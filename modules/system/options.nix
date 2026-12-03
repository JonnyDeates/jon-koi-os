{ lib, hostVars, ... }:

# Feature toggles for the machine-specific parts of modules/system. The host
# (hosts/<host>/config.nix) flips these; the modules themselves stay generic.
let
  inherit (lib) mkEnableOption mkOption types;
in
{
  options.jonkoi = {
    remoteAccess = {
      enable = mkEnableOption "Wake-on-LAN, VPN-only wayvnc and the Hyprland default session for remote use";
      interface = mkOption {
        type = types.str;
        default = hostVars.lanInterface;
        description = "Wired NIC that receives Wake-on-LAN packets and VPN traffic.";
      };
      vpnSubnet = mkOption {
        type = types.str;
        default = hostVars.vpnSubnet;
        description = "CIDR of OpenVPN clients; the only source allowed to reach wayvnc.";
      };
      vncPort = mkOption {
        type = types.port;
        default = 5900;
      };
    };

    gaming.enable = mkEnableOption "Flatpak game launchers, gamemode, steamcmd and the Steam sysctl";

    virtualization = {
      docker.enable = mkEnableOption "Docker (socket-activated) and docker-compose";
      podman.enable = mkEnableOption "Podman";
      libvirt.enable = mkEnableOption "libvirtd, virt-manager and virt-viewer";
      kubernetes.enable = mkEnableOption "kubectl, helm and minikube";
    };

    vaultwarden.enable = mkEnableOption "the local Vaultwarden instance behind Caddy";
    printerMaintenance.enable = mkEnableOption "the twice-monthly Epson head-cleaning print";
    deskthing.enable = mkEnableOption "Spotify Car Thing (DeskThing) udev rules and USB reset";
  };
}
