{
  config,
  lib,
  hostVars,
  palette,
  ...
}:
let
  # Clickable power buttons along the bottom of the primary monitor. hyprlock
  # (>= 0.9) runs a widget's `onclick` command; card, icon and caption all carry
  # it so the whole button is clickable.
  buttons = [
    {
      text = "Shut down";
      icon = ../wlogout/shutdown.png;
      cmd = "systemctl poweroff";
      x = -300;
    }
    {
      text = "Reboot";
      icon = ../wlogout/reboot.png;
      cmd = "systemctl reboot";
      x = -100;
    }
    {
      text = "Log out";
      icon = ../wlogout/logout.png;
      cmd = "hyprctl dispatch 'hl.dsp.exit()'";
      x = 100;
    }
    {
      text = "Suspend";
      icon = ../wlogout/suspend.png;
      cmd = "systemctl suspend";
      x = 300;
    }
  ];
  bottom = 60; # px from the bottom edge to the bottom of each card
  common = {
    monitor = hostVars.primaryMonitor;
    halign = "center";
    valign = "bottom";
  };
  card =
    b:
    common
    // {
      size = "150, 140";
      position = "${toString b.x}, ${toString bottom}";
      color = "$koi_glass"; # theme base, translucent (koi-theme hyprlock.conf)
      rounding = 18;
      border_size = 2;
      border_color = "$koi_highlight";
      onclick = b.cmd;
      zindex = 1;
    };
  icon =
    b:
    common
    // {
      path = "${b.icon}";
      size = 56;
      rounding = 0;
      border_size = 0;
      position = "${toString b.x}, ${toString (bottom + 58)}";
      onclick = b.cmd;
      zindex = 2;
    };
  caption =
    b:
    common
    // {
      inherit (b) text;
      font_family = palette.font;
      font_size = 14;
      color = "$koi_text";
      position = "${toString b.x}, ${toString (bottom + 18)}";
      onclick = b.cmd;
      zindex = 2;
    };
in
{
  programs.hyprlock = {
    enable = true;
    settings = {
      # $koi_* colours: the koi theme of the day (modules/home/koi-theme).
      source = [ "${palette.themeDir}/hyprlock.conf" ];
      general = {
        disable_loading_bar = false;
        grace = 3;
        hide_cursor = false;
        no_fade_in = false;
      };
      background = [
        {
          path = "${config.home.homeDirectory}/Pictures/Wallpapers/jonkoios.png";
          blur_passes = 3;
          blur_size = 8;
        }
      ];
      input-field = [
        {
          size = "400, 50";
          position = "0, -80";
          monitor = hostVars.primaryMonitor;
          dots_center = true;
          fade_on_empty = false;
          font_color = "$koi_text";
          inner_color = "$koi_highlight";
          outer_color = palette.hypr palette.hex.black;
          outline_thickness = 2;
          placeholder_text = "Enter Password";
          rounding = 16;
        }
      ];
      shape = map card buttons;
      image = map icon buttons;
      label = map caption buttons ++ [
        {
          monitor = hostVars.primaryMonitor;
          text = "$USER";
          font_size = "48";
          color = "$koi_text";
          valign = "center";
          halign = "center";
          position = "0, 0";
        }
        {
          monitor = hostVars.primaryMonitor;
          text = "$TIME";
          font_size = "72";
          color = "$koi_text";
          valign = "center";
          halign = "center";
          position = "0, 144";
        }
        {
          monitor = hostVars.primaryMonitor;
          text = "Failure Count: $ATTEMPTS";
          font_size = "12";
          color = palette.hypr palette.hex.love;
          valign = "bottom";
          halign = "right";
          position = "-20, 0";

        }
      ];
    };

  };
}
