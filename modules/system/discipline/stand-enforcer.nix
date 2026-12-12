# Quarter-hourly 50% chance (at most once an hour, 09:00–17:59) of raising the
# standing desk for 15 minutes through its ESPHome controller.
#
# Two units: stand-enforcer (root, for notifications into the user's session,
# no network) decides when; desk-control@{stand,sit} (throwaway DynamicUser,
# network to the desk only) talks to the ESP32. The desk key is a credential of
# desk-control only, so the user still can't read it.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.discipline;
  scfg = cfg.standEnforcer;
  dlib = import ./lib.nix {
    inherit lib pkgs cfg;
    uid = config.users.users.${cfg.user}.uid;
  };
  python = pkgs.python312.withPackages (ps: [ ps.aioesphomeapi ]);

  # Hardening shared by both units: read-only system, no kernel or clock
  # changes, no new namespaces, and no root capabilities that could reach
  # beyond the service (modules, raw devices, ptrace, mounts, firewall).
  sandbox = {
    ProtectSystem = "strict";
    PrivateTmp = true;
    ProtectKernelTunables = true;
    ProtectKernelModules = true;
    ProtectKernelLogs = true;
    ProtectControlGroups = true;
    ProtectClock = true;
    ProtectHostname = true;
    RestrictNamespaces = true;
    RestrictRealtime = true;
    RestrictSUIDSGID = true;
    LockPersonality = true;
    NoNewPrivileges = true;
    SystemCallArchitectures = "native";
    CapabilityBoundingSet = "~CAP_SYS_ADMIN CAP_SYS_MODULE CAP_SYS_RAWIO CAP_SYS_PTRACE CAP_SYS_BOOT CAP_SYS_TIME CAP_NET_ADMIN CAP_BPF CAP_PERFMON CAP_MKNOD CAP_SYS_CHROOT CAP_LINUX_IMMUTABLE CAP_MAC_ADMIN CAP_MAC_OVERRIDE CAP_SYSLOG CAP_WAKE_ALARM";
  };

  deskControl = pkgs.writeScript "desk-control" ''
    #!${python}/bin/python3
    import os
    import sys
    import asyncio
    from pathlib import Path
    import aioesphomeapi

    HOST = "${scfg.host}"
    PORT = ${toString scfg.port}
    PSK = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "esphome-psk").read_text().strip()
    BUTTONS = ${builtins.toJSON scfg.buttons}
    # Target for "stand" in the desk's units (inches); None = the Stand preset.
    STAND_HEIGHT = ${if scfg.standHeight == null then "None" else toString scfg.standHeight}

    async def go_to_height(cli, target):
        """Drive the desk to `target` via its "Desk height" number entity.
        Returns False (nothing sent) if the entity or a current reading is missing."""
        entities, _ = await cli.list_entities_services()
        # Newer ESPHome firmware no longer sends object_id, so match on the name too.
        number = next((e for e in entities
                       if isinstance(e, aioesphomeapi.NumberInfo)
                       and (e.object_id == "desk_height" or e.name.lower() == "desk height")), None)
        if number is None:
            print("No 'Desk height' number entity on the desk; numbers it has: "
                  + ", ".join(f"{e.name!r} (object_id {e.object_id!r})" for e in entities
                              if isinstance(e, aioesphomeapi.NumberInfo)), file=sys.stderr)
            return False

        height = {}
        seen = asyncio.Event()
        def on_state(st):
            if st.key == number.key and not st.missing_state and st.state == st.state:  # not NaN
                height["now"] = st.state
                seen.set()
        cli.subscribe_states(on_state)

        # The on-device move compares against the current height, so it must be known.
        try:
            await asyncio.wait_for(seen.wait(), 5)
        except asyncio.TimeoutError:
            print("Current desk height unknown", file=sys.stderr)
            return False

        print(f"Desk at {height['now']:.1f}, moving to {target:.1f}")
        cli.number_command(number.key, float(target))
        # Best effort: wait for it to arrive so the log shows where it ended up.
        loop = asyncio.get_running_loop()
        deadline = loop.time() + 60
        while loop.time() < deadline and abs(height["now"] - target) > 0.5:
            await asyncio.sleep(1)
        print(f"Desk now at {height['now']:.1f}")
        return True

    async def main():
        action = sys.argv[1] if len(sys.argv) > 1 else None
        if action not in BUTTONS:
            print("Usage: desk-control [sit|stand]", file=sys.stderr)
            sys.exit(1)
        cli = aioesphomeapi.APIClient(HOST, PORT, password="", noise_psk=PSK)
        try:
            await cli.connect(login=True)
            if action == "stand" and STAND_HEIGHT is not None and await go_to_height(cli, STAND_HEIGHT):
                pass
            else:
                if action == "stand" and STAND_HEIGHT is not None:
                    print("Falling back to the Stand preset", file=sys.stderr)
                result = cli.button_command(BUTTONS[action])
                if asyncio.iscoroutine(result):
                    await result
                print(f"Sent {action} command to desk")
                await asyncio.sleep(1)
            await cli.disconnect()
        except Exception as e:
            print(f"Failed to send {action} command: {e}", file=sys.stderr)
            sys.exit(1)

    asyncio.run(main())
  '';

  enforcer = pkgs.writeShellApplication {
    name = "discipline-stand-enforcer";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      pkgs.systemd
      dlib.notify
      dlib.paused
    ];
    text = ''
      log() { echo "[stand-enforcer] $(date '+%F %T') $*"; }

      if discipline-paused; then
        log "Discipline paused. Skipping."
        exit 0
      fi

      # Re-entrancy guard (STATE_DIRECTORY comes from systemd's StateDirectory=)
      exec 200>"$STATE_DIRECTORY/.lock"
      if ! flock -n 200; then
        log "Another instance is already running. Exiting."
        exit 0
      fi

      ROLL=$((RANDOM % 2))
      if [ "$ROLL" -ne 0 ]; then
        log "Roll was $ROLL (not 0). Skipping."
        exit 0
      fi

      STAMP=$(date +%Y-%m-%d-%H)
      if [ "$(cat "$STATE_DIRECTORY/last-hour" 2>/dev/null || true)" = "$STAMP" ]; then
        log "Already ran this hour ($STAMP). Skipping."
        exit 0
      fi
      printf '%s\n' "$STAMP" > "$STATE_DIRECTORY/last-hour"

      log "Roll was 0. STAND TIME!"
      discipline-notify normal "Stand Enforcer" "Standing break - 15 minutes" || true
      systemctl start desk-control@stand.service || log "WARNING: failed to send stand command (journalctl -u desk-control@stand)"
      sleep 900
      systemctl start desk-control@sit.service || log "WARNING: failed to send sit command (journalctl -u desk-control@sit)"
      discipline-notify normal "Stand Enforcer" "Standing break complete" || true
      log "Stand enforcement complete."
    '';
  };
in
{
  config = lib.mkIf (cfg.enable && scfg.enable) {
    systemd.services.stand-enforcer = {
      description = "Random standing desk enforcement (50% chance, max once per hour, 9AM-5PM)";
      # Silent until the key has been provisioned on this machine.
      unitConfig.ConditionPathExists = scfg.pskFile;
      serviceConfig = sandbox // {
        Type = "oneshot";
        ExecStart = lib.getExe enforcer;
        StateDirectory = "discipline/stand-enforcer";
        TimeoutStartSec = "1200";
        # Root only to reach the user's session bus (runuser) and start
        # desk-control; nothing here needs the network.
        PrivateNetwork = true;
        IPAddressDeny = "any";
        RestrictAddressFamilies = [
          "AF_UNIX"
          "AF_NETLINK"
        ];
        # /run/user/<uid>/bus must stay reachable for notifications.
        ProtectHome = "read-only";
      };
    };

    # One desk command per run, as a throwaway user that can only reach the desk.
    systemd.services."desk-control@" = {
      description = "Send '%i' to the standing desk";
      unitConfig.ConditionPathExists = scfg.pskFile;
      serviceConfig = sandbox // {
        Type = "oneshot";
        ExecStart = "${deskControl} %i";
        DynamicUser = true;
        LoadCredential = [ "esphome-psk:${scfg.pskFile}" ];
        TimeoutStartSec = "120";
        ProtectHome = true;
        PrivateDevices = true;
        PrivateUsers = true;
        CapabilityBoundingSet = "";
        IPAddressDeny = "any";
        IPAddressAllow = scfg.host;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX" # asyncio's internal socketpair
        ];
      };
    };
    systemd.timers.stand-enforcer = {
      description = "Quarter-hourly trigger for standing desk enforcement (9AM-5PM)";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 09..17:00,15,30,45:00";
        RandomizedDelaySec = "300";
        Persistent = false;
        Unit = "stand-enforcer.service";
      };
    };
  };
}
