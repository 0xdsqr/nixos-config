{
  flake.nixosModules.mosquitto =
    { config, lib, ... }:
    let
      inherit (builtins) hashFile;
      inherit (lib.attrsets)
        mapAttrs
        mapAttrs'
        mapAttrsToList
        nameValuePair
        ;
      inherit (lib.lists) singleton;
      inherit (lib.modules) mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types)
        attrsOf
        listOf
        path
        str
        submodule
        ;
      cfg = config.dsqr.nixos.mosquitto;
    in
    {
      options.dsqr.nixos.mosquitto = {
        enable = mkEnableOption "Enable the Mosquitto MQTT broker";

        users = mkOption {
          type = attrsOf (submodule {
            options = {
              passwordAgeFile = mkOption {
                type = path;
                description = "Encrypted age file that stores this user's password.";
              };

              acl = mkOption {
                type = listOf str;
                default = [ ];
                example = [ "readwrite frigate/#" ];
                description = "Topics this user may read or write.";
              };
            };
          });
          default = { };
          description = "MQTT users. Each password is readable by services as age secret mqtt-<name>.";
        };
      };

      config = mkIf cfg.enable {
        age.secrets = mapAttrs' (name: user: nameValuePair "mqtt-${name}" { file = user.passwordAgeFile; }) cfg.users;

        # Every client runs on this host, so the broker stays off the network.
        services.mosquitto = {
          enable = true;
          listeners = singleton {
            address = "127.0.0.1";
            port = 1883;
            users = mapAttrs (name: user: {
              inherit (user) acl;
              passwordFile = config.age.secrets."mqtt-${name}".path;
            }) cfg.users;
          };
        };

        # The secret's path never changes, so restart when its content does.
        systemd.services.mosquitto.restartTriggers = mapAttrsToList (_: user: hashFile "sha256" user.passwordAgeFile) cfg.users;
      };
    };
}
