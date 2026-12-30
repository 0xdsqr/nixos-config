{
  flake.nixosModules.home-assistant =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (builtins) hashFile;
      inherit (lib.attrsets) filterAttrs mapAttrs mapAttrsToList;
      inherit (lib.lists) singleton;
      inherit (lib.modules) mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types)
        attrs
        attrsOf
        listOf
        nullOr
        path
        str
        submodule
        ;
      cfg = config.dsqr.nixos.home-assistant;
      inherit (config.services.home-assistant) configDir package;
      passwordFile = config.age.secrets.homeAssistantPassword.path;

      setupSettings = (pkgs.formats.json { }).generate "home-assistant-setup.json" {
        inherit (cfg) user;
        integrations = mapAttrs (_: integration: integration.settings) cfg.integrations;
      };
    in
    {
      options.dsqr.nixos.home-assistant = {
        enable = mkEnableOption "Enable Home Assistant";

        user = mkOption {
          type = str;
          default = config.dsqr.nixos.user.name;
          defaultText = lib.literalExpression "config.dsqr.nixos.user.name";
          description = "Login of the owner account.";
        };

        passwordAgeFile = mkOption {
          type = path;
          description = "Encrypted age file that stores the owner's password.";
        };

        secretsAgeFile = mkOption {
          type = path;
          description = "Encrypted age file in YAML with latitude, longitude, elevation and any other value used as !secret.";
        };

        integrations = mkOption {
          type = attrsOf (submodule {
            options = {
              settings = mkOption {
                type = attrs;
                default = { };
                description = "Answers to the integration's setup form.";
              };

              passwordFile = mkOption {
                type = nullOr str;
                default = null;
                description = "File with the answer to the form's password field.";
              };
            };
          });
          default = { };
          description = "Integrations that can only be added from the UI, added once through the API instead.";
        };

        extraComponents = mkOption {
          type = listOf str;
          default = [ ];
          example = [ "hue" ];
          description = "Integrations to install without setting them up.";
        };
      };

      config = mkIf cfg.enable {
        services.home-assistant = {
          enable = true;

          extraComponents = [
            # Added by the first-run setup.
            "google_translate"
            "met"
            "radio_browser"
            "shopping_list"

            "isal"
            "mqtt"
          ]
          ++ cfg.extraComponents;

          customComponents = singleton pkgs.home-assistant-custom-components.frigate;
          customLovelaceModules = singleton pkgs.home-assistant-custom-lovelace-modules.advanced-camera-card;

          config = {
            default_config = { };

            homeassistant = {
              latitude = "!secret latitude";
              longitude = "!secret longitude";
              elevation = "!secret elevation";
            };
          };
        };

        age.secrets = {
          homeAssistantPassword.file = cfg.passwordAgeFile;
          homeAssistantSecrets = {
            file = cfg.secretsAgeFile;
            owner = "hass";
            group = "hass";
          };
        };

        systemd.tmpfiles.rules = singleton "L+ ${configDir}/secrets.yaml - - - - ${config.age.secrets.homeAssistantSecrets.path}";

        systemd.services = {
          home-assistant = {
            restartTriggers = map (hashFile "sha256") [
              cfg.passwordAgeFile
              cfg.secretsAgeFile
            ];
            preStart = lib.modules.mkAfter ''
              ${package.python3Packages.python.interpreter} ${./home-assistant/password.py} ${configDir} ${cfg.user}
            '';
            serviceConfig.LoadCredential = [ "password:${passwordFile}" ];
          };

          home-assistant-setup = {
            description = "Set up the Home Assistant account and integrations";
            wantedBy = [ "multi-user.target" ];
            requires = [ "home-assistant.service" ];
            after = [ "home-assistant.service" ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              DynamicUser = true;
              LoadCredential = [
                "password:${passwordFile}"
              ]
              ++ mapAttrsToList (name: integration: "${name}-password:${integration.passwordFile}") (
                filterAttrs (_: integration: integration.passwordFile != null) cfg.integrations
              );
              ExecStart = "${lib.getExe pkgs.python3} -I ${./home-assistant/setup.py} ${setupSettings}";
              TimeoutStartSec = "15min";
            };
          };
        };
      };
    };
}
