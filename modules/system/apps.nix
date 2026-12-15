{
  pkgs,
  ...
}:
{
  # LocalSend: AirDrop-style transfers with the iPad/phones over the LAN
  # (opens TCP/UDP 53317 in the firewall).
  programs.localsend.enable = true;

  environment.systemPackages = with pkgs; [
    brave
    vesktop # Discord client: native Wayland, PipeWire screen-share
    obs-studio
    audacity
    r2modman
    bettercrewlink
    keymapp
    trilium-server
    ledger-live-desktop
    prusa-slicer
    bambu-studio
    blender
    antimicrox
    spotify
    libreoffice # GTK build, matches the rest of the desktop
    hunspell # Spell check for libreoffice
    prismlauncher
    claude-code
    zed-editor-fhs
    mission-center
    godot_4-mono
    dotnet-sdk_8
    material-maker
    inkscape
    upscayl
  ];
  programs = {
    java.enable = true;
  };
}
