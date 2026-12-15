{
  pkgs,
  lib,
  hostVars,
  palette,
  ...
}:

# Hyprland 0.57+ only reads ~/.config/hypr/hyprland.lua (the hyprlang
# hyprland.conf is ignored), so HM renders `settings` as Lua: each attribute
# becomes hl.<name>(...) calls, one per list element, and `_args` passes
# several arguments. Dispatchers are Lua values (hl.dsp.*), written with lua.
let
  inherit (hostVars) browser terminal;
  lua = lib.generators.mkLuaInline;
  str = builtins.toJSON; # a JSON string is a valid Lua string literal

  binds = import ./binds.nix { inherit terminal browser; };
  realBinds = builtins.filter (b: !(b.cheatOnly or false)) binds;

  # Workspace selectors: plain numbers stay numbers; "e+1", "special:x" stay strings.
  wsSel = ws: if builtins.match "[0-9]+" ws != null then ws else str ws;

  # The binds.nix table keeps hyprlang dispatcher names (the cheat sheet shows
  # them); this maps them to the Lua dispatchers.
  action =
    b:
    let
      a = b.arg or "";
    in
    {
      exec = "hl.dsp.exec_cmd(${str a})";
      killactive = "hl.dsp.window.close()";
      forcekillactive = "hl.dsp.window.kill()";
      pseudo = "hl.dsp.window.pseudo()";
      togglesplit = "hl.dsp.layout(\"togglesplit\")";
      fullscreen = "hl.dsp.window.fullscreen()";
      togglefloating = "hl.dsp.window.float({ action = \"toggle\" })";
      movefocus = "hl.dsp.focus({ direction = ${str a} })";
      movewindow =
        if (b.type or "bind") == "bindm" then
          "hl.dsp.window.drag()"
        else
          "hl.dsp.window.move({ direction = ${str a} })";
      resizewindow = "hl.dsp.window.resize()";
      workspace = "hl.dsp.focus({ workspace = ${wsSel a} })";
      movetoworkspace = "hl.dsp.window.move({ workspace = ${
        wsSel (if a == "special" then "special:${scratchpad}" else a)
      } })";
      togglespecialworkspace = "hl.dsp.workspace.toggle_special(${str scratchpad})";
      cyclenext = "hl.dsp.window.cycle_next()";
      bringactivetotop = "hl.dsp.window.bring_to_top()";
    }
    .${b.dispatcher}
      or (throw "hyprland.nix: no Lua mapping for dispatcher '${b.dispatcher}' (binds.nix)");
  scratchpad = "special";

  mkBind = b: {
    _args = [
      (lib.concatStringsSep " + " (b.mods ++ [ b.key ]))
      (lua (action b))
      (
        {
          description = b.desc;
        }
        // lib.optionalAttrs ((b.type or "bind") == "binde") { repeating = true; }
        // lib.optionalAttrs ((b.type or "bind") == "bindm") { mouse = true; }
      )
    ];
  };

  # Window rules: `match` picks windows, the remaining attributes are effects.
  rule = match: effects: { inherit match; } // effects;
  wine = "^(affinity.*|wine.*)$";
in
{
  # HM's Hyprland module points NIX_XDG_DESKTOP_PORTAL_DIR at the user profile, hiding the
  # system portals; without gtk here, OpenURI (xdg-open) and FileChooser are missing.
  xdg.portal.extraPortals = [ pkgs.xdg-desktop-portal-gtk ];

  wayland.windowManager.hyprland = {
    enable = true;
    configType = "lua"; # Hyprland 0.57 dropped hyprlang configs
    xwayland.enable = true;
    systemd = {
      enable = true;
      variables = [ "--all" ];
    };

    settings = {
      env = map (kv: { _args = kv; }) [
        [
          "NIXOS_OZONE_WL"
          "1"
        ]
        [
          "XDG_CURRENT_DESKTOP"
          "Hyprland"
        ]
        [
          "XDG_SESSION_TYPE"
          "wayland"
        ]
        [
          "XDG_SESSION_DESKTOP"
          "Hyprland"
        ]
        [
          "GDK_BACKEND"
          "wayland,x11"
        ]
        [
          "CLUTTER_BACKEND"
          "wayland"
        ]
        [
          "QT_QPA_PLATFORM"
          "wayland;xcb"
        ]
        [
          "QT_WAYLAND_DISABLE_WINDOWDECORATION"
          "1"
        ]
        [
          "QT_AUTO_SCREEN_SCALE_FACTOR"
          "1"
        ]
        [
          "SDL_VIDEODRIVER"
          "x11"
        ]
        [
          "MOZ_ENABLE_WAYLAND"
          "1"
        ]
        # ROCm for GPU apps launched from the session. /opt/rocm/hip is the
        # tmpfiles symlink from modules/system/drivers/amd-drivers.nix.
        [
          "LD_LIBRARY_PATH"
          "/opt/rocm/hip/lib:$LD_LIBRARY_PATH"
        ]
        [
          "HIP_VISIBLE_DEVICES"
          "1"
        ]
        [
          "CUDA_VISIBLE_DEVICES"
          "1"
        ] # PyTorch-ROCm honours this name too
        [
          "HSA_OVERRIDE_GFX_VERSION"
          "11.0.0"
        ]
        [
          "HCC_AMDGPU_TARGET"
          "gfx1100"
        ]
        [
          "HSA_ENABLE_SDMA"
          "0"
        ]
      ];

      # Catch-all first, then one rule per declared monitor (hostVars.monitors).
      monitor = [
        {
          output = "";
          mode = "preferred";
          position = "auto";
          scale = 1;
        }
      ]
      ++ map (
        m:
        {
          output = m.name;
          inherit (m) mode position scale;
        }
        // lib.optionalAttrs (m ? transform) { inherit (m) transform; }
      ) hostVars.monitors;

      config = {
        general = {
          gaps_in = 3;
          gaps_out = 6;
          border_size = 2;
          layout = "dwindle";
          resize_on_border = true;
          col = {
            active_border = {
              colors = [
                # Fallback; the koi theme overrides these (extraConfig in koi-theme/)
                (palette.hypr palette.hex.love)
                (palette.hypr palette.hex.foam)
              ];
              angle = 45;
            };
            inactive_border = palette.hypr palette.hex.surface;
          };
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

        misc = {
          initial_workspace_tracking = 0;
          mouse_move_enables_dpms = true;
          key_press_enables_dpms = false;
          disable_hyprland_logo = true;
          force_default_wallpaper = 0;
          background_color = lua "0x05060f";
        };

        # No "Hyprland was updated" popup and no donation reminder.
        ecosystem = {
          no_update_news = true;
          no_donation_nag = true;
        };

        animations.enabled = true;

        decoration = {
          rounding = 10;
          blur = {
            enabled = true;
            variant = "frost"; # frosted glass (0.57 blur variants)
            size = 5;
            passes = 2;
            new_optimizations = true;
            ignore_opacity = false;
          };
        };

        dwindle.preserve_split = true;
        # Only used where a workspace rule picks scrolling (see workspace_rule).
        scrolling.direction = "down";
      };

      gesture = {
        fingers = 3;
        direction = "horizontal";
        action = "workspace";
      };

      curve =
        map
          (c: {
            _args = [
              c.name
              {
                type = "bezier";
                points = c.points;
              }
            ];
          })
          [
            {
              name = "wind";
              points = [
                [
                  0.05
                  0.9
                ]
                [
                  0.1
                  1.05
                ]
              ];
            }
            {
              name = "winIn";
              points = [
                [
                  0.1
                  1.1
                ]
                [
                  0.1
                  1.1
                ]
              ];
            }
            {
              name = "winOut";
              points = [
                [
                  0.3
                  (-0.3)
                ]
                [
                  0
                  1
                ]
              ];
            }
            {
              name = "liner";
              points = [
                [
                  1
                  1
                ]
                [
                  1
                  1
                ]
              ];
            }
          ];

      animation =
        map
          (
            a:
            {
              enabled = true;
            }
            // a
          )
          [
            {
              leaf = "windows";
              speed = 6;
              bezier = "wind";
              style = "slide";
            }
            {
              leaf = "windowsIn";
              speed = 6;
              bezier = "winIn";
              style = "slide";
            }
            {
              leaf = "windowsOut";
              speed = 5;
              bezier = "winOut";
              style = "slide";
            }
            {
              leaf = "windowsMove";
              speed = 5;
              bezier = "wind";
              style = "slide";
            }
            {
              leaf = "border";
              speed = 1;
              bezier = "liner";
            }
            {
              leaf = "fade";
              speed = 10;
              bezier = "default";
            }
            {
              leaf = "workspaces";
              speed = 5;
              bezier = "wind";
            }
          ];

      # Per-monitor layouts from hostVars.monitors (m[NAME] = workspaces on NAME).
      workspace_rule = map (m: {
        workspace = "m[${m.name}]";
        inherit (m) layout;
      }) (builtins.filter (m: m ? layout) hostVars.monitors);

      # Layer surfaces are only blurred when a rule asks for it (frost variant).
      layer_rule = [
        {
          match.namespace = "^(logout_dialog)$"; # wlogout
          blur = true;
        }
        {
          match.namespace = "^(rofi)$"; # launcher, window switcher, emoji, web search
          blur = true;
          ignore_alpha = 0.0; # blur only under rofi's pixels, so the rounded corners stay round
        }
        {
          match.namespace = "^(swaync-control-center|swaync-notification-window)$";
          blur = true;
          ignore_alpha = 0.0;
        }
      ];

      window_rule = [
        # Ignore apps asking to be maximized (kitty does on launch): Hyprland
        # 0.57 honours it, and a maximized window won't tile, float or move
        # between monitors. Same rule as Hyprland's default config.
        (rule { class = ".*"; } { suppress_event = "maximize"; })
        # Waybar clock's calendar popup (waybar.nix): float it under the clock.
        (rule { class = "^(gsimplecal)$"; } {
          float = true;
          pin = true;
          move = "monitor_w-346 46"; # popup is ~334px wide; 12px from the edge
        })
        (rule { title = "steam"; } { center = true; })
        (rule { title = "nm-connection-editor"; } { float = true; })
        (rule { title = "blueman-manager"; } { float = true; })
        (rule { title = "swayimg"; } { float = true; })
        (rule { title = "vlc"; } { float = true; })
        (rule { class = "^(com.saivert.pwvucontrol)$"; } { float = true; })
        (rule { title = "nwg-look"; } { float = true; })
        (rule { title = "^(lot-map)$"; } {
          float = true;
          size = "520 500";
          pin = true;
        })
        (rule { title = "qt5ct"; } { float = true; })
        (rule { title = "mpv"; } { float = true; })
        (rule { title = "zoom"; } { float = true; })
        (rule {
          title = "^()$";
          class = "^(steam)$";
        } { min_size = "1 1"; })
        (rule { class = "^(thunar)$"; } {
          float = true;
          size = "50% 40%";
          center = true;
        })
        # Affinity (Wine) windows
        (rule { class = wine; } {
          border_size = 0;
          no_anim = true;
          force_rgbx = true;
          min_size = "1 1";
        })
        (rule {
          class = wine;
          title = "negative:.*Photo.*";
        } { float = true; })
        # Keep the screen awake (no lock/dpms/suspend) while something is being watched or played
        (rule { class = ".*"; } { idle_inhibit = "fullscreen"; })
        (rule { class = "^(steam_app_.*|gamescope)$"; } { idle_inhibit = "always"; })
      ];

      bind = map mkBind realBinds;
    };
  };
}
