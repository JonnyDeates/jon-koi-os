{ username, ... }:

# Home Manager entry point for this host. Shared configuration lives in modules/home.
{
  imports = [ ../../modules/home ];

  home.username = "${username}";
  home.homeDirectory = "/home/${username}";
  # Bumped from 23.11 on 2026-12-14: the only changed default was
  # programs.git.signing.format (unused; no commit signing).
  home.stateVersion = "26.11";
  home.sessionPath = [ "$HOME/.local/bin" ];

  programs.home-manager.enable = true;
}
