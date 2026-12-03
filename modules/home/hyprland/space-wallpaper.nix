# The animated space wallpaper, from NUR (nur.repos.jonnydeates, built from
# github:JonnyDeates/nur-packages): the same module and package NUR users get.
# Super+Alt+W toggles it (hyprland.nix).
{ inputs, hostVars, ... }:
{
  imports = [
    inputs.nur.legacyPackages.${hostVars.system}.repos.jonnydeates.homeModules.space-wallpaper
  ];

  services.space-wallpaper = {
    enable = true;
    monitors = hostVars.monitorNames;
    preview.output = hostVars.previewMonitor;
  };
}
