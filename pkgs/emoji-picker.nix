{
  writeShellApplication,
  rofi,
  gawk,
  wl-clipboard,
  libnotify,
}:

# Pick an emoji from ~/.config/.emoji (modules/home/emoji.nix) and copy it.
writeShellApplication {
  name = "emopicker9000";
  runtimeInputs = [
    rofi
    gawk
    wl-clipboard
    libnotify
  ];
  text = ''
    chosen=$(rofi -i -dmenu -config ~/.config/rofi/config-emoji.rasi < "$HOME/.config/.emoji" | awk '{print $1}') || true
    [ -n "$chosen" ] || exit 0
    printf '%s' "$chosen" | wl-copy
    notify-send "'$chosen' copied to clipboard." &
  '';
}
