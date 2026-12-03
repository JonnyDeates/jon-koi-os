{
  pkgs,
  lib,
  config,
  username,
  hostVars,
  ...
}:

let
  inherit (hostVars) gitUsername;
in
{
  users.groups.adbusers = { };
  users.users = {
    "${username}" = {
      homeMode = "755";
      isNormalUser = true;
      # Fixed so system services can address /run/user/<uid> without guessing.
      uid = 1000;
      description = "${gitUsername}";
      extraGroups = [
        "networkmanager"
        "wheel"
        "docker"
        "libvirtd"
        "scanner"
        "lp"
        "adbusers"
        "video"
        "plugdev"
        "dialout"
      ]
      ++ lib.optional config.jonkoi.gaming.enable "gamemode";
      shell = pkgs.bash;
      ignoreShellProgramCheck = true;
    };
  };
}
