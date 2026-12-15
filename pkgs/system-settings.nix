{
  writeShellApplication,
  yad,
  swaynotificationcenter,
  jonkoi,
  palette,
}:

# yad dialog: shutdown schedule (+ postpone), Steam blocker, DND and the idle
# switches (auto-lock / screen off / sleep / hibernate, stored by idle-ctl).
# Checkboxes apply on Save; Postpone and Inbox act immediately.
# Styled by the shared yad stylesheet (pkgs/yad-css.nix).
let
  p = palette; # colours for the label markup
in
writeShellApplication {
  name = "system-settings";
  runtimeInputs = [
    yad
    swaynotificationcenter
    jonkoi.idle-ctl
  ];
  text = ''
    # Dark Adwaita as the base so anything the CSS misses still fits.
    export GTK_THEME=Adwaita:dark
    # Pango colours: the koi theme of the day (modules/home/koi-theme), else the defaults.
    koi_accent="${p.hex.koi}" koi_text="${p.hex.text}"
    # shellcheck source=/dev/null
    if [ -r "${p.themeDir}/colors.sh" ]; then . "${p.themeDir}/colors.sh"; fi

    # Labels are pango markup: escape what comes from other commands.
    esc() { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }
    dim() { printf '<span foreground="%s">%s</span>' "$koi_text" "$1"; }
    # Section heading plus its body; a small gap above every section but the
    # first (FIRST is cleared in the main shell, since section runs in $(...)).
    FIRST=1
    section() {
      local gap=""
      if [ "$FIRST" -eq 0 ]; then gap='<span size="6pt"> </span>
    '; fi
      printf '%s<span foreground="%s" weight="bold">%s</span>' "$gap" "$koi_accent" "$1"
      if [ -n "$2" ]; then printf '\n%s' "$2"; fi
    }
    tf() { if "$@" >/dev/null 2>&1; then echo TRUE; else echo FALSE; fi; }

    # The form is built up in order; KEYS lists the checkboxes in field order,
    # which is how their TRUE/FALSE values are matched up after Save.
    FIELDS=()
    KEYS=()
    INITIAL=()
    lbl() { FIELDS+=("--field=$1:LBL" ""); }
    btn() { FIELDS+=("--field=$1:BTN" "$2"); }
    chk() { FIELDS+=("--field=$2:CHK" "$3"); KEYS+=("$1"); INITIAL+=("$3"); }

    # ── Shutdown (text from discipline-window-check, the single source of the deadlines)
    SCHEDULE=$(discipline-window-check --schedule 2>/dev/null | esc || echo "unavailable")
    TONIGHT=$(discipline-window-check --tonight 2>/dev/null | esc || true)
    lbl "$(section "󰐥  Shutdown" "$(dim "$SCHEDULE")
    <b>$TONIGHT</b>")"
    FIRST=0
    case "$TONIGHT" in
      *"Postpone: available"*) btn "󰔟  Postpone shutdown 1h" "shutdown-postpone" ;;
    esac

    # ── Steam blocker
    if command -v steam-blocker >/dev/null; then
      STEAM=$(discipline-window-check --steam 2>/dev/null | esc || true)
      lbl "$(section "󰓓  Steam" "$(dim "$STEAM")")"
      chk steam "Block games during work hours" "$(tf steam-blocker status)"
    else
      lbl "$(section "󰓓  Steam" "$(dim "Steam blocker not installed (needs a rebuild)")")"
    fi

    # ── Notifications
    lbl "$(section "󰂚  Notifications" "")"
    chk dnd "Do Not Disturb" "$( [ "$(swaync-client -D 2>/dev/null)" = true ] && echo TRUE || echo FALSE )"
    btn "󰂚  Open notification inbox" "swaync-client -t"

    # ── Idle
    if systemctl --user is-active --quiet hypridle.service; then
      IDLE_STATE=$(dim "Lock at 10 min · screens off at 30 · sleep at 45")
    else
      IDLE_STATE='<span foreground="${p.love}">hypridle is stopped (idlestop): nothing happens on idle</span>'
    fi
    lbl "$(section "󰒲  Idle" "$IDLE_STATE")"
    chk lock "Auto-lock  ·  also before sleep" "$(tf idle-ctl is-on lock)"
    chk screen "Turn screens off" "$(tf idle-ctl is-on screen)"
    chk sleep "Sleep (suspend)" "$(tf idle-ctl is-on sleep)"
    chk hibernate "Hibernate  ·  after 2h asleep if sleep is on" "$(tf idle-ctl is-on hibernate)"

    # Save is 0 (even codes print the form), Close 1, Escape 252.
    rc=0
    OUT=$(yad \
      --title="System Settings" \
      --window-icon=preferences-system \
      --center --width=460 --fixed --borders=18 \
      --css="${jonkoi.yad-css}" \
      --form \
      "''${FIELDS[@]}" \
      --buttons-layout=end \
      --button="󰆓  Save:0" \
      --button="Close:1") || rc=$?
    [ "$rc" -eq 0 ] || exit 0

    # Labels and buttons print empty fields; keep only the checkbox values.
    VALUES=()
    IFS='|' read -r -a ALL <<< "$OUT"
    for v in "''${ALL[@]}"; do
      case "$v" in TRUE | FALSE) VALUES+=("$v") ;; esac
    done
    if [ "''${#VALUES[@]}" -ne "''${#KEYS[@]}" ]; then
      notify-send -u critical "System Settings" "Couldn't read the form; nothing saved." || true
      exit 1
    fi

    onoff() { if [ "$1" = TRUE ]; then echo on; else echo off; fi; }
    for i in "''${!KEYS[@]}"; do
      key=''${KEYS[$i]} new=''${VALUES[$i]}
      [ "$new" = "''${INITIAL[$i]}" ] && continue # only act on what changed
      case "$key" in
        steam) steam-blocker "$(onoff "$new")" >/dev/null || true ;; # it notifies itself
        dnd) if [ "$new" = TRUE ]; then swaync-client -dn; else swaync-client -df; fi >/dev/null ;;
        *) idle-ctl set "$key" "$(onoff "$new")" ;;
      esac
    done
  '';
}
