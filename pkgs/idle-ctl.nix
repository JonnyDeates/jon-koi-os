{
  writeShellApplication,
  systemd,
}:

# Per-feature switches for what hypridle does when the machine sits idle.
# hypridle's listeners call `idle-ctl lock|screen-off|sleep` instead of acting
# directly, so a switch flipped in system-settings applies at the next timeout
# without restarting anything, and survives reboots (state is plain files).
#
#   idle-ctl status              print "<feature> on|off" for every feature
#   idle-ctl is-on <feature>     exit 0 if enabled
#   idle-ctl set <feature> on|off
#   idle-ctl lock                lock the session, if auto-lock is on
#   idle-ctl screen-off          turn displays off, if screen-off is on
#   idle-ctl sleep               suspend / hibernate / suspend-then-hibernate,
#                                depending on the sleep + hibernate switches
writeShellApplication {
  name = "idle-ctl";
  runtimeInputs = [ systemd ];
  text = ''
    STATE_DIR="''${XDG_STATE_HOME:-$HOME/.local/state}/idle-ctl"
    FEATURES="lock screen sleep hibernate"

    default_for() {
      case "$1" in
        hibernate) echo off ;; # opt-in: hibernating on idle is new behaviour
        *) echo on ;;
      esac
    }

    valid() {
      case " $FEATURES " in
        *" $1 "*) return 0 ;;
        *) echo "idle-ctl: unknown feature '$1' (one of: $FEATURES)" >&2; return 2 ;;
      esac
    }

    get() {
      local v
      v=$(cat "$STATE_DIR/$1" 2>/dev/null || true)
      case "$v" in
        on | off) echo "$v" ;;
        *) default_for "$1" ;;
      esac
    }

    is_on() { [ "$(get "$1")" = on ]; }

    cmd="''${1:-status}"
    case "$cmd" in
      status)
        for f in $FEATURES; do echo "$f $(get "$f")"; done
        ;;
      is-on)
        valid "''${2:-}"
        is_on "$2"
        ;;
      set)
        valid "''${2:-}"
        case "''${3:-}" in
          on | off) ;;
          *) echo "usage: idle-ctl set <feature> on|off" >&2; exit 2 ;;
        esac
        mkdir -p "$STATE_DIR"
        echo "$3" > "$STATE_DIR/$2"
        ;;
      lock)
        if is_on lock; then loginctl lock-session; fi
        ;;
      screen-off)
        if is_on screen; then hyprctl dispatch 'hl.dsp.dpms({ action = "off" })'; fi
        ;;
      sleep)
        # discipline-paused exits 0 in away mode: stay awake for remote access
        if command -v discipline-paused >/dev/null && discipline-paused; then exit 0; fi
        if is_on sleep && is_on hibernate; then
          systemctl suspend-then-hibernate
        elif is_on sleep; then
          systemctl suspend
        elif is_on hibernate; then
          systemctl hibernate
        fi
        ;;
      *)
        echo "usage: idle-ctl status | is-on <f> | set <f> on|off | lock | screen-off | sleep" >&2
        exit 2
        ;;
    esac
  '';
}
