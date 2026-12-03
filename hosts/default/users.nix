{
  pkgs,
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
        "gamemode"
        "lp"
        "adbusers"
        "video"
        "plugdev"
        "dialout"
      ];
      shell = pkgs.bash;
      ignoreShellProgramCheck = true;
    };
  };
}
