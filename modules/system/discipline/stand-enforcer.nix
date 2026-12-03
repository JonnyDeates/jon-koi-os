{
  pkgs,
  username,
  hostVars,
  ...
}:

let
  pause = import ./pause.nix { inherit pkgs; };
  pythonWithDeps = pkgs.python312.withPackages (ps: [ ps.aioesphomeapi ]);

  # The ESPHome noise key lives in a root-only file and is handed to the
  # service through systemd's LoadCredential= (see serviceConfig below).
  pskFile = "/var/lib/secrets/esphome-psk";

  deskControlScript = pkgs.writeScript "desk-control" ''
    #!${pythonWithDeps}/bin/python3
    import os
    import sys
    import asyncio
    from pathlib import Path
    import aioesphomeapi

    ESP32_HOST = "${hostVars.esp32.host}"
    ESP32_PORT = ${toString hostVars.esp32.port}
    NOISE_PSK = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "esphome-psk").read_text().strip()

    BUTTONS = {
        "sit": 577793763,
        "stand": 1214700371,
    }

    async def main():
        action = sys.argv[1] if len(sys.argv) > 1 else None
        if action not in BUTTONS:
            print(f"Usage: desk-control [sit|stand]", file=sys.stderr)
            sys.exit(1)

        cli = aioesphomeapi.APIClient(ESP32_HOST, ESP32_PORT, password="", noise_psk=NOISE_PSK)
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

  standEnforcerScript = pkgs.writeShellScript "stand-enforcer" ''
    LOCK_FILE="/tmp/stand-enforcer.lock"
    LOG_TAG="stand-enforcer"

    log() {
      echo "[$LOG_TAG] $(date '+%Y-%m-%d %H:%M:%S') $1"
    }

    if ${pause.check}; then
      log "Discipline paused until ${pause.until}. Skipping."
      exit 0
    fi

    # Re-entrancy guard
    exec 200>"$LOCK_FILE"
    if ! ${pkgs.util-linux}/bin/flock -n 200; then
      log "Another instance is already running. Exiting."
      exit 0
    fi

    # 50% probability gate (RANDOM % 2 == 0)
    ROLL=$(( RANDOM % 2 ))
    if [ "$ROLL" -ne 0 ]; then
      log "Roll was $ROLL (not 0). Skipping stand enforcement."
      exit 0
    fi

    # Once-per-hour guard: skip if already ran this hour
    HOUR_STAMP=$(date +%Y-%m-%d-%H)
    STATE_FILE="/tmp/stand-enforcer-''${HOUR_STAMP}"
    if [ -f "$STATE_FILE" ]; then
      log "Already ran this hour ($HOUR_STAMP). Skipping."
      exit 0
    fi
    touch "$STATE_FILE"

    log "Roll was 0. STAND TIME!"

    # Notification
    ${pkgs.libnotify}/bin/notify-send -u normal -a "Stand Enforcer" \
      "Standing break - 15 minutes"

    # Raise desk via ESP32
    log "Sending STAND command to desk via ESP32..."
    ${deskControlScript} stand || log "WARNING: Failed to send stand command"

    # Wait 15 minutes
    sleep 900

    # Lower desk via ESP32
    log "Sending SIT command to desk via ESP32..."
    ${deskControlScript} sit || log "WARNING: Failed to send sit command"

    ${pkgs.libnotify}/bin/notify-send -u normal -a "Stand Enforcer" \
      "Standing break complete"

    log "Stand enforcement complete."
  '';
in
{
  config = {
    systemd.services.stand-enforcer = {
      description = "Random standing desk enforcement (50% chance, max once per hour, 9AM-5PM)";
      # Stay quiet until the secret has been provisioned on this machine.
      unitConfig.ConditionPathExists = pskFile;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = false;
        User = "${username}";
        LoadCredential = [ "esphome-psk:${pskFile}" ];
        Environment = [
          "DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus"
          "WAYLAND_DISPLAY=wayland-1"
          "XDG_RUNTIME_DIR=/run/user/1000"
        ];
        ExecStart = "${standEnforcerScript}";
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
