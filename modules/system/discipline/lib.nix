# Single source of truth for the discipline schedule. Everything that needs to
# know a deadline (the check, the guard, the postpone helper, the rebuild guard,
# system-settings) sources the generated shell library below instead of
# restating the rules.
{
  lib,
  pkgs,
  cfg,
  uid,
}:
let
  days = [
    "sun"
    "mon"
    "tue"
    "wed"
    "thu"
    "fri"
    "sat"
  ];
  dowNum = {
    mon = 1;
    tue = 2;
    wed = 3;
    thu = 4;
    fri = 5;
    sat = 6;
    sun = 7;
  };
  dayLabel = {
    mon = "Mon";
    tue = "Tue";
    wed = "Wed";
    thu = "Thu";
    fri = "Fri";
    sat = "Sat";
    sun = "Sun";
  };

  sch = cfg.schedule;
  # "HH:MM" -> minutes after the night's start (00:00 of the evening's date).
  # Times before noon belong to the following morning (+1440).
  toMin =
    s:
    let
      p = lib.splitString ":" s;
      h = lib.toIntBase10 (builtins.elemAt p 0);
      m = lib.toIntBase10 (builtins.elemAt p 1);
    in
    h * 60 + m + (if h < 12 then 1440 else 0);

  deadlineMin = d: toMin sch.deadlines.${d};
  postponeMin = toMin sch.postpone.until;
  allMins = map deadlineMin days;
  earliest = lib.foldl' lib.min (builtins.head allMins) allMins;
  latest = lib.foldl' lib.max postponeMin allMins;
  startHour = builtins.div earliest 60;
  endHourAbs = builtins.div (latest + sch.warningMinutes + sch.graceMinutes + 59) 60;
  endHour = lib.mod endHourAbs 24;
  windowHours = builtins.genList (i: lib.mod (startHour + i) 24) (endHourAbs - startHour);
  hoursList = lib.concatMapStringsSep "," (lib.fixedWidthNumber 2) windowHours;

  byTime = lib.groupBy (d: sch.deadlines.${d}) days;
  descLines = lib.mapAttrsToList (
    t: ds: "${lib.concatMapStringsSep ", " (d: dayLabel.${d}) ds} nights: ${t}"
  ) byTime;
  postponeDesc =
    if sch.postpone.nights == [ ] then
      "not available"
    else
      "${
        lib.concatMapStringsSep ", " (d: dayLabel.${d}) sch.postpone.nights
      }, once, until ${sch.postpone.until}";
in
rec {
  inherit postponeDesc;

  # Timers fire only inside the enforcement window (22,23,00,01 by default).
  checkOnCalendar = "*-*-* ${hoursList}:00,15,30,45:00";
  guardOnCalendar = "*-*-* ${hoursList}:*:00";

  scheduleSh = pkgs.writeText "discipline-schedule.sh" ''
    # Generated from the discipline.schedule options (modules/system/discipline).
    DISCIPLINE_STATE_DIR=${cfg.stateDir}
    WINDOW_START_HOUR=${toString startHour}
    WINDOW_END_HOUR=${toString endHour}
    WARN_MINUTES=${toString sch.warningMinutes}
    GRACE_MINUTES=${toString sch.graceMinutes}
    PRE_WINDOW_MINUTES=${toString cfg.rebuildGuard.preWindowMinutes}
    POST_WINDOW_MINUTES=${toString cfg.rebuildGuard.postWindowMinutes}
    POSTPONE_UNTIL_LABEL=${lib.escapeShellArg sch.postpone.until}

    deadline_minutes_for_dow() {
      case "$1" in
    ${
      lib.concatMapStrings (d: "    ${toString dowNum.${d}}) echo ${toString (deadlineMin d)} ;;\n") days
    }  esac
    }
    postpone_allowed_for_dow() {
    ${
      if sch.postpone.nights == [ ] then
        "  return 1"
      else
        ''
          case "$1" in
              ${lib.concatMapStringsSep "|" (d: toString dowNum.${d}) sch.postpone.nights}) return 0 ;;
            esac
            return 1''
    }
    }
    # The night currently in progress (before WINDOW_END_HOUR it started yesterday).
    night_date() {
      if [ "$(date +%-H)" -lt "$WINDOW_END_HOUR" ]; then date -d yesterday +%F; else date +%F; fi
    }
    night_start() { date -d "$1 00:00" +%s; }
    deadline_for_night() {
      echo $(( $(night_start "$1") + $(deadline_minutes_for_dow "$(date -d "$1" +%u)") * 60 ))
    }
    postpone_until_for_night() { echo $(( $(night_start "$1") + ${toString postponeMin} * 60 )); }
    night_postponed() { [ "$(cat "$DISCIPLINE_STATE_DIR/postponed-night" 2>/dev/null || true)" = "$1" ]; }
    effective_deadline_for_night() {
      if night_postponed "$1"; then postpone_until_for_night "$1"; else deadline_for_night "$1"; fi
    }
    in_enforcement_window() {
      local h
      h=$(date +%-H)
      [ "$h" -ge "$WINDOW_START_HOUR" ] || [ "$h" -lt "$WINDOW_END_HOUR" ]
    }
    schedule_description() { printf '%s\n' ${lib.escapeShellArgs descLines}; }
    # Steam blocker: armed while this root-owned flag exists (steam-blocker-helper);
    # it then blocks Mon–Thu 06:00–17:00, Fri 06:00–13:00.
    steam_blocker_on() { [ -e "$DISCIPLINE_STATE_DIR/steam-blocker-on" ]; }
    steam_blocked_now() {
      local d h
      d=$(date +%u)
      h=$(date +%-H)
      { [ "$d" -le 4 ] && [ "$h" -ge 6 ] && [ "$h" -lt 17 ]; } ||
        { [ "$d" -eq 5 ] && [ "$h" -ge 6 ] && [ "$h" -lt 13 ]; }
    }
  '';

  # discipline-notify <urgency> <app> <body>: works from root services (hops to
  # the user's session bus) and from the user's own shell.
  notify = pkgs.writeShellApplication {
    name = "discipline-notify";
    runtimeInputs = with pkgs; [
      coreutils
      util-linux
      libnotify
    ];
    text = ''
      urgency=$1 app=$2 body=$3
      if [ "$(id -u)" -eq 0 ]; then
        rt=/run/user/${toString uid}
        [ -S "$rt/bus" ] || exit 0 # no graphical session: nobody to notify
        exec runuser -u ${cfg.user} -- env XDG_RUNTIME_DIR="$rt" \
          DBUS_SESSION_BUS_ADDRESS="unix:path=$rt/bus" \
          notify-send -u "$urgency" -a "$app" "$body"
      fi
      exec notify-send -u "$urgency" -a "$app" "$body"
    '';
  };

  # Exit 0 while away mode (discipline.pauseUntil) is active. hypridle uses it too.
  paused = pkgs.writeShellApplication {
    name = "discipline-paused";
    runtimeInputs = [ pkgs.coreutils ];
    text =
      if cfg.pauseUntil == null then
        "exit 1"
      else
        ''[ "$(date +%s)" -lt "$(date -d ${lib.escapeShellArg cfg.pauseUntil} +%s)" ]'';
  };
}
