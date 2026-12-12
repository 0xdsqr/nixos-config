{
  flake.darwinModules.tailscale =
    {
      config,
      hostName,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (lib.meta) getExe;
      inherit (lib.lists) singleton;
      inherit (lib.modules) mkIf mkMerge;
      inherit (lib.options) mkEnableOption mkOption mkPackageOption;
      inherit (lib.types)
        enum
        nullOr
        path
        str
        ;

      cfg = config.dsqr.darwin.desktop.tailscale;
      hasAuthKey = cfg.authKeyAgeFile != null && builtins.pathExists cfg.authKeyAgeFile;
      authKeyPath = if hasAuthKey then config.age.secrets.tailscaleAuthKey.path else "/dev/null";
      authKeyGeneration = if hasAuthKey then builtins.hashFile "sha256" cfg.authKeyAgeFile else "";

      autoconnect = pkgs.writeShellApplication {
        name = "tailscaled-autoconnect";
        runtimeInputs = [
          cfg.daemon.package
          pkgs.jq
        ];
        text = ''
          for _ in {1..60}; do
            backend_state="$(
              tailscale status --json 2>/dev/null \
                | jq --raw-output '.BackendState // empty' 2>/dev/null \
                || true
            )"

            case "$backend_state" in
              Running)
                exit 0
                ;;
              NeedsLogin|NoState)
                if tailscale up \
                  --auth-key=${lib.escapeShellArg "file:${authKeyPath}"} \
                  --hostname=${lib.escapeShellArg hostName} \
                  --timeout=30s; then
                  exit 0
                fi
                ;;
              Stopped)
                if tailscale up; then
                  exit 0
                fi
                ;;
            esac

            sleep 2
          done

          echo "tailscaled-autoconnect: timed out waiting for tailscaled" >&2
          exit 1
        '';
      };
    in
    {
      options.dsqr.darwin.desktop.tailscale = {
        enable = mkEnableOption "Tailscale client" // {
          default = true;
        };

        mode = mkOption {
          type = enum [
            "app"
            "daemon"
          ];
          default = "app";
          description = "Whether to run the Tailscale GUI app or the headless launchd daemon.";
        };

        package = mkOption {
          type = str;
          default = "tailscale-app";
          description = "Homebrew cask to install when using app mode.";
        };

        daemon.package = mkPackageOption pkgs "tailscale" { };

        authKeyAgeFile = mkOption {
          type = nullOr path;
          default = null;
          description = "Encrypted age file containing the Tailscale auth key for daemon mode.";
        };
      };

      config = mkIf cfg.enable (mkMerge [
        (mkIf (cfg.mode == "app") { homebrew.casks = singleton cfg.package; })

        (mkIf (cfg.mode == "daemon") {
          age.secrets.tailscaleAuthKey = mkIf hasAuthKey {
            file = cfg.authKeyAgeFile;
            owner = "root";
            mode = "0400";
          };

          services.tailscale = {
            enable = true;
            package = cfg.daemon.package;
          };

          launchd.daemons.tailscaled-autoconnect = mkIf hasAuthKey {
            command = getExe autoconnect;
            serviceConfig = {
              Label = "com.tailscale.tailscaled-autoconnect";
              RunAtLoad = true;
              KeepAlive.SuccessfulExit = false;
              EnvironmentVariables.TAILSCALE_AUTH_KEY_GENERATION = authKeyGeneration;
              ProcessType = "Background";
              StandardErrorPath = "/var/log/tailscaled-autoconnect.log";
              StandardOutPath = "/var/log/tailscaled-autoconnect.log";
            };
          };

          # tailscaled writes /etc/resolver/<tailnet> files itself, ts.net
          # included. nix-darwin also links /etc/resolver/ts.net, and
          # tailscaled refuses to write through that link, which leaves a
          # DNS health warning. Let tailscaled own it.
          environment.etc."resolver/ts.net".enable = false;

          # tailscaled only reads the OS host name at startup, so a renamed
          # Mac keeps its old tailnet name. Set it explicitly once
          # tailscaled is connected; launchd retries until that works.
          launchd.daemons.tailscaled-hostname = {
            script = ''
              ${getExe cfg.daemon.package} wait
              exec ${getExe cfg.daemon.package} set --hostname=${lib.escapeShellArg hostName}
            '';
            serviceConfig = {
              Label = "com.tailscale.tailscaled-hostname";
              RunAtLoad = true;
              KeepAlive.SuccessfulExit = false;
              ThrottleInterval = 10;
              StandardErrorPath = "/var/log/tailscaled-hostname.log";
              StandardOutPath = "/var/log/tailscaled-hostname.log";
            };
          };
        })
      ]);
    };
}
