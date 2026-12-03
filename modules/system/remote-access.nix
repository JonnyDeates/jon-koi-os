{
  pkgs,
  lib,
  config,
  ...
}:

# Remote access through the OpenVPN server on pfSense. VPN clients (iPad,
# laptop) get an address in `vpnSubnet`, and pfSense routes them onto the LAN
# without NAT, so traffic arrives on the LAN interface from that subnet. On top of that:
#   - SSH (port 22, already enabled in core.nix)
#   - wayvnc remote desktop of the Hyprland session (port 5900), allowed ONLY
#     from the VPN subnet. wayvnc has no auth of its own here; the OpenVPN
#     cert + login is the gate, so never open 5900 more widely.
#
# Enabled and parameterised through jonkoi.remoteAccess (modules/system/options.nix).
let
  cfg = config.jonkoi.remoteAccess;
  inherit (cfg) vpnSubnet interface vncPort;
in
{
  config = lib.mkIf cfg.enable {
    networking.firewall.extraCommands = ''
      iptables -A nixos-fw -p tcp -s ${vpnSubnet} --dport ${toString vncPort} -j nixos-fw-accept
    '';
    networking.firewall.extraStopCommands = ''
      iptables -D nixos-fw -p tcp -s ${vpnSubnet} --dport ${toString vncPort} -j nixos-fw-accept 2>/dev/null || true
    '';

    # Wake-on-LAN: keep the NIC listening for magic packets while powered off.
    # pfSense (always on) sends the packet: Services > Wake-on-LAN, MAC of the LAN NIC.
    # Also needs WoL enabled and ErP/deep-sleep disabled in the BIOS.
    networking.interfaces.${interface}.wakeOnLan.enable = true;

    # Autologin is intentionally off: SDDM asks for a password at boot.
    # (wayvnc only starts once the Hyprland session is logged in.)
    services.displayManager.defaultSession = "hyprland";

    environment.systemPackages = [
      pkgs.ethtool
    ];
  };
}
