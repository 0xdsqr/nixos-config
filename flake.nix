{
  description = "Dave's homelab";
  nixConfig = {
    experimental-features = [
      "flakes"
      "nix-command"
    ];

    builders-use-substitutes = true;
    flake-registry = "";
    show-trace = true;
    trusted-users = [
      "@wheel"
      "dsqr"
      "@build"
    ];
    warn-dirty = false;
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # Kubernetes is pinned apart from nixpkgs so rebuilding a node can never
    # move the cluster to a new minor version by accident. Upgrade on purpose
    # (control plane first, with `kubeadm upgrade`), then bump this revision.
    # Currently v1.36.3.
    nixpkgs-kubernetes.url = "github:NixOS/nixpkgs/e72e4f299401a3689d4b3d5fc6496b11db7064eb";

    flake-parts.url = "github:hercules-ci/flake-parts";

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-homebrew = {
      url = "github:zhaofengli/nix-homebrew";
    };

    homebrew-brew = {
      url = "github:Homebrew/brew/7.0.22";

      flake = false;
    };

    homebrew-core = {
      url = "github:homebrew/homebrew-core";

      flake = false;
    };

    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";

      flake = false;
    };

    datadog-lapdog = {
      url = "github:DataDog/homebrew-lapdog";

      flake = false;
    };

    datadog-pup = {
      url = "github:datadog-labs/homebrew-pack";

      flake = false;
    };

    darwin = {
      url = "github:LnL7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/3";

    rustfs = {
      url = "github:rustfs/rustfs-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    agenix = {
      url = "github:ryantm/agenix";

      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixos-facter = {
      url = "github:nix-community/nixos-facter-modules";
    };

    helium = {
      url = "github:amaanq/helium-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pinned to the latest stable release: Nix is a Tier 2 Hermes platform and
    # `main` may break it at any commit. update-pins bumps the tag daily.
    hermes-agent = {
      url = "github:NousResearch/hermes-agent/v1.1.2";
    };

    i-have-adhd = {
      url = "github:ayghri/i-have-adhd";
      flake = false;
    };

    effect-skills = {
      url = "github:Effect-TS/skills";
      flake = false;
    };

    opencode = {
      url = "github:anomalyco/opencode";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    charon = {
      url = "github:0xdsqr/charon";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";
      # The prebuilt binary is patched against this nixpkgs' glibc, and the
      # login server dlopens the host's PAM modules; mismatched glibc makes
      # every login fail with "Module is unknown".
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pinned to the latest release, so the Tyto in daily use only moves when one
    # is made. `nix run .#dev` in its checkout is the one to try changes with.
    # update-pins bumps the tag daily.
    tyto = {
      url = "github:0xdsqr/tyto/v0.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.treefmt-nix.follows = "treefmt-nix";
    };

    ublock = {
      url = "github:gorhill/uBlock";
      flake = false;
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      inherit (inputs.nixpkgs.lib.filesystem) listFilesRecursive;
      inherit (inputs.nixpkgs.lib.lists) sort;
      inherit (inputs.nixpkgs.lib.strings) hasInfix hasSuffix;

      # Bootstrap copy of self.lib.collectNix. The flake has to discover and import
      # modules/common/lib.nix before self.lib exists, so this stays local here.
      collectNix =
        {
          path,
          exclude ? _: false,
        }:
        sort (a: b: toString a < toString b) (
          builtins.filter (file: hasSuffix ".nix" (toString file) && !(exclude file)) (listFilesRecursive path)
        );

      moduleImports = collectNix {
        path = ./modules;
        exclude =
          path:
          let
            pathString = toString path;
          in
          hasInfix "/home/neovim/plugins/" pathString
          || hasSuffix "/home/neovim/init-lua.nix" pathString
          || hasSuffix "/home/neovim/packages.nix" pathString;
      };

      hostImports = collectNix {
        path = ./hosts;
        exclude =
          path:
          let
            pathString = toString path;
          in
          builtins.match ".*/hosts/[^/]+/default\\.nix" pathString == null;
      };

      packageImports = collectNix {
        path = ./packages;
        exclude =
          path:
          let
            pathString = toString path;
          in
          builtins.match ".*/packages/[^/]+/default\\.nix" pathString == null;
      };
    in
    flake-parts.lib.mkFlake { inherit inputs; } (
      { ... }: {
        systems = [
          "x86_64-linux"
          "aarch64-linux"
          "aarch64-darwin"
        ];

        imports = [
          inputs.home-manager.flakeModules.home-manager
          ./checks
        ]
        ++ packageImports
        ++ moduleImports
        ++ hostImports;

        perSystem =
          { pkgs, ... }:
          let
            treefmtEval = inputs.treefmt-nix.lib.evalModule pkgs {
              projectRootFile = "flake.nix";

              programs.nixfmt = {
                enable = true;
                strict = true;
                width = 120;
              };

              programs.deadnix.enable = true;
              programs.statix.enable = true;
            };
          in
          {
            formatter = treefmtEval.config.build.wrapper;
            devShells.default = pkgs.mkShellNoCC {
              packages = with pkgs; [
                deadnix
                nixd
                statix
                treefmtEval.config.build.wrapper
              ];
            };

            checks = {
              formatting = treefmtEval.config.build.check ./.;
            };
          };
      }
    );
}
