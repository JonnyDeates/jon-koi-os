{ pkgs, ... }:

{
  # Scanner
  hardware.sane = {
    enable = true;
    extraBackends = [ pkgs.sane-airscan ];
    disabledDefaultBackends = [ "escl" ];
  };
  services.ipp-usb.enable = true;

  # Logitech receiver (MX Vertical)
  hardware.logitech.wireless.enable = true;
  programs.solaar.enable = true; # was hardware.logitech.wireless.enableGraphical

  hardware.ledger.enable = true;

  # ZSA keyboard (Moonlander) flashing. Not hardware.keyboard.zsa.enable: its
  # rules package grants MODE:="0666" to every device under vendor 3297,
  # including the keyboard's evdev and hidraw nodes, so any process (any user,
  # any sandbox given /dev/input) could read every keystroke. The patched rule
  # tags only the USB device node with uaccess (logged-in user's ACL), which is
  # what Keymapp/Wally needs; 50-oryx.rules already uaccess-tags hidraw for
  # browser flashing and live training.
  services.udev.packages = [
    (pkgs.zsa-udev-rules.overrideAttrs (old: {
      installPhase = old.installPhase + ''
        rules=$out/lib/udev/rules.d/50-wally.rules
        substituteInPlace "$rules" --replace-fail \
          'SUBSYSTEMS=="usb", ATTRS{idVendor}=="3297", MODE:="0666", SYMLINK+="ignition_dfu"' \
          'SUBSYSTEM=="usb", ATTR{idVendor}=="3297", TAG+="uaccess", SYMLINK+="ignition_dfu"'
        if grep -q 0666 "$rules"; then
          echo "50-wally.rules still grants 0666" >&2
          exit 1
        fi
      '';
    }))
  ];
}
