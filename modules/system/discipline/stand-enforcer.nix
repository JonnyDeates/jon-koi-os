# Quarter-hourly 50% chance (at most once an hour, 09:00–17:59) of raising the
# standing desk for 15 minutes through its ESPHome controller. Runs as root so
# the desk key (LoadCredential) is never readable by the user.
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

    async def main():
        action = sys.argv[1] if len(sys.argv) > 1 else None
        if action not in BUTTONS:
            print("Usage: desk-control [sit|stand]", file=sys.stderr)
            sys.exit(1)
        cli = aioesphomeapi.APIClient(HOST, PORT, password="", noise_psk=PSK)
        try:
            await cli.connect(login=True)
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
      ${deskControl} stand || log "WARNING: failed to send stand command"
      sleep 900
      ${deskControl} sit || log "WARNING: failed to send sit command"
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
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe enforcer;
        LoadCredential = [ "esphome-psk:${scfg.pskFile}" ];
        StateDirectory = "discipline/stand-enforcer";
        TimeoutStartSec = "1200";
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
