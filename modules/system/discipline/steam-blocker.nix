# Kills game launchers during weekday work hours (Mon–Thu 06:00–17:00,
# Fri 06:00–13:00; the hours live in steam_blocked_now in lib.nix).
#
# discipline.steamBlocker.enable installs the timers and the on/off switch;
# the blocker only acts while it's switched on (a root-owned flag in stateDir).
# `steam-blocker on|off|status` (also the checkbox in system-settings) flips it
# through a root helper that turns it on any time but refuses to turn it off
# during block hours.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.discipline;
  dlib = import ./lib.nix {
    inherit lib pkgs cfg;
    uid = config.users.users.${cfg.user}.uid;
  };
  shell =
    name: runtimeInputs: text:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      excludeShellChecks = [ "SC1091" ]; # sourcing the generated schedule library
      text = ''
        # shellcheck source=/dev/null
        source ${dlib.scheduleSh}
      ''
      + text;
    };

  blocker = shell "discipline-steam-blocker" [ pkgs.coreutils pkgs.flatpak pkgs.procps ] ''
    steam_blocker_on || exit 0
    steam_blocked_now || exit 0
    flatpak kill com.valvesoftware.Steam 2>/dev/null || true
    pkill -f "steamwebhelper" 2>/dev/null || true
    pkill -f "/steam" 2>/dev/null || true
    pkill -fi "r2modman" 2>/dev/null || true
    pkill -fi "prismlauncher" 2>/dev/null || true
    # Minecraft: target its main classes so unrelated Java processes survive
    pkill -f "net.minecraft" 2>/dev/null || true
    pkill -f "minecraft.launcher" 2>/dev/null || true
  '';

  # Root helper behind `sudo` (NOPASSWD). Exit codes: 0 ok, 3 usage,
  # 4 state write failed, 7 can't switch off during block hours.
  helper = shell "steam-blocker-helper" [ pkgs.coreutils ] ''
    flag="$DISCIPLINE_STATE_DIR/steam-blocker-on"
    case "''${1:-}" in
      on)
        install -d -m 0755 "$DISCIPLINE_STATE_DIR"
        touch "$flag" || exit 4
        chmod 0644 "$flag"
        # Act right away instead of waiting for the next timer tick.
        ${lib.getExe blocker} || true
        ;;
      off)
        if steam_blocker_on && steam_blocked_now; then
          echo "steam-blocker-helper: can't switch off during block hours" >&2
          exit 7
        fi
        rm -f "$flag" || exit 4
        ;;
      *)
        echo "usage: steam-blocker-helper on|off" >&2
        exit 3
        ;;
    esac
  '';

  wrapper = shell "steam-blocker" [ pkgs.coreutils dlib.notify ] ''
    case "''${1:-status}" in
      status)
        if steam_blocker_on; then echo on; else echo off; exit 1; fi
        ;;
      on | off)
        rc=0
        OUT=$(/run/wrappers/bin/sudo /run/current-system/sw/bin/steam-blocker-helper "$1" 2>&1) || rc=$?
        case "$rc" in
          0)
            if [ "$1" = on ]; then MSG="Steam blocker on (Mon–Thu 06–17, Fri 06–13)."; else MSG="Steam blocker off."; fi
            ;;
          7) MSG="Can't switch the Steam blocker off during block hours. Try again after them." ;;
          *) MSG="Steam blocker: failed (code $rc): $OUT" ;;
        esac
        echo "$MSG"
        discipline-notify normal "Steam Blocker" "$MSG" || true
        exit "$rc"
        ;;
      *)
        echo "usage: steam-blocker on|off|status" >&2
        exit 3
        ;;
    esac
  '';

  unit = description: {
    inherit description;
    unitConfig.RefuseManualStop = true;
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe blocker;
    };
  };
  timer = description: onCalendar: unitName: {
    inherit description;
    wantedBy = [ "timers.target" ];
    unitConfig.RefuseManualStop = true;
    timerConfig = {
      OnCalendar = onCalendar;
      Persistent = false;
      Unit = unitName;
    };
  };
in
{
  config = lib.mkIf (cfg.enable && cfg.steamBlocker.enable) {
    environment.systemPackages = [
      helper # must be in /run/current-system/sw/bin for sudo's secure_path
      wrapper
    ];
    security.sudo.extraConfig = ''
      ${cfg.user} ALL=(root) NOPASSWD: /run/current-system/sw/bin/steam-blocker-helper
    '';

    systemd.services.steam-blocker = unit "Kill game launchers during weekday work hours";
    systemd.timers.steam-blocker =
      timer "Game blocker, every 5 min during work hours" "Mon..Fri *-*-* 06..16:00/5:00"
        "steam-blocker.service";
    # Watchdog: still culls launched games within a minute if the main timer is masked.
    systemd.services.steam-guard = unit "Watchdog: kill game launchers if the main blocker was defeated";
    systemd.timers.steam-guard =
      timer "Game blocker watchdog, every minute during work hours" "Mon..Fri *-*-* 06..16:*:00"
        "steam-guard.service";
  };
}
