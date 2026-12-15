{ username, ... }:
{
  # Shared colours/font for every home module (see palette.nix).
  _module.args.palette = import ./palette.nix { inherit username; };

  imports = [
    ./files.nix
    ./theme.nix
    ./shell.nix
    ./packages.nix
    ./hyprland
    ./rofi
    ./wlogout/wlogout.nix
    ./emoji.nix
    ./swaync.nix
    ./waybar.nix
    ./night-light.nix
    ./koi-theme
    ./session.nix
    ./deskthing.nix
    ./docker-apps.nix
  ];
}
