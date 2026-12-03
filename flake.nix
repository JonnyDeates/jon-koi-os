{
  description = "JonKoiOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-25.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager/release-25.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    openclaude-flake.url = "github:JonnyDeates/openclaude-flake";
    space-wallpaper.url = "github:JonnyDeates/nix-space-wallpaper";
    space-wallpaper.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      host = "default";
      username = "jonkoi";
      hostVars = import ./hosts/${host}/variables.nix;

      unstable-overlay =
        final: prev:
        let
          unstable = import nixpkgs-unstable {
            inherit system;
            config.allowUnfree = true;
          };
        in
        {
          bambu-studio = unstable.bambu-studio;
          r2modman = unstable.r2modman;
          claude-code = unstable.claude-code;
          blender = unstable.blender;
          godot_4-mono = unstable.godot_4-mono; # 4.7.2, matches the Steam Audio fork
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
                    inherit hostVars;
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
              home-manager.users.${username} = import ./hosts/${host}/home.nix;
            }
          ];
        };
      };
    };
}
