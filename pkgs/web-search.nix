{
  writeShellApplication,
  rofi,
  jq,
  xdg-utils,
}:

# Pick a site in rofi, type a query, open the URL-encoded search in the browser.
writeShellApplication {
  name = "web-search";
  runtimeInputs = [
    rofi
    jq
    xdg-utils
  ];
  text = ''
    # Parallel arrays keep the menu order stable (an associative array would not).
    names=(
      "🌎 Search"
      "❄️  Unstable Packages"
      "🎞️ YouTube"
      "🦥 Arch Wiki"
      "🐃 Gentoo Wiki"
    )
    urls=(
      "https://search.brave.com/search?q="
      "https://search.nixos.org/packages?channel=unstable&from=0&size=50&sort=relevance&type=packages&query="
      "https://www.youtube.com/results?search_query="
      "https://wiki.archlinux.org/title/"
      "https://wiki.gentoo.org/index.php?title="
    )

    platform=$(printf '%s\n' "''${names[@]}" | rofi -dmenu -i -p "Search with") || exit 0
    [ -n "$platform" ] || exit 0

    base=""
    for i in "''${!names[@]}"; do
      if [ "''${names[$i]}" = "$platform" ]; then
        base="''${urls[$i]}"
        break
      fi
    done
    [ -n "$base" ] || exit 0

    query=$(rofi -dmenu -p "$platform" < /dev/null) || exit 0
    [ -n "$query" ] || exit 0

    encoded=$(jq -rn --arg q "$query" '$q|@uri')
    xdg-open "$base$encoded"
  '';
}
