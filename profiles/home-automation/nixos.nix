# Home Assistant and Frigate, joined by a local MQTT broker. A host imports
# this and sets the password files, its location and its cameras.
{ config, lib, ... }:
let
  inherit (lib.modules) mkDefault;
in
{
  dsqr.nixos = {
    mosquitto = {
      enable = mkDefault true;
      users = {
        # Home Assistant is the hub, so it sees every topic.
        home-assistant.acl = [ "readwrite #" ];
        frigate.acl = [ "readwrite frigate/#" ];
      };
    };

    home-assistant = {
      enable = mkDefault true;
      integrations = {
        mqtt = {
          settings = {
            broker = "127.0.0.1";
            port = 1883;
            protocol = "5";
            username = "home-assistant";
            other_settings = {
              set_ca_cert = "off";
              set_client_cert = false;
              transport = "tcp";
            };
          };
          passwordFile = config.age.secrets."mqtt-home-assistant".path;
        };

        # Frigate asks for no login on this port, which only this host can reach.
        frigate.settings = {
          url = "http://127.0.0.1:5000";
          validate_ssl = false;
        };
      };
    };
    frigate.enable = mkDefault true;

    # https://<host>.<tailnet> and https://<host>.<tailnet>:8971, for browsers
    # and the phone app.
    tailscale.serve = {
      home-assistant = {
        port = mkDefault 443;
        localPort = 8123;
      };
      frigate = {
        port = mkDefault 8971;
        localPort = 80;
      };
    };
  };

  # Home Assistant connects to Frigate while it is being set up.
  systemd.services.home-assistant-setup.after = [
    "frigate.service"
    "mosquitto.service"
    "nginx.service"
  ];

  services.home-assistant.config.homeassistant = {
    name = mkDefault "Home";
    country = mkDefault "US";
    currency = mkDefault "USD";
    language = mkDefault "en";
    unit_system = mkDefault "us_customary";
  };
}
