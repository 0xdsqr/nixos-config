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

  hostName = "srv-lx-gateway";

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
    sshHost = "10.10.60.100";
    system = "x86_64-linux";
  };

  flake.nixosConfigurations.${hostName} = self.lib.nixosSystem {
    inherit hostName;

    modules = singleton (
      { ... }: {
        imports = modules ++ [
          ../../profiles/observability/nixos.nix
          ./cloudflared.nix
          ./disk.nix
          ./tls.nix
        ];

        networking.hostName = hostName;
        hardware.report = ./srv-lx-gateway.report.json;

        allowedUnfreePackageNames = [ "vault-bin" ];

        dsqr.nixos = {
          fonts.enable = true;
          openssh.enable = true;
          proxmox.enable = true;
          tailscale.enable = true;
          user.enable = true;

          caddy = {
            enable = true;
            allowedSourceRanges = [
              "127.0.0.0/8"
              "::1/128"
              "10.10.10.0/24"
              "10.10.20.0/24"
              "10.10.60.100/32"
              "100.64.0.0/10"
            ];
            httpRoutes."vault.home.arpa" = {
              upstream = "https://10.10.30.110:8200";
              tlsServerName = "vault.service.home.arpa";
              pathRegexp = "^/v1/(pki_root|pki_int)/(issuer/[^/]+/(der|crl/der)|ocsp)$";
            };
            routes = {
              "argocd.indigo.home.arpa" = {
                upstream = "https://10.10.80.200";
                hostHeader = "argocd.indigo.home.arpa";
                tlsServerName = "argocd.indigo.home.arpa";
                # Retry safe reads across a MetalLB VIP handoff; never replay writes.
                retryReadRequests = true;
              };
              "exo.home.arpa" = {
                upstream = "http://10.10.30.100:52415";
                basicAuth.users.dsqr = "$argon2id$v=19$m=47104,t=1,p=1$LNbI6VnTETiB3C4XeCVUxg$PcF044tqYCRPvimP8U0uV0bBAvjPaV3gLzeQvSz6pZw";
                failover = {
                  upstreams = [ "http://10.10.30.101:52415" ];
                  healthUri = "/state";
                };
              };
              "exo.service.home.arpa" = {
                upstream = "http://10.10.30.100:52415";
                basicAuth.users.dsqr = "$argon2id$v=19$m=47104,t=1,p=1$LNbI6VnTETiB3C4XeCVUxg$PcF044tqYCRPvimP8U0uV0bBAvjPaV3gLzeQvSz6pZw";
                failover = {
                  upstreams = [ "http://10.10.30.101:52415" ];
                  healthUri = "/state";
                };
              };
              "grafana.home.arpa".upstream = "http://10.10.30.102:8000";
              "prometheus.home.arpa".upstream = "http://10.10.30.102:9090";
              "rustfs.home.arpa" = {
                upstream = "https://10.10.30.107:9001";
                tlsServerName = "rustfs.service.home.arpa";
              };
              "temporal.home.arpa".upstream = "http://10.10.30.107:8088";
              "vault.home.arpa" = {
                upstream = "https://10.10.30.110:8200";
                tlsServerName = "vault.service.home.arpa";
              };
            };
          };
        };

        # Same bare home as profiles/server: the full one (Neovim with every
        # language toolchain) is ~8.5 GiB and no longer fits next to a new
        # generation on this 32 GiB disk.
        home-manager.users.dsqr = {
          programs.pi.enable = false;

          dsqr.home = {
            aws.enable = false;
            bat.enable = false;
            btop.enable = false;
            claudeCode.enable = false;
            codex.enable = false;
            difftastic.enable = false;
            hushlogin.enable = false;
            neovim.enable = false;
            nu.enable = false;
            opencode.enable = false;
            ssh.enable = false;
            starship.enable = false;
            tailscale.enable = false;
            versionControl.enable = false;
            xdg.enable = false;

            packages = {
              containers.enable = false;
              databases.enable = false;
              debugging.enable = false;
              kubernetes.enable = false;
              media.enable = false;
              networkTools.enable = false;
              node.enable = false;
              shellUtils.enable = false;
              signing.enable = false;
            };

            desktop = {
              browsers.helium.enable = false;
              ghostty.enable = false;
            };
          };
        };

        system.stateVersion = "25.05";
      }
    );
  };

  flake.nixosConfigurations.srv-lx-gateway-installer = self.lib.nixosSystem {
    hostMeta = self.hostDefinitions.${hostName};
    hostName = "srv-lx-gateway-installer";

    modules = singleton (
      { ... }: {
        imports = installerModules;

        dsqr.nixos.installer = {
          enable = true;
          hostName = "srv-lx-gateway-installer";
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
