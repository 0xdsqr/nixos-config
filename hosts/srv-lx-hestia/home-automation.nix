_: {
  dsqr.nixos.mosquitto.users = {
    home-assistant.passwordAgeFile = ./mqtt-home-assistant.password.age;
    frigate.passwordAgeFile = ./mqtt-frigate.password.age;
  };
}
