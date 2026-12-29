{
  description = "my nix flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    srvctl.url = "github:santikid/srvctl";
    srvctl.inputs.nixpkgs.follows = "nixpkgs";

    llm-agents.url = "github:numtide/llm-agents.nix";

    home-manager.url = "github:nix-community/home-manager/master";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    darwin.url = "github:lnl7/nix-darwin";
    darwin.inputs.nixpkgs.follows = "nixpkgs";

    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";

    homebrew-cask.url = "github:homebrew/homebrew-cask";
    homebrew-cask.flake = false;

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    paneru.url = "github:karinushka/paneru";
    paneru.inputs.nixpkgs.follows = "nixpkgs";

    niri.url = "github:sodiboo/niri-flake";
    niri.inputs.nixpkgs.follows = "nixpkgs";

    nixos-apple-silicon.url = "github:nix-community/nixos-apple-silicon/main";
    nixos-apple-silicon.inputs.nixpkgs.follows = "nixpkgs";

    # Aurora Silicon experiment. Built against this flake's nixpkgs and
    # nixos-apple-silicon, so nothing comes from Aurora's binary cache.
    aurora.url = "github:aurora-silicon/nixos-aurora/channel-testing";
    aurora.inputs.nixpkgs.follows = "nixpkgs";
    aurora.inputs.apple-silicon.follows = "nixos-apple-silicon";

    zen-browser.url = "github:0xc000022070/zen-browser-flake";
    zen-browser.inputs.nixpkgs.follows = "nixpkgs";

    # Prebuilt release binary; the flake allows the unfree rex package itself.
    rex.url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
    rex.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs = inputs @ {
    self,
    nixpkgs,
    home-manager,
    darwin,
    nix-homebrew,
    homebrew-cask,
    sops-nix,
    nixos-apple-silicon,
    aurora,
    ...
  }: let
    lib = nixpkgs.lib;

    systems = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-linux"
    ];

    forAllSystems = lib.genAttrs systems;

    user = {
      name = "santi";
      description = "Lukas Santner";
      email = "lukas@santi.gg";
      sshKeys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAILds3nmPYniDOxaeLUY6B7Om/nQF04wXpIqWaHwrkriA santi"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIF3RkGoQaJGtdljyefEXXPOjviIJeWVc+CHU/s9RMBLG personal"
      ];
    };

    darwinHosts = {
      santibook = {
        system = "aarch64-darwin";
        extraModules = [
          ./hosts/santibook
          ./modules/darwin/desktop.nix
          ./modules/darwin/paneru.nix
          ./modules/coding-agents.nix
        ];
      };
    };

    nixosHosts = {
      opal = {
        system = "x86_64-linux";
        extraModules = [
          ./hosts/opal
          ./modules/linux/srvctl.nix
          ./modules/linux/monitored-server.nix
        ];
      };

      lime = {
        system = "x86_64-linux";
        extraModules = [
          ./hosts/lime
          ./modules/linux/monitored-server.nix
        ];
      };

      jade = {
        system = "x86_64-linux";
        extraModules = [
          ./hosts/jade
          ./modules/linux/srvctl.nix
          ./modules/linux/monitored-server.nix
        ];
      };

      ruby = {
        system = "x86_64-linux";
        extraModules = [
          ./hosts/ruby
          ./modules/linux/server.nix
          ./modules/coding-agents.nix
          ./modules/rex.nix
          ./modules/t3code.nix
        ];
      };

      santisasahi = {
        system = "aarch64-linux";
        extraModules = [
          nixos-apple-silicon.nixosModules.default
          aurora.nixosModules.default
          aurora.nixosModules.installed
          ./hosts/santisasahi
          ./modules/linux/desktop/niri
          ./modules/coding-agents.nix
        ];
      };
    };

    commonModules = hostName: [
      ./modules/common/base.nix
      ./modules/home.nix
      ./modules/packages.nix
      ./modules/dev-tools
      {
        networking.hostName = hostName;
        home-manager.useUserPackages = true;
        home-manager.useGlobalPkgs = true;
        home-manager.extraSpecialArgs = {inherit inputs user;};
      }
    ];

    makeDarwin = hostName: {
      system,
      extraModules,
    }:
      darwin.lib.darwinSystem {
        inherit system;
        specialArgs = {inherit inputs self user;};
        modules =
          [
            home-manager.darwinModules.default
            sops-nix.darwinModules.sops
            nix-homebrew.darwinModules.nix-homebrew
            ./modules/darwin
            {
              networking.computerName = hostName;
              networking.localHostName = hostName;
              nix-homebrew = {
                enable = true;
                user = user.name;
                autoMigrate = true;
                taps = {
                  "homebrew/homebrew-cask" = homebrew-cask;
                };
              };
            }
          ]
          ++ commonModules hostName
          ++ extraModules;
      };

    makeNixOS = hostName: {
      system,
      extraModules,
    }:
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {inherit inputs self user;};
        modules =
          [
            home-manager.nixosModules.default
            sops-nix.nixosModules.sops
            ./modules/linux
          ]
          ++ commonModules hostName
          ++ extraModules;
      };
  in {
    darwinConfigurations = lib.mapAttrs makeDarwin darwinHosts;
    nixosConfigurations = lib.mapAttrs makeNixOS nixosHosts;

    formatter = forAllSystems (system: let
      pkgs = import nixpkgs {inherit system;};
    in
      pkgs.treefmt.withConfig {
        runtimeInputs = [pkgs.alejandra];
        settings = {
          tree-root-file = "flake.nix";
          formatter.alejandra = {
            command = "alejandra";
            includes = ["*.nix"];
          };
        };
      });

    devShells = forAllSystems (system: let
      pkgs = import nixpkgs {inherit system;};
    in {
      default = pkgs.mkShell {
        packages = [
          pkgs.alejandra
          pkgs.deadnix
          pkgs.shellcheck
          pkgs.statix
          pkgs.stylua
        ];
      };
    });
  };
}
