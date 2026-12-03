{
  writeShellApplication,
  grim,
  slurp,
  swappy,
}:

# Select a region, screenshot it, open it in swappy for annotation.
writeShellApplication {
  name = "screenshootin";
  runtimeInputs = [
    grim
    slurp
    swappy
  ];
  text = ''
    region=$(slurp) || exit 0
    grim -g "$region" - | swappy -f -
  '';
}
