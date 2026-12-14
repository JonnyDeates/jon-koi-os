{
  pkgs,
  ...
}:
{
  environment.systemPackages = with pkgs; [
    # A command‑line utility that lets you control media players (play, pause, next, etc.) that support the MPRIS D‑Bus interface.
    playerctl
    # A volume control application (“PulseAudio Volume Control”) that provides fine‑grained control over your audio streams and devices.
    pavucontrol
    # Text‑to‑speech synthesizer with multi‑language support.
    espeak-ng
    # A voice synthesis system that provides higher‑quality voices.
    mbrola
    # Multi‑language voice files for mbrola.
    mbrola-voices
    pipewire.jack # pw-jack wrapper for the odd JACK-only app
  ];
  services = {
    pulseaudio.enable = false;
    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # No jack.enable: it sets a global LD_LIBRARY_PATH. Run JACK apps via pw-jack.

      # The attribute name here becomes a file in wireplumber.conf.d/, so the
      # bluez section has to be nested under it (not used as the file name).
      wireplumber.extraConfig."10-bluez" = {
        "monitor.bluez.properties" = {
          "bluez5.enable-sbc-xq" = true;
          "bluez5.enable-msbc" = true;
          "bluez5.enable-hw-volume" = true;
          "bluez5.roles" = [
            "hsp_hs"
            "hsp_ag"
            "hfp_hf"
            "hfp_ag"
          ];
        };
      };
    };
  };
}
