# The repo's own scripts and tools, as a callPackage set. flake.nix exposes
# this as `pkgs.jonkoi.*` through an overlay, so both NixOS and Home Manager
# modules can reference them without threading imports around.
{
  pkgs,
  hostVars,
  username,
}:
let
  # Shared colours (modules/home/palette.nix); the koi-themed ones resolve at runtime.
  palette = import ../modules/home/palette.nix { inherit username; };
in
{
  emoji-picker = pkgs.callPackage ./emoji-picker.nix { };
  idle-ctl = pkgs.callPackage ./idle-ctl.nix { };
  yad-css = pkgs.callPackage ./yad-css.nix { inherit palette; };
  openclaude = pkgs.callPackage ./openclaude/package.nix { };
  list-hypr-bindings = pkgs.callPackage ./list-hypr-bindings.nix {
    inherit palette;
    binds = import ../modules/home/hyprland/binds.nix { inherit (hostVars) terminal browser; };
  };
  rofi-launcher = pkgs.callPackage ./rofi-launcher.nix { };
  screenshootin = pkgs.callPackage ./screenshootin.nix { };
  svgview = pkgs.callPackage ./svgview/package.nix { };
  system-settings = pkgs.callPackage ./system-settings.nix { inherit palette; };
  vaultwarden-backup = pkgs.callPackage ./vaultwarden-backup.nix { };
  web-search = pkgs.callPackage ./web-search.nix { };
  zed-open = pkgs.callPackage ./zed-open.nix { };
}
