# Kills game launchers during weekday work hours (Mon–Thu 06:00–17:00,
# Fri 06:00–13:00; the hours live in steam_blocked_now in lib.nix).
# Off by default: discipline.steamBlocker.enable.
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
  blocker = pkgs.writeShellApplication {
    name = "discipline-steam-blocker";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.flatpak
      pkgs.procps
    ];
    excludeShellChecks = [ "SC1091" ];
    text = ''
      # shellcheck source=/dev/null
      source ${dlib.scheduleSh}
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
  };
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
    systemd.services.steam-blocker = unit "Kill game launchers during weekday work hours";
    systemd.timers.steam-blocker =
      timer "Game blocker, every 5 min during work hours" "*-*-* 06..16:00/5:00"
        "steam-blocker.service";
    # Watchdog: still culls launched games within a minute if the main timer is masked.
    systemd.services.steam-guard = unit "Watchdog: kill game launchers if the main blocker was defeated";
    systemd.timers.steam-guard =
      timer "Game blocker watchdog, every minute during work hours" "*-*-* 06..16:*:00"
        "steam-guard.service";
  };
}
