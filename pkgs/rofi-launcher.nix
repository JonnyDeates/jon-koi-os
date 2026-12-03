{
  writeShellApplication,
  rofi,
  procps,
}:

# Toggle the rofi app launcher: a second press closes it.
writeShellApplication {
  name = "rofi-launcher";
  runtimeInputs = [
    rofi
    procps
  ];
  text = ''
    if pgrep -x rofi > /dev/null; then
      pkill -x rofi
      exit 0
    fi
    rofi -show drun
  '';
}
