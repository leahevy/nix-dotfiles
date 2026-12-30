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
    enabled = config: {
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          tag = "gnome-keyring-daemon";
          string = "asked to register item /org/freedesktop/secrets/collection/.*, but it's already registered";
          user = true;
          unitless = true;
        }
      ];
    };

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
