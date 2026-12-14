{
  config,
  pkgs,
  lib,
  utils,
  username,
  ...
}:

# Transmission as a system daemon that only exists while the Proton VPN tunnel
# does, and whose traffic may only leave through that tunnel.
#
#  1. Lifecycle: the service is bound to the tunnel's network device. systemd
#     starts it when the interface appears (Proton connects) and stops it when
#     the interface disappears (Proton disconnects). It does not start at boot,
#     and a manual start without the tunnel fails.
#  2. Firewall: the daemon runs as its own "transmission" user; anything that
#     user sends out of an interface other than the tunnel or loopback is
#     rejected. This covers the moments between the tunnel dropping and
#     systemd stopping the service.
#
# UI: the web interface at http://localhost:9091 (only while connected).
let
  cfg = config.jonkoi.torrent;
  user = config.services.transmission.user;
  chain = "transmission-vpn-only";
  device = "sys-subsystem-net-devices-${utils.escapeSystemdPath cfg.vpnInterface}.device";
in
{
  config = lib.mkIf cfg.enable {
    services.transmission = {
      enable = true;
      package = pkgs.transmission_4; # stateVersion predates 25.11, so no default
      openPeerPorts = false;
      openRPCPort = false;
      # RPC needs a password: any local process (flatpaks share the host
      # network) could otherwise set script-torrent-done-filename and run
      # commands as transmission. File (root, 0600): {"rpc-password": "..."}
      credentialsFile = "/var/lib/secrets/transmission-rpc.json";
      # The module bind-mounts the download folders into the daemon's sandbox,
      # so their parents may stay private; the user is in the transmission group.
      downloadDirPermissions = "775";
      settings = {
        download-dir = "${cfg.dir}";
        # Unfinished files on the same disk, so completion is a rename, not a copy.
        incomplete-dir = "${cfg.dir}/.incomplete";
        umask = "002"; # group-writable files so the desktop user can move/delete them
        rpc-authentication-required = true;
        rpc-username = "jonkoi";
        rpc-bind-address = "127.0.0.1";
        rpc-whitelist = "127.0.0.1,::1";
        rpc-host-whitelist-enabled = true;
        rpc-host-whitelist = "localhost";
        # UPnP/NAT-PMP would ask the home router to open a port on the real IP.
        port-forwarding-enabled = false;
      };
    };

    systemd.services.transmission = {
      # Started by the tunnel device appearing, not at boot.
      wantedBy = lib.mkForce [ device ];
      # Stopped as soon as the device goes away; cannot start without it.
      bindsTo = [ device ];
      after = [ device ];
      # The disk is an automount with nofail: never run without it mounted.
      unitConfig.RequiresMountsFor = [ cfg.dir ];
    };

    users.users.${username}.extraGroups = [ config.services.transmission.group ];

    # Kill switch scoped to the transmission user (IPv4 and IPv6).
    networking.firewall.extraCommands = ''
      ip46tables -D OUTPUT -m owner --uid-owner ${user} -j ${chain} 2>/dev/null || true
      ip46tables -F ${chain} 2>/dev/null || true
      ip46tables -X ${chain} 2>/dev/null || true
      ip46tables -N ${chain}
      ip46tables -A ${chain} -o lo -j RETURN
      ip46tables -A ${chain} -o ${cfg.vpnInterface} -j RETURN
      # WireGuard's encrypted copy of each packet (bound for the Proton server
      # over the real link) is still owned by the transmission socket, but
      # carries the tunnel's fwmark. NetworkManager picks that mark, so match
      # any mark: transmission never marks its own plaintext traffic.
      ip46tables -A ${chain} -p udp -m mark ! --mark 0x0 -j RETURN
      ip46tables -A ${chain} -j REJECT
      ip46tables -A OUTPUT -m owner --uid-owner ${user} -j ${chain}
    '';
    networking.firewall.extraStopCommands = ''
      ip46tables -D OUTPUT -m owner --uid-owner ${user} -j ${chain} 2>/dev/null || true
      ip46tables -F ${chain} 2>/dev/null || true
      ip46tables -X ${chain} 2>/dev/null || true
    '';
  };
}
