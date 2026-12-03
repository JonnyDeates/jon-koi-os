{
  pkgs,
  hostVars,
  ...
}:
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
      listenAddresses = [ "*:631" ];
      allowFrom = hostVars.printerAllowedIps;
      browsing = true;
      defaultShared = true;
      openFirewall = true;
      enable = true;
      drivers = [
        pkgs.epson-escpr
        pkgs.epson-escpr2
      ];
    };
  };
}
