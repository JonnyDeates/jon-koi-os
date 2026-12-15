{
  description = "JonKoiOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    # NUR: the space wallpaper comes from it (nur.repos.jonnydeates), so this
    # config runs exactly what NUR users get.
    nur.url = "github:nix-community/NUR";
    nur.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      ...
    }@inputs:
    let
      host = "default";
      username = "jonkoi";
      hostVars = import ./hosts/${host}/variables.nix;

      # pkgs.unstable is the whole nixos-unstable set (same config as the main
      # pkgs, so allowUnfree carries over); a few packages are taken from it.
      unstable-overlay = final: prev: {
        unstable = import nixpkgs-unstable {
          inherit (prev) config;
          system = prev.stdenv.hostPlatform.system;
        };
        # 26.11 stable matches unstable for everything else (checked
        # 2026-12-14); claude-code ships near-daily, so it tracks unstable.
        inherit (final.unstable) claude-code;
      };
    in
    {
      nixosConfigurations = {
        "${host}" = nixpkgs.lib.nixosSystem {
          specialArgs = {
            inherit
              inputs
              username
              host
              hostVars
              ;
          };
          modules = [
            {
              nixpkgs.overlays = [
                (import ./overlays/bettercrewlink.nix)
                unstable-overlay
                # The repo's own scripts as pkgs.jonkoi.* (pkgs/default.nix)
                (final: _prev: {
                  jonkoi = import ./pkgs {
                    pkgs = final;
                    inherit hostVars username;
                  };
                })
              ];
            }
            ./hosts/${host}/config.nix
            home-manager.nixosModules.home-manager
            {
              home-manager.extraSpecialArgs = {
                inherit
                  inputs
                  username
                  host
                  hostVars
                  ;
              };
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              # A stale *.backup would otherwise make the next collision fail activation.
              home-manager.overwriteBackup = true;
              home-manager.users.${username} = import ./hosts/${host}/home.nix;
            }
          ];
        };
      };
    };
}
