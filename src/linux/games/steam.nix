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
  name = "steam";

  group = "games";
  input = "linux";

  unfree = [
    "steam"
    "steam-unwrapped"
  ];

  submodules = {
    linux = {
      games = {
        common = true;
        game-quirks = true;
        mangohud = true;
      };
    };
  };

  settings = {
    withWayland = false;
    dataSubPath = "steam-data";
    usePinnedProtonGE = true;
    pinnedNixpkgsProtonGERev = "9aa1957a97793db1ac0df0b9f6a9d1da286a24f9";
    pinnedNixpkgsProtonGEHash = "sha256-IZIoFLlkJAW0aMWocIJ99SocfGk1WFrUiDZCH1UdUe0=";
  };

  module = {

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri = {
        settings = {
          window-rules = [
            {
              matches = [
                {
                  app-id = "steam";
                  title = "^notificationtoasts_\\d+_desktop$";
                }
              ];
              open-focused = false;
              default-floating-position = {
                x = 10;
                y = 10;
                relative-to = "bottom-right";
              };
            }
            {
              matches = [ { app-id = "steam"; } ];
              excludes = [ { title = "^notificationtoasts_\\d+_desktop$"; } ];
              open-on-workspace = "3";
            }
          ];
        };
      };
    };

    enabled = config: {
      nx.flakeInputs.extra = lib.mkIf self.settings.usePinnedProtonGE [
        {
          name = "nixpkgs-proton-ge-pin";
          source = builtins.fetchTarball {
            url = "https://github.com/NixOS/nixpkgs/archive/${self.settings.pinnedNixpkgsProtonGERev}.tar.gz";
            sha256 = self.settings.pinnedNixpkgsProtonGEHash;
          };
        }
      ];

      nx.linux.desktop.niri.autoTiler.ignoredAppIds = [ "steam" ];

      nx.linux.desktop.niri.lateWindowRules = [
        {
          match = {
            regex = "^steam_app_\\d+$";
            is-floating = true;
          };
          apply = {
            workspace = "scratch";
            float = false;
          };
        }
      ];

      nx.common.browser.firefox.extensions.steam-database = {
        addonId = "firefox-extension@steamdb.info";
        slug = "steam-database";
        allowedInPrivateWindows = false;
      };

      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          tag = "steam";
          string = "pressure-vessel-wrap\\[[0-9]+\\]: Internal error: _srt_architecture_read_elf: assertion.*failed";
          user = true;
          unitless = true;
        }
        {
          tag = "systemd-coredump";
          string = "Process [0-9]+ \\(wine\\) of user [0-9]+ dumped core\\.";
        }
        {
          tag = "systemd-coredump";
          string = "Process [0-9]+ \\(steam\\) of user [0-9]+ dumped core\\.";
        }
        {
          tag = "systemd-coredump";
          string = "Process [0-9]+ \\(wine64-preloade\\) of user [0-9]+ dumped core\\.";
        }
        {
          string = "hid-steam [0-9a-fA-F:.]+: steam_send_report: error -[0-9]+ \\([0-9a-fA-F ]+\\)";
          kernel = true;
        }
        {
          tag = "steam-runtime-steam-remote";
          string = "E: Steam is not running: No such device or address";
          user = true;
          unitless = true;
        }
        {
          tag = "steam-runtime-steam-remote";
          string = "E: Steam is not running: No such device or address";
          unitless = true;
        }
      ];
    };

    standalone =
      config:
      let
        withWayland = self.settings.withWayland;
      in
      {
        home.packages = with pkgs; [
          steam
          mangohud
          protonup-ng
          protontricks
          winetricks
          (if withWayland then wineWow64Packages.waylandFull else wineWow64Packages.stable)
        ];

        home.sessionVariables = {
          STEAM_EXTRA_COMPAT_TOOLS_PATHS = "$HOME/.steam/root/compatibilitytools.d";
        }
        // lib.optionalAttrs withWayland {
          STEAM_USE_WAYLAND = "1";
        };
      };

    integrated =
      config:
      let
        usesDataPath = config.nx.linux.storage."luks-data-drive".enable;
      in
      {
        home.persistence."${self.persist}".directories = [
          ".local/share/steam-data"
        ]
        ++ lib.optionals (!usesDataPath) [
          ".local/share/Steam"
          ".steam"
        ];
      };

    system =
      config:
      let
        withWayland = self.settings.withWayland;
        dataPath =
          if config.nx.linux.storage."luks-data-drive".enable then
            "${
              config.nx.linux.storage."luks-data-drive".mountpoint
            }/${self.host.hostname}${self.host.mainUser.home}/${self.settings.dataSubPath}"
          else
            null;
        pinnedProtonGEPkg =
          (import (builtins.fetchTarball {
            url = "https://github.com/NixOS/nixpkgs/archive/${self.settings.pinnedNixpkgsProtonGERev}.tar.gz";
            sha256 = self.settings.pinnedNixpkgsProtonGEHash;
          }) { system = pkgs.stdenv.hostPlatform.system; }).proton-ge-bin;

        wrapSteamBinary =
          pkg: binaryName:
          if (dataPath != null) then
            pkg.overrideAttrs (oldAttrs: {
              nativeBuildInputs = (oldAttrs.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
              postInstall = (oldAttrs.postInstall or "") + ''
                wrapProgram $out/bin/${binaryName} \
                  --set HOME "${dataPath}" \
                  --set XDG_DATA_HOME "${dataPath}/.local/share" \
                  --set XDG_CONFIG_HOME "${dataPath}/.config" \
                  --set XDG_CACHE_HOME "${dataPath}/.cache" \
                  --set XDG_STATE_HOME "${dataPath}/.local/state"
              '';
            })
          else
            pkg;

        wrappedProtonupNg = wrapSteamBinary pkgs.protonup-ng "protonup";
        wrappedProtontricks = wrapSteamBinary pkgs.protontricks "protontricks";
      in
      {
        programs.gamescope = {
          enable = true;
          capSysNice = true;
        };

        programs.steam = {
          enable = true;
          package =
            if (dataPath != null) then
              pkgs.steam.override {
                extraEnv = {
                  HOME = dataPath;
                  XDG_DATA_HOME = "${dataPath}/.local/share";
                  XDG_CONFIG_HOME = "${dataPath}/.config";
                  XDG_CACHE_HOME = "${dataPath}/.cache";
                  XDG_STATE_HOME = "${dataPath}/.local/state";
                };
              }
            else
              pkgs.steam;

          remotePlay.openFirewall = true;
          dedicatedServer.openFirewall = true;
          localNetworkGameTransfers.openFirewall = true;
          gamescopeSession.enable = true;

          extraCompatPackages = [
            (if self.settings.usePinnedProtonGE then pinnedProtonGEPkg else pkgs.proton-ge-bin)
          ];
        };

        environment.systemPackages = [
          wrappedProtonupNg
          wrappedProtontricks
        ]
        ++ (with pkgs; [
          mangohud
          winetricks
          prelink
          (if withWayland then wineWow64Packages.waylandFull else wineWow64Packages.stable)
        ]);

        environment.sessionVariables = {
          STEAM_EXTRA_COMPAT_TOOLS_PATHS =
            if (dataPath != null) then
              "${dataPath}/.steam/root/compatibilitytools.d"
            else
              "$HOME/.steam/root/compatibilitytools.d";
        }
        // lib.optionalAttrs withWayland {
          STEAM_USE_WAYLAND = "1";
        };
      };
  };
}
