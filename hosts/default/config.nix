{ config, pkgs, ... }:

# Host-specific settings for this machine. Shared configuration lives in modules/system.
{
  imports = [
    ./hardware.nix
    ./users.nix
    ../../modules/system
  ];

  hardware.enableAllFirmware = true;
  boot = {
    # Kernel
    kernelPackages = pkgs.linuxPackages_latest; # Newest amdgpu fixes; 6.12 hit RDNA3 MES hangs. Fallback: pkgs.linuxPackages_6_18 (LTS)
    # This is for OBS Virtual Cam Support
    kernelModules = [ "v4l2loopback" ];
    extraModulePackages = [ config.boot.kernelPackages.v4l2loopback ];
    kernelParams = [
      "mem_sleep_default=deep" # Explicitly use deep sleep
      "resume_offset=81305600" # swapfile offset: first physical_offset of `filefrag -v /swap/swapfile`
      "usbcore.autosuspend=-1"
      "amdgpu.gpu_recovery=1" # Enable GPU recovery on reset instead of full crash
      "amdgpu.runpm=0" # Disable GPU runtime power management (prevents RDNA3 power state reset crashes)
    ];
    # Hibernation into /swap/swapfile. The initrd waits for this device and
    # writes it to /sys/power/resume; a bare resume=UUID= kernel parameter was
    # never resolved (the NVMe isn't up yet when the kernel parses it), so
    # hibernate failed with "resume= is not populated".
    resumeDevice = "/dev/disk/by-uuid/a56d2645-af86-4b76-9a7e-1d6b45464c3e";
    # Bootloader.
    loader.systemd-boot = {
      enable = true;
      configurationLimit = 10; # keeps the ESP and boot menu small
    };
    loader.timeout = 1; # hold Space during boot for the menu
    loader.efi.canTouchEfiVariables = true;
    # /tmp stays on disk and is wiped at boot
    tmp = {
      useTmpfs = false;
      cleanOnBoot = true;
    };
    plymouth.enable = true;
  };

  powerManagement = {
    enable = true;
    # amd-pstate-epp: "powersave" still boosts to full clocks under load; it
    # only lets idle cores drop. power-profiles-daemon picks the EPP (default
    # balanced), and gamemode switches to "performance" while a game runs.
    cpuFreqGovernor = "powersave";
    powertop.enable = false;
  };
  services.power-profiles-daemon.enable = true; # Balanced / Performance / Power Saver
  # With both the idle "sleep" and "hibernate" switches on (system-settings),
  # idle-ctl uses suspend-then-hibernate: suspend, then hibernate after this long.
  systemd.sleep.settings.Sleep.HibernateDelaySec = "2h";

  environment.variables = {
    HSA_OVERRIDE_GFX_VERSION = "11.0.0";
    AMD_VULKAN_ICD = "RADV";
  };

  # Extra Module Options
  drivers.amdgpu.enable = true;

  # Feature toggles (modules/system/options.nix)
  jonkoi = {
    remoteAccess.enable = true;
    gaming.enable = true;
    virtualization = {
      docker.enable = true;
      podman.enable = true;
      libvirt.enable = true;
      kubernetes.enable = true;
    };
    vaultwarden.enable = true;
    torrent.enable = true; # Transmission daemon, VPN-only (web UI on :9091)
    printerMaintenance.enable = true;
    deskthing.enable = true;
  };

  # Nightly shutdown, stand breaks, rebuild guard (modules/system/discipline).
  discipline = {
    enable = true;
    pauseUntil = "2026-12-15 09:00"; # one night off (game build overnight); set back to null after
    # pauseUntil = null; # e.g. "2026-12-24 12:00" for away mode
    steamBlocker.enable = true; # installed; switch it on/off from system-settings
  };

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?
}
