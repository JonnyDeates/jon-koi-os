# Host-specific values for this machine. flake.nix passes this attrset to every
# NixOS and Home Manager module as `hostVars`, so nothing under modules/ needs
# to hardcode a monitor name, interface, IP, path or locale.
rec {
  system = "x86_64-linux";

  # Git identity
  gitUsername = "JonnyDeates";
  gitEmail = "jonnydeates@gmail.com";

  timeZone = "America/Chicago";
  locale = "en_US.UTF-8";

  # Where this flake is checked out (used by the build-os/upgrade-os aliases).
  flakePath = "/home/jonkoi/jon-koi-os";

  # Monitors. `primary` gets the lock screen, VNC and login focus; `preview`
  # is where the space-wallpaper previews render.
  monitors = [
    {
      name = "DP-1";
      mode = "2560x1440@144";
      position = "auto";
      scale = 1;
      primary = true;
    }
    {
      name = "DP-2";
      mode = "3840x2160@120";
      position = "auto-right";
      scale = 2;
      preview = true;
    }
    {
      name = "DP-3";
      mode = "3840x2160@60";
      position = "auto-left";
      scale = 2;
      transform = 3;
    }
  ];
  monitorNames = map (m: m.name) monitors;
  primaryMonitor = (builtins.head (builtins.filter (m: m.primary or false) monitors)).name;
  previewMonitor = (builtins.head (builtins.filter (m: m.preview or false) monitors)).name;
  # Hyprland `monitor =` values generated from `monitors` (plus a catch-all).
  hyprlandMonitors = [
    ",preferred,auto,1"
  ]
  ++ map (
    m:
    "${m.name}, ${m.mode}, ${m.position}, ${toString m.scale}"
    + (if m ? transform then ", transform, ${toString m.transform}" else "")
  ) monitors;

  # Waybar / programs
  clock24h = true;
  browser = "brave"; # google-chrome-stable for google-chrome
  terminal = "kitty";

  # Network
  lanInterface = "eno1"; # wired NIC: Wake-on-LAN + VPN traffic arrives here
  vpnSubnet = "10.0.8.0/24"; # must match pfSense OpenVPN "IPv4 Tunnel Network"
  printerAllowedIps = [
    "192.168.1.139"
    "192.168.1.9"
  ];
  esp32 = {
    # Flexispot desk controller (ESPHome)
    host = "192.168.1.7";
    port = 6053;
  };
}
