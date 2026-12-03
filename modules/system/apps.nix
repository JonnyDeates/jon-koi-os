{
  pkgs,
  ...
}:
{

  environment.systemPackages = with pkgs; [
    brave
    discord
    obs-studio
    audacity
    r2modman
    bettercrewlink
    keymapp
    trilium-next-server
    ledger-live-desktop
    prusa-slicer
    bambu-studio
    blender
    antimicrox
    spotify
    libreoffice-qt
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
    popsicle
  ];
  programs = {
    java.enable = true;
  };
}
