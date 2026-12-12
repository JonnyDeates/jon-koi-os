{ host, hostVars, ... }:

let
  flake = hostVars.flakePath;
in

{
  programs.command-not-found.enable = false;

  programs.bash.shellAliases = {
    # System
    build-os = "nixos-rebuild-guard switch --flake ${flake}#${host}";
    upgrade-os = "nix flake update --flake ${flake}";
    gcCleanup = "nix-collect-garbage --delete-old && sudo nix-collect-garbage -d && sudo /run/current-system/bin/switch-to-configuration boot";
    zed = "zed-open";
    gammastop = "systemctl --user stop gammastep; pkill -RTMIN+8 waybar";
    gammastart = "systemctl --user start gammastep; pkill -RTMIN+8 waybar";
    restartDeskThing = "systemctl --user restart deskThingService";
    restartWaybar = "systemctl --user reset-failed waybar.service; systemctl --user restart waybar.service";
    idlestart = "systemctl --user enable --now hypridle.service";
    idlestop = "systemctl --user disable --now hypridle.service";
    pythonShell = "nix-shell ${flake}/shells/python/python3.nix";
    pythonAIShell = "nix-shell ${flake}/shells/python/pythonAI.nix";
    pythonAIAudioShell = "nix-shell ${flake}/shells/python/pythonAISound.nix";
    ls = "eza --icons";
    ll = "eza -lh --icons --grid --group-directories-first";
    la = "eza -lah --icons --grid --group-directories-first";
    ".." = "cd ..";

    # Git
    gs = "git status";
    gc = "git checkout";
    yeet = "git push --force-with-lease";
    YEET = "git push --force";
    poosh = "git push";
    yoink = "git pull";

    # Quitting things
    kill-steam = "kill -9 $(pgrep -i Steam)";
    kill-gamma = "kill $(pidof gammastep)";

    # Gaming
    steam = "~/.local/bin/steam";

    # Containers
    k = "kubectl";
    h = "helm";
    kctx = "kubectx";
    kns = "kubens";
    ytMP4 = "sudo docker run --rm -i -e PGID=$(id -g) -e PUID=$(id -u) -v ~/Videos:/workdir:rw ghcr.io/mikenye/docker-youtube-dl:latest -t mp4 -k ";
    ytMP3 = "sudo docker run --rm -i -e PGID=$(id -g) -e PUID=$(id -u) -v ~/Music:/workdir:rw ghcr.io/mikenye/docker-youtube-dl:latest -t mp3 -k ";
  };
}
