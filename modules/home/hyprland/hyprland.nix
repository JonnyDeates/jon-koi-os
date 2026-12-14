{
  pkgs,
  lib,
  hostVars,
  palette,
  ...
}:

let
  inherit (hostVars) browser terminal;
  binds = import ./binds.nix { inherit terminal browser; };
  realBinds = builtins.filter (b: !(b.cheatOnly or false)) binds;
  bindLine =
    b:
    "${lib.concatStrings b.mods},${b.key},${b.dispatcher}"
    + lib.optionalString ((b.arg or "") != "") ",${b.arg}";
  bindsOfType = t: map bindLine (builtins.filter (b: (b.type or "bind") == t) realBinds);
in
{
  # HM's Hyprland module points NIX_XDG_DESKTOP_PORTAL_DIR at the user profile, hiding the
  # system portals; without gtk here, OpenURI (xdg-open) and FileChooser are missing.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "hyprlang"; # HM 26.11 defaults to lua
    xwayland.enable = true;
    systemd = {
      enable = true;
      variables = [ "--all" ];
    };

    settings = {
      env = [
        "NIXOS_OZONE_WL,1"
        "XDG_CURRENT_DESKTOP,Hyprland"
        "XDG_SESSION_TYPE,wayland"
        "XDG_SESSION_DESKTOP,Hyprland"
        "GDK_BACKEND,wayland,x11"
        "CLUTTER_BACKEND,wayland"
        "QT_QPA_PLATFORM,wayland;xcb"
        "QT_WAYLAND_DISABLE_WINDOWDECORATION,1"
        "QT_AUTO_SCREEN_SCALE_FACTOR,1"
        "SDL_VIDEODRIVER,x11"
        "MOZ_ENABLE_WAYLAND,1"
        # ROCm for GPU apps launched from the session. /opt/rocm/hip is the
        # tmpfiles symlink from modules/system/drivers/amd-drivers.nix.
        "LD_LIBRARY_PATH,/opt/rocm/hip/lib:$LD_LIBRARY_PATH"
        "HIP_VISIBLE_DEVICES,1"
        "CUDA_VISIBLE_DEVICES,1" # PyTorch-ROCm honours this name too
        "HSA_OVERRIDE_GFX_VERSION,11.0.0"
        "HCC_AMDGPU_TARGET,gfx1100"
        "HSA_ENABLE_SDMA,0"
      ];

      monitor = hostVars.hyprlandMonitors;

      general = {
        gaps_in = 3;
        gaps_out = 6;
        border_size = 2;
        layout = "dwindle";
        resize_on_border = true;
        "col.active_border" = "${palette.hypr palette.love} ${palette.hypr palette.foam} 45deg";
        "col.inactive_border" = palette.hypr palette.surface;
      };

      input = {
        kb_layout = "us";
        kb_options = "grp:alt_shift_toggle,caps:super";
        numlock_by_default = true;
        scroll_factor = 0.7;
        follow_mouse = 1;
        touchpad.natural_scroll = false;
        sensitivity = 0; # -1.0 - 1.0, 0 means no modification
        accel_profile = "flat";
      };

      windowrule = [
        "center, title:steam"
        "float, title:nm-connection-editor"
        "float, title:blueman-manager"
        "float, title:swayimg"
        "float, title:vlc"
        "float, class:^(com.saivert.pwvucontrol)$"
        "float, title:nwg-look"
        "float, title:^(lot-map)$"
        "size 520 500, title:^(lot-map)$"
        "pin, title:^(lot-map)$"
        "float, title:qt5ct"
        "float, title:mpv"
        "float, title:zoom"
        "minsize 1 1, title:^()$,class:^(steam)$"
        "float, class:^(thunar)$"
        "size 50% 40%, class:^(thunar)$"
        "center, class:^(thunar)$"
        # Affinity (Wine) windows
        "noborder, class:^(affinity.*|wine.*)$"
        "noanim, class:^(affinity.*|wine.*)$"
        "forcergbx, class:^(affinity.*|wine.*)$"
        "float, class:^(affinity.*|wine.*)$,title:^(?!.*Photo.*)"
        "minsize 1 1, class:^(affinity.*|wine.*)$"
        # Keep the screen awake (no lock/dpms/suspend) while something is being watched or played
        "idleinhibit fullscreen, class:.*"
        "idleinhibit always, class:^(steam_app_.*|gamescope)$"
      ];

      gestures.workspace = "3, horizontal, workspace";

      misc = {
        initial_workspace_tracking = 0;
        mouse_move_enables_dpms = true;
        key_press_enables_dpms = false;
        disable_hyprland_logo = true;
        force_default_wallpaper = 0;
        background_color = "0x05060f";
      };

      animations = {
        enabled = true;
        bezier = [
          "wind, 0.05, 0.9, 0.1, 1.05"
          "winIn, 0.1, 1.1, 0.1, 1.1"
          "winOut, 0.3, -0.3, 0, 1"
          "liner, 1, 1, 1, 1"
        ];
        animation = [
          "windows, 1, 6, wind, slide"
          "windowsIn, 1, 6, winIn, slide"
          "windowsOut, 1, 5, winOut, slide"
          "windowsMove, 1, 5, wind, slide"
          "border, 1, 1, liner"
          "fade, 1, 10, default"
          "workspaces, 1, 5, wind"
        ];
      };

      decoration = {
        rounding = 10;
        blur = {
          enabled = true;
          size = 5;
          passes = 2;
          new_optimizations = true;
          ignore_opacity = false;
        };
      };

      dwindle = {
        pseudotile = true;
        preserve_split = true;
      };

      bind = bindsOfType "bind";
      binde = bindsOfType "binde";
      bindm = bindsOfType "bindm";
    };
  };
}
