{
  lib,
  pkgs,
  variables,
  helpers,
  defs,
  self,
  ...
}:
{
  config.host = {
    hostname = "testing-niri";

    mainUser = "testuser";

    deploymentMode = "develop";

    addBaseGroup = true;

    sopsPublicKey = "@SOPS_AGE_PUBLIC_KEY@";

    displays = {
      main = "Virtual-1";
    };

    modules = {
      linux = {
        notifications = {
          pushover = true;
        };
        virtualisation = {
          docker = true;
        };
        desktop-modules = {
          swaybg = {
            additionalWallpaperDirectories = [
              "~/wallpaper"
            ];
          };
          nwg-wrapper = {
            usedShell = "fish";
          };
          waybar = true;
          bongocat = {
            useKeydVirtual = true;
          };
        };
      };
    };

    settings = {
      system = {
        desktop = "niri";
      };
    };

    impermanence = true;

    allowedUnfreePackages = [
      "1password"
      "1password-cli"
    ];

    profile.home =
      args@{
        lib,
        pkgs,
        funcs,
        helpers,
        defs,
        self,
        ...
      }:
      config: {
        home.packages = [
          pkgs._1password-gui
          pkgs._1password-cli
        ];
      };
  };
}
