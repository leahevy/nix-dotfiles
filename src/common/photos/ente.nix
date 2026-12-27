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
  name = "ente";

  group = "photos";
  input = "common";

  requirePlatforms = [ "linux" ];

  module = {
    linux.enabled = config: {
      nx.linux.desktop.niri.autostartPrograms = lib.mkIf (self.linux.isModuleEnabled "desktop.niri") [
        "ente-desktop"
      ];
      nx.linux.desktop.niri.lateWindowRules = lib.mkIf (self.linux.isModuleEnabled "desktop.niri") [
        {
          match = {
            app-id = "ente";
            title = "Ente Photos";
          };
          apply = {
            float = true;
            workspace = "scratch";
          };
        }
      ];
    };

    home = config: {
      home.packages = with pkgs; [
        ente-desktop
        (symlinkJoin {
          name = "ente-cli-wrapped";
          paths = [ ente-cli ];
          buildInputs = [ makeWrapper ];
          postBuild = ''
            wrapProgram $out/bin/ente \
              --run 'mkdir -p "${self.user.home}/.cache/ente-cli"' \
              --set TMPDIR "${self.user.home}/.cache/ente-cli"
          '';
        })
      ];

      home.persistence."${self.persist}" = {
        directories = [
          ".config/ente"
          ".ente"
        ];
      };
    };

    ifEnabled.linux.desktop.niri.linux.enabled = config: {
      nx.linux.desktop.niri.protectedAppIds = [ "ente" ];
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri = {
        settings.binds = with config.lib.niri.actions; {
          "Mod+Ctrl+Alt+8" = {
            action = spawn-sh "niri-scratchpad --title 'Ente Photos' --all-windows --spawn ente-desktop";
            hotkey-overlay.title = "Apps:Ente";
          };
        };
      };
    };
  };
}
