# Self-imposed discipline: a nightly shutdown, standing breaks, an optional game
# blocker, and the guards that make them hard to switch off.
#
# Enforcement layers: RefuseManualStop on every unit, two independent timers for
# the shutdown (15-min check + 1-min guard that powers off if a scheduled
# shutdown is cancelled), polkit/sudoers refusing stop/disable, and a
# nixos-rebuild shim that refuses to rebuild inside the window. The sudoers
# rules are friction only (the user is in wheel); the timers are the teeth.
{
  config,
  lib,
  pkgs,
  username,
  hostVars,
  ...
}:
let
  cfg = config.discipline;
  inherit (lib) mkOption mkEnableOption types;
  timeOfNight = types.strMatching "[0-2][0-9]:[0-5][0-9]";
  day = types.enum [
    "mon"
    "tue"
    "wed"
    "thu"
    "fri"
    "sat"
    "sun"
  ];
  dlib = import ./lib.nix {
    inherit lib pkgs cfg;
    uid = config.users.users.${cfg.user}.uid;
  };

  protectedUnits = [
    "shutdown-timer.timer"
    "shutdown-check.service"
    "shutdown-guard.timer"
    "shutdown-guard.service"
  ]
  ++ lib.optionals cfg.steamBlocker.enable [
    "steam-blocker.timer"
    "steam-blocker.service"
    "steam-guard.timer"
    "steam-guard.service"
  ];
  # `systemctl stop x.service` and `systemctl stop x` are different sudo commands.
  unitNames = lib.unique (protectedUnits ++ map (lib.removeSuffix ".service") protectedUnits);
  blockedCmds =
    lib.concatMap (verb: map (u: "/run/current-system/sw/bin/systemctl ${verb} ${u}") unitNames)
      [
        "stop"
        "disable"
      ];
in
{
  imports = [
    ./shutdown.nix
    ./rebuild-guard.nix
    ./stand-enforcer.nix
    ./steam-blocker.nix
  ];

  options.discipline = {
    enable = mkEnableOption "the nightly shutdown, stand breaks and their guards";
    user = mkOption {
      type = types.str;
      default = username;
      description = "User whose desktop gets the notifications.";
    };
    stateDir = mkOption {
      type = types.str;
      default = "/var/lib/discipline";
      readOnly = true;
    };
    pauseUntil = mkOption {
      type = types.nullOr types.str;
      default = null;
      example = "2026-12-24 12:00";
      description = ''
        Away mode: every discipline script exits early until this local time
        (GNU date syntax). Changing it needs a rebuild outside the window; that
        friction is deliberate.
      '';
    };
    schedule = {
      deadlines = mkOption {
        type = types.attrsOf timeOfNight;
        default = {
          sun = "22:00";
          mon = "22:00";
          tue = "22:00";
          wed = "22:00";
          thu = "00:00";
          fri = "00:00";
          sat = "00:00";
        };
        description = "Shutdown time per night, keyed by the evening's weekday. Times before 12:00 are after midnight.";
      };
      postpone = {
        nights = mkOption {
          type = types.listOf day;
          default = [
            "thu"
            "fri"
            "sat"
          ];
        };
        until = mkOption {
          type = timeOfNight;
          default = "01:00";
          description = "The postponed deadline (once per night).";
        };
      };
      warningMinutes = mkOption {
        type = types.ints.positive;
        default = 5;
      };
      graceMinutes = mkOption {
        type = types.ints.positive;
        default = 1;
      };
    };
    rebuildGuard = {
      enable = mkOption {
        type = types.bool;
        default = true;
      };
      preWindowMinutes = mkOption {
        type = types.ints.unsigned;
        default = 60;
      };
      postWindowMinutes = mkOption {
        type = types.ints.unsigned;
        default = 120;
      };
    };
    standEnforcer = {
      enable = mkOption {
        type = types.bool;
        default = true;
      };
      host = mkOption {
        type = types.str;
        default = hostVars.esp32.host;
      };
      port = mkOption {
        type = types.port;
        default = hostVars.esp32.port;
      };
      pskFile = mkOption {
        type = types.str;
        default = "/var/lib/secrets/esphome-psk";
        description = "Root-only file with the ESPHome noise key (loaded via LoadCredential).";
      };
      buttons = mkOption {
        type = types.attrsOf types.int;
        default = {
          sit = 577793763;
          stand = 1214700371;
        };
      };
      standHeight = mkOption {
        type = types.nullOr types.number;
        default = 36;
        example = 42.5;
        description = ''
          Height (in the desk's units, inches) to raise the desk to for a
          standing break, via the ESPHome "Desk height" number entity. null
          uses the desk's Stand preset button instead.
        '';
      };
    };
    steamBlocker.enable = mkEnableOption "the game blocker (weekday work hours), switched on/off at runtime with `steam-blocker` or system-settings";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.users.users.${cfg.user}.uid != null;
        message = "discipline: set users.users.${cfg.user}.uid explicitly so services can reach /run/user/<uid>.";
      }
      {
        assertion = lib.all (d: cfg.schedule.deadlines ? ${d}) [
          "sun"
          "mon"
          "tue"
          "wed"
          "thu"
          "fri"
          "sat"
        ];
        message = "discipline.schedule.deadlines needs an entry for every weekday.";
      }
    ];
    warnings = lib.optional (
      cfg.pauseUntil != null
    ) "discipline is paused until ${cfg.pauseUntil}; clear discipline.pauseUntil when you're back.";

    systemd.tmpfiles.rules = [ "d ${cfg.stateDir} 0755 root root -" ];

    environment.systemPackages = [
      dlib.notify
      dlib.paused # also used by hypridle to skip suspend while away
    ];

    security.polkit.extraConfig = ''
      polkit.addRule(function(action, subject) {
        if (subject.user != "${cfg.user}") return null;
        if (action.id != "org.freedesktop.systemd1.manage-units" &&
            action.id != "org.freedesktop.systemd1.manage-unit-files") return null;
        var blockedUnits = ${builtins.toJSON (lib.genAttrs protectedUnits (_: true))};
        var blockedVerbs = { "stop": true, "disable": true };
        if (blockedUnits[action.lookup("unit")] && blockedVerbs[action.lookup("verb")]) {
          return polkit.Result.NO;
        }
      })
    '';

    security.sudo.extraConfig = ''
      Cmnd_Alias BLOCKED_UNITS = \
        ${lib.concatStringsSep ", \\\n  " blockedCmds}
      # Block `sudo shutdown` with any arguments (closes `sudo shutdown -c`).
      # Plain poweroff needs no sudo, and the postpone helper runs as root.
      Cmnd_Alias BLOCKED_SHUTDOWN = /run/current-system/sw/bin/shutdown
      ${cfg.user} ALL=(ALL) !BLOCKED_UNITS, !BLOCKED_SHUTDOWN
      ${cfg.user} ALL=(root) NOPASSWD: /run/current-system/sw/bin/shutdown-postpone-helper
    '';
  };
}
