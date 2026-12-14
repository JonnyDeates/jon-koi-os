{ pkgs, ... }:

{
  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc.lib
      zlib
      glib
      dbus
      expat
      fontconfig
      freetype
      libxkbcommon

      libGL
      libglvnd

      libx11
      libxcursor
      libxext
      libxi
      libxrandr
      libxrender
      libxtst
      libxxf86vm
      libxcomposite
      libxdamage
      libxfixes
      libxcb
      libxkbfile

      alsa-lib
      libpulseaudio

      gtk3
      cairo
      pango
      gdk-pixbuf
      atk
      nspr
      nss
      cups

      curl
      openssl
      icu
    ];
  };
}
