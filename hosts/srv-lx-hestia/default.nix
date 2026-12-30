{ self, ... }:
let
  inherit (self.lib)
    commonModules
    homeModules
    nixLib
    nixosModules
    ;
  inherit (nixLib.attrsets) attrValues;
  inherit (nixLib.lists) singleton;

  hostName = "srv-lx-hestia";
in
{
  flake.hostDefinitions.${hostName} = self.lib.mkHostMeta {
    class = "nixos";
    path = ./.;
    sshHost = "10.10.30.113";
    system = "x86_64-linux";
  };

  flake.nixosConfigurations.${hostName} = self.lib.nixosSystem {
    inherit hostName;

    modules = singleton (
      { ... }: {
        imports =
          attrValues commonModules
          ++ attrValues nixosModules
          ++ singleton (self.lib.mkHomeManagerSharedModule homeModules)
          ++ [
            ../../profiles/dsqr/common.nix
            ../../profiles/dsqr/nixos.nix
            ../../profiles/home-automation/nixos.nix
            ../../profiles/observability/nixos.nix
            ../../profiles/server/nixos.nix
          ]
          ++ self.lib.collectNix {
            path = ./.;
            recursive = true;
            exclude = path: path == ./default.nix;
          };

        networking.hostName = hostName;

        # Written by nixos-anywhere from the VM itself, before the first build.
        hardware.report = ./srv-lx-hestia.report.json;

        dsqr.nixos.tailscale.enable = true;

        system.stateVersion = "27.05";
      }
    );
  };
}
