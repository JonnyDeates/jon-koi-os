# Shared colours (Rosé Pine Moon plus the koi accent) and the UI font.
# modules/home/default.nix exposes this to every Home Manager module as `palette`.
rec {
  # The non-"Mono" variant: Nerd Font icons get double-width cells, so they render at
  # normal size in waybar/rofi/swaync/wlogout instead of squeezed into one cell.
  font = "JetBrainsMono Nerd Font";
  fontSize = 12;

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
  koi = "#7bc9ff"; # the JonKoiOS blue (waybar, rofi selection)
  green = "#9ece6a"; # swaync notification summaries
  black = "#000000";
  white = "#ffffff";

  # "#rrggbb" -> "rgb(rrggbb)" for hyprland/hyprlock colour fields.
  hypr = hex: "rgb(${builtins.substring 1 6 hex})";
}
