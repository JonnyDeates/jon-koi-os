{
  config,
  pkgs,
  lib,
  username,
  ...
}:

# Declarative-ish Flatpak management. Runs as a oneshot after the network is
# up (not as an activation script), so `build-os` and offline boots no longer
# block on Flathub.
let
  # Flathub apps to keep installed.
  desiredFlatpaks = [
    "com.valvesoftware.Steam"
    "com.github.tchx84.Flatseal"
    "org.kde.isoimagewriter"
    "com.heroicgameslauncher.hgl"
    "io.github.limo_app.limo"
    "com.github.Matoking.protontricks"
    "org.kde.kdenlive"
  ];

  # Apps shipped as GitHub release bundles rather than through Flathub. They are
  # installed once if missing; afterwards `flatpak update` tracks their origin.
  bundles = [
    {
      id = "io.github.Amethyst.ModManager";
      version = "2.6.3";
      url = "https://github.com/ChrisDKN/Amethyst-Mod-Manager/releases/download/v2.6.3/AmethystModManager.flatpak";
    }
    {
      id = "ai.storyteller.artcraft-launcher";
      version = "0.20.7";
      url = "https://github.com/storytold/craft-launcher/releases/download/v0.20.7/artcraft-launcher-0.20.7-linux-x86_64.flatpak";
    }
  ];

  # Everything the cleanup step must leave alone.
  protectedFlatpaks = desiredFlatpaks ++ map (b: b.id) bundles;

  amethystId = (builtins.head bundles).id;

  manageScript = pkgs.writeShellApplication {
    name = "flatpak-managed";
    runtimeInputs = with pkgs; [
      flatpak
      curl
      coreutils
    ];
    text = ''
      flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

      protected=(${lib.escapeShellArgs protectedFlatpaks})
      is_protected() {
        local p
        for p in "''${protected[@]}"; do [ "$p" = "$1" ] && return 0; done
        return 1
      }

      # Remove anything not on the protected list.
      while read -r installed; do
        [ -n "$installed" ] || continue
        if ! is_protected "$installed"; then
          echo "Removing $installed: not in the protected list."
          flatpak uninstall -y --noninteractive "$installed"
        fi
      done < <(flatpak list --app --columns=application)

      # Install the Flathub apps.
      for app in ${lib.escapeShellArgs desiredFlatpaks}; do
        echo "Ensuring $app is installed."
        flatpak install -y --noninteractive flathub "$app"
      done

      # Bootstrap bundle apps that are missing. A private temp dir instead of
      # fixed names under /tmp.
      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      ${lib.concatMapStringsSep "\n" (b: ''
        if ! flatpak info ${b.id} >/dev/null 2>&1; then
          echo "Installing ${b.id} ${b.version}."
          curl -fL -o "$tmp/bundle.flatpak" ${lib.escapeShellArg b.url}
          flatpak install -y --noninteractive --bundle "$tmp/bundle.flatpak"
        fi
      '') bundles}

      # Amethyst needs the game library and Steam's flatpak data.
      flatpak override ${amethystId} \
        --filesystem=/mnt/game_disc \
        --filesystem=/home/${username}/.var/app/com.valvesoftware.Steam

      flatpak update -y --noninteractive
    '';
  };
in
{
  config = lib.mkIf config.jonkoi.gaming.enable {
    services.flatpak.enable = true;
    environment.systemPackages = [ pkgs.flatpak-builder ];

    systemd.services.flatpak-managed = {
      description = "Install, prune and update the declared Flatpaks";
      wantedBy = [ "multi-user.target" ];
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe manageScript;
        # Flathub can be slow; don't let a stuck download hang the unit forever.
        TimeoutStartSec = "30min";
      };
    };
  };
}
