{
  pkgs,
  lib,
  palette,
  ...
}:

# Koi themes for the desktop: the 24 themes of the koi apps (koi-pool), as
# dark palettes in themes.json (regenerate with ./export.sh). A random one is
# picked at the first login of each day; `koi-theme` switches by hand.
#
# Nothing is rebuilt to switch: koi-theme writes the colours to
# palette.themeDir in every format the desktop reads, then reloads what is
# running (waybar, swaync, Hyprland borders). rofi, wlogout, the yad dialogs,
# the calendar popup and hyprlock read the files when they open.
let
  dir = palette.themeDir;
  themes = ./themes.json;

  # Each theme's koi as a 256px PNG (fish.svg painted with its `fish` colours),
  # for the notification and the picker. Named after the theme ("Kin Showa.png").
  fishIcons =
    pkgs.runCommand "koi-fish-icons"
      {
        nativeBuildInputs = [
          pkgs.jq
          pkgs.librsvg
        ];
      }
      ''
        mkdir -p $out
        jq -r 'to_entries[] | [.key, .value.fish[0], (.value.fish[1] // .value.fish[0]), (.value.fish[2] // "none")] | @tsv' \
          ${themes} | while IFS=$'\t' read -r name body pattern spots; do
          sed -e "s/@BODY@/$body/g" -e "s/@PATTERN@/$pattern/g" -e "s/@SPOTS@/$spots/g" \
            ${./fish.svg} > "$out/$name.svg"
          rsvg-convert -w 256 -h 256 "$out/$name.svg" -o "$out/$name.png"
        done
      '';

  koiTheme = pkgs.writeShellApplication {
    name = "koi-theme";
    runtimeInputs = with pkgs; [
      jq
      coreutils
      procps
      libnotify
      rofi
      swaynotificationcenter
      hyprland
    ];
    text = ''
      DIR="${dir}"
      THEMES="${themes}"
      mkdir -p "$DIR"

      names() { jq -r 'keys_unsorted[]' "$THEMES"; }
      current() { cat "$DIR/current" 2>/dev/null || true; }
      valid() { jq -e --arg n "$1" 'has($n)' "$THEMES" >/dev/null; }

      # Writes the colour files for theme $1 (each written to a temp file, then
      # moved, so nothing reads a half-written file).
      write() {
        local name=$1 tmp
        tmp=$(mktemp -d "$DIR/.tmp.XXXXXX")
        jq -r --arg n "$name" '.[$n].colors | to_entries[]
          | "@define-color koi_\(.key) \(.value);"' "$THEMES" > "$tmp/colors.css"
        {
          echo '* {'
          jq -r --arg n "$name" '.[$n].colors | to_entries[] | "  koi-\(.key): \(.value);"' "$THEMES" # rasi names take no "_"
          echo '}'
        } > "$tmp/colors.rasi"
        jq -r --arg n "$name" '.[$n].colors | to_entries[] | "koi_\(.key)=\(.value)"' "$THEMES" > "$tmp/colors.sh"
        jq -r --arg n "$name" '.[$n].colors | to_entries[]
          | "$koi_\(.key) = rgb(\(.value[1:]))",
            (select(.key == "base") | "$koi_glass = rgba(\(.value[1:])8c)")' "$THEMES" > "$tmp/hyprlock.conf"
        jq -r --arg n "$name" '.[$n].colors as $c
          | "-- Written by koi-theme (\($n)); loaded at the end of hyprland.lua.",
            "hl.config({ general = { col = {",
            "  active_border = { colors = { \"rgb(\($c.accent[1:]))\", \"rgb(\($c.accent2[1:]))\" }, angle = 45 },",
            "  inactive_border = \"rgb(\($c.surface[1:]))\",",
            "} } })"' "$THEMES" > "$tmp/hyprland.lua"
        echo "$name" > "$tmp/current"
        mv -f "$tmp"/colors.css "$tmp"/colors.rasi "$tmp"/colors.sh "$tmp"/hyprlock.conf "$tmp"/hyprland.lua "$tmp"/current "$DIR/"
        rmdir "$tmp"
      }

      # Tells the running desktop. Each step is optional (e.g. at boot nothing runs yet).
      reload() {
        pkill -USR2 -x waybar 2>/dev/null || pkill -USR2 waybar 2>/dev/null || true
        swaync-client --reload-css >/dev/null 2>&1 || true
        if [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
          hyprctl eval "dofile(\"$DIR/hyprland.lua\")" >/dev/null 2>&1 || true
        fi
      }

      announce() {
        local blurb
        blurb=$(jq -r --arg n "$1" '.[$n].blurb' "$THEMES")
        notify-send -a "Koi theme" -i "${fishIcons}/$1.png" "Today's koi: $1" "$blurb" 2>/dev/null || true
      }

      apply() { write "$1"; reload; announce "$1"; }

      # A random theme other than the current one.
      random_name() { names | grep -vxF -- "$(current)" | shuf -n1; }

      case "''${1:-}" in
        daily)
          # First run of the day picks a new theme; later runs (re)apply today's.
          today=$(date +%F)
          if [ "$(cat "$DIR/day" 2>/dev/null || true)" != "$today" ] || ! valid "$(current)"; then
            name=$(random_name)
            echo "$today" > "$DIR/day"
            apply "$name"
          else
            write "$(current)"
            reload
          fi
          ;;
        random)
          apply "$(random_name)"
          ;;
        set)
          name=''${2:-}
          if ! valid "$name"; then
            echo "koi-theme: unknown theme '$name' (koi-theme list)" >&2
            exit 1
          fi
          apply "$name"
          ;;
        pick)
          cur=$(current)
          choice=$(
            {
              # Rows end in \0icon\x1f<path>: rofi shows each theme's koi beside it.
              printf '   Surprise me  —  a random koi\0icon\x1fmedia-playlist-shuffle\n'
              jq -r --arg cur "$cur" --arg icons "${fishIcons}" 'to_entries[]
                | "\(if .key == $cur then "● " else "   " end)\(.key)  —  \(.value.blurb)\u0000icon\u001f\($icons)/\(.key).png"' "$THEMES"
            } | rofi -dmenu -i -show-icons -p " Koi theme" -no-custom || true
          )
          [ -n "$choice" ] || exit 0
          name=$(sed -E 's/^(● |   )//; s/  —  .*//' <<< "$choice")
          if [ "$name" = "Surprise me" ]; then name=$(random_name); fi
          apply "$name"
          ;;
        write)
          # Rewrite the files for the current theme without touching the desktop
          # (Home Manager activation: the files must exist before anything starts).
          name=$(current)
          valid "$name" || name=Asagi
          write "$name"
          ;;
        current)
          current
          ;;
        list)
          names
          ;;
        *)
          echo "usage: koi-theme daily | random | pick | set <name> | current | list | write" >&2
          exit 2
          ;;
      esac
    '';
  };
in
{
  home.packages = [ koiTheme ];

  # Files must exist before waybar/swaync/Hyprland parse their configs.
  home.activation.koiTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${koiTheme}/bin/koi-theme write
  '';

  # A new theme at the first login of the day (re-applies today's otherwise).
  systemd.user.services.koi-theme = {
    Unit = {
      Description = "Koi theme of the day";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${koiTheme}/bin/koi-theme daily";
    };
    Install.WantedBy = [ "graphical-session.target" ];
  };

  # Hyprland: borders follow the theme on every config load (reloads included).
  wayland.windowManager.hyprland.extraConfig = ''
    -- Koi theme borders (modules/home/koi-theme), when the file exists.
    pcall(dofile, "${dir}/hyprland.lua")
  '';
}
