{ pkgs, ... }:

# The repo's own scripts (pkgs/, exposed as pkgs.jonkoi by the overlay in flake.nix).
# shutdown-postpone now comes from the discipline module (system packages).
{
  home.packages = with pkgs.jonkoi; [
    emoji-picker
    idle-ctl
    list-hypr-bindings
    rofi-launcher
    screenshootin
    svgview
    system-settings
    vaultwarden-backup
    web-search
    zed-open
  ];
}
