{
  config,
  pkgs,
  lib,
  username,
  ...
}:

let
  uid = toString config.users.users.${username}.uid;
  runtimeDir = "/run/user/${uid}";

  # The Car Thing (Superbird firmware) does not enumerate on cold boot on this
  # machine — kernel sees nothing until the cable is physically replugged. The
  # usb_dev `authorized` flag is a trust bit, not a port power cycle, so it
  # can't rescue a device that never attached. The real equivalent of a physical
  # replug is unbinding and rebinding the xHCI PCI driver for the controller
  # the device lives on — that drops VBUS on every port of that controller and
  # re-initialises them, which the Car Thing responds to.
  #
  # The script locates the controller by walking from `/sys/bus/usb/devices/usb5`
  # back to its PCI parent, so you only need to update `deskthingUsbBus` if you
  # move the cable to a different port. The current controller also backs USB
  # bus 6, which is empty on this system — if you plug anything into bus 6, it
  # will also be reset on each cycle.
  deskthingUsbBus = "usb5";

  # Shared hardening for the two root helpers below: no network, read-only
  # system, no kernel module/log/clock access, no new namespaces, and none of
  # the root capabilities that reach beyond what they do.
  sandbox = {
    PrivateNetwork = true;
    IPAddressDeny = "any";
    RestrictAddressFamilies = [
      "AF_UNIX"
      "AF_NETLINK"
    ];
    ProtectSystem = "strict";
    PrivateTmp = true;
    ProtectKernelModules = true;
    ProtectKernelLogs = true;
    ProtectControlGroups = true;
    ProtectClock = true;
    ProtectHostname = true;
    RestrictNamespaces = true;
    RestrictRealtime = true;
    RestrictSUIDSGID = true;
    LockPersonality = true;
    MemoryDenyWriteExecute = true;
    NoNewPrivileges = true;
    SystemCallArchitectures = "native";
    CapabilityBoundingSet = "~CAP_SYS_ADMIN CAP_SYS_MODULE CAP_SYS_RAWIO CAP_SYS_PTRACE CAP_SYS_BOOT CAP_SYS_TIME CAP_NET_ADMIN CAP_BPF CAP_PERFMON CAP_MKNOD CAP_SYS_CHROOT CAP_LINUX_IMMUTABLE CAP_MAC_ADMIN CAP_MAC_OVERRIDE CAP_SYSLOG CAP_WAKE_ALARM";
  };

  deskthingUsbResetScript = pkgs.writeShellScript "deskthing-usb-reset" ''
    # Runs 30 s after boot (timer), so the kernel has already had its chance.
    if ${pkgs.usbutils}/bin/lsusb -d 1d6b:1014 > /dev/null 2>&1; then
      echo "deskthing-usb-reset: device already present, no cycle needed"
      exit 0
    fi

    USB_PATH=$(${pkgs.coreutils}/bin/readlink -f /sys/bus/usb/devices/${deskthingUsbBus} 2>/dev/null)
    if [ -z "$USB_PATH" ]; then
      echo "deskthing-usb-reset: /sys/bus/usb/devices/${deskthingUsbBus} not found"
      exit 0
    fi

    # Parent of usbN is the xHCI PCI device, e.g. /sys/devices/.../0000:13:00.3/usb5
    XHCI_PCI=$(${pkgs.coreutils}/bin/basename "$(${pkgs.coreutils}/bin/dirname "$USB_PATH")")
    DRIVER_LINK=/sys/bus/pci/drivers/xhci_hcd/$XHCI_PCI

    if [ ! -e "$DRIVER_LINK" ]; then
      echo "deskthing-usb-reset: xhci driver not bound to $XHCI_PCI"
      exit 0
    fi

    echo "deskthing-usb-reset: unbinding xhci_hcd from $XHCI_PCI"
    echo "$XHCI_PCI" > /sys/bus/pci/drivers/xhci_hcd/unbind
    sleep 3
    echo "deskthing-usb-reset: rebinding xhci_hcd to $XHCI_PCI"
    echo "$XHCI_PCI" > /sys/bus/pci/drivers/xhci_hcd/bind

    for i in $(seq 1 10); do
      if ${pkgs.usbutils}/bin/lsusb -d 1d6b:1014 > /dev/null 2>&1; then
        echo "deskthing-usb-reset: device enumerated after xhci rebind"
        exit 0
      fi
      sleep 1
    done

    echo "deskthing-usb-reset: device still missing after xhci rebind (cable issue?)"
    exit 0
  '';

  deskthingTriggerScript = pkgs.writeShellScript "deskthing-udev-trigger" ''
    # Wait for USB device to fully settle after plug event
    sleep 3

    # Check if the user's graphical session is running
    if [ ! -S ${runtimeDir}/wayland-1 ] && [ ! -S ${runtimeDir}/wayland-0 ]; then
      echo "deskthing-udev-trigger: graphical session not ready, skipping restart"
      exit 0
    fi

    # Clear any prior rate-limit / failed state, then restart.
    # `runuser -u` (not `-l`) avoids the login-shell that treats `env` as a script path.
    ${pkgs.util-linux}/bin/runuser -u ${username} -- \
      ${pkgs.coreutils}/bin/env \
        XDG_RUNTIME_DIR=${runtimeDir} \
        DBUS_SESSION_BUS_ADDRESS=unix:path=${runtimeDir}/bus \
      ${pkgs.systemd}/bin/systemctl --user reset-failed deskThingService || true

    ${pkgs.util-linux}/bin/runuser -u ${username} -- \
      ${pkgs.coreutils}/bin/env \
        XDG_RUNTIME_DIR=${runtimeDir} \
        DBUS_SESSION_BUS_ADDRESS=unix:path=${runtimeDir}/bus \
      ${pkgs.systemd}/bin/systemctl --user restart deskThingService

    echo "deskthing-udev-trigger: deskThingService restart requested"
  '';
in
{
  config = lib.mkIf config.jonkoi.deskthing.enable {
    # udev rules for Spotify Car Thing (Superbird)
    # Car Thing: access for the logged-in seat user only (1d6b is the generic
    # Linux Foundation ID, so 0666 would hand any USB gadget to every account).
    # In a package as 70-*.rules: uaccess must be tagged before 73-seat-late.
    services.udev.packages = [
      (pkgs.writeTextDir "lib/udev/rules.d/70-deskthing.rules" ''
        SUBSYSTEM=="usb", ATTR{idVendor}=="1d6b", ATTR{idProduct}=="1014", TAG+="uaccess"
      '')
    ];
    services.udev.extraRules = ''
      # Trigger DeskThing service restart on hotplug
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="1d6b", ATTR{idProduct}=="1014", TAG+="systemd", ENV{SYSTEMD_WANTS}+="deskthing-udev-trigger.service"
    '';

    # System-level oneshot service triggered by udev
    systemd.services.deskthing-udev-trigger = {
      description = "Trigger DeskThing user service on USB hotplug";
      serviceConfig = sandbox // {
        Type = "oneshot";
        RemainAfterExit = false;
        ExecStart = "${deskthingTriggerScript}";
        # Root only to runuser into the user's manager; reads /run/user/<uid>.
        ProtectHome = "read-only";
        ProtectKernelTunables = true;
        PrivateDevices = true;
      };
    };

    # Boot-time software "replug" so the Car Thing enumerates without manual
    # intervention. Started by a timer 30 s after boot: as a multi-user.target
    # dependency the target waited for it (up to ~53 s when the device was absent).
    systemd.timers.deskthing-usb-reset = {
      wantedBy = [ "timers.target" ];
      timerConfig.OnBootSec = "30s";
    };
    systemd.services.deskthing-usb-reset = {
      description = "Software-replug the Spotify Car Thing on boot";
      serviceConfig = sandbox // {
        Type = "oneshot";
        RemainAfterExit = false;
        TimeoutStartSec = "90s";
        ExecStart = "${deskthingUsbResetScript}";
        # Needs to write the xhci_hcd bind/unbind files in /sys and read
        # /dev/bus/usb (lsusb), so /sys stays writable and devices visible.
        ProtectHome = true;
      };
    };
  };
}
