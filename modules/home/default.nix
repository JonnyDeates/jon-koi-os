{
  # Shared colours/font for every home module (see palette.nix).
  _module.args.palette = import ./palette.nix;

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
    ./session.nix
    ./deskthing.nix
    ./docker-apps.nix
  ];
}
