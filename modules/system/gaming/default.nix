{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [ ./flatpak.nix ];

  config = lib.mkIf config.jonkoi.gaming.enable {
    programs.gamemode.enable = true; # also creates the gamemode group users.nix refers to
    boot.kernel.sysctl."vm.max_map_count" = 2147483642; # needed by some Steam games
    environment.systemPackages = [ pkgs.steamcmd ]; # dedicated servers, workshop mods
  };
}
