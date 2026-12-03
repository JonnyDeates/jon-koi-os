{
  config,
  hostVars,
  palette,
  ...
}:
{
  programs.hyprlock = {
    enable = true;
    settings = {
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
          font_color = palette.hypr palette.text;
          inner_color = palette.hypr palette.highlightMid;
          outer_color = palette.hypr palette.black;
          outline_thickness = 2;
          placeholder_text = "Enter Password";
          rounding = 16;
        }
      ];
      label = [
        {
          monitor = hostVars.primaryMonitor;
          text = "$USER";
          font_size = "48";
          color = palette.hypr palette.text;
          valign = "center";
          halign = "center";
          position = "0, 0";
        }
        {
          monitor = hostVars.primaryMonitor;
          text = "$TIME";
          font_size = "72";
          color = palette.hypr palette.text;
          valign = "center";
          halign = "center";
          position = "0, 144";
        }
        {
          monitor = hostVars.primaryMonitor;
          text = "Failure Count: $ATTEMPTS";
          font_size = "12";
          color = palette.hypr palette.love;
          valign = "bottom";
          halign = "right";
          position = "-20, 0";

        }
      ];
    };

  };
}
