{
  pkgs,
  lib,
  osConfig,
  hostVars,
  ...
}:

# Desktop session daemons, as systemd user services bound to
# graphical-session.target instead of `exec-once = sleep N && ...` lines.
# (hypridle and swaync have their own modules; waybar is in waybar.nix.)
{
  # nm-applet: preferStatusNotifierItems makes HM pass --indicator (tray icon).
  services.network-manager-applet.enable = true;
  xsession.preferStatusNotifierItems = true;

  # PolicyKit authentication agent (replaces lxqt-policykit-agent).
  services.hyprpolkitagent.enable = true;

  # wayvnc remote desktop of the primary output. No auth of its own: it is only
  # reachable from the OpenVPN subnet (firewall rule in modules/system/remote-access.nix).
  # Written as a plain unit because HM's services.wayvnc cannot pass --output.
  systemd.user.services.wayvnc = lib.mkIf osConfig.jonkoi.remoteAccess.enable {
    Unit = {
      Description = "wayvnc remote desktop (VPN subnet only)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStart = "${lib.getExe pkgs.wayvnc} --output=${hostVars.primaryMonitor} 0.0.0.0 ${toString osConfig.jonkoi.remoteAccess.vncPort}";
      Restart = "on-failure";
      RestartSec = 5;
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Unmute and reset the default sink to 100% once per login.
  systemd.user.services.audio-defaults = {
    Unit = {
      Description = "Unmute and set the default sink volume at login";
      After = [
        "wireplumber.service"
        "graphical-session.target"
      ];
      Requires = [ "wireplumber.service" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "audio-defaults" ''
        # The default sink can take a moment to appear after wireplumber starts.
        for _ in $(seq 1 20); do
          ${pkgs.wireplumber}/bin/wpctl inspect @DEFAULT_AUDIO_SINK@ >/dev/null 2>&1 && break
          sleep 0.5
        done
        ${pkgs.wireplumber}/bin/wpctl set-mute @DEFAULT_AUDIO_SINK@ 0
        ${pkgs.wireplumber}/bin/wpctl set-volume @DEFAULT_AUDIO_SINK@ 1.0
      '';
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };
}
