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
