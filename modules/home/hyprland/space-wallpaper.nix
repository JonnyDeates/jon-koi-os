# The animated space wallpaper, from its own flake (github:JonnyDeates/nix-space-wallpaper). Super+Alt+W
# toggles it (hyprland.nix).
{ inputs, hostVars, ... }:
{
  imports = [ inputs.space-wallpaper.homeManagerModules.default ];

  services.space-wallpaper = {
    enable = true;
    monitors = hostVars.monitorNames;
    preview.output = hostVars.previewMonitor;
  };
}
