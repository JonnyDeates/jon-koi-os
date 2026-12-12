{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.jonkoi.virtualization;
in
{
  config = lib.mkMerge [
    (lib.mkIf cfg.docker.enable {
      virtualisation.docker = {
        enable = true;
        package = pkgs.docker_29;
        # Socket-activated: the daemon starts on first use instead of at boot.
        enableOnBoot = false;
        # Published ports ("5432:5432") bind to localhost unless a compose file
        # names an address. Docker's own iptables rules bypass the NixOS
        # firewall, so the default would otherwise put every container on the LAN.
        daemon.settings.ip = "127.0.0.1";
      };
      environment.systemPackages = [ pkgs.docker-compose ];
    })
    (lib.mkIf cfg.podman.enable {
      virtualisation.podman = {
        enable = true;
        defaultNetwork.settings.dns_enabled = true;
      };
      environment.systemPackages = [ pkgs.distrobox ];
    })
    (lib.mkIf cfg.libvirt.enable {
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
      environment.systemPackages = [ pkgs.virt-viewer ];
    })
  ];
}
