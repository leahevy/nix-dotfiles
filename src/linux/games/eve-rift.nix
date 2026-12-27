args@{
  lib,
  pkgs,
  funcs,
  helpers,
  defs,
  self,
  ...
}:
let
  version = "5.33.0";
  rev = "daf5170c9f1cc450a57d6296fec659e1de173904";
  icon = pkgs.fetchurl {
    url = "https://gitlab.com/rift-intel-fusion-tool/rift-intel-fusion-tool/-/raw/${rev}/icon/Icon-256.png";
    hash = "sha256-/AWm9ATiWG3tTFaj0ceOuWu85sf2yHYX541qBH5r+m0=";
  };
  src = pkgs.fetchurl {
    url = "https://riftforeve.online/download/appimage/RIFT_Intel_Fusion_Tool-${version}.AppImage";
    hash = "sha256-1PpUCWSoNBaC9U0V8M0FK1HLrgpH9PWeqbZ0cbuPGDc=";
  };
  appimage = pkgs.appimageTools.wrapType2 {
    pname = "eve-rift";
    inherit version src;
    extraBwrapArgs = [
      "--bind"
      "${self.user.home}/.cache/RIFT-tmp"
      "/tmp"
    ];
  };
  eveRift = pkgs.writeShellScriptBin "eve-rift" ''
    mkdir -p "${self.user.home}/.cache/RIFT-tmp"
    exec ${appimage}/bin/eve-rift "$@"
  '';
in
{
  name = "eve-rift";
  description = "EVE Online intel tool";

  group = "games";
  input = "linux";

  options = {
    autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Start RIFT automatically with the desktop.";
    };
  };

  module = {
    enabled = config: {
      nx.linux.sound.pipewire.rules.speaker.nodeNames = [ "alsa_playback.rift" ];

      nx.common.browser.browser.bookmarks = {
        "Games" = {
          "EVE Online" = {
            "Community" = {
              "Rift" = "https://riftforeve.online/";
            };
          };
        };
      };
    };

    ifEnabled.linux.desktop.niri.linux.enabled = config: {
      nx.linux.desktop.niri.autostartPrograms = lib.mkIf config.nx.linux.games.eve-rift.autostart [
        "eve-rift"
      ];
      nx.linux.desktop.niri.protectedAppIds = [ "dev-nohus-rift-MainKt" ];
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri.settings = {
        binds = with config.lib.niri.actions; {
          "Mod+Ctrl+Alt+E" = {
            action = spawn-sh "niri-scratchpad --title RIFT --spawn eve-rift";
            hotkey-overlay.title = "Apps:RIFT Intel Fusion Tool";
          };
        };

        window-rules = [
          {
            matches = [
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^RIFT Intel Fusion Tool$";
              }
            ];
            open-on-workspace = "scratch";
            open-focused = false;
          }
          {
            matches = [
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^RIFT$";
              }
            ];
            open-on-workspace = "scratch";
            open-floating = true;
            open-focused = false;
            min-width = 200;
            max-width = 200;
            min-height = 800;
            max-height = 800;
          }
          {
            matches = [
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^About RIFT$";
              }
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^RIFT Settings$";
              }
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^Jukebox$";
              }
            ];
            open-floating = false;
          }
          {
            matches = [
              {
                app-id = "^dev-nohus-rift-MainKt$";
                title = "^Notification$";
              }
            ];
            open-floating = true;
            open-focused = false;
            default-floating-position = {
              x = 10;
              y = 10;
              relative-to = "bottom-left";
            };
          }
        ];
      };
    };

    home =
      config:
      let
        prefixPath = config.nx.linux.games.eve-online.prefixPath;
        resolvedPrefix =
          if lib.hasPrefix "~/" prefixPath then
            "${self.user.home}${lib.removePrefix "~" prefixPath}"
          else
            prefixPath;
        eveLogsDir = "${resolvedPrefix}/drive_c/${config.nx.linux.games.eve-online.eveLogsPath}";
        eveLauncherLogsDir = "${resolvedPrefix}/drive_c/${config.nx.linux.games.eve-online.eveLauncherLogsPath}";
        eveSettingsDir = "${resolvedPrefix}/drive_c/${config.nx.linux.games.eve-online.eveSettingsPath}/${config.nx.linux.games.eve-online.eveSettingsDirName}";
        eveSharedCacheDir = "${resolvedPrefix}/drive_c/${config.nx.linux.games.eve-online.eveDataPath}";
        configuredEveRift = pkgs.writeShellScriptBin "eve-rift" ''
          set -euo pipefail
          settingsFile="${self.user.home}/.config/RIFT/settings.json"
          mkdir -p "${self.user.home}/.config/RIFT"
          if [ ! -f "$settingsFile" ]; then
            ${pkgs.jq}/bin/jq -n \
              --arg a "${eveLogsDir}" \
              --arg b "${eveLauncherLogsDir}" \
              --arg c "${eveSettingsDir}" \
              --arg d "${eveSharedCacheDir}" \
              '{eveLogsDirectory: $a, launcherLogsDirectory: $b, eveSettingsDirectory: $c, eveSharedCacheDirectory: $d}' > "$settingsFile"
          else
            if tmp=$(${pkgs.jq}/bin/jq \
              --arg a "${eveLogsDir}" \
              --arg b "${eveLauncherLogsDir}" \
              --arg c "${eveSettingsDir}" \
              --arg d "${eveSharedCacheDir}" \
              '.eveLogsDirectory = $a | .launcherLogsDirectory = $b | .eveSettingsDirectory = $c | .eveSharedCacheDirectory = $d' \
              "$settingsFile"); then
              printf '%s\n' "$tmp" > "$settingsFile"
            fi
          fi
          exec ${eveRift}/bin/eve-rift "$@"
        '';
      in
      {
        home.packages = [
          configuredEveRift
          pkgs.xwininfo
          pkgs.xprop
        ];

        xdg.dataFile."icons/hicolor/256x256/apps/eve-rift.png".source = icon;

        xdg.dataFile."applications/dev.nohus.rift.window.desktop".text = ''
          [Desktop Entry]
          Hidden=true
        '';

        xdg.desktopEntries.eve-rift = {
          name = "RIFT Intel Fusion Tool";
          exec = "${configuredEveRift}/bin/eve-rift %U";
          icon = "eve-rift";
          terminal = false;
          categories = [ "Game" ];
          settings.StartupWMClass = "dev-nohus-rift-MainKt";
        };

        home.persistence."${self.persist}" = {
          directories = [
            ".config/RIFT"
            ".cache/RIFT"
          ];
        };
      };
  };
}
