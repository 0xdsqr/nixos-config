_: {
  dsqr.nixos = {
    mosquitto.users = {
      home-assistant.passwordAgeFile = ./mqtt-home-assistant.password.age;
      frigate.passwordAgeFile = ./mqtt-frigate.password.age;
    };

    home-assistant = {
      passwordAgeFile = ./home-assistant.password.age;
      secretsAgeFile = ./home-assistant.secrets.age;
    };

    frigate.passwordAgeFile = ./frigate.password.age;
  };
}
