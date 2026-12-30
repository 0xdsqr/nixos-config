{
  flake.nixosModules.tailscale =
    {
      config,
      lib,
      utils,
      ...
    }:
    let
      inherit (lib.attrsets) attrNames mapAttrs' nameValuePair;
      inherit (lib.modules) mkDefault mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.lists) filter singleton;
      inherit (lib.types)
        attrsOf
        enum
        nullOr
        path
        port
        submodule
        ;
      cfg = config.dsqr.nixos.tailscale;
      tailscale = lib.getExe config.services.tailscale.package;
      hasAuthKey = cfg.authKeyAgeFile != null && builtins.pathExists cfg.authKeyAgeFile;
    in
    {
      options.dsqr.nixos.tailscale = {
        enable = mkEnableOption "Enable the shared Tailscale baseline";

        authKeyAgeFile = mkOption {
          type = nullOr path;
          default = null;
          description = "Encrypted age file containing the Tailscale auth key.";
        };

        firewallMode = mkOption {
          type = enum [
            "auto"
            "iptables"
            "nftables"
          ];
          default = if config.networking.nftables.enable then "nftables" else "iptables";
          description = "Firewall backend used by tailscaled for its own packet-filter rules.";
        };

        serve = mkOption {
          type = attrsOf (submodule {
            options = {
              port = mkOption {
                type = port;
                description = "Tailnet port, served with this host's Tailscale certificate.";
              };

              localPort = mkOption {
                type = port;
                description = "Port on 127.0.0.1 that receives the decrypted traffic.";
              };
            };
          });
          default = { };
          description = "Local services offered over HTTPS to the tailnet with Tailscale Serve.";
        };
      };

      config = mkIf cfg.enable {
        age.secrets.tailscaleAuthKey = mkIf hasAuthKey {
          file = cfg.authKeyAgeFile;
          owner = "root";
          mode = "0400";
        };

        services.tailscale = {
          enable = true;
          interfaceName = mkDefault "ts0";
          useRoutingFeatures = mkDefault "both";
          authKeyFile = mkIf hasAuthKey config.age.secrets.tailscaleAuthKey.path;
        };

        networking.firewall.trustedInterfaces = singleton "ts0";

        systemd.services = {
          tailscaled.serviceConfig.Environment = [ "TS_DEBUG_FIREWALL_MODE=${cfg.firewallMode}" ];

          # The upstream autoconnect helper waits for the daemon's BackendState to
          # become Running. During a switch that also restarts networking, the
          # control-plane handshake can exceed systemd's 90-second default even
          # though the node is already authenticated and recovers normally.
          tailscaled-autoconnect = {
            after = [ "network-online.target" ];
            wants = [ "network-online.target" ];
            serviceConfig.TimeoutStartSec = "5min";
          };
        }
        # Each unit owns one port and leaves the others alone, Rex's included.
        # Terminating TLS without parsing HTTP keeps proxy headers out, which
        # Home Assistant rejects until a proxy is trusted in its UI.
        // mapAttrs' (
          name: serve:
          nameValuePair "tailscale-serve-${name}" {
            description = "Tailscale Serve for ${name}";
            wantedBy = [ "multi-user.target" ];
            requires = [ "tailscaled.service" ];
            # Tailscale refuses a change while another one is being made, so
            # these run one at a time, after Rex's.
            after = [
              "tailscaled.service"
              "tailscaled-autoconnect.service"
              "rex-tailscale-serve.service"
            ]
            ++ map (other: "tailscale-serve-${other}.service") (filter (other: other < name) (attrNames cfg.serve));
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStartPre = utils.escapeSystemdExecArgs [
                tailscale
                "wait"
              ];
              ExecStart = utils.escapeSystemdExecArgs [
                tailscale
                "serve"
                "--bg"
                "--yes"
                "--tls-terminated-tcp=${toString serve.port}"
                "tcp://127.0.0.1:${toString serve.localPort}"
              ];
              ExecStop = utils.escapeSystemdExecArgs [
                tailscale
                "serve"
                "--tls-terminated-tcp=${toString serve.port}"
                "off"
              ];
              Restart = "on-failure";
              RestartSec = 5;
            };
          }
        ) cfg.serve;
      };
    };
}
