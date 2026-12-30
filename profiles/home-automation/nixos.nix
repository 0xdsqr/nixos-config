# Home Assistant and Frigate, joined by a local MQTT broker. A host imports
# this and sets the two MQTT password files and its cameras.
{ lib, ... }:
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

    home-assistant.enable = mkDefault true;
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
}
