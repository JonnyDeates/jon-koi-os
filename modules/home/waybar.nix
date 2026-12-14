{
  pkgs,
  lib,
  hostVars,
  palette,
  ...
}:

let
  betterTransition = "all 0.3s cubic-bezier(.55,-0.68,.48,1.682)";
  koiColor = palette.koi;
  textColor = "black";

  # A lightweight script just for the icon/tooltip in Waybar
  # logic is handled by the night-light dialog (night-light.nix)
  gammaWaybarModule = pkgs.writeShellScriptBin "gamma-waybar" ''
    if systemctl --user is-active hyprsunset >/dev/null; then
        echo '{"text": "", "tooltip": "Night light is ON", "class": "active"}'
    else
        echo '{"text": "", "tooltip": "Night light is OFF", "class": "inactive"}'
    fi
  '';

  # Click the clock: a calendar popup right away (the hover tooltip waits for
  # GTK's delay). Clicking again, or clicking elsewhere, closes it. Placed
  # under the clock by a window rule in hyprland.nix (title jonkoi-calendar).
  calendarCss = pkgs.writeText "jonkoi-calendar.css" ''
    @import url("${pkgs.jonkoi.yad-css}");
    calendar { padding: 6px; }
    calendar:selected {
      background-color: ${palette.koi};
      color: ${palette.black};
      border-radius: 6px;
    }
    calendar.header { color: ${palette.koi}; }
  '';
  clockCalendar = pkgs.writeShellScript "clock-calendar" ''
    ${pkgs.procps}/bin/pkill -f -- "--title=jonkoi-calendar" && exit 0
    GTK_THEME=Adwaita:dark exec ${pkgs.yad}/bin/yad --calendar --title=jonkoi-calendar \
      --undecorated --no-buttons --close-on-unfocus --borders=10 \
      --css=${calendarCss} >/dev/null
  '';

  inherit (hostVars) clock24h;
in
with lib;
{
  # Configure & Theme Waybar
  # Keep retrying instead of hitting systemd's start limit while the compositor is down (e.g. after a Hyprland crash)
  systemd.user.services.waybar = {
    Unit.StartLimitIntervalSec = 0;
    Service.RestartSec = 2;
  };

  programs.waybar = {
    enable = true;
    package = pkgs.waybar;
    systemd.enable = true;
    settings = [
      {
        layer = "top";
        position = "top";
        modules-center = [ "hyprland/workspaces" ];
        modules-left = [
          "custom/startmenu"
          "hyprland/window"
          "pulseaudio"
          "cpu"
          "memory"
          "custom/gamma_toggle"
        ];
        modules-right = [
          "custom/system_settings"
          "custom/hyprbindings"
          "custom/exit"
          "tray"
          "clock"
        ];

        "hyprland/workspaces" = {
          format = "{name}";
          format-icons = {
            default = " ";
            active = " ";
            urgent = " ";
          };
          on-scroll-up = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"e+1\" })'";
          on-scroll-down = "hyprctl dispatch 'hl.dsp.focus({ workspace = \"e-1\" })'";
        };
        "clock" = {
          format = if clock24h == true then " {:L%H:%M}" else " {:L%I:%M %p}";
          tooltip = true;
          tooltip-format = "<big>{:%A, %d.%B %Y }</big>\n<tt><small>{calendar}</small></tt>";
          calendar = {
            mode = "month";
            format.today = "<span color='${palette.koi}'><b><u>{}</u></b></span>";
          };
          on-click = "${clockCalendar}";
        };
        "hyprland/window" = {
          max-length = 22;
          separate-outputs = false;
          rewrite = {
            "" = "Idle";
          };
        };
        "memory" = {
          interval = 5;
          format = " {}%";
          tooltip = true;
        };
        "cpu" = {
          interval = 5;
          format = " {usage:2}%";
          tooltip = true;
        };
        "tray" = {
          spacing = 12;
        };
        "pulseaudio" = {
          format = "{icon} {volume}% {format_source}";
          format-bluetooth = "{volume}% {icon} {format_source}";
          format-bluetooth-muted = " {icon} {format_source}";
          format-muted = " {format_source}";
          format-source = " {volume}%";
          format-source-muted = "";
          format-icons = {
            headphone = "";
            hands-free = "";
            headset = "";
            phone = "";
            portable = "";
            car = "";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "sleep 0.1 && pwvucontrol";
        };
        "custom/exit" = {
          tooltip = false;
          format = "";
          on-click = "sleep 0.1 && wlogout";
        };
        "custom/startmenu" = {
          tooltip = false;
          format = "";
          # exec = "rofi -show drun";
          on-click = "sleep 0.1 && rofi-launcher";
        };
        "custom/system_settings" = {
          tooltip = false;
          format = "";
          on-click = "sleep 0.1 && system-settings";
        };
        "custom/hyprbindings" = {
          tooltip = false;
          format = "";
          on-click = "sleep 0.1 && list-hypr-bindings";
        };
        "custom/gamma_toggle" = {
          return-type = "json";
          exec = "${gammaWaybarModule}/bin/gamma-waybar";
          # Refresh on SIGRTMIN+8 (sent by night-light and the gammastart/gammastop aliases) instead of polling.
          signal = 8;
          interval = "once";
          # Left click opens the Night Light dialog (night-light.nix)
          on-click = "night-light";
          # Right click can be a quick toggle if you want (optional)
          on-click-right = "night-light";
          format = "{}";
          tooltip = true;
        };
      }
    ];
    style = concatStrings [
      ''
        * {
          font-family: ${palette.font};
          font-size: 16px;
          border-radius: 0px;
          border: none;
          min-height: 0px;
        }
        window#waybar {
          background: rgba(0,0,0,0);
        }
        #workspaces {
          color: ${textColor};
          background: ${koiColor};
          margin: 4px 4px;
          padding: 5px 5px;
          border-radius: 16px;
        }
        #workspaces button {
          font-weight: bold;
          padding: 0px 5px;
          margin: 0px 3px;
          border-radius: 16px;
          color: ${textColor};
          background: white;
          opacity: 0.5;
          transition: ${betterTransition};
        }
        #workspaces button.active {
          font-weight: bold;
          padding: 0px 5px;
          margin: 0px 3px;
          border-radius: 16px;
          color: ${textColor};
          background: linear-gradient(45deg, white, ${koiColor});
          transition: ${betterTransition};
          opacity: 1.0;
          min-width: 40px;
        }
        #workspaces button:hover {
          font-weight: bold;
          border-radius: 16px;
          color: white;
          background: black;
          opacity: 0.8;
          transition: ${betterTransition};
        }
                        #custom-gamma_toggle.active {
                            color: ${textColor};
                        }
                        #custom-gamma_toggle.inactive {
                            color: ${palette.muted};
                        }

        tooltip {
          background: black;
          border: 1px solid ${koiColor};
          border-radius: 12px;
        }
        tooltip label {
          color: ${koiColor};
        }
        #window, #pulseaudio, #cpu, #memory, #custom-gamma_toggle {
          font-weight: bold;
          margin: 4px 0px;
          margin-left: 7px;
          padding: 0px 18px;
          color: ${textColor};
          background: ${koiColor};
          border-radius: 8px;
          box-shadow: 1px 1px 1px rgba(0,0,0,0.25);
        }
        #custom-startmenu {
          color: ${textColor};
          background: ${koiColor};
          font-size: 32px;
          margin: 0px;
          padding: 0px 12px;
          border-radius: 0px 0px 16px 0px;
        }
        #custom-system_settings, #custom-hyprbindings,
        #tray, #custom-exit {
          font-weight: bold;
          color: ${textColor};
          background: ${koiColor};
          margin: 4px 0px;
          margin-right: 7px;
          border-radius: 8px;
          padding: 0px 18px;
        }
        #clock {
          font-weight: bold;
          color: ${textColor};
          background: ${koiColor};
          margin: 0px;
          padding: 0px 12px;
          border-radius: 0px 0px 0px 16px;
        }
      ''
    ];
  };
}
