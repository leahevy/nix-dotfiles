args@{
  lib,
  pkgs,
  funcs,
  helpers,
  defs,
  self,
  ...
}:
{
  name = "discord";

  group = "chat";
  input = "common";

  unfree = [
    "discord"
    "discord-unwrapped"
  ];

  module = {
    home = config: {
      programs.discord = {
        enable = true;
        package = pkgs.discord;
        settings = {
          SKIP_HOST_UPDATE = true;
        };
      };

      home.persistence."${self.persist}" = {
        directories = [
          ".config/discord"
        ];
      };
    };
  };
}
