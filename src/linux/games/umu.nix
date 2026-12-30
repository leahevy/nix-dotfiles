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
        {
          tag = "pressure-vessel-wrap";
          string = "Internal error: _srt_architecture_read_elf: assertion.*failed";
          user = true;
          unitless = true;
        }
        {
          tag = "systemd-coredump";
          string = "Process [0-9]+ \\(wine\\) of user [0-9]+ dumped core\\.";
        }
        {
          tag = "systemd-coredump";
          string = "Process [0-9]+ \\(wine64-preloade\\) of user [0-9]+ dumped core\\.";
        }
        {
          string = "symbol lookup error: /usr/lib/pressure-vessel/overrides.*undefined symbol:";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Item 'wine-[0-9a-fx]+-[0-9]+': No icon name or pixmap given\\.";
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
