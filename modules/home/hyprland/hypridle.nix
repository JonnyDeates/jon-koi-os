{ ... }:

# Idle daemon as a systemd user service (hypridle.service), so system-settings
# and the idlestart/idlestop aliases can actually toggle it.
{
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "hyprlock"; # avoid starting multiple hyprlock instances
        before_sleep_cmd = "loginctl lock-session"; # lock before suspend
        after_sleep_cmd = "hyprctl dispatch dpms on"; # avoid pressing a key twice to wake the display
      };
      listener = [
        {
          timeout = 1800;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
        {
          timeout = 2700;
          # discipline-paused exits 0 in away mode: stay awake for remote access
          on-timeout = "discipline-paused || systemctl suspend";
        }
      ];
    };
  };
}
