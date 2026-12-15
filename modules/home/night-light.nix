{
  pkgs,
  config,
  palette,
  ...
}:

# Night light: hyprsunset (Hyprland's own blue-light filter; replaced gammastep)
# with a yad dialog to edit it. The config stays mutable on purpose: the
# dialog rewrites ~/.config/hypr/hyprsunset.conf and restarts the service, so
# services.hyprsunset.settings is left empty (HM would make it read-only).
let
  configPath = "${config.xdg.configHome}/hypr/hyprsunset.conf";
  p = palette;

  # $1 day start, $2 night start, $3 temperature (K), $4 gamma (0.1-1.0)
  writeConfig = pkgs.writeShellScript "hyprsunset-write-config" ''
    mkdir -p "$(dirname "${configPath}")"
    cat > "${configPath}" <<EOF
    # Written by night-light (Night Light dialog). Edit there, not here.
    profile {
        time = $1
        identity = true
    }
    profile {
        time = $2
        temperature = $3
        gamma = $4
    }
    EOF
  '';

  # yad dialog in the same style as system-settings (shared pkgs/yad-css.nix).
  nightLight = pkgs.writeShellApplication {
    name = "night-light";
    runtimeInputs = with pkgs; [
      yad
      libnotify
      gnugrep
      gnused
      coreutils
      procps
    ];
    text = ''
          export GTK_THEME=Adwaita:dark
          # Pango colours: the koi theme of the day (modules/home/koi-theme), else the defaults.
          koi_accent="${p.hex.koi}" koi_text="${p.hex.text}"
          # shellcheck source=/dev/null
          if [ -r "${p.themeDir}/colors.sh" ]; then . "${p.themeDir}/colors.sh"; fi
          CONFIG_FILE="${configPath}"

          if systemctl --user is-active --quiet hyprsunset; then
            CUR_ENABLED="TRUE"
          else
            CUR_ENABLED="FALSE"
          fi

          # Values from the config: the profile with identity is day, the other night.
          get() { grep -m1 "^ *$1 *=" "$CONFIG_FILE" 2>/dev/null | sed 's/.*= *//' || true; }
          times=$(grep '^ *time *=' "$CONFIG_FILE" 2>/dev/null | sed 's/.*= *//' || true)
          CUR_DAY=$(echo "$times" | sed -n 1p)
          CUR_NIGHT=$(echo "$times" | sed -n 2p)
          CUR_TEMP=$(get temperature)
          CUR_BRIGHT=$(get gamma)
          : "''${CUR_DAY:=07:00}"
          : "''${CUR_NIGHT:=19:00}"
          : "''${CUR_TEMP:=2000}"
          : "''${CUR_BRIGHT:=0.9}"

          # Section heading (pango markup), with a gap above all but the first.
          section() {
            local gap=""
            if [ "''${2:-}" != first ]; then gap='<span size="6pt"> </span>
      '; fi
            printf '%s<span foreground="%s" weight="bold">%s</span>' "$gap" "$koi_accent" "$1"
          }
          dim() { printf '<span foreground="%s">%s</span>' "$koi_text" "$1"; }

          # NUM fields take VAL!MIN..MAX!STEP(!PRECISION).
          # Save is 0 (even codes print the form), Cancel 1, Escape 252.
          rc=0
          OUTPUT=$(yad --title="Night Light" \
            --window-icon=weather-clear-night \
            --center --width=420 --fixed --borders=18 \
            --css="${pkgs.jonkoi.yad-css}" \
            --form \
            --field="$(section "󰖔  Night Light" first)
      $(dim "Warmer, dimmer screen from night until day"):LBL" "" \
            --field="Turn on night light:CHK" "$CUR_ENABLED" \
            --field="$(section "󰌁  Colour"):LBL" "" \
            --field="Temperature (K):NUM" "$CUR_TEMP!1000..6500!50" \
            --field="Brightness:NUM" "$CUR_BRIGHT!0.1..1.0!0.05!2" \
            --field="$(section "󰥔  Schedule")
      $(dim "Switches at these times, as HH:MM"):LBL" "" \
            --field="Day starts" "$CUR_DAY" \
            --field="Night starts" "$CUR_NIGHT" \
            --buttons-layout=end \
            --button="󰆓  Save:0" \
            --button="Cancel:1") || rc=$?
          [ "$rc" -eq 0 ] || exit 0

          # Labels print empty fields: _ skips them.
          IFS='|' read -r _ ENABLED _ NEW_TEMP NEW_BRIGHT _ NEW_DAY NEW_NIGHT _ <<< "$OUTPUT"

          # Sanity checks: hyprsunset refuses to start on a bad value.
          NEW_TEMP=''${NEW_TEMP%.*} # yad may print decimals
          if [ -z "$NEW_TEMP" ] || [ "$NEW_TEMP" -lt 1000 ]; then NEW_TEMP=1000; fi
          NEW_BRIGHT=''${NEW_BRIGHT/,/.} # locales with decimal commas
          hhmm='^([01]?[0-9]|2[0-3]):[0-5][0-9]$'
          for which in DAY NIGHT; do
            new="NEW_$which" cur="CUR_$which"
            if ! [[ ''${!new} =~ $hhmm ]]; then
              notify-send "Night Light" "Ignored ''${which,,} time \"''${!new}\" (use HH:MM); kept ''${!cur}." -i dialog-warning
              printf -v "$new" '%s' "''${!cur}"
            fi
          done

          ${writeConfig} "$NEW_DAY" "$NEW_NIGHT" "$NEW_TEMP" "$NEW_BRIGHT"

          if [ "$ENABLED" = "TRUE" ]; then
            systemctl --user restart hyprsunset
            sleep 0.5
            if systemctl --user is-active --quiet hyprsunset; then
              notify-send "Night Light" "On: ''${NEW_TEMP}K from $NEW_NIGHT to $NEW_DAY" -i weather-clear-night
            else
              notify-send "Night Light" "Failed to start. Check: journalctl --user -u hyprsunset" -i dialog-error
            fi
          else
            systemctl --user stop hyprsunset
            notify-send "Night Light" "Off" -i weather-clear
          fi
          # Tell waybar's night-light module to refresh (it listens on SIGRTMIN+8 instead of polling).
          pkill -RTMIN+8 waybar || true
    '';
  };
in
{
  home.packages = [ nightLight ];

  services.hyprsunset.enable = true;
  # First start: seed the config with the settings carried over from gammastep.
  systemd.user.services.hyprsunset.Service.ExecStartPre =
    "${pkgs.writeShellScript "hyprsunset-seed" ''
      [ -e "${configPath}" ] || ${writeConfig} 07:00 19:00 2000 0.9
    ''}";
}
