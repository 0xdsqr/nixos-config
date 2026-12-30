{
  flake.nixosModules.frigate =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      inherit (builtins) hashFile;
      inherit (lib.attrsets)
        concatMapAttrs
        mapAttrs
        mapAttrs'
        mapAttrsToList
        nameValuePair
        ;
      inherit (lib.modules) mkIf;
      inherit (lib.options) mkEnableOption mkOption;
      inherit (lib.types)
        attrsOf
        path
        str
        submodule
        ;
      cfg = config.dsqr.nixos.frigate;
      mqttPasswordFile = config.age.secrets."mqtt-frigate".path;

      # go2rtc fills in ''${<name>-password} from its systemd credentials.
      streamUrl =
        name: camera: streamPath:
        "rtsp://${camera.user}:\${${name}-password}@${camera.address}${streamPath}";

      restream = stream: role: {
        path = "rtsp://127.0.0.1:8554/${stream}";
        input_args = "preset-rtsp-restream";
        roles = [ role ];
      };

      streams = concatMapAttrs (name: camera: {
        ${name} = streamUrl name camera camera.recordPath;
        "${name}-detect" = streamUrl name camera camera.detectPath;
      }) cfg.cameras;
    in
    {
      options.dsqr.nixos.frigate = {
        enable = mkEnableOption "Enable Frigate";

        user = mkOption {
          type = str;
          default = config.dsqr.nixos.user.name;
          defaultText = lib.literalExpression "config.dsqr.nixos.user.name";
          description = "Admin login.";
        };

        passwordAgeFile = mkOption {
          type = path;
          description = "Encrypted age file that stores the admin password, at least 12 characters.";
        };

        cameras = mkOption {
          type = attrsOf (submodule {
            options = {
              address = mkOption {
                type = str;
                example = "10.10.40.20:554";
                description = "Camera address and RTSP port.";
              };

              user = mkOption {
                type = str;
                default = "admin";
                description = "Camera login.";
              };

              passwordAgeFile = mkOption {
                type = path;
                description = "Encrypted age file that stores the camera password. Letters and digits only, it becomes part of a URL.";
              };

              recordPath = mkOption {
                type = str;
                example = "/h264Preview_01_main";
                description = "RTSP path of the full-quality stream, used for recording and live view.";
              };

              detectPath = mkOption {
                type = str;
                example = "/h264Preview_01_sub";
                description = "RTSP path of the small stream, used for object detection.";
              };
            };
          });
          default = { };
          description = "Cameras Frigate watches.";
        };
      };

      config = mkIf cfg.enable {
        assertions = [
          {
            assertion = config.dsqr.nixos.mosquitto.users ? frigate;
            message = "dsqr.nixos.frigate needs the MQTT user dsqr.nixos.mosquitto.users.frigate.";
          }
        ];

        age.secrets = {
          frigatePassword.file = cfg.passwordAgeFile;
        }
        // mapAttrs' (name: camera: nameValuePair "camera-${name}" { file = camera.passwordAgeFile; }) cfg.cameras;

        # Each camera is read once, by go2rtc. Everything else uses its copy.
        services.go2rtc = {
          enable = true;
          settings = {
            inherit streams;
            api.listen = "127.0.0.1:1984";
            rtsp.listen = "127.0.0.1:8554";
            srtp.listen = "";
            webrtc.listen = "";
          };
        };

        services.frigate = {
          enable = true;
          hostname = config.networking.hostName;

          # The build checks the config, where the real password is not available.
          preCheckConfig = "export FRIGATE_MQTT_PASSWORD=check";

          settings = {
            version = "0.18-0";

            auth.cookie_secure = true;

            mqtt = {
              enabled = true;
              host = "127.0.0.1";
              user = "frigate";
              password = "{FRIGATE_MQTT_PASSWORD}";
            };

            # Only footage with movement, until recordings go to the NAS.
            record = {
              enabled = true;
              motion.days = 3;
              alerts.retain.days = 7;
              detections.retain.days = 7;
            };
            snapshots.enabled = true;

            # Tells Frigate which cameras have a live stream in go2rtc.
            go2rtc = { inherit streams; };

            cameras = mapAttrs (name: _: {
              ffmpeg.inputs = [
                (restream name "record")
                (restream "${name}-detect" "detect")
              ];
              detect.enabled = true;
            }) cfg.cameras;
          };
        };

        # The secrets' paths never change, so restart when their content does.
        systemd.services = {
          frigate = {
            wants = [ "mosquitto.service" ];
            after = [ "mosquitto.service" ];
            restartTriggers = [ (hashFile "sha256" config.age.secrets."mqtt-frigate".file) ];
            serviceConfig.LoadCredential = [ "FRIGATE_MQTT_PASSWORD:${mqttPasswordFile}" ];
          };

          frigate-setup = {
            description = "Set up the Frigate login";
            wantedBy = [ "multi-user.target" ];
            requires = [ "frigate.service" ];
            after = [
              "frigate.service"
              "nginx.service"
            ];
            restartTriggers = [ (hashFile "sha256" cfg.passwordAgeFile) ];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              DynamicUser = true;
              LoadCredential = [ "password:${config.age.secrets.frigatePassword.path}" ];
              ExecStart = "${lib.getExe pkgs.python3} -I ${./frigate/setup.py} ${cfg.user}";
              TimeoutStartSec = "10min";
            };
          };

          go2rtc = {
            restartTriggers = mapAttrsToList (_: camera: hashFile "sha256" camera.passwordAgeFile) cfg.cameras;
            serviceConfig.LoadCredential = mapAttrsToList (
              name: _: "${name}-password:${config.age.secrets."camera-${name}".path}"
            ) cfg.cameras;
          };
        };
      };
    };
}
