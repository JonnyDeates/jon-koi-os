# Nightly shutdown: the 15-minute check, the 1-minute guard, the Thu–Sat
# postpone (root helper + user wrapper) and discipline-window-check.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.discipline;
  dlib = import ./lib.nix {
    inherit lib pkgs cfg;
    uid = config.users.users.${cfg.user}.uid;
  };
  inherit (dlib) scheduleSh notify paused;
  shell =
    name: runtimeInputs: text:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      excludeShellChecks = [ "SC1091" ]; # sourcing the generated schedule library
      text = ''
        # shellcheck source=/dev/null
        source ${scheduleSh}
      ''
      + text;
    };

  # Runs as root: reads root-owned state and calls shutdown(8) itself.
  check = shell "discipline-shutdown-check" [ pkgs.coreutils config.systemd.package notify paused ] ''
    MODE="''${1:-warn}" # warn (15-min timer) or silent (1-min guard); both warn when arming
    log() { echo "[shutdown-check] $(date '+%F %T') $*"; }

    if discipline-paused; then
      log "Discipline paused. Exiting."
      exit 0
    fi
    # Timers only fire inside the window, but a manual start could land outside it.
    if ! in_enforcement_window; then
      log "Outside enforcement window. Exiting."
      exit 0
    fi

    NOW=$(date +%s)
    night=$(night_date)
    DEADLINE=$(effective_deadline_for_night "$night")
    note=""
    if night_postponed "$night"; then note=" (postponed)"; fi
    log "MODE=$MODE night=$night deadline=$(date -d "@$DEADLINE" '+%F %H:%M')$note"

    if [ "$NOW" -lt "$DEADLINE" ]; then
      log "Not past deadline yet."
      exit 0
    fi
    if [ -f /run/systemd/shutdown/scheduled ]; then
      log "Shutdown already scheduled. Nothing to do."
      exit 0
    fi
    # Past the warning plus grace with nothing scheduled: it was cancelled or the
    # machine was rebooted to buy time. Power off now, no second warning.
    if [ "$NOW" -ge $((DEADLINE + (WARN_MINUTES + GRACE_MINUTES) * 60)) ]; then
      log "Past grace period with no pending shutdown. Powering off now."
      discipline-notify critical "System Shutdown" "Shutdown was cancelled. Powering off now — go to bed." || true
      shutdown -h now "Nightly shutdown enforcement — cancellation ignored"
      exit 0
    fi
    log "Past deadline. Scheduling shutdown in $WARN_MINUTES minutes."
    discipline-notify critical "System Shutdown" "Computer will shut down in $WARN_MINUTES minute(s)." || true
    shutdown -h "+$WARN_MINUTES" "Nightly shutdown enforcement — go to bed"
  '';

  # Root helper behind `sudo` (NOPASSWD). Exit codes: 0 ok (stdout: new deadline
  # epoch), 2 already postponed tonight, 4 state write failed, 5 not a postpone
  # night, 6 already past the postponed deadline.
  postponeHelper = shell "shutdown-postpone-helper" [ pkgs.coreutils config.systemd.package ] ''
    night=$(night_date)
    if ! postpone_allowed_for_dow "$(date -d "$night" +%u)"; then
      echo "shutdown-postpone-helper: postpone not allowed tonight" >&2
      exit 5
    fi
    until_ts=$(postpone_until_for_night "$night")
    if [ "$(date +%s)" -ge "$until_ts" ]; then
      echo "shutdown-postpone-helper: already past $POSTPONE_UNTIL_LABEL" >&2
      exit 6
    fi
    if night_postponed "$night"; then
      echo "shutdown-postpone-helper: already postponed tonight ($night)" >&2
      exit 2
    fi
    install -d -m 0755 "$DISCIPLINE_STATE_DIR"
    tmp=$(mktemp "$DISCIPLINE_STATE_DIR/.postponed-night.XXXXXX") || exit 4
    printf '%s\n' "$night" > "$tmp" || exit 4
    chmod 0644 "$tmp"
    mv "$tmp" "$DISCIPLINE_STATE_DIR/postponed-night" || exit 4
    # Cancel an already-queued shutdown; "none pending" is not an error.
    shutdown -c 2>/dev/null || true
    echo "$until_ts"
  '';

  postpone = pkgs.writeShellApplication {
    name = "shutdown-postpone";
    runtimeInputs = [
      pkgs.coreutils
      notify
    ];
    text = ''
      rc=0
      OUT=$(/run/wrappers/bin/sudo /run/current-system/sw/bin/shutdown-postpone-helper 2>&1) || rc=$?
      case "$rc" in
        0) ;;
        2) MSG="Already postponed tonight. Shutdown stays at ${cfg.schedule.postpone.until}." ;;
        5) MSG="Postpone is only available on: ${dlib.postponeDesc}." ;;
        6) MSG="Too late. ${cfg.schedule.postpone.until} is the latest you can stay up." ;;
        *) MSG="Postpone failed (code $rc): $OUT" ;;
      esac
      if [ "$rc" -ne 0 ]; then
        echo "$MSG"
        discipline-notify normal "Shutdown Postpone" "$MSG" || true
        exit 1
      fi
      UNTIL=$(date -d "@$(echo "$OUT" | tail -n1)" '+%H:%M')
      echo "Shutdown postponed until $UNTIL. That's the max for tonight."
      discipline-notify normal "Shutdown Postpone" "Shutdown pushed back to $UNTIL. That's the max for tonight." || true
    '';
  };

  # Exit 1 inside [deadline - pre, deadline + post], 0 outside. Also the source of
  # the schedule text shown by system-settings.
  windowCheck = shell "discipline-window-check" [ pkgs.coreutils paused ] ''
    PAUSED=0
    if discipline-paused; then PAUSED=1; fi

    case "''${1:-}" in
      --schedule)
        schedule_description
        echo "Postpone: ${dlib.postponeDesc}"
        exit 0
        ;;
      --tonight)
        if [ "$PAUSED" -eq 1 ]; then
          echo "Tonight: discipline paused${
            lib.optionalString (cfg.pauseUntil != null) " until ${cfg.pauseUntil}"
          }"
          exit 0
        fi
        night=$(night_date)
        dl=$(effective_deadline_for_night "$night")
        echo "Tonight ($(date -d "$night" +%A)): $(date -d "@$dl" +%H:%M)"
        if ! postpone_allowed_for_dow "$(date -d "$night" +%u)"; then
          echo "Postpone: not available tonight"
        elif night_postponed "$night"; then
          echo "Postpone: used (shutdown at $POSTPONE_UNTIL_LABEL)"
        else
          echo "Postpone: available (to $POSTPONE_UNTIL_LABEL)"
        fi
        exit 0
        ;;
      --steam)
        ${
          if cfg.steamBlocker.enable then
            ''
              echo "Blocks Mon–Thu 06–17, Fri 06–13"
                      if ! steam_blocker_on; then echo "Right now: off"
                      elif steam_blocked_now; then echo "Right now: blocked (can't switch off until the block ends)"
                      else echo "Right now: free"; fi''
          else
            ''echo "Steam blocker: not installed"''
        }
        exit 0
        ;;
    esac

    if [ "$PAUSED" -eq 1 ]; then
      case "''${1:-}" in
        --status) echo "OK discipline paused" ;;
        --next-unlock) echo "now" ;;
      esac
      exit 0
    fi

    NOW=$(date +%s)
    PRE=$((PRE_WINDOW_MINUTES * 60))
    POST=$((POST_WINDOW_MINUTES * 60))
    IN_WINDOW=0
    DEADLINE=""
    for day in yesterday today tomorrow; do
      d=$(deadline_for_night "$(date -d "$day" +%F)")
      if [ "$NOW" -ge $((d - PRE)) ] && [ "$NOW" -le $((d + POST)) ]; then
        IN_WINDOW=1
        DEADLINE=$d
        break
      fi
      if [ -z "$DEADLINE" ] && [ "$d" -gt "$NOW" ]; then DEADLINE=$d; fi
    done

    case "''${1:-}" in
      --status)
        if [ "$IN_WINDOW" -eq 1 ]; then
          if [ "$NOW" -lt "$DEADLINE" ]; then
            echo "BLOCKED shutdown in $(( (DEADLINE - NOW + 59) / 60 )) min at $(date -d "@$DEADLINE" '+%H:%M')"
          else
            echo "BLOCKED $(( (NOW - DEADLINE + 59) / 60 )) min past deadline $(date -d "@$DEADLINE" '+%H:%M')"
          fi
        else
          echo "OK next deadline in $(( (DEADLINE - NOW + 59) / 60 )) min at $(date -d "@$DEADLINE" '+%a %H:%M')"
        fi
        exit 0
        ;;
      --next-unlock)
        if [ "$IN_WINDOW" -eq 1 ]; then date -d "@$((DEADLINE + POST))" '+%a %H:%M'; else echo "now"; fi
        exit 0
        ;;
    esac
    [ "$IN_WINDOW" -eq 0 ]
  '';

  common = {
    unitConfig.RefuseManualStop = true;
    # Only ever triggered by their timers, never as a side effect of a rebuild.
    restartIfChanged = false;
    stopIfChanged = false;
  };
in
{
  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      postponeHelper # must be in /run/current-system/sw/bin for sudo's secure_path
      postpone
      windowCheck
    ];

    systemd.services.shutdown-check = common // {
      description = "Check if past the nightly shutdown deadline and power off";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe check} warn";
        TimeoutStartSec = "600";
      };
    };
    systemd.timers.shutdown-timer = {
      description = "Nightly shutdown enforcement (every 15 min inside the window)";
      wantedBy = [ "timers.target" ];
      unitConfig.RefuseManualStop = true;
      timerConfig = {
        OnCalendar = dlib.checkOnCalendar;
        Persistent = false;
        Unit = "shutdown-check.service";
      };
    };

    # Independent watchdog: re-arms within a minute if the shutdown was cancelled.
    systemd.services.shutdown-guard = common // {
      description = "Re-arm the nightly shutdown if it was cancelled";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe check} silent";
        TimeoutStartSec = "60";
      };
    };
    systemd.timers.shutdown-guard = {
      description = "Watchdog: re-arm the nightly shutdown every minute inside the window";
      wantedBy = [ "timers.target" ];
      unitConfig.RefuseManualStop = true;
      timerConfig = {
        OnCalendar = dlib.guardOnCalendar;
        Persistent = false;
        Unit = "shutdown-guard.service";
      };
    };
  };
}
