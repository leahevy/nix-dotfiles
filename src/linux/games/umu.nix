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
  name = "umu";
  description = "umu-launcher Steam-independent Proton runtime";

  group = "games";
  input = "linux";

  module = {
    enabled = config: {
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          tag = "pressure-vessel-wrap";
          string = ''W: "/run/current-system/sw/bin/getent" is unlikely to appear in "/run/host"'';
          user = true;
          unitless = true;
        }
        {
          tag = "pressure-vessel-wrap";
          string = ''W: Unable to determine architecture of provider / ldconfig: Error reading "\(null\)" ELF header: invalid `Elf' handle'';
          user = true;
          unitless = true;
        }
        {
          tag = "pressure-vessel-wrap";
          string = ''W: "run/opengl-driver/share/drirc\.d" is unlikely to appear in "/run/host"'';
          user = true;
          unitless = true;
        }
        {
          tag = "pressure-vessel-wrap";
          string = ''W: "run/opengl-driver-32/share/drirc\.d" is unlikely to appear in "/run/host"'';
          user = true;
          unitless = true;
        }
      ];
    };

    home = config: {
      home.packages = [ pkgs.umu-launcher ];

      home.persistence."${self.persist}" = {
        directories = [
          ".local/share/umu"
          ".cache/umu"
          ".cache/umu-protonfixes"
        ];
      };
    };
  };
}
