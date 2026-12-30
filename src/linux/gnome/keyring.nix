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
  name = "keyring";

  group = "gnome";
  input = "linux";

  module = {
    linux.home = config: {
      home.persistence."${self.persist}" = {
        directories = [
          ".local/share/keyrings"
        ];
      };
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri.settings.window-rules = [
        {
          matches = [ { app-id = "org.gnome.seahorse.Application"; } ];
          open-floating = true;
        }
      ];
    };
  };
}
