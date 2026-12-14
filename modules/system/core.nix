{
  pkgs,
  lib,
  hostVars,
  ...
}:

{
  nixpkgs.config.allowUnfree = true;

  # Kernel hardening that costs nothing on a desktop (gaming included).
  boot.kernel.sysctl = {
    # Ignore ICMPv6 redirects: a LAN host could use them to reroute traffic.
    "net.ipv6.conf.all.accept_redirects" = 0;
    "net.ipv6.conf.default.accept_redirects" = 0;
    # Unprivileged programs can't autoload rarely used TTY line disciplines.
    "dev.tty.ldisc_autoload" = 0;
    # No swapping in a different kernel at runtime (one-way until reboot).
    "kernel.kexec_load_disabled" = 1;
  };

  # /tmp is wiped at boot (boot.tmp.cleanOnBoot in hosts/default/config.nix).
  # /var/lib/secrets holds root-only credentials that services load with
  # systemd LoadCredential= (never committed to this repo).
  systemd.tmpfiles.rules = [
    "d /var/lib/secrets 0700 root root -"
  ];

  time.timeZone = hostVars.timeZone;

  i18n.defaultLocale = hostVars.locale;
  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS"
    "LC_IDENTIFICATION"
    "LC_MEASUREMENT"
    "LC_MONETARY"
    "LC_NAME"
    "LC_NUMERIC"
    "LC_PAPER"
    "LC_TELEPHONE"
    "LC_TIME"
  ] (_: hostVars.locale);

  programs = {
    # Modern release of the GNU Privacy Guard, a GPL OpenPGP implementation
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };
  };

  users = {
    mutableUsers = true;
  };

  environment.systemPackages = with pkgs; [
    vim
    wget
    killall
    eza # basically just ls
    git
    fastfetch
    htop
    lm_sensors # A utility to monitor hardware sensors
    unzip # A tool for extracting files from ZIP archives.
    unrar # A utility to extract files from RAR archives.
    libnotify # A library that enables desktop applications to send user notifications.
    v4l-utils # A collection of command‑line utilities for controlling and testing Video4Linux devices
    pciutils # A set of utilities (like lspci) that provide information about PCI buses and devices on your system.
    lshw # A tool that displays detailed information about your hardware configuration.
    pkg-config # A helper tool used when compiling applications; it retrieves metadata about installed libraries (such as compiler and linker flags).
    nixfmt # The official Nix formatter (RFC 166 style).
    android-tools # adb/fastboot (programs.adb was removed in 26.11)
    nixd # Nix language server (used by Zed/VSCode Nix extensions for completion, diagnostics, go-to-def).
    yt-dlp # ytMP4/ytMP3 aliases (replaced a root docker image)
    ffmpeg # A comprehensive multimedia framework for recording, converting, and streaming audio and video.
    inxi # A command‑line tool that displays detailed system information about your hardware and software configuration.
    usbutils # A set of utilities (like lsusb) for listing and interacting with USB devices connected to your computer.
    bitwarden-cli # CLI for Bitwarden/Vaultwarden password manager
    jq # Command-line JSON processor
    libsecret
  ];

  services = {
    speechd.enable = true;
    # No inbound SSH: nothing logs in remotely over it (remote desktop is
    # wayvnc over the VPN). The SSH client is unaffected.
    openssh.enable = false;
    rpcbind.enable = false;
    nfs.server.enable = false;
  };

  # Security / Polkit
  security.rtkit.enable = true;
  security.sudo.execWheelOnly = true; # sudo binary only executable by wheel
  security.polkit.enable = true;
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (
        subject.isInGroup("users")
          && (
            action.id == "org.freedesktop.login1.reboot" ||
            action.id == "org.freedesktop.login1.reboot-multiple-sessions" ||
            action.id == "org.freedesktop.login1.power-off" ||
            action.id == "org.freedesktop.login1.power-off-multiple-sessions"
          )
        )
      {
        return polkit.Result.YES;
      }
    })
  '';
  # adb needs no sudo: programs.adb.enable + the adbusers group grant device
  # access. (A former NOPASSWD+SETENV rule for adb was removed; SETENV lets the
  # caller carry arbitrary environment into a root process.)

  # Optimization settings and garbage collection automation
  nix = {
    settings = {
      download-buffer-size = 52428800;
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 7d";
    };
    # Deduplicate the store weekly instead of on every build.
    optimise = {
      automatic = true;
      dates = [ "weekly" ];
    };
  };
}
