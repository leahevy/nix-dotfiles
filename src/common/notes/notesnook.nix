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
  name = "notesnook";

  group = "notes";
  input = "common";

  module = {
    ifEnabled.linux.desktop.niri.linux.enabled = config: {
      nx.linux.desktop.niri.protectedAppIds = [ "Notesnook" ];
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri = lib.mkIf (!(self.linux.isModuleEnabled "organising.logseq")) {
        settings = {
          binds = with config.lib.niri.actions; {
            "Mod+Ctrl+Alt+J" = {
              action = spawn-sh "niri-scratchpad --app-id Notesnook --all-windows --spawn notesnook";
              hotkey-overlay.title = "Apps:Notes app";
            };
          };

          window-rules = [
            {
              matches = [
                {
                  app-id = "Notesnook";
                }
              ];
              open-on-workspace = "scratch";
              open-floating = true;
              open-focused = false;
              block-out-from = "screencast";
            }
          ];
        };
      };

    };

    home = config: {
      home.packages = with pkgs; [
        notesnook
      ];

      home.persistence."${self.persist}" = {
        directories = [
          ".config/Notesnook"
        ];
      };
    };
  };
}
