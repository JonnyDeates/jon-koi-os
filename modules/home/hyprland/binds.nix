# The keybind table. Used twice: hyprland.nix turns it into bind/bindm/binde
# lines, and pkgs/list-hypr-bindings.nix turns it into the cheat sheet, so
# the two can't drift apart.
#
# Fields: mods (list), key, dispatcher, arg (optional), desc. Optional:
#   type      "bind" (default), "binde" (repeat while held), "bindm" (mouse)
#   cheat     false hides the row from the cheat sheet (workspace 1..10 rows)
#   cheatOnly true  is a cheat-sheet-only summary row, not a real bind
#   (key labels in the cheat sheet are generated; see pkgs/list-hypr-bindings.nix)
{ terminal, browser }:
let
  super = [ "SUPER" ];
  superShift = [
    "SUPER"
    "SHIFT"
  ];
  superCtrl = [
    "SUPER"
    "CONTROL"
  ];
  superAlt = [
    "SUPER"
    "ALT"
  ];
  none = [ ];

  exec = mods: key: arg: desc: {
    inherit
      mods
      key
      arg
      desc
      ;
    dispatcher = "exec";
  };
  dispatch = mods: key: dispatcher: arg: desc: {
    inherit
      mods
      key
      dispatcher
      arg
      desc
      ;
  };
  focus = key: dir: dispatch super key "movefocus" dir "Move focus ${dir}";
  move = key: dir: dispatch superShift key "movewindow" dir "Move window ${dir}";
  workspaceBinds = builtins.concatLists (
    builtins.genList (
      i:
      let
        n = toString (i + 1);
        key = if n == "10" then "0" else n;
      in
      [
        (dispatch super key "workspace" n "Go to workspace ${n}" // { cheat = false; })
        (dispatch superShift key "movetoworkspace" n "Move window to workspace ${n}" // { cheat = false; })
      ]
    ) 10
  );
in
[
  # Launchers
  (exec super "Return" terminal "Terminal")
  (exec superShift "Return" "rofi-launcher" "App launcher")
  (exec super "TAB" "rofi -show window" "Window switcher")
  (exec superShift "W" "web-search" "Search websites (Nix packages, YouTube, ...)")
  (exec superAlt "W" "space-wallpaper-toggle" "Toggle animated wallpaper")
  (exec superShift "N" "swaync-client -rs" "Reload swaync styling")
  (exec superShift "T" "koi-theme pick" "Pick a koi theme")
  (exec super "W" browser "Web browser")
  (exec super "E" "emopicker9000" "Emoji picker")
  (exec super "S" "screenshootin" "Screenshot a region")
  (exec super "D" "vesktop" "Discord (Vesktop)")
  (exec super "O" "obs" "OBS")
  (exec super "C" "hyprpicker -a" "Colour picker")
  (exec superShift "G" "godot4-mono" "Godot")
  (exec superShift "V" "vaultwarden-backup" "Vaultwarden backup")
  (exec super "T" "thunar" "File browser")
  (exec super "M" "spotify" "Spotify")
  (exec [ "CTRL" "ALT" ] "Delete" "missioncenter" "Mission Center")

  # Window management
  (dispatch super "Q" "killactive" "" "Close focused window")
  (dispatch superShift "Q" "forcekillactive" "" "Force kill focused window")
  (dispatch super "P" "pseudo" "" "Pseudo tiling")
  (dispatch superShift "I" "togglesplit" "" "Toggle split direction")
  (dispatch super "F" "fullscreen" "" "Toggle fullscreen")
  (dispatch superShift "F" "togglefloating" "" "Toggle floating")
  (move "left" "l")
  (move "right" "r")
  (move "up" "u")
  (move "down" "d")
  (move "h" "l")
  (move "l" "r")
  (move "k" "u")
  (move "j" "d")
  (focus "left" "l")
  (focus "right" "r")
  (focus "up" "u")
  (focus "down" "d")
  (focus "h" "l")
  (focus "l" "r")
  (focus "k" "u")
  (focus "j" "d")

  # Workspaces
  (dispatch superShift "SPACE" "movetoworkspace" "special" "Send window to special workspace")
  (dispatch super "SPACE" "togglespecialworkspace" "" "Toggle special workspace")
  {
    cheatOnly = true;
    desc = "Go to workspace 1-10";
    dispatcher = "workspace";
    arg = "N";
    mods = super;
    key = "1-0";
  }
  {
    cheatOnly = true;
    desc = "Move window to workspace 1-10";
    dispatcher = "movetoworkspace";
    arg = "N";
    mods = superShift;
    key = "1-0";
  }
  (dispatch superCtrl "right" "workspace" "e+1" "Next workspace")
  (dispatch superCtrl "left" "workspace" "e-1" "Previous workspace")
  (dispatch super "mouse_down" "workspace" "e+1" "Next workspace")
  (dispatch super "mouse_up" "workspace" "e-1" "Previous workspace")
  (
    dispatch super "mouse:272" "movewindow" "" "Drag window"
    // {
      type = "bindm";
    }
  )
  (
    dispatch super "mouse:273" "resizewindow" "" "Resize window"
    // {
      type = "bindm";
    }
  )
  (dispatch [ "ALT" ] "Tab" "cyclenext" "" "Cycle window focus")
  (dispatch [ "ALT" ] "Tab" "bringactivetotop" "" "Bring focused window to top")

  # Media keys (volume repeats while held; mute does not)
  (
    exec none "XF86AudioRaiseVolume" "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+" "Volume up"
    // {
      type = "binde";
    }
  )
  (
    exec none "XF86AudioLowerVolume" "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-" "Volume down"
    // {
      type = "binde";
    }
  )
  (exec none "XF86AudioMute" "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle" "Toggle mute")
  (exec none "XF86AudioPlay" "playerctl play-pause" "Play/pause")
  (exec none "XF86AudioPause" "playerctl play-pause" "Play/pause")
  (exec none "XF86AudioNext" "playerctl next" "Next track")
  (exec none "XF86AudioPrev" "playerctl previous" "Previous track")
]
++ workspaceBinds
