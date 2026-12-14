{
  pkgs,
  lib,
  hostVars,
  ...
}:
let
  # CUPS listens on the LAN, but the firewall only lets these hosts reach 631,
  # and only on the wired NIC (CUPS' own allowFrom is the second check).
  iface = hostVars.lanInterface;
  rule =
    op: ip: "iptables -${op} nixos-fw -i ${iface} -p tcp -s ${ip} --dport 631 -j nixos-fw-accept";
in
{

  environment.systemPackages = with pkgs; [
    epson-escpr
    epson-escpr2
  ];
  services = {
    # Facilitates zero-configuration networking (service discovery using mDNS/DNS‑SD).
    avahi = {
      enable = true;
      nssmdns4 = true;
      openFirewall = true;
    };
    printing = {
      enable = true;
      listenAddresses = [ "*:631" ];
      allowFrom = hostVars.printerAllowedIps;
      browsing = true; # advertise the shared printer to the allowed hosts
      defaultShared = true;
      openFirewall = false; # per-host rules below instead of 631 to everyone
      # cups-browsed only discovers *remote* printers; nothing here needs it.
      browsed.enable = false;
      drivers = [
        pkgs.epson-escpr
        pkgs.epson-escpr2
      ];
    };
  };

  networking.firewall.extraCommands =
    lib.concatMapStringsSep "\n" (rule "A")
      hostVars.printerAllowedIps;
  networking.firewall.extraStopCommands = lib.concatMapStringsSep "\n" (
    ip: "${rule "D" ip} 2>/dev/null || true"
  ) hostVars.printerAllowedIps;
}
