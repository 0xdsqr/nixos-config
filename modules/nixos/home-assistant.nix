{
  flake.nixosModules.home-assistant =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (lib.lists) singleton;
      inherit (lib.modules) mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types) listOf str;
      cfg = config.dsqr.nixos.home-assistant;
      inherit (config.services.home-assistant) configDir;
    in
    {
      options.dsqr.nixos.home-assistant = {
        enable = mkEnableOption "Enable Home Assistant";

        extraComponents = mkOption {
          type = listOf str;
          default = [ ];
          example = [ "hue" ];
          description = "Integrations to install so they can be added from the UI.";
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

            # Name, location and time zone are set in the UI. Setting any of
            # them here would lock all of them there.
            homeassistant.time_zone = null;

            # Automations, scenes and scripts made in the UI live in these files.
            "automation ui" = "!include automations.yaml";
            "scene ui" = "!include scenes.yaml";
            "script ui" = "!include scripts.yaml";
          };
        };

        # Home Assistant does not start when an included file is missing.
        systemd.tmpfiles.rules = map (file: "f ${configDir}/${file}.yaml 0600 hass hass - -") [
          "automations"
          "scenes"
          "scripts"
        ];
      };
    };
}
