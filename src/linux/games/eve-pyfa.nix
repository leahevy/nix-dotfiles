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
  version = "2.71.0";
  rev = "3cc02d7950dae3059b32614212d889277d332d65";
  icon = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/pyfa-org/Pyfa/${rev}/imgs/gui/pyfa64.png";
    hash = "sha256-hk1H07/uqf4BeyCvRuj20rPoVMEzl8zBMxwNCSVwadg=";
  };
  src = pkgs.fetchurl {
    url = "https://github.com/pyfa-org/Pyfa/releases/download/v${version}/pyfa-v${version}-linux.AppImage";
    hash = "sha256-vVdD6CHlobI3GH0nkyS6oBvYn+FLGzPuvA62Nnhqaac=";
  };
  appimage = pkgs.appimageTools.wrapType2 {
    pname = "eve-pyfa";
    inherit version src;
  };
  evePyfa = pkgs.writeShellScriptBin "eve-pyfa" ''
    unset GIO_EXTRA_MODULES
    unset GTK_IM_MODULE
    export BROWSER=open-url-portal
    exec ${appimage}/bin/eve-pyfa "$@"
  '';
in
{
  name = "eve-pyfa";
  description = "EVE Online ship fitting assistant";

  group = "games";
  input = "linux";

  submodules = {
    common.browser.browser = true;
  };

  module = {
    enabled = config: {
      nx.common.browser.browser.bookmarks = {
        "Games" = {
          "EVE Online" = {
            "Community" = {
              "Pyfa" = "https://github.com/pyfa-org/Pyfa";
            };
          };
        };
      };
    };

    home = config: {
      home.packages = [ evePyfa ];

      xdg.dataFile."icons/hicolor/64x64/apps/eve-pyfa.png".source = icon;

      xdg.desktopEntries.eve-pyfa = {
        name = "Pyfa";
        exec = "${evePyfa}/bin/eve-pyfa %U";
        icon = "eve-pyfa";
        terminal = false;
        categories = [
          "Game"
          "Utility"
        ];
        settings.StartupWMClass = "pyfa.py";
      };

      home.persistence."${self.persist}" = {
        directories = [ ".pyfa" ];
      };
    };
  };
}
