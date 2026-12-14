{ pkgs, ... }:

# Idle daemon as a systemd user service (hypridle.service). Each listener goes
# through idle-ctl, which checks the auto-lock / screen-off / sleep / hibernate
# switches set from system-settings (the idlestart/idlestop aliases still stop
# the whole daemon).
let
  idle-ctl = "${pkgs.jonkoi.idle-ctl}/bin/idle-ctl";
in
{
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "pidof hyprlock || hyprlock"; # never start a second instance
        # Apps that ask to stay awake pause every timer below: browsers/players
        # playing video (D-Bus or Wayland inhibit), plus the Hyprland
        # `idleinhibit` window rules for fullscreen windows and Steam games.
        ignore_dbus_inhibit = false;
        ignore_wayland_inhibit = false;
        before_sleep_cmd = "${idle-ctl} lock"; # lock before suspend, if auto-lock is on
        after_sleep_cmd = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'"; # avoid pressing a key twice to wake the display
      };
      listener = [
        {
          timeout = 600; # 10 min idle: lock
          on-timeout = "${idle-ctl} lock";
        }
        {
          timeout = 1800; # 30 min: displays off
          on-timeout = "${idle-ctl} screen-off";
          on-resume = "hyprctl dispatch 'hl.dsp.dpms({ action = \"on\" })'";
        }
        {
          timeout = 2700; # 45 min: suspend, hibernate, or suspend-then-hibernate
          on-timeout = "${idle-ctl} sleep";
        }
      ];
    };
  };
}
