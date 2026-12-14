{
  config,
  lib,
  pkgs,
  hostVars,
  palette,
  ...
}:

# Files placed in the home directory, default apps and desktop entries.
{
  home.file."Pictures/Wallpapers" = {
    source = ./wallpapers;
    recursive = true;
  };
  home.file.".config/fastfetch" = {
    source = ./fastfetch;
    recursive = true;
  };
  programs.swappy = {
    enable = true;
    package = null; # installed system-wide (modules/system/desktop.nix)
    settings.Default = {
      save_dir = "${config.home.homeDirectory}/Pictures/Screenshots";
      save_filename_format = "swappy-%Y%m%d-%H%M%S.png";
      show_panel = false;
      line_size = 5;
      text_size = 20;
      text_font = palette.font;
      paint_mode = "brush";
      early_exit = true;
      fill_shape = false;
    };
  };

  # Apps (browsers, file managers) rewrite mimeapps.list all the time; the
  # declared defaults always win instead of tripping a backup collision.
  xdg.configFile."mimeapps.list".force = true;
  xdg.dataFile."applications/mimeapps.list".force = true;

  # Create XDG Dirs
  xdg = {
    userDirs = {
      enable = true;
      createDirectories = true;
      setSessionVariables = true; # XDG_*_DIR; default flipped to false in HM 26.11
    };
    mimeApps = {
      enable = true;
      defaultApplications = {
        "x-scheme-handler/deskthing" = "deskthing.desktop";
        "x-scheme-handler/terminal" = "${hostVars.terminal}.desktop";
        "inode/directory" = "thunar.desktop";
        "x-scheme-handler/file" = "thunar.desktop";
        "image/png" = "imv-dir.desktop";
        "image/jpeg" = "imv-dir.desktop";
        "image/gif" = "imv-dir.desktop";
        "image/webp" = "imv-dir.desktop";
        "image/bmp" = "imv-dir.desktop";
        "image/tiff" = "imv-dir.desktop";
        "image/svg+xml" = "imv-dir.desktop";
        "image/avif" = "imv-dir.desktop";
        "video/mp4" = "umpv.desktop";
        "video/x-matroska" = "umpv.desktop";
        "video/webm" = "umpv.desktop";
        "video/quicktime" = "umpv.desktop";
      };
    };
  };

  # Thunar terminal helper (XFCE uses its own helper system)
  home.file.".config/xfce4/helpers.rc".text = ''
    TerminalEmulator=${hostVars.terminal}
  '';

  # Steam wrapper for Flatpak (game shortcuts call "steam steam://...")
  # Time block DISABLED — kept for easy re-enable
  home.file.".local/bin/steam" = {
    executable = true;
    text = ''
      #!/bin/sh
      exec flatpak run com.valvesoftware.Steam "$@"
    '';
  };

  # Per-user Flatpak overrides, reset and reapplied on every activation so
  # hand edits (Flatseal) don't accumulate. Applied here rather than in the
  # Steam wrapper so they hold however the app is launched.
  home.activation.flatpakUserOverrides = lib.hm.dag.entryAfter [ "writeBoundary" ] (
    let
      flatpak = "${pkgs.flatpak}/bin/flatpak";
      home = config.home.homeDirectory;
    in
    ''
      if ${flatpak} info --user com.valvesoftware.Steam >/dev/null 2>&1 \
         || ${flatpak} info --system com.valvesoftware.Steam >/dev/null 2>&1; then
        # Steam: no raw session/system bus (that let anything Steam launches,
        # Proton games included, act outside the sandbox) and no blanket /mnt
        # (which reached the torrent folder): just the libraries, r2modman,
        # desktop shortcuts, and the read-only Nix paths launch options use.
        run ${flatpak} override --user --reset com.valvesoftware.Steam
        run ${flatpak} override --user \
          --nofilesystem=/mnt \
          --filesystem=/mnt/game_disc \
          --filesystem=/mnt/large_disc/SteamLibrary \
          --filesystem=${home}/Documents/r2modman \
          --filesystem=${home}/Documents/Games/r2modman \
          --filesystem=xdg-config/r2modmanPlus-local \
          --filesystem=${home}/.local/share/applications \
          --filesystem=xdg-desktop \
          --filesystem=/nix/store:ro \
          --filesystem=/run/current-system:ro \
          com.valvesoftware.Steam
      fi

      # Storyteller.ai apps (GitHub bundles, user installs): no access to the
      # Flatpak service, which let them run any command on the host.
      for app in ai.storyteller.artcraft-launcher ai.storyteller.filmcraft ai.storyteller.photocraft; do
        if ${flatpak} info --user "$app" >/dev/null 2>&1; then
          run ${flatpak} override --user --no-talk-name=org.freedesktop.Flatpak "$app"
        fi
      done
    ''
  );

  # Override Zed desktop entry to use zed-open (bypasses bwrap sandbox GPU issues)
  home.file.".local/share/applications/dev.zed.Zed.desktop".text = ''
    [Desktop Entry]
    Name=Zed
    Comment=High-performance, GPU-accelerated code editor
    Exec=zed-open %U
    Icon=dev.zed.Zed
    Terminal=false
    Type=Application
    Categories=Development;Editor;TextEditor;
    MimeType=text/plain;text/x-chdr;text/x-csrc;text/x-c++src;text/x-java;text/x-js;text/x-objcsrc;text/x-php;text/x-python;text/x-ruby;text/x-sh;application/x-php;application/xhtml+xml;application/xml;
  '';

  dconf.settings = {
    "org/virt-manager/virt-manager/connections" = {
      autoconnect = [ "qemu:///system" ];
      uris = [ "qemu:///system" ];
    };
  };
}
