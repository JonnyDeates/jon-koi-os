{
  pkgs,
  lib,
  config,
  osConfig,
  hostVars,
  ...
}:

# Desktop session daemons, as systemd user services bound to
# graphical-session.target instead of `exec-once = sleep N && ...` lines.
# (hypridle and swaync have their own modules; waybar is in waybar.nix.)
let
  wayvncDir = "${config.xdg.configHome}/wayvnc";
  wayvncConfig = pkgs.writeText "wayvnc.conf" ''
    enable_auth=true
    enable_pam=true
    rsa_private_key_file=${wayvncDir}/rsa_key.pem
    private_key_file=${wayvncDir}/tls_key.pem
    certificate_file=${wayvncDir}/tls_cert.pem
  '';
in
{
  # nm-applet: preferStatusNotifierItems makes HM pass --indicator (tray icon).
  services.network-manager-applet.enable = true;
  xsession.preferStatusNotifierItems = true;

  # PolicyKit authentication agent (replaces lxqt-policykit-agent).
  services.hyprpolkitagent.enable = true;

  # wayvnc remote desktop of the primary output. Only reachable from the OpenVPN
  # subnet on the LAN NIC (modules/system/remote-access.nix), and it asks for your
  # login password too (PAM), because local programs, flatpaks included, can
  # reach it over loopback, where the firewall does not apply.
  # Encryption: RSA-AES (RealVNC Viewer etc.) or VeNCrypt/TLS (most other clients).
  # The keys are generated on first start in ~/.config/wayvnc.
  # Written as a plain unit because HM's services.wayvnc cannot pass --output.
  systemd.user.services.wayvnc = lib.mkIf osConfig.jonkoi.remoteAccess.enable {
    Unit = {
      Description = "wayvnc remote desktop (VPN subnet only, password required)";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      ExecStartPre = pkgs.writeShellScript "wayvnc-keys" ''
        set -eu
        dir="${wayvncDir}"
        mkdir -p "$dir" && chmod 700 "$dir"
        [ -e "$dir/rsa_key.pem" ] || ${pkgs.openssl}/bin/openssl genrsa -traditional -out "$dir/rsa_key.pem" 4096
        [ -e "$dir/tls_key.pem" ] || ${pkgs.openssl}/bin/openssl req -x509 -newkey ec \
          -pkeyopt ec_paramgen_curve:secp384r1 -sha384 -days 3650 -nodes \
          -keyout "$dir/tls_key.pem" -out "$dir/tls_cert.pem" -subj /CN=wayvnc
        chmod 600 "$dir"/*.pem
      '';
      ExecStart = "${lib.getExe pkgs.wayvnc} --config=${wayvncConfig} --output=${hostVars.primaryMonitor} 0.0.0.0 ${toString osConfig.jonkoi.remoteAccess.vncPort}";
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
