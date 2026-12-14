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
    "com.usebottles.bottles"
  ];

  # Apps shipped as GitHub release bundles rather than through Flathub. They are
  # installed once if missing; afterwards `flatpak update` tracks their origin.
  bundles = [
    {
      id = "io.github.Amethyst.ModManager";
      version = "2.6.3";
      url = "https://github.com/ChrisDKN/Amethyst-Mod-Manager/releases/download/v2.6.3/AmethystModManager.flatpak";
      sha256 = "872c202fb7da1ed357ed4ad1047000386cd4a753f8d0f3ebe2de10b3db7115e0";
    }
    {
      id = "ai.storyteller.artcraft-launcher";
      version = "0.20.7";
      url = "https://github.com/storytold/craft-launcher/releases/download/v0.20.7/artcraft-launcher-0.20.7-linux-x86_64.flatpak";
      sha256 = "d42dc4a77a04542fd22be19a9a6cc5ad7aec9eb8eb0f68ad53071325d9cad045";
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
          # Refuse a release asset that was swapped after we pinned it.
          echo "${b.sha256}  $tmp/bundle.flatpak" | sha256sum -c -
          flatpak install -y --noninteractive --bundle "$tmp/bundle.flatpak"
        fi
      '') bundles}

      # Amethyst needs the game library and Steam's flatpak data. No access to
      # the Flatpak service: that let it run any command on the host.
      flatpak override ${amethystId} \
        --filesystem=/mnt/game_disc \
        --filesystem=/home/${username}/.var/app/com.valvesoftware.Steam \
        --no-talk-name=org.freedesktop.Flatpak

      # ArtCraft launcher (GitHub bundle): same escape hatch removed.
      if flatpak info ai.storyteller.artcraft-launcher >/dev/null 2>&1; then
        flatpak override ai.storyteller.artcraft-launcher \
          --no-talk-name=org.freedesktop.Flatpak
      fi

      # Bottles runs untrusted Windows programs, so its sandbox is cut down to
      # its own data folder: no network (no phoning home, no exfiltration), no
      # disk mounting over UDisks2, only the GPU, and the download folder
      # read-only so installers can be opened but not altered. No input
      # devices: /dev/input carries raw keyboard events, which an untrusted
      # program must not read. (Costs gamepad support inside Bottles.)
      # One-off network for downloading runners:
      #   flatpak run --share=network com.usebottles.bottles
      flatpak override com.usebottles.bottles \
        --unshare=network \
        --nodevice=all --nodevice=input --device=dri \
        --nofilesystem='~/Games/umu' --nofilesystem=xdg-data/umu \
        --system-no-talk-name=org.freedesktop.UDisks2 \
        ${lib.optionalString config.jonkoi.torrent.enable "--filesystem=${config.jonkoi.torrent.dir}:ro"}

      flatpak update -y --noninteractive
    '';
  };
in
{
  config = lib.mkIf config.jonkoi.gaming.enable {
    services.flatpak.enable = true;
    environment.systemPackages = [ pkgs.flatpak-builder ];

    # Daily and 5 min after boot instead of every boot as a multi-user.target
    # dependency (it held up the boot ~5 s, doing network work).
    systemd.timers.flatpak-managed = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "5min";
        OnUnitActiveSec = "1d";
      };
    };

    systemd.services.flatpak-managed = {
      description = "Install, prune and update the declared Flatpaks";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = lib.getExe manageScript;
        # Flathub can be slow; don't let a stuck download hang the unit forever.
        TimeoutStartSec = "30min";
        # Writes only the system installation; can't touch /home, the rest of
        # the system, kernel modules/logs or the clock. Namespaces and
        # CAP_SYS_ADMIN stay: Flatpak runs install triggers through bwrap.
        ProtectSystem = "strict";
        ReadWritePaths = [ "/var/lib/flatpak" ];
        ProtectHome = "tmpfs";
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectClock = true;
        ProtectHostname = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
      };
    };
  };
}
