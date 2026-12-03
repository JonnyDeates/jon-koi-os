{
  lib,
  writeShellApplication,
  yad,
  binds,
}:

# Cheat sheet generated from modules/home/hyprland/binds.nix (the same table
# that produces the Hyprland config).
let
  # U+F313, the Nerd Font NixOS logo (Font Logos range), built from its codepoint
  # so it can't be mangled by an editor.
  superGlyph = builtins.fromJSON ''"\uf313"'';
  modLabel =
    m:
    {
      SUPER = "${superGlyph} "; # trailing space: GTK gives the glyph a narrow advance
      SHIFT = "SHIFT";
      ALT = "ALT";
      CONTROL = "CTRL";
      CTRL = "CTRL";
    }
    .${m} or m;
  keyNames = {
    Return = "ENTER";
    mouse_down = "SCROLL DOWN";
    mouse_up = "SCROLL UP";
    "mouse:272" = "LEFT MOUSE";
    "mouse:273" = "RIGHT MOUSE";
    XF86AudioRaiseVolume = "VOLUME UP";
    XF86AudioLowerVolume = "VOLUME DOWN";
    XF86AudioMute = "MUTE";
    XF86AudioPlay = "PLAY";
    XF86AudioPause = "PAUSE";
    XF86AudioNext = "NEXT";
    XF86AudioPrev = "PREV";
  };
  keyLabel =
    b:
    lib.concatStringsSep " + " (map modLabel b.mods ++ [ (keyNames.${b.key} or (lib.toUpper b.key)) ]);
  command = b: if b.dispatcher == "exec" then b.arg else "${b.dispatcher} ${b.arg or ""}";
  rows = builtins.filter (b: b.cheat or true) binds;
  row =
    b:
    lib.concatMapStringsSep " " lib.escapeShellArg [
      (keyLabel b)
      b.desc
      (command b)
    ];
in
writeShellApplication {
  name = "list-hypr-bindings";
  runtimeInputs = [ yad ];
  text = ''
    yad --width=800 --height=650 \
      --center \
      --fixed \
      --title="Hyprland Keybindings" \
      --no-buttons \
      --list \
      --column=Key: \
      --column=Description: \
      --column=Command: \
      --timeout=90 \
      --timeout-indicator=right \
      ${lib.escapeShellArg "${superGlyph}  = Super/CAPS LOCK"} "Modifier key, used for keybindings" "" \
      ${lib.concatMapStringsSep " \\\n      " row rows} || true
  '';
}
