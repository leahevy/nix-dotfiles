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
  searchEngineType = lib.types.submodule {
    options = {
      shortName = lib.mkOption { type = lib.types.str; };
      queryUrl = lib.mkOption { type = lib.types.str; };
      homeUrl = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
    };
  };

  capitalize = s: (lib.toUpper (lib.substring 0 1 s)) + (lib.substring 1 (lib.stringLength s - 1) s);

  portalBrowser = pkgs.writeShellScriptBin "open-url-portal" ''
    exec ${pkgs.glib}/bin/gdbus call \
      --session \
      --dest org.freedesktop.portal.Desktop \
      --object-path /org/freedesktop/portal/desktop \
      --method org.freedesktop.portal.OpenURI.OpenURI \
      "" "$1" {}
  '';

  serviceSuffixes = {
    paperless-ngx = "/dashboard";
  };

  nixOSHosts = self.nixOSHosts or { };

  remoteHostBookmarks =
    let
      perHost = lib.mapAttrs' (
        profileName: hostCfg:
        let
          hostname = hostCfg.hostname or profileName;
          domain = hostCfg.remote.baseDomain or (hostCfg.remote.address or null);
          exposedServices = hostCfg.remote.exposedServices or { };
          knownServices = builtins.removeAttrs exposedServices [ "additionalServices" ];
          additionalServices = exposedServices.additionalServices or { };
          entries =
            if domain == null then
              { }
            else
              lib.listToAttrs (
                lib.concatMap (
                  serviceName:
                  let
                    val = knownServices.${serviceName};
                    subdomain =
                      if builtins.isAttrs val then
                        val.subdomain or serviceName
                      else if val == true then
                        serviceName
                      else
                        val;
                    suffix = serviceSuffixes.${serviceName} or "";
                  in
                  lib.optional (val != false) (
                    lib.nameValuePair (capitalize serviceName) "https://${subdomain}.${domain}${suffix}"
                  )
                ) (lib.attrNames knownServices)
                ++ lib.mapAttrsToList (
                  key: svc:
                  let
                    displayName = if svc.name != null then svc.name else capitalize key;
                    href =
                      if svc.url != null then
                        svc.url
                      else if svc.subdomain != null then
                        "https://${svc.subdomain}.${domain}"
                      else
                        "https://${key}.${domain}";
                  in
                  lib.nameValuePair displayName href
                ) additionalServices
              );
        in
        lib.nameValuePair hostname entries
      ) nixOSHosts;
    in
    lib.filterAttrs (_: entries: entries != { }) perHost;
in
{
  name = "browser";

  group = "browser";
  input = "common";

  options = {
    forceSquareCSSMode = lib.mkOption {
      type = lib.types.enum [
        "none"
        "normal"
        "strict"
      ];
      default = "strict";
    };
    forceBlackCSSOverwrite = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    privacySearch = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    startpageAsPrivacySearch = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    addAmazon = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    amazonDomain = lib.mkOption {
      type = lib.types.str;
      default = "amazon.com";
    };
    googleDomain = lib.mkOption {
      type = lib.types.str;
      default = "google.com";
    };
    home = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    baseBookmarks = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = {
        nixpkgs = "https://github.com/NixOS/nixpkgs";
        nix-datatypes = "https://nlewo.github.io/nixos-manual-sphinx/development/option-types.xml.html";
        nixos-wiki = "https://nixos.wiki/wiki/Main_Page";
        mynixos = "https://mynixos.com/";
        nx = "https://github.com/leahevy/nix-dotfiles";
        nxac = "https://github.com/leahevy/nix-dotfiles/actions/workflows/update-flake-lock.yml";
        nxpr = "https://github.com/leahevy/nix-dotfiles/pulls";
      };
    };
    bookmarks = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    baseSearchEngines = lib.mkOption {
      type = lib.types.attrsOf searchEngineType;
      default = {
        nix-packages = {
          shortName = "pkgs";
          queryUrl = "https://search.nixos.org/packages?query={}";
        };
        nix-options = {
          shortName = "opts";
          queryUrl = "https://search.nixos.org/options?query={}";
        };
        mynixos = {
          shortName = "nix";
          queryUrl = "https://mynixos.com/search?q={}";
        };
      };
    };
    additionalSearchEngines = lib.mkOption {
      type = lib.types.attrsOf searchEngineType;
      default = { };
    };
    themedCSS = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    defaultSearchUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://www.startpage.com/sp/search?q=";
    };
    homeUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://www.startpage.com";
    };
    final = lib.mkOption {
      type = lib.types.submodule {
        options = {
          searchEngines = lib.mkOption {
            type = lib.types.attrsOf searchEngineType;
            default = { };
          };
          bookmarks = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
          };
          userContentCSS = lib.mkOption {
            type = lib.types.nullOr (
              lib.types.submodule {
                options = {
                  data = lib.mkOption { type = lib.types.str; };
                  derivation = lib.mkOption { type = lib.types.package; };
                };
              }
            );
            default = null;
          };
        };
      };
      default = { };
    };
  };

  module = {
    enabled = config: {
      nx.common.browser.browser.defaultSearchUrl =
        if config.nx.common.browser.browser.privacySearch then
          if config.nx.common.browser.browser.startpageAsPrivacySearch then
            "https://www.startpage.com/sp/search?q="
          else
            "https://duckduckgo.com/?q="
        else
          "https://${config.nx.common.browser.browser.googleDomain}/search?q=";

      nx.common.browser.browser.homeUrl =
        if config.nx.common.browser.browser.home != null then
          config.nx.common.browser.browser.home
        else if config.nx.common.browser.browser.privacySearch then
          if config.nx.common.browser.browser.startpageAsPrivacySearch then
            "https://www.startpage.com"
          else
            "https://duckduckgo.com"
        else
          "https://${config.nx.common.browser.browser.googleDomain}";

      nx.common.browser.browser.final.searchEngines = {
        google = {
          shortName = "google";
          queryUrl = "https://${config.nx.common.browser.browser.googleDomain}/search?q={}";
          homeUrl = "https://${config.nx.common.browser.browser.googleDomain}";
        };
      }
      // lib.optionalAttrs config.nx.common.browser.browser.addAmazon {
        amazon = {
          shortName = "amazon";
          queryUrl = "https://${config.nx.common.browser.browser.amazonDomain}/s?k={}";
          homeUrl = "https://${config.nx.common.browser.browser.amazonDomain}";
        };
      }
      // lib.optionalAttrs config.nx.common.browser.browser.startpageAsPrivacySearch {
        startpage = {
          shortName = "start";
          queryUrl = "https://www.startpage.com/sp/search?q={}";
          homeUrl = "https://www.startpage.com";
        };
      }
      // lib.optionalAttrs (!config.nx.common.browser.browser.startpageAsPrivacySearch) {
        duckduckgo = {
          shortName = "duck";
          queryUrl = "https://duckduckgo.com/?q={}";
          homeUrl = "https://duckduckgo.com";
        };
      }
      // config.nx.common.browser.browser.baseSearchEngines
      // config.nx.common.browser.browser.additionalSearchEngines;

      nx.common.browser.browser.final.bookmarks =
        lib.recursiveUpdate
          (lib.recursiveUpdate config.nx.common.browser.browser.baseBookmarks config.nx.common.browser.browser.bookmarks)
          (lib.optionalAttrs (remoteHostBookmarks != { }) { "Remote Hosts" = remoteHostBookmarks; });

      nx.common.browser.browser.final.userContentCSS =
        lib.mkIf config.nx.common.browser.browser.themedCSS
          (
            let
              data =
                (import (self.file "css.nix") {
                  inherit lib;
                  css = (
                    builtins.replaceStrings
                      [
                        "#000"
                        "#262626"
                        "#2a2a2a"
                        "#2e2e2e"
                        "#323232"
                        "#363636"
                        "#2c4125"
                        "#5e6263"
                        "#797fd4"
                        "#909396"
                        "#a6aaab"
                        "#b8bbbd"
                        "#c7c9ca"
                        "#d2d8d9"
                        "#fff"
                        "#fba"
                        "#aba"
                        "#2f7bde"
                        "#639ce6"
                        "#15968d"
                        "#436237"
                        "#598249"
                        "#b68800"
                        "#e05f27"
                        "#5e1c19"
                        "#bd3832"
                        "#ce4139"
                        "#a8366b"
                      ]
                      [
                        config.nx.preferences.theme.colors.main.backgrounds.primary.html
                        config.nx.preferences.theme.colors.main.backgrounds.primary.html
                        config.nx.preferences.theme.colors.main.backgrounds.primary.html
                        config.nx.preferences.theme.colors.main.backgrounds.primary.html
                        config.nx.preferences.theme.colors.separators.ultraDark.html
                        config.nx.preferences.theme.colors.separators.ultraDark.html
                        config.nx.preferences.theme.colors.main.backgrounds.themed.html
                        config.nx.preferences.theme.colors.main.foregrounds.primary.html
                        config.nx.preferences.theme.colors.main.foregrounds.emphasized.html
                        config.nx.preferences.theme.colors.main.foregrounds.primary.html
                        config.nx.preferences.theme.colors.main.foregrounds.emphasized.html
                        config.nx.preferences.theme.colors.main.foregrounds.strong.html
                        config.nx.preferences.theme.colors.main.foregrounds.strong.html
                        config.nx.preferences.theme.colors.main.foregrounds.strong.html
                        config.nx.preferences.theme.colors.main.foregrounds.primary.html
                        config.nx.preferences.theme.colors.main.foregrounds.emphasized.html
                        config.nx.preferences.theme.colors.main.foregrounds.strong.html
                        config.nx.preferences.theme.colors.semantic.modifiedDarker.html
                        config.nx.preferences.theme.colors.semantic.removedDarker.html
                        config.nx.preferences.theme.colors.semantic.success.html
                        config.nx.preferences.theme.colors.semantic.successDarker.html
                        config.nx.preferences.theme.colors.semantic.success.html
                        config.nx.preferences.theme.colors.semantic.warning.html
                        config.nx.preferences.theme.colors.semantic.error.html
                        config.nx.preferences.theme.colors.semantic.errorDarker.html
                        config.nx.preferences.theme.colors.semantic.info.html
                        config.nx.preferences.theme.colors.semantic.info.html
                        config.nx.preferences.theme.colors.semantic.selected.html
                      ]
                      (
                        builtins.readFile "${self.inputs.solarized-everything-css}/css/darculized/darculized-all-sites.css"
                      )
                  );
                  colors = config.nx.preferences.theme.colors;
                  options = config.nx.common.browser.browser;
                }).result;
            in
            {
              inherit data;
              derivation = pkgs.writeText "browser-user-content.css" data;
            }
          );
    };

    home = config: {
      home.packages = [ portalBrowser ];
    };
  };
}
