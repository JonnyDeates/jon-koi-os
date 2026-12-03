{ pkgs, ... }:

# The repo's own scripts (pkgs/, exposed as pkgs.jonkoi by the overlay in flake.nix).
{
  home.packages =
    (with pkgs.jonkoi; [
      emoji-picker
      list-hypr-bindings
      rofi-launcher
      screenshootin
      svgview
      system-settings
      vaultwarden-backup
      web-search
      zed-open
    ])
    ++ [
      # Moves into the discipline module in Phase D.
      (import ../system/discipline/shutdown-postpone.nix { inherit pkgs; })
    ];
}
