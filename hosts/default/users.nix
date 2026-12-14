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
      homeMode = "700"; # service accounts (transmission, caddy, ...) stay out
      isNormalUser = true;
      # Fixed so system services can address /run/user/<uid> without guessing.
      uid = 1000;
      description = "${gitUsername}";
      extraGroups = [
        "networkmanager"
        "wheel"
        # Not "docker" or "libvirtd": both are root without a password. Use
        # `sudo docker`; virt-manager asks for the password through polkit.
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
