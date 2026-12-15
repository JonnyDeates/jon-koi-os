# Shared colours and the UI font. modules/home/default.nix exposes this to every
# Home Manager module as `palette`; pkgs/ import it with the username.
#
# The accent and the neutrals follow the koi theme of the day (koi-theme/):
# they are `@koi_*` references, which GTK CSS (@define-color) and rofi rasi
# (variables) both resolve from files koi-theme writes to `themeDir`. Every
# stylesheet using them starts with `cssImport` (GTK) or imports colors.rasi.
# Anything that needs a literal colour (pango markup, Hyprland, hyprlock)
# reads the same values from colors.sh / hyprland.lua / hyprlock.conf there.
# `hex` keeps the original Rosé Pine Moon values as fallbacks.
{
  username ? "jonkoi",
}:
let
  hex = {
    # Rosé Pine Moon
    base = "#232136";
    surface = "#2a273f";
    overlay = "#393552";
    muted = "#6e6a86";
    subtle = "#908caa";
    text = "#e0def4";
    love = "#eb6f92";
    gold = "#f6c177";
    rose = "#ea9a97";
    pine = "#3e8fb0";
    foam = "#9ccfd8";
    iris = "#c4a7e7";
    highlightMid = "#56526e";

    # Accents outside Rosé Pine
    koi = "#7bc9ff"; # the original JonKoiOS blue
    green = "#9ece6a"; # swaync notification summaries
    black = "#000000";
    white = "#ffffff";
  };

  # Roles that follow the koi theme -> the name koi-theme defines them under.
  themed = {
    base = "@koi_base";
    surface = "@koi_surface";
    overlay = "@koi_overlay";
    highlightMid = "@koi_highlight";
    muted = "@koi_muted";
    subtle = "@koi_subtle";
    text = "@koi_text";
    koi = "@koi_accent"; # bright accent: waybar pills, rofi selection, headings
    foam = "@koi_accent2"; # second accent: border gradient, hovers
    iris = "@koi_accent2";
    pine = "@koi_pine"; # mid-tone accent
  };

  themeDir = "/home/${username}/.local/state/koi-theme";
in
hex
// themed
// {
  inherit hex themeDir;

  # The non-"Mono" variant: Nerd Font icons get double-width cells, so they render at
  # normal size in waybar/rofi/swaync/wlogout instead of squeezed into one cell.
  font = "JetBrainsMono Nerd Font";
  fontSize = 12;

  # First line of every GTK stylesheet that uses the themed colours.
  cssImport = ''@import url("file://${themeDir}/colors.css");'';

  # "#rrggbb" -> "rgb(rrggbb)" for hyprland/hyprlock colour fields (literal colours only).
  hypr = h: "rgb(${builtins.substring 1 6 h})";
}
