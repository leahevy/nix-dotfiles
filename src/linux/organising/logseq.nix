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
  name = "logseq";

  group = "organising";
  input = "linux";

  module = {
    linux.overlays = [
      (final: prev: {
        "logseq-og" =
          let
            base = prev."logseq-og";
          in
          final.symlinkJoin {
            name = base.name;
            paths = [ base ];
            nativeBuildInputs = [ final.jq ];
            postBuild = ''
              rm $out/share/logseq-og/resources/app/package.json
              jq '. + {"desktopName": "Logseq"}' \
                ${base}/share/logseq-og/resources/app/package.json \
                > $out/share/logseq-og/resources/app/package.json

              rm $out/bin/logseq-og
              sed "s|${base}/share/logseq-og/resources/app|$out/share/logseq-og/resources/app|" \
                ${base}/bin/logseq-og > $out/bin/logseq-og
              chmod +x $out/bin/logseq-og
            '';
          };
      })
    ];

    ifEnabled.linux.desktop.niri.linux.enabled = config: {
      nx.linux.desktop.niri.autostartPrograms = [
        "logseq-og"
      ];

      nx.linux.desktop.niri.lateWindowRules = [
        {
          match = {
            app-id = "Logseq";
          };
          apply = {
            float = true;
            workspace = "scratch";
            width = "1750";
            height = "1000";
          };
        }
      ];
      nx.linux.desktop.niri.protectedAppIds = [ "Logseq" ];
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri = {
        settings = {
          binds = with config.lib.niri.actions; {
            "Mod+Ctrl+Alt+J" = {
              action = spawn-sh "niri-scratchpad --app-id Logseq --all-windows --spawn logseq-og";
              hotkey-overlay.title = "Apps:Logseq";
            };
          };

          window-rules = [
            {
              matches = [
                {
                  app-id = "Logseq";
                }
              ];
              open-floating = true;
              open-focused = false;
              block-out-from = "screencast";
            }
          ];
        };
      };
    };

    linux.home = config: {
      home.packages = [
        pkgs."logseq-og"
      ];

      home.persistence."${self.persist}" = {
        directories = [
          ".config/Logseq"
          ".config/Logseq OG"
          ".logseq"
          ".logseq-og"
        ];
      };
    };
  };
}
