{
  lib,
  writeShellApplication,
  yad,
  jonkoi,
  binds,
}:

# Cheat sheet generated from modules/home/hyprland/binds.nix (the same table
# that produces the Hyprland config). Styled by the shared yad stylesheet
# (pkgs/yad-css.nix); cells are pango markup, so every value is XML-escaped.
let
  p = import ../modules/home/palette.nix;

  # U+F313, the Nerd Font NixOS logo (Font Logos range), built from its codepoint
  # so it can't be mangled by an editor.
  superGlyph = builtins.fromJSON ''""'';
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
  # Keys in koi blue; "+" joins and commands in plain text (grey was unreadable on frosted glass).
  plus = ''<span foreground="${p.text}"> + </span>'';
  keyLabel =
    b:
    ''<span foreground="${p.koi}" weight="bold">''
    + lib.concatStringsSep plus (
      map lib.escapeXML (map modLabel b.mods ++ [ (keyNames.${b.key} or (lib.toUpper b.key)) ])
    )
    + "</span>";
  dim = s: ''<span foreground="${p.text}">${lib.escapeXML s}</span>'';
  command = b: if b.dispatcher == "exec" then b.arg else "${b.dispatcher} ${b.arg or ""}";
  rows = builtins.filter (b: b.cheat or true) binds;
  row =
    b:
    lib.concatMapStringsSep " " lib.escapeShellArg [
      (keyLabel b)
      (lib.escapeXML b.desc)
      (dim (command b))
    ];
  header = ''<span foreground="${p.koi}" weight="bold" size="large">󰌌  Keybindings</span>
<span foreground="${p.text}">${superGlyph}  is Super / Caps Lock  ·  type to search  ·  Esc to close</span>'';
in
writeShellApplication {
  name = "list-hypr-bindings";
  runtimeInputs = [ yad ];
  text = ''
    export GTK_THEME=Adwaita:dark
    yad --width=1080 --height=720 \
      --center \
      --fixed \
      --borders=18 \
      --title="Hyprland Keybindings" \
      --window-icon=input-keyboard \
      --css=${jonkoi.yad-css} \
      --text=${lib.escapeShellArg header} \
      --no-buttons \
      --list \
      --search-column=2 \
      --column=Key \
      --column=Description \
      --column=Command \
      --timeout=90 \
      --timeout-indicator=bottom \
      ${lib.concatMapStringsSep " \\\n      " row rows} || true
  '';
}
