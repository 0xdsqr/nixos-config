{ self, inputs, ... }:
let
  inherit (self.lib)
    commonModules
    homeModules
    nixLib
    nixosModules
    ;
  inherit (nixLib.attrsets) attrValues;
  inherit (nixLib.lists) singleton;

  hostName = "srv-lx-beacon";

  modules =
    attrValues commonModules
    ++ attrValues nixosModules
    ++ [
      ../../profiles/dsqr/common.nix
      ../../profiles/dsqr/nixos.nix
    ]
    ++ singleton (self.lib.mkHomeManagerSharedModule homeModules);

  installerModules = modules ++ [ (inputs.nixpkgs + /nixos/modules/installer/cd-dvd/iso-image.nix) ];
in
{
  flake.hostDefinitions.${hostName} = self.lib.mkHostMeta {
    class = "nixos";
    path = ./.;
    sshHost = "10.10.30.102";
    system = "x86_64-linux";
  };

  flake.nixosConfigurations.${hostName} = self.lib.nixosSystem {
    inherit hostName;

    modules = singleton (
      { ... }: {
        imports =
          modules
          ++ [
            ../../profiles/observability/nixos.nix
            ../../profiles/server/nixos.nix
          ]
          ++ self.lib.collectNix {
            path = ./.;
            exclude = path: path == ./default.nix;
          };

        networking.hostName = hostName;
        hardware.report = ./srv-lx-beacon.report.json;

        dsqr.nixos = {
          restic = {
            enable = true;
            hosts = [ "srv-lx-backup" ];
            # This repository predates the shared password change. Keep its
            # original password isolated; other hosts still use the shared file.
            passwordAgeFile = ./restic-repository.password.age;
          };
          tailscale.enable = true;
        };

        # Grafana, Mimir, Tempo, Pyroscope, Alloy and Caddy bind 10.10.30.102
        # once, at start. If one restarts while dhcpcd is (re)acquiring the
        # lease, at boot or during a switch, its bind fails. Let them bind
        # the address before it is up (same fix as knox's Postgres).
        boot.kernel.sysctl = {
          "net.ipv4.ip_nonlocal_bind" = 1;
          "net.ipv6.ip_nonlocal_bind" = 1;
        };

        networking.firewall.extraInputRules = ''
          ip saddr { 10.10.30.0/24, 10.10.60.100/32 } tcp dport { 8000, 9090, 3100, 4040, 4317, 4318, 9009 } accept
          # OPNsense sends over its directly connected SERVERS interface,
          # not its MGMT address. Keep this plaintext syslog exception scoped.
          iifname "ens18" ip saddr 10.10.30.1/32 ip daddr 10.10.30.102 tcp dport 1514 accept
          iifname "tailscale0" ip saddr 100.125.141.48/32 tcp dport 1515 accept
        '';

        system.stateVersion = "25.05";
      }
    );
  };

  flake.nixosConfigurations.srv-lx-beacon-installer = self.lib.nixosSystem {
    hostMeta = self.hostDefinitions.${hostName};
    hostName = "srv-lx-beacon-installer";

    modules = singleton (
      { ... }: {
        imports = installerModules;

        dsqr.nixos.installer = {
          enable = true;
          hostName = "srv-lx-beacon-installer";
          targetHostName = hostName;
        };

        home-manager.users.dsqr.dsqr.home = {
          claudeCode.enable = false;
          opencode.enable = false;
        };

        system.stateVersion = "25.05";
      }
    );
  };
}
