{
  pkgs,
  options,
  host,
  ...
}:
{

  # Enable networking
  networking.networkmanager.enable = true;
  networking.hostName = "${host}";
  networking.timeServers = options.networking.timeServers.default ++ [ "pool.ntp.org" ];

  environment.systemPackages = with pkgs; [
    # A system tray applet that provides a graphical interface for managing network connections via NetworkManager.
    networkmanagerapplet
    # Official Proton VPN app; it creates its WireGuard/OpenVPN tunnels through
    # NetworkManager and keeps the login in the Secret Service (gnome-keyring).
    unstable.protonvpn-gui # stable lags; Proton blocks old versions
  ];
  programs = {
    # Network diagnostics tool
    mtr.enable = true;
  };
  networking.firewall = {
    enable = true;
    # WireGuard VPNs (Proton) route replies through the tunnel, which the
    # strict reverse-path check drops; "loose" still rejects unroutable sources.
    checkReversePath = "loose";
    # enp15s0u2 is the USB network link to the Spotify Car Thing (DeskThing).
    # Only the DeskThing server port is open on it; it used to be every TCP
    # port, which also exposed sshd, CUPS and wayvnc on that link.
    interfaces."enp15s0u2".allowedTCPPorts = [ 8891 ];
  };
}
