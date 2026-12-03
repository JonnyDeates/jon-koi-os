{
  writeShellApplication,
  yad,
  swaynotificationcenter,
}:

# yad dialog: discipline schedule + postpone state, DND and idle toggles.
writeShellApplication {
  name = "system-settings";
  runtimeInputs = [
    yad
    swaynotificationcenter
  ];
  text = ''
    # Schedule text comes from discipline-window-check (modules/system/discipline),
    # the single source of the deadlines.
    SCHEDULE=$(discipline-window-check --schedule 2>/dev/null || echo "unavailable")
    TONIGHT=$(discipline-window-check --tonight 2>/dev/null || true)
    STEAM=$(discipline-window-check --steam 2>/dev/null || true)

    DND=$(swaync-client -D 2>/dev/null || echo unknown)
    case "$DND" in
      true)  DND_STATE="ON" ;;
      false) DND_STATE="OFF" ;;
      *)     DND_STATE="?" ;;
    esac

    if systemctl --user is-active --quiet hypridle.service; then
      IDLE_STATE="Normal (screen may sleep)"
    else
      IDLE_STATE="Inhibited (screen stays on)"
    fi

    TEXT="━━━ Shutdown Schedule ━━━
    ''${SCHEDULE}

    ''${TONIGHT}

    ━━━ Steam Block Schedule ━━━
    ''${STEAM}

    ━━━ Notifications ━━━
    Do Not Disturb: ''${DND_STATE}

    ━━━ Idle ━━━
    ''${IDLE_STATE}
    "

    # yad reports the pressed button through its exit code, so don't let errexit swallow it.
    rc=0
    yad \
      --title="System Settings" \
      --center --width=520 --fixed \
      --text="''${TEXT}" \
      --text-align=left \
      --button="Postpone Shutdown (1h):200" \
      --button="Toggle DND:202" \
      --button="Open Notification Center:203" \
      --button="Toggle Idle Inhibitor:204" \
      --button="Close:0" || rc=$?

    case $rc in
      200) shutdown-postpone ;;
      202) swaync-client -d ;;
      203) swaync-client -t ;;
      204)
        if systemctl --user is-active --quiet hypridle.service; then
          systemctl --user stop hypridle.service
        else
          systemctl --user start hypridle.service
        fi
        ;;
    esac
  '';
}
