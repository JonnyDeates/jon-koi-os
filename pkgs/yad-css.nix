{ writeText }:

# Shared GTK CSS for the repo's yad dialogs (system-settings, gamma-gui,
# list-hypr-bindings), from the shared palette (modules/home/palette.nix).
# Pass it with `--css=<this file>` and run yad with GTK_THEME=Adwaita:dark so
# anything not covered here still matches. The first bottom button is the
# accent, so put the confirming one (Save) first.
let
  p = import ../modules/home/palette.nix;
in
writeText "jonkoi-yad.css" ''
  /* See-through tint; Hyprland frosts what is behind (blur variant frost).
     Only the window is tinted so the inner boxes don't stack the alpha. */
  dialog, dialog > box, .dialog-vbox { background-color: transparent; }
  window, window.background, dialog, dialog > box, .dialog-vbox {
    color: ${p.text};
    font-family: "${p.font}";
    font-size: ${toString p.fontSize}pt;
  }
  window, window.background { background-color: alpha(${p.base}, 0.6); }
  label { color: ${p.text}; }
  *:focus { outline: none; }

  /* checkboxes */
  checkbutton { padding: 3px 2px; }
  checkbutton label { color: ${p.text}; margin-left: 6px; }
  checkbutton check {
    min-width: 18px;
    min-height: 18px;
    border-radius: 5px;
    border: 1px solid ${p.highlightMid};
    background-color: ${p.surface};
    background-image: none;
    box-shadow: none;
  }
  checkbutton:hover check, checkbutton:focus check { border-color: ${p.koi}; }
  checkbutton check:checked {
    background-color: ${p.koi};
    border-color: ${p.koi};
    color: ${p.base};
  }

  /* text entries and number spinners */
  entry, spinbutton, textview, textview text {
    background-color: ${p.surface};
    background-image: none;
    color: ${p.text};
    caret-color: ${p.koi};
    box-shadow: none;
  }
  entry, spinbutton {
    border: 1px solid ${p.highlightMid};
    border-radius: 8px;
    min-height: 32px;
  }
  entry:focus, spinbutton:focus-within { border-color: ${p.koi}; }
  spinbutton entry { border: none; background: transparent; min-height: 0; }
  entry selection, spinbutton selection { background-color: ${p.koi}; color: ${p.base}; }
  spinbutton button {
    background-color: transparent;
    color: ${p.subtle};
    border: none;
    border-left: 1px solid ${p.overlay};
    border-radius: 0;
    margin: 0;
    padding: 0 10px;
  }
  spinbutton button:hover { background-color: ${p.overlay}; color: ${p.koi}; }

  /* buttons (in-form actions and the bottom row) */
  button {
    background-color: ${p.overlay};
    background-image: none;
    color: ${p.text};
    border: none;
    border-radius: 10px;
    box-shadow: none;
    text-shadow: none;
    padding: 6px 12px;
  }
  button label { color: ${p.text}; }
  button:hover { background-color: ${p.highlightMid}; }
  button:active { background-color: ${p.muted}; }
  /* in-form action buttons, a little inset */
  grid > button { margin: 2px 0 2px 2px; }
  /* the first bottom button (Save) carries the koi accent */
  buttonbox > button:first-child { background-color: ${p.koi}; }
  buttonbox > button:first-child label { color: ${p.base}; font-weight: bold; }
  buttonbox > button:first-child:hover { background-color: ${p.foam}; }
  buttonbox { margin-top: 14px; }

  /* lists (list-hypr-bindings) */
  scrolledwindow, frame, frame > border { border: none; background-color: ${p.base}; }
  treeview.view {
    background-color: ${p.base};
    color: ${p.text};
    -GtkTreeView-vertical-separator: 10px;
    -GtkTreeView-horizontal-separator: 14px;
  }
  treeview.view:hover { background-color: ${p.surface}; }
  treeview.view:selected, treeview.view:selected:focus {
    background-color: ${p.overlay};
    color: ${p.text};
  }
  treeview.view header button {
    background-color: ${p.base};
    color: ${p.muted};
    font-weight: bold;
    border: none;
    border-bottom: 1px solid ${p.overlay};
    border-radius: 0;
    padding: 4px 8px 8px 8px;
  }
  treeview.view header button:hover { background-color: ${p.base}; color: ${p.subtle}; }
  /* type-to-search popup */
  treeview.view + entry, window.popup entry { border-color: ${p.koi}; }
  scrollbar { background-color: transparent; border: none; }
  scrollbar slider {
    background-color: ${p.highlightMid};
    min-width: 6px;
    min-height: 6px;
    border-radius: 6px;
    border: none;
  }
  scrollbar slider:hover { background-color: ${p.koi}; }
  /* timeout indicator */
  progressbar trough { background-color: ${p.surface}; border: none; min-height: 3px; border-radius: 3px; }
  progressbar progress { background-color: ${p.koi}; border: none; min-height: 3px; border-radius: 3px; }
  progressbar text { color: ${p.muted}; }
''
