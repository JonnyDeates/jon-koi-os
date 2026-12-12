{
  pkgs,
  config,
  palette,
  ...
}:

let
  configPath = "${config.home.homeDirectory}/.config/gammastep/config_mutable.ini";
  p = palette;

  # --- THE GUI SCRIPT ---
  # yad dialog in the same style as system-settings (shared pkgs/yad-css.nix).
  gammaGui = pkgs.writeShellApplication {
    name = "gamma-gui";
    runtimeInputs = with pkgs; [
      yad
      libnotify
      gnugrep
      coreutils
      procps
    ];
    text = ''
          export GTK_THEME=Adwaita:dark
          CONFIG_FILE="${configPath}"

          # 1. Read status
          if systemctl --user is-active --quiet gammastep; then
            CUR_ENABLED="TRUE"
          else
            CUR_ENABLED="FALSE"
          fi

          # Defaults
          DEF_TEMP=2500
          DEF_BRIGHT=0.7
          DEF_DAWN="06:00-07:00"
          DEF_DUSK="18:00-20:00"

          # Read existing values
          get() { grep "^$1=" "$CONFIG_FILE" 2>/dev/null | cut -d'=' -f2 || true; }
          CUR_TEMP=$(get temp-night)
          CUR_BRIGHT=$(get brightness-night)
          CUR_DAWN=$(get dawn-time)
          CUR_DUSK=$(get dusk-time)
          : "''${CUR_TEMP:=$DEF_TEMP}"
          : "''${CUR_BRIGHT:=$DEF_BRIGHT}"
          : "''${CUR_DAWN:=$DEF_DAWN}"
          : "''${CUR_DUSK:=$DEF_DUSK}"

          # Section heading (pango markup), with a gap above all but the first.
          section() {
            local gap=""
            if [ "''${2:-}" != first ]; then gap='<span size="6pt"> </span>
      '; fi
            printf '%s<span foreground="${p.koi}" weight="bold">%s</span>' "$gap" "$1"
          }
          dim() { printf '<span foreground="${p.subtle}">%s</span>' "$1"; }

          # 2. Dialog. NUM fields take VAL!MIN..MAX!STEP(!PRECISION).
          # Save is 0 (even codes print the form), Cancel 1, Escape 252.
          rc=0
          OUTPUT=$(yad --title="Night Light" \
            --window-icon=weather-clear-night \
            --center --width=420 --fixed --borders=18 \
            --css="${pkgs.jonkoi.yad-css}" \
            --form \
            --field="$(section "󰖔  Night Light" first)
      $(dim "Warmer, dimmer screen between dusk and dawn"):LBL" "" \
            --field="Turn on night light:CHK" "$CUR_ENABLED" \
            --field="$(section "󰌁  Colour"):LBL" "" \
            --field="Temperature (K):NUM" "$CUR_TEMP!1000..25000!50" \
            --field="Brightness:NUM" "$CUR_BRIGHT!0.1..1.0!0.05!2" \
            --field="$(section "󰥔  Schedule")
      $(dim "Fades in over each range, as HH:MM-HH:MM"):LBL" "" \
            --field="Dawn" "$CUR_DAWN" \
            --field="Dusk" "$CUR_DUSK" \
            --buttons-layout=end \
            --button="󰆓  Save:0" \
            --button="Cancel:1") || rc=$?
          [ "$rc" -eq 0 ] || exit 0

          # Labels print empty fields: _ skips them.
          IFS='|' read -r _ ENABLED _ NEW_TEMP NEW_BRIGHT _ NEW_DAWN NEW_DUSK _ <<< "$OUTPUT"

          # 3. Sanity checks: gammastep refuses to start on a bad value.
          NEW_TEMP=''${NEW_TEMP%.*} # yad may print decimals
          if [ -z "$NEW_TEMP" ] || [ "$NEW_TEMP" -lt 1000 ]; then NEW_TEMP=1000; fi
          NEW_BRIGHT=''${NEW_BRIGHT/,/.} # locales with decimal commas
          range='^[0-2][0-9]:[0-5][0-9]-[0-2][0-9]:[0-5][0-9]$'
          for which in DAWN DUSK; do
            new="NEW_$which" cur="CUR_$which"
            if ! [[ ''${!new} =~ $range ]]; then
              notify-send "Night Light" "Ignored ''${which,,} time \"''${!new}\" (use HH:MM-HH:MM); kept ''${!cur}." -i dialog-warning
              printf -v "$new" '%s' "''${!cur}"
            fi
          done

          # 4. Write config
          mkdir -p "$(dirname "$CONFIG_FILE")"
          cat > "$CONFIG_FILE" <<EOF
      [general]
      temp-day=6500
      temp-night=$NEW_TEMP
      brightness-day=1.0
      brightness-night=$NEW_BRIGHT
      gamma-day=1.0
      gamma-night=1.0
      dawn-time=$NEW_DAWN
      dusk-time=$NEW_DUSK
      adjustment-method=wayland
      location-provider=manual

      [manual]
      lat=30.633
      lon=-97.678
      EOF

          # 5. Apply state
          if [ "$ENABLED" = "TRUE" ]; then
            systemctl --user restart gammastep
            sleep 0.5
            if systemctl --user is-active --quiet gammastep; then
              notify-send "Night Light" "On: ''${NEW_TEMP}K" -i weather-clear-night
            else
              notify-send "Night Light" "Failed to start. Check: journalctl --user -u gammastep" -i dialog-error
            fi
          else
            systemctl --user stop gammastep
            notify-send "Night Light" "Off" -i weather-clear
          fi
          # Tell waybar's gamma module to refresh (it listens on SIGRTMIN+8 instead of polling).
          pkill -RTMIN+8 waybar || true
    '';
  };

  # --- THE START SCRIPT ---
  # Only creates default config if missing, does NOT launch GUI (prevents hanging)
  gammastartScript = pkgs.writeShellScriptBin "gammastart" ''
    if [ ! -f "${configPath}" ]; then
      mkdir -p "$(dirname "${configPath}")"
      echo "[general]" > "${configPath}"
      echo "temp-night=2500" >> "${configPath}"
      echo "brightness-night=0.7" >> "${configPath}"
      echo "location-provider=manual" >> "${configPath}"
      echo "adjustment-method=wayland" >> "${configPath}"
      echo "[manual]" >> "${configPath}"
      echo "lat=30.633" >> "${configPath}"
      echo "lon=-97.678" >> "${configPath}"
    fi
    ${pkgs.gammastep}/bin/gammastep -c ${configPath}
  '';

in
{
  home.packages = with pkgs; [
    gammastep
    gammaGui
  ];

  services.gammastep.enable = false;

  systemd.user.services.gammastep = {
    Unit = {
      Description = "Gammastep (Mutable GUI)";
      After = [ "graphical-session.target" ];
    };

    Service = {
      Type = "simple";
      ExecStart = "${gammastartScript}/bin/gammastart";
      Restart = "on-failure";
      RestartSec = "5s"; # Don't spam restart if config is bad
      # Removed DISPLAY env var; usually not needed for pure Wayland and can confuse gammastep
    };

    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };
}
