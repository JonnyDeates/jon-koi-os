# Refuses `nixos-rebuild` inside the shutdown window, so the units can't be
# rebuilt away at the last minute. Not a security boundary: the store-path
# binary is still reachable on purpose ("if you really mean it"). Every attempt
# is logged with `logger -t discipline-rebuild`.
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
  guard = pkgs.writeShellApplication {
    name = "nixos-rebuild-guard";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.util-linux
      dlib.notify
    ];
    text = ''
      CHECK=/run/current-system/sw/bin/discipline-window-check
      if ! "$CHECK" >/dev/null 2>&1; then
        STATUS=$("$CHECK" --status 2>/dev/null || echo "BLOCKED")
        UNLOCK=$("$CHECK" --next-unlock 2>/dev/null || echo "later")
        discipline-notify critical "Rebuild Guard" "Rebuild blocked. $STATUS" || true
        echo "nixos-rebuild blocked: $STATUS" >&2
        echo "Try again at: $UNLOCK" >&2
        logger -t discipline-rebuild "BLOCKED $(date -Is) args=$*"
        exit 1
      fi
      logger -t discipline-rebuild "ALLOWED $(date -Is) args=$*"
      exec /run/wrappers/bin/sudo ${pkgs.nixos-rebuild}/bin/nixos-rebuild "$@"
    '';
  };
in
{
  config = lib.mkIf (cfg.enable && cfg.rebuildGuard.enable) {
    environment.systemPackages = [
      guard
      # Shadow nixos-rebuild on PATH with a shim that goes through the guard;
      # hiPrio wins the buildEnv collision with the real package.
      (lib.hiPrio (
        pkgs.writeShellScriptBin "nixos-rebuild" ''
          exec /run/current-system/sw/bin/nixos-rebuild-guard "$@"
        ''
      ))
    ];
  };
}
