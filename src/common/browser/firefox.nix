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
  lockTrue = {
    Value = true;
    Status = "locked";
  };
  lockFalse = {
    Value = false;
    Status = "locked";
  };
  lockValue = v: {
    Value = v;
    Status = "locked";
  };

  capitalizeFirst =
    s: (lib.toUpper (lib.substring 0 1 s)) + (lib.substring 1 (lib.stringLength s - 1) s);

  firefoxSpecificBookmarks = {
    firefox-config = "about:config";
    firefox-policies = "about:policies";
    firefox-extensions = "about:addons";
  };

  esc =
    s:
    builtins.replaceStrings
      [
        "&"
        "<"
        ">"
        "\""
      ]
      [
        "&amp;"
        "&lt;"
        "&gt;"
        "&quot;"
      ]
      s;

  renderBookmarks =
    prefix: attrs:
    let
      stripSpaces = s: builtins.replaceStrings [ " " "\t" "\n" ] [ "" "" "" ] s;
      startsWithAlnum = s: builtins.match "^[A-Za-z0-9].*" (stripSpaces s) != null;

      folderIconPrefix = "📁 ";
      urlIconPrefix = "";

      names = lib.attrNames attrs;
      folderNames = builtins.filter (n: builtins.isAttrs attrs.${n}) names;
      urlNames = builtins.filter (n: builtins.isString attrs.${n}) names;

      renderName =
        name:
        let
          value = attrs.${name};
          fullName = if prefix == "" then name else "${prefix}/${name}";
        in
        if builtins.isString value then
          let
            injectedUrlPrefix = if startsWithAlnum name then urlIconPrefix else "";
          in
          ''<DT><A HREF="${esc value}">+${esc "${injectedUrlPrefix}${fullName}"}</A>''
        else if builtins.isAttrs value then
          let
            injectedFolderPrefix = if startsWithAlnum name then folderIconPrefix else "";
          in
          ''
            <DT><H3>${esc "${injectedFolderPrefix}${name}"}</H3>
            <DL><p>
            ${renderBookmarks fullName value}
            </DL><p>
          ''
        else
          throw "firefox bookmark: value for '${name}' must be string or attrset!";
    in
    lib.concatStringsSep "\n" (map renderName (folderNames ++ urlNames));

  mkBookmarksHtml =
    config:
    let
      browserCfg = config.nx.common.browser.browser;
    in
    pkgs.writeText "firefox-bookmarks.html" ''
      <!DOCTYPE NETSCAPE-Bookmark-file-1>
      <META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">
      <TITLE>Bookmarks</TITLE>
      <H1>Bookmarks Menu</H1>
      <DL><p>
      <DT><H3 PERSONAL_TOOLBAR_FOLDER="true">Bookmarks Toolbar</H3>
      <DL><p>
      ${renderBookmarks "" (browserCfg.final.bookmarks // firefoxSpecificBookmarks)}
      </DL><p>
      </DL><p>
    '';

  getDownloadDir =
    config: homeDir: defaultName:
    if self.isLinux && config.nx.linux.xdg."user-dirs".enable then
      "${homeDir}/${config.nx.linux.xdg."user-dirs".download}"
    else
      "${homeDir}/${defaultName}";

  niriLauncherEffectivelyEnabled =
    config:
    self.isLinux
    && config.nx.linux.desktop.niri.enable
    && config.nx.common.browser.firefox.enableNiriKeybinds
    && (self.user.settings.browser or null) == "firefox"
    && config.nx.preferences.desktop.programs.dmenu != null;

  extensionType = lib.types.submodule {
    options = {
      addonId = lib.mkOption { type = lib.types.str; };
      fileId = lib.mkOption {
        type = lib.types.nullOr lib.types.int;
        default = null;
      };
      filename = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
      sha256 = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
      slug = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
      };
      settings = lib.mkOption {
        type = lib.types.nullOr lib.types.anything;
        default = null;
      };
      managedSettings = lib.mkOption {
        type = lib.types.nullOr lib.types.anything;
        default = null;
      };
      showInToolbar = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      forceLatest = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      disabled = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
      allowedInPrivateWindows = lib.mkOption {
        type = lib.types.bool;
        default = true;
      };
    };
  };

  baseExtensions =
    config: darkMode: enableFingerprintingProtection:
    {
      new-tab-override = {
        addonId = "newtaboverride@agenedia.com";
        slug = "new-tab-override";
        fileId = 4442226;
        filename = "new_tab_override-17.0.0";
        sha256 = "sha256-vedHJdHOSXodqKrUZSJIjAPWFXxUGpYpfiC5yEnAUxw=";
        settings = {
          type = "custom_url";
          url = config.nx.common.browser.browser.homeUrl;
          focus_website = true;
        };
      };
      ublock-origin = {
        addonId = "uBlock0@raymondhill.net";
        slug = "ublock-origin";
        showInToolbar = true;
      };
      privacy-badger = {
        addonId = "jid1-MnnxcxisBPnSXQ@jetpack";
        slug = "privacy-badger17";
      };
      adblock-for-youtube = {
        addonId = "jid1-q4sG8pYhq8KGHs@jetpack";
        slug = "adblock-for-youtube";
      };
      decentraleyes = {
        addonId = "jid1-BoFifL9Vbdl2zQ@jetpack";
        slug = "decentraleyes";
      };
      vimium = {
        addonId = "{d7742d87-e61d-4b78-b8a1-b469842139fa}";
        slug = "vimium-ff";
      };
      clearurls = {
        addonId = "{74145f27-f039-47ce-a470-a662b129930a}";
        slug = "clearurls";
        showInToolbar = true;
      };
    }
    // lib.optionalAttrs (!enableFingerprintingProtection) {
      user-agent-string-switcher = {
        addonId = "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}";
        slug = "user-agent-string-switcher";
        showInToolbar = true;
      };
    }
    // lib.optionalAttrs darkMode {
      dark-reader =
        let
          firefoxCfg = config.nx.common.browser.firefox;
        in
        {
          addonId = "addon@darkreader.org";
          slug = "darkreader";
          settings = {
            schemeVersion = 2;
            enabled = true;
            enabledByDefault = true;
            syncSettings = false;
            fetchNews = false;
            enableForPDF = false;
            detectDarkTheme = false;
            automation = {
              enabled = false;
              mode = "";
              behavior = "OnOff";
            };
            theme = {
              mode = 1;
              brightness = 100;
              contrast = 100;
              grayscale = 0;
              sepia = 0;
              useFont = true;
              fontFamily = "monospace";
              textStroke = 0;
              engine = "dynamicTheme";
              stylesheet = "";
              darkSchemeBackgroundColor = "#000000";
              darkSchemeTextColor = "#e8e6e3";
              lightSchemeBackgroundColor = "#dcdad7";
              lightSchemeTextColor = "#181a1b";
              scrollbarColor = "";
              selectionColor = "auto";
              styleSystemControls = false;
              lightColorScheme = "Default";
              darkColorScheme = "Default";
              immediateModify = false;
            };
            disabledFor =
              let
                normalized = map (d: lib.toLower (lib.removeSuffix "/" d)) (
                  (builtinUserContentExcludedDomains ++ firefoxCfg.userContentExcludedDomains)
                  ++ (builtinUserContentDarkReaderExcludedDomains ++ firefoxCfg.userContentDarkReaderExcludedDomains)
                );
                isPlainDomain =
                  d:
                  d != "localhost" && !(lib.hasPrefix "[" d) && !(helpers.isValidIPv4 d) && !(helpers.isValidIPv6 d);
              in
              normalized ++ map (d: "*.${d}") (lib.filter isPlainDomain normalized);
          };
        };
    };

  mkExtensionUrl =
    ext:
    if !(ext.forceLatest or false) && (ext.sha256 or null) != null then
      "file://${
        pkgs.fetchurl {
          url = "https://addons.mozilla.org/firefox/downloads/file/${toString ext.fileId}/${ext.filename}.xpi";
          inherit (ext) sha256;
        }
      }"
    else
      "https://addons.mozilla.org/firefox/downloads/latest/${ext.slug}/latest.xpi";

  mkExtensionSettings =
    allExtensions:
    {
      "*" = {
        installation_mode = "blocked";
      };
    }
    // lib.mapAttrs' (
      _: ext:
      lib.nameValuePair ext.addonId {
        installation_mode = "force_installed";
        install_url = mkExtensionUrl ext;
        toolbar_pin = if (ext.showInToolbar or false) then "force_pinned" else "default_off";
        default_area = if (ext.showInToolbar or false) then "navbar" else "menupanel";
        updates_disabled = !(ext.forceLatest or false) && (ext.sha256 or null) != null;
        private_browsing = ext.allowedInPrivateWindows or true;
      }
    ) allExtensions;

  mkPreferenceValues =
    {
      config,
      darkMode,
      downloadDir,
      nextdnsID,
      allowDNSRebinding,
      enableNova,
      hasExternalPasswordManager,
      isLinux ? true,
      isDarwin ? false,
    }:
    {
      "browser.startup.page" = 3;
      "browser.aboutConfig.showWarning" = false;
      "browser.tabs.closeWindowWithLastTab" = false;
      "browser.warnOnQuit" = false;
      "browser.tabs.warnOnClose" = false;
      "browser.tabs.warnOnCloseOtherTabs" = true;
      "media.autoplay.default" = 5;
      "dom.disable_open_during_load" = true;
      "pdfjs.disabled" = false;
      "network.dns.disablePrefetch" = true;
      "network.dns.disablePrefetchFromHTTPS" = true;
      "network.prefetch-next" = false;
      "network.predictor.enabled" = false;
      "network.http.speculative-parallel-limit" = 0;
      "network.captive-portal-service.enabled" = false;
      "network.connectivity-service.enabled" = false;
      "network.IDN_show_punycode" = true;
      "network.http.referer.XOriginPolicy" = 1;
      "network.http.referer.XOriginTrimmingPolicy" = 2;
      "media.peerconnection.ice.default_address_only" = true;
      "media.peerconnection.ice.no_host" = true;
      "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      "browser.topsites.contile.enabled" = false;
      "browser.newtabpage.activity-stream.showSponsored" = false;
      "browser.newtabpage.activity-stream.system.showSponsored" = false;
      "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
      "browser.newtabpage.activity-stream.feeds.topsites" = false;
      "browser.newtabpage.activity-stream.showSearch" = false;
      "browser.tabs.firefox-view" = false;
      "browser.translations.enable" = false;
      "browser.translations.automaticallyPopup" = false;
      "browser.toolbars.bookmarks.visibility" = "never";
      "browser.bookmarks.file" = "${mkBookmarksHtml config}";
      "browser.download.dir" = downloadDir;
      "browser.download.folderList" = 2;
      "browser.download.useDownloadDir" = true;
      "dom.security.https_only_mode" = true;
      "dom.security.https_only_mode.upgrade_local" = false;
      "network.lna.enabled" = true;
      "network.lna.block_trackers" = true;
      "browser.nova.enabled" = enableNova;
    }
    // lib.optionalAttrs (nextdnsID != null) {
      "network.trr.mode" = 3;
      "network.trr.uri" = "https://dns.nextdns.io/${nextdnsID}";
      "network.trr.allow-rfc1918" = allowDNSRebinding;
    }
    // lib.optionalAttrs isLinux {
      "widget.use-xdg-desktop-portal.mime-handler" = 1;
      "widget.use-xdg-desktop-portal.open-uri" = 1;
      "widget.use-xdg-desktop-portal.file-picker" = 1;
      "media.webspeech.synth.enabled" = false;
    }
    // lib.optionalAttrs isDarwin {
      "ui.key.accelKey" = 17;
    }
    // lib.optionalAttrs darkMode {
      "ui.systemUsesDarkTheme" = 1;
      "layout.css.prefers-color-scheme.content-override" = 0;
    }
    // lib.optionalAttrs hasExternalPasswordManager {
      "signon.rememberSignons" = false;
      "signon.autofillForms" = false;
      "signon.generation.enabled" = false;
      "signon.generation.available" = false;
      "signon.formlessCapture.enabled" = false;
      "signon.formRemovalCapture.enabled" = false;
      "signon.capture.inputChanges.enabled" = false;
      "signon.privateBrowsingCapture.enabled" = false;
      "signon.storeWhenAutocompleteOff" = false;
      "browser.contextual-password-manager.enabled" = false;
    };

  mkPolicies =
    {
      config,
      syncEnable,
      darkMode,
      sidebar,
      lockedPreferences,
      extraPolicies,
      extensions,
      downloadDir,
      nextdnsID,
      enableFingerprintingProtection,
      allowDNSRebinding,
      enableNova,
    }:
    let
      browserCfg = config.nx.common.browser.browser;
      defaultEngineName =
        if browserCfg.privacySearch then
          if browserCfg.startpageAsPrivacySearch then "Startpage" else capitalizeFirst "duckduckgo"
        else
          "Google";
      allExtensions = lib.filterAttrs (_: ext: !(ext.disabled or false)) (
        (baseExtensions config darkMode enableFingerprintingProtection) // extensions
      );
      thirdPartyExtensions = lib.filterAttrs (
        _: ext: (ext.managedSettings or null) != null
      ) allExtensions;
      hasExternalPasswordManager =
        config.nx.common.passwords.bitwarden.enable || config.nx.common.passwords.keepassxc.enable;

      builtInSearchEnginesToRemove = [
        "Google"
        "Bing"
        "DuckDuckGo"
        "Wikipedia (en)"
        "eBay"
        "Perplexity"
        "Ecosia"
      ];
    in
    {
      HttpsOnlyMode = "force_enabled";
      HttpAllowlist = [
        "http://localhost"
        "http://127.0.0.1"
        "http://[::1]"
      ];
      AppAutoUpdate = false;
      BackgroundAppUpdate = false;
      DisableAppUpdate = true;
      ExtensionUpdate = true;
      ManualAppUpdateOnly = true;
      DisableSystemAddonUpdate = true;
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      LocalNetworkAccess = {
        Enabled = true;
        BlockTrackers = true;
        EnablePrompting = false;
        Locked = true;
      };
      TranslateEnabled = false;
      GenerativeAI = {
        Chatbot = false;
        LinkPreviews = false;
        TabGroups = false;
        Locked = true;
      };
      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
        EmailTracking = true;
        SuspectedFingerprinting = true;
        Category = "strict";
        BaselineExceptions = false;
        ConvenienceExceptions = false;
      };
      Permissions = {
        VirtualReality = {
          BlockNewRequests = true;
          Locked = true;
        };
      };
      Homepage = {
        URL = browserCfg.homeUrl;
        Locked = true;
        StartPage = "homepage";
      };
      SearchEngines = {
        Add = lib.mapAttrsToList (name: e: {
          Name = "@" + (capitalizeFirst name);
          Alias = "@${e.shortName}";
          URLTemplate = builtins.replaceStrings [ "{}" ] [ "{searchTerms}" ] e.queryUrl;
        }) browserCfg.final.searchEngines;
        Default = "@" + defaultEngineName;
        PreventInstalls = true;
        Locked = true;
        Remove = builtInSearchEnginesToRemove;
      };
      DisableSecurityBypass = {
        InvalidCertificate = true;
        SafeBrowsing = true;
      };

      DisableFormHistory = true;
      DisablePasswordReveal = true;
      AutofillAddressEnabled = false;
      AutofillCreditCardEnabled = false;

      ExtensionSettings = mkExtensionSettings allExtensions;
      Preferences =
        lib.mapAttrs (_: lockValue) (mkPreferenceValues {
          inherit
            config
            darkMode
            downloadDir
            nextdnsID
            allowDNSRebinding
            enableNova
            hasExternalPasswordManager
            ;
          isLinux = self.isLinux;
          isDarwin = self.isDarwin;
        })
        // lockedPreferences;
    }
    // lib.optionalAttrs hasExternalPasswordManager {
      PasswordManagerEnabled = false;
      OfferToSaveLogins = false;
    }
    // lib.optionalAttrs (!syncEnable) {
      DisableAccounts = true;
      DisableFirefoxAccounts = true;
    }
    // lib.optionalAttrs (thirdPartyExtensions != { }) {
      "3rdparty".Extensions = lib.mapAttrs' (
        _: ext: lib.nameValuePair ext.addonId ext.managedSettings
      ) thirdPartyExtensions;
    }
    // extraPolicies;

  builtinUserContentExcludedDomains = [
    "docs.google.com"
    "teams.microsoft.com"
    "microsoftonline.com"
    "localhost"
    "zoom.us"
    "bitwarden.com"
    "bitwarden.eu"
  ];

  builtinUserContentDarkReaderExcludedDomains = [
  ];

  firefoxSpecificCSS = "";

  mkUserContentCSS =
    {
      browserUserContent,
      userContentExcludedDomains,
    }:
    let
      cssData = browserUserContent.data + firefoxSpecificCSS;
      cssStringEscapeRegex = regex: lib.replaceStrings [ "\\" "\"" ] [ "\\\\" "\\\"" ] regex;

      stripIPv6Brackets =
        addr:
        if lib.hasPrefix "[" addr && lib.hasSuffix "]" addr then
          lib.removeSuffix "]" (lib.removePrefix "[" addr)
        else
          addr;

      mkExcludedDomainRegex =
        domain:
        let
          normalized = lib.toLower (lib.removeSuffix "/" domain);
          unbracketed = stripIPv6Brackets normalized;

          isLocalhost = normalized == "localhost";
          isIPv4 = helpers.isValidIPv4 normalized;
          isIPv6 = helpers.isValidIPv6 unbracketed;

          hostPattern =
            if isIPv6 then
              "\\[${lib.escapeRegex unbracketed}\\]"
            else if isLocalhost || isIPv4 then
              lib.escapeRegex normalized
            else
              "(?:[^./?#:]+\\.)*${lib.escapeRegex normalized}";
        in
        "https?://${hostPattern}(?::[0-9]+)?(?:[/?#].*|$)";

      excludedDomainPattern =
        if userContentExcludedDomains == [ ] then
          null
        else
          cssStringEscapeRegex (
            lib.concatStringsSep "|" (map mkExcludedDomainRegex userContentExcludedDomains)
          );
    in
    if excludedDomainPattern == null then
      cssData
    else
      ''
        @-moz-document regexp("^(?!(?:${excludedDomainPattern})).*$") {
        ${cssData}
        }
      '';
in
{
  name = "firefox";

  group = "browser";
  input = "common";

  submodules = {
    common.browser = [ "browser" ];
    common.security = [ "firejail" ];
  };

  options = {
    profileName = lib.mkOption {
      type = lib.types.str;
      default = "default-release";
    };
    enableFingerprintingProtection = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    monospaceFont = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    bottomToolbars = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    syncEnable = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    darkMode = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    sidebar = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    lockedPreferences = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    extraPolicies = lib.mkOption {
      type = lib.types.attrsOf lib.types.anything;
      default = { };
    };
    firejailXDGAllowedUserDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "download" ];
    };
    defaultDownloadsName = lib.mkOption {
      type = lib.types.str;
      default = "Downloads";
    };
    nextdnsID = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
    };
    allowDNSRebinding = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Allow DNS over HTTPS answers to resolve to private RFC1918 addresses";
    };
    userContentExcludedDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "List of domains (e.g. 'example.com') where both Firefox userContent CSS and Dark Reader are disabled.";
    };
    userContentDarkReaderExcludedDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "List of domains (e.g. 'example.com') where only Dark Reader is disabled.";
    };
    fingerprintingProtectionExcludedDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "List of base domains (e.g. 'example.com') where all fingerprinting protection targets are disabled, subdomains are always included and must not be listed separately";
    };
    extensions = lib.mkOption {
      type = lib.types.attrsOf extensionType;
      default = { };
    };
    enableNiriKeybinds = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    enableNova = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    firejailExtraRules = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    firejailAllowHomeExec = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Allow executing files inside the home directory in the Firejail sandbox which Firefox requires for the media plugins it downloads at runtime such as OpenH264 and Widevine";
    };
  };

  module = {
    home =
      {
        config,
        profileName,
        extensions,
        darkMode,
        sidebar,
        enableFingerprintingProtection,
        monospaceFont,
        bottomToolbars,
        userContentExcludedDomains,
        userContentDarkReaderExcludedDomains,
        fingerprintingProtectionExcludedDomains,
        enableNova,
        ...
      }:
      let
        themeColors = config.nx.preferences.theme.colors;
        activeTabBg = themeColors.blocks.primary.background.html;
        activeTabFg = themeColors.blocks.primary.foreground.html;
        allExtensions = lib.filterAttrs (_: ext: !(ext.disabled or false)) (
          (baseExtensions config darkMode enableFingerprintingProtection) // extensions
        );
        settingsExtensions = lib.filterAttrs (_: ext: (ext.settings or null) != null) (
          lib.mapAttrs (
            name: ext:
            if name == "new-tab-override" && !niriLauncherEffectivelyEnabled config then
              ext
              // {
                settings = {
                  type = "background_color";
                  background_color = "#000000";
                };
              }
            else
              ext
          ) allExtensions
        );
        userChromeCSS =
          let
            hideSingleTabToolbarCSS = ''
              #TabsToolbar:has(.tabbrowser-tab:only-of-type) { display: none !important; }
              #tabbrowser-tabs .tabbrowser-tab:only-of-type,
              #tabbrowser-tabs .tabbrowser-tab:only-of-type + #tabbrowser-arrowscrollbox-periphery {
                display: none !important;
              }
              #tabbrowser-tabs, #tabbrowser-arrowscrollbox { min-height: 0 !important; }
            '';

            hideBookmarkToolbarIconsCSS = ''
              .bookmark-item .toolbarbutton-icon { display: none !important; }
              .bookmark-item .menu-icon { display: none !important; }
            '';

            forceBlackToolbarBackgroundsCSS =
              (
                if enableNova then
                  ''
                    #navigator-toolbox,
                    #nav-bar,
                    #PersonalToolbar {
                      background: #000000 !important;
                      background-image: none !important;
                    }
                  ''
                else
                  ''
                    #navigator-toolbox,
                    #nav-bar,
                    #PersonalToolbar { background-color: #000000 !important; }
                  ''
              )
              + ''
                .urlbar-background { background-color: #000000 !important; border-color: #000000 !important; }
                #urlbar-input { background-color: transparent !important; }
                .urlbarView,
                .urlbarView-body-inner { background-color: #000000 !important; }
                .urlbarView { border-color: #000000 !important; }
                #urlbar-searchmode-switcher,
                #urlbar .searchmode-switcher {
                  background: #000000 !important;
                  background-color: #000000 !important;
                  border-color: #000000 !important;
                  box-shadow: none !important;
                }
                #urlbar .searchmode-switcher {
                  --button-background-color: #000000 !important;
                  --button-background-color-muted: #000000 !important;
                  --button-border-color: #000000 !important;
                  --button-background-color-hover: #1a1a1a !important;
                  --button-border-color-hover: #1a1a1a !important;
                  --button-background-color-active: #2a2a2a !important;
                  --button-border-color-active: #2a2a2a !important;
                  --button-background-color-selected: #000000 !important;
                  --button-border-color-selected: #000000 !important;
                }
                .searchmode-switcher-popup,
                .searchmode-switcher-panel { background-color: #000000 !important; border-color: #000000 !important; box-shadow: none !important; }
                .searchmode-switcher-popup-description,
                .searchmode-switcher-installed,
                .searchmode-switcher-local,
                .searchmode-switcher-popup-search-settings-button { background-color: #000000 !important; }
                .tabs-alltabs-button { background-color: #000000 !important; }
                .sticky-container,
                .card-container { background-color: #000000 !important; }
                .panel-subview-body,
                .panel-header,
                .panel-no-padding,
                .cui-widget-panelview,
                #unified-extensions-area { background-color: #000000 !important; }
                #site-information-popup { background-color: #000000 !important; }
                #toolbar-context-menu { background-color: #000000 !important; }
              '';

            forceBlackMainCSS = ''
              #browser,
              #main-window,
              .notificationbox-stack,
              .infobar { background-color: #000000 !important; }
            '';

            forceBlackContextMenuCSS = ''
              .tooltip-xul-wrapper,
              .tooltip-container,
              #toolbox-meatball-menu-button-panel,
              .tooltip-filler,
              .tooltip-panel,
              .tooltip-arrow,
              #toolbox-meatball-menu,
              .checkbox-container,
              .menu-standard-padding,
              .menuitem,
              button.command,
              button.command.iconic,
              span.label,
              span.accelerator,
              #mainPopupSet,
              #contextAreaContextMenu,
              #context-back,
              #context-forward,
              #context-reload,
              #context-bookmarkpage,
              #context-sep-navigation,
              #context-navigation { background-color: #000000 !important; }

              .menupopup-arrowscrollbox {
                background-color: #000000 !important;
                border-color: #000000 !important;
                border-radius: 0 !important;
              }
            '';

            novaLayoutFixCSS = ''
              @media -moz-pref("browser.nova.enabled") {
                :root {
                  --chrome-window-gap: 0px !important;
                  --chrome-content-separator-color: transparent !important;
                }
                #browser {
                  padding: 0 !important;
                  border-radius: 0 !important;
                }
                #navigator-toolbox {
                  margin: 0 !important;
                  border-radius: 0 !important;
                }
                #tabbrowser-tabbox {
                  border-radius: 0 !important;
                }
                #tabbrowser-tabpanels > :not(.split-view-panel) .browserContainer {
                  border-radius: 0 !important;
                  border: none !important;
                }
                #browser,
                #tabbrowser-tabbox,
                #tabbrowser-tabpanels,
                .browserContainer,
                .browserStack {
                  min-width: 0 !important;
                }
              }
            '';

            novaTabsBarCSS = ''
              #TabsToolbar,
              #TabsToolbar-customization-target,
              #tabbrowser-arrowscrollbox,
              #tabbrowser-tabs {
                background: #000000 !important;
                background-color: #000000 !important;
                border-radius: 0 !important;
                border: none !important;
                outline: none !important;
                box-shadow: none !important;
                --tabstrip-inner-border: none !important;
                opacity: 1 !important;
                transition: none !important;
              }
              #TabsToolbar::before,
              #TabsToolbar::after {
                background: none !important;
                display: none !important;
              }
              #main-window:not([active]) #TabsToolbar,
              #main-window:not([active]) #TabsToolbar-customization-target {
                background: #000000 !important;
                background-color: #000000 !important;
                opacity: 1 !important;
              }
            '';

            novaUrlbarContainerCSS = ''
              .urlbar-input-container,
              .browserStack {
                border-radius: 0 !important;
                border: none !important;
                outline: none !important;
                background-color: #000000 !important;
                box-shadow: none !important;
              }
            '';

            disableVPNButtonCSS = ''
              #ipprotection-button { display: none !important; }
            '';

            disableAllTabsButtonCSS = ''
              #alltabs-button { display: none !important; }
            '';

            disableSidebarButtonCSS = ''
              #sidebar-button { display: none !important; }
            '';

            disableStarIconCSS = ''
              #star-button-box { display: none !important; }
            '';

            disableReaderModeButtonCSS = ''
              #reader-mode-button { display: none !important; }
            '';

            hideToolbarTabStopCSS = ''
              toolbartabstop { display: none !important; }
            '';

            removeTabsLeftBorderCSS = ''
              #tabbrowser-tabs { border-inline-start: none !important; }
            '';

            disableFirefoxViewButtonCSS = ''
              #firefox-view-button,
              #firefox-view-button + toolbarseparator { display: none !important; }
            '';

            adjustToolboxButtonHoverColorsCSS = ''
              #navigator-toolbox {
                --toolbarbutton-hover-background: #1a1a1a;
                --toolbarbutton-active-background: #2a2a2a;
                --toolbarbutton-border-radius: 0px;
              }
            '';

            squareOffPopupsAndButtonsCSS =
              if enableNova then
                ''
                  :root {
                    --panel-border-radius: 0px !important;
                    --panel-menuitem-border-radius: 0px !important;
                    --chrome-block-radius: 0px !important;
                    --tab-border-radius: 0px !important;
                    --urlbar-border-radius: 0px !important;
                    --urlbar-inner-border-radius: 0px !important;
                    --button-border-radius: 0px !important;
                  }
                  .urlbarView-row,
                  .urlbarView-row-inner,
                  .urlbarView-action-btn,
                  menuitem,
                  menu,
                  menupopup,
                  panel,
                  tooltip,
                  .panel-arrowcontent,
                  .subviewbutton,
                  .toolbarbutton-1,
                  #identity-box,
                  .identity-box-button { border-radius: 0 !important; }
                ''
              else
                ''
                  .urlbarView-row,
                  .urlbarView-row-inner,
                  .urlbarView-action-btn,
                  menuitem,
                  menu,
                  .panel-arrowcontent,
                  .subviewbutton,
                  .toolbarbutton-1 { border-radius: 0 !important; }
                '';

            hideTitlebarCloseButtonCSS = ''
              .titlebar-button.titlebar-close { display: none !important; }
            '';

            activeTabBackgroundCSS =
              if enableNova then
                ''
                  .tabbrowser-tab[selected] .tab-background {
                    background-color: ${activeTabBg} !important;
                    border: none !important;
                    border-image: none !important;
                    box-shadow: none !important;
                    --tab-border-color-accent: transparent !important;
                    --tab-border-color-selected-leading: transparent !important;
                    --tab-border-color-selected-trailing: transparent !important;
                    --tab-selected-shadow: none !important;
                  }
                  .tabbrowser-tab[selected] .tab-label,
                  .tabbrowser-tab[selected] .tab-text {
                    color: ${activeTabFg} !important;
                  }
                ''
              else
                ''
                  .tabbrowser-tab[selected] .tab-background { background-color: #1a1a1a !important; }
                '';

            squareTabBackgroundCSS = ''
              .tab-background { border-radius: 0 !important; }
            '';

            disableUnifiedExtensionsButtonCSS = ''
              #unified-extensions-button { display: none !important; }
            '';

            toolbarExtensionsForceHiddenCSS = ''
              #nav-bar .webextension-browser-action { display: none !important; }
            '';

            toolbarExtensionsForceShownCSS = lib.concatStringsSep "\n" (
              lib.mapAttrsToList (
                _: ext:
                "#nav-bar .webextension-browser-action[data-extensionid=\"${ext.addonId}\"] { display: revert !important; }"
              ) (lib.filterAttrs (_: ext: (ext.showInToolbar or false)) allExtensions)
            );

            letterboxingForceBlackCSS = ''
              #appcontent,
              #tabbrowser-tabbox,
              #tabbrowser-tabpanels,
              .browserContainer,
              .browserStack,
              browser[type="content"] {
                background-color: #000000 !important;
              }
            '';

            monospaceFontCSS = ''
              *,
              *::before,
              *::after,
              toolbar,
              toolbarbutton,
              button,
              label,
              description,
              textbox,
              menulist,
              menu,
              menuitem,
              tab,
              .urlbar-input,
              .searchbar-textbox {
                font-family: monospace !important;
              }
            '';

            movePermissionPromptsAboveNavbarCSS = ''
              #notification-popup[side="top"],
              #permission-popup[side="top"] {
                margin-top: calc(-1 * var(--nx-nav-height) - 75vh) !important;
              }
            '';

            bottomToolbarsCss = ''
              :root {
                --nx-nav-height: 42px;
              }

              #browser {
                margin-bottom: var(--nx-nav-height) !important;
              }

              #nav-bar {
                position: fixed !important;
                left: 0 !important;
                right: 0 !important;
                bottom: 0 !important;
                z-index: 1000 !important;

                min-height: var(--nx-nav-height) !important;
                max-height: var(--nx-nav-height) !important;
              }

              #urlbar-container {
                height: var(--nx-nav-height) !important;
                min-height: var(--nx-nav-height) !important;
              }

              #urlbar {
                --urlbar-container-height: var(--nx-nav-height) !important;
                --urlbar-height: var(--nx-nav-height) !important;
              }

              #urlbar[breakout],
              #urlbar[breakout][breakout-extend],
              #urlbar:popover-open {
                position: fixed !important;
                top: auto !important;
                bottom: 0 !important;
                inset-block-start: auto !important;
                inset-block-end: 0 !important;
                display: flex !important;
                flex-direction: column-reverse !important;
                z-index: 1001 !important;
              }

              #urlbar-searchmode-switcher,
              #urlbar .searchmode-switcher {
                position: static !important;
                top: auto !important;
                bottom: auto !important;
                left: auto !important;
                right: auto !important;
                inset-block-start: auto !important;
                inset-block-end: auto !important;
                inset-inline-start: auto !important;
                inset-inline-end: auto !important;
              }

              #titlebar,
              #TabsToolbar,
              #PersonalToolbar,
              #toolbar-menubar {
                position: static !important;
                bottom: auto !important;
                top: auto !important;
                left: auto !important;
                right: auto !important;
                z-index: auto !important;
              }

              #navigator-toolbox {
                display: block !important;
                flex-direction: unset !important;
                border-bottom: var(--chrome-content-separator-color) !important;
              }

              .notificationbox-stack {
                order: -1 !important;
              }

              :root[inFullscreen] #nav-bar {
                display: none !important;
              }

              :root[inFullscreen] #browser {
                margin-bottom: 0 !important;
              }
            '';
          in
          lib.concatStringsSep "\n" (
            [
              hideSingleTabToolbarCSS
              hideBookmarkToolbarIconsCSS
              forceBlackToolbarBackgroundsCSS
              forceBlackMainCSS
              forceBlackContextMenuCSS
            ]
            ++ lib.optionals enableNova [
              novaLayoutFixCSS
              novaTabsBarCSS
              novaUrlbarContainerCSS
            ]
            ++ [
              disableVPNButtonCSS
              disableAllTabsButtonCSS
              disableSidebarButtonCSS
              disableStarIconCSS
              disableReaderModeButtonCSS
              hideToolbarTabStopCSS
              removeTabsLeftBorderCSS
              disableFirefoxViewButtonCSS
              adjustToolboxButtonHoverColorsCSS
              squareOffPopupsAndButtonsCSS
              hideTitlebarCloseButtonCSS
              activeTabBackgroundCSS
              squareTabBackgroundCSS
              letterboxingForceBlackCSS
            ]
            ++ (lib.optionals (allExtensions == { }) [
              disableUnifiedExtensionsButtonCSS
            ])
            ++ (lib.optionals monospaceFont [
              monospaceFontCSS
            ])
            ++ (lib.optionals bottomToolbars [
              bottomToolbarsCss
              movePermissionPromptsAboveNavbarCSS
            ])
            ++ [
              toolbarExtensionsForceHiddenCSS
              toolbarExtensionsForceShownCSS
            ]
          );
        userContentCSS = mkUserContentCSS {
          browserUserContent = config.nx.common.browser.browser.final.userContentCSS;
          userContentExcludedDomains = builtinUserContentExcludedDomains ++ userContentExcludedDomains;
        };
      in
      {
        assertions =
          lib.mapAttrsToList (name: ext: {
            assertion = (ext.slug or null) != null;
            message = "nx.common.browser.firefox: extension '${name}' must have slug set (required for forceLatest fallback)!";
          }) allExtensions
          ++ lib.mapAttrsToList (name: ext: {
            assertion =
              let
                hasSha = (ext.sha256 or null) != null;
                hasId = (ext.fileId or null) != null;
                hasFile = (ext.filename or null) != null;
              in
              (hasSha && hasId && hasFile) || (!hasSha && !hasId && !hasFile);
            message = "nx.common.browser.firefox: extension '${name}' requires sha256, fileId, and filename to all be set together or not at all!";
          }) allExtensions
          ++ lib.concatMap (
            d:
            let
              stripped = lib.removeSuffix "/" d;
              unbracketed =
                if lib.hasPrefix "[" stripped && lib.hasSuffix "]" stripped then
                  lib.removeSuffix "]" (lib.removePrefix "[" stripped)
                else
                  stripped;
              isValidHostname =
                builtins.match "[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?" stripped != null
                && builtins.match ".*[a-zA-Z].*" stripped != null;
            in
            [
              {
                assertion =
                  stripped == "localhost"
                  || helpers.isValidIPv4 stripped
                  || helpers.isValidIPv6 unbracketed
                  || isValidHostname;
                message = "nx.common.browser.firefox userContent excluded domains: '${d}' is not a valid domain or IP address (no schemes, no regex chars, use plain hostnames or IPs)!";
              }
            ]
          ) (userContentExcludedDomains ++ userContentDarkReaderExcludedDomains)
          ++ (
            let
              overlap = lib.intersectLists userContentExcludedDomains userContentDarkReaderExcludedDomains;
            in
            [
              {
                assertion = overlap == [ ];
                message = "nx.common.browser.firefox: domains must not appear in multiple userContent excluded domains lists (${lib.concatStringsSep ", " overlap})!";
              }
            ]
          )
          ++ [
            {
              assertion = userContentDarkReaderExcludedDomains == [ ] || darkMode;
              message = "nx.common.browser.firefox.userContentDarkReaderExcludedDomains requires darkMode to be enabled!";
            }
          ]
          ++ lib.concatMap (d: [
            {
              assertion =
                d == "*"
                ||
                  builtins.match "[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?(\\.[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)*\\.[a-zA-Z]{2,6}" d
                  != null;
              message = "nx.common.browser.firefox.fingerprintingProtectionExcludedDomains: '${d}' is not a valid domain (no schemes, no paths, use plain base domains such as 'example.com' or '*')!";
            }
          ]) fingerprintingProtectionExcludedDomains;

        programs.firefox.enable = true;

        stylix = lib.mkIf (self.isModuleEnabled "style.stylix") {
          targets.firefox.profileNames = [ profileName ];
        };

        programs.firefox.profiles.${profileName} = {
          extensions.force = true;
          extensions.settings = lib.mapAttrs' (
            _: ext: lib.nameValuePair ext.addonId { settings = ext.settings; }
          ) settingsExtensions;
          settings = {
            "browser.places.importBookmarksHTML" = true;
            "devtools.theme" = "dark";
            "devtools.toolbox.host" = "window";
            "privacy.donottrackheader.enabled" = true;
            "security.pki.crlite_mode" = 2;
          }
          // lib.optionalAttrs enableFingerprintingProtection {
            "privacy.resistFingerprinting" = false;
            "privacy.resistFingerprinting.letterboxing" = true;
            "privacy.fingerprintingProtection" = true;
            "privacy.fingerprintingProtection.overrides" = "+AllTargets,-CSSPrefersColorScheme,-JSDateTimeUTC";
          }
          // lib.optionalAttrs (fingerprintingProtectionExcludedDomains != [ ]) (
            let
              granularOverrides = builtins.toJSON (
                map (d: {
                  firstPartyDomain = d;
                  overrides = "-AllTargets";
                }) fingerprintingProtectionExcludedDomains
              );
            in
            {
              "privacy.fingerprintingProtection.granularOverrides" = granularOverrides;
              "privacy.baselineFingerprintingProtection.granularOverrides" = granularOverrides;
            }
          )
          // lib.optionalAttrs (!sidebar) {
            "sidebar.revamp" = false;
          };

          userContent = lib.mkIf (config.nx.common.browser.browser.final.userContentCSS != null) (
            userContentCSS
          );
          userChrome = userChromeCSS;
        };

        home.packages = [
          (pkgs.writeTurtleScript {
            name = "firefox-get-extension-manifest";
            libraries = hpkgs: [ hpkgs.uri-encode ];
            presets = [
              "text"
              "aeson"
              "regex"
            ];
            imports = [ "Network.URI.Encode (encodeText)" ];
            text = ''
              main :: IO ()
              main = do
                args <- arguments
                url <- case args of
                  [u] -> return u
                  _   -> die "Usage: firefox-get-extension-manifest <xpi-url>"
                unless ("https://addons.mozilla.org/firefox/downloads/" `T.isPrefixOf` url) $
                  die "Error: URL must start with https://addons.mozilla.org/firefox/downloads/"
                fileId <- case T.splitOn "/file/" url of
                  [_, rest] ->
                    let fid = T.takeWhile (/= '/') rest
                    in if not (T.null fid) && T.all (\c -> c >= '0' && c <= '9') fid
                         then return fid
                         else die "Error: could not parse fileId from URL"
                  _ -> die "Error: could not parse fileId from URL"
                let urlBase  = T.takeWhileEnd (/= '/') url
                    filename = if ".xpi" `T.isSuffixOf` urlBase then T.dropEnd 4 urlBase else urlBase
                when (T.null filename) $ die "Error: could not parse filename from URL"
                (storePath, sha256) <- decodeOrDie parsePrefetch "Error: could not parse nix prefetch output"
                  =<< procOutput "nix" ["store", "prefetch-file", "--json", url]
                unless ("sha256-" `T.isPrefixOf` sha256) $
                  die ("Error: unexpected sha256 format: " <> sha256)
                addonId <- decodeOrDie parseAddonId "Error: addonId not found in manifest"
                  =<< procOutput "unzip" ["-p", storePath, "manifest.json"]
                slug <- decodeOrDie parseSlug "Error: slug not found via AMO API"
                  =<< procOutput "curl" ["-s", "https://addons.mozilla.org/api/v5/addons/addon/" <> encodeText addonId <> "/"]
                let slugKey =
                      if slug =~ ("^[a-zA-Z]([a-zA-Z-]*[a-zA-Z])?$" :: Text)
                        then slug
                        else "\"" <> slug <> "\""
                mapM_ TIO.putStrLn
                  [ slugKey <> " = {"
                  , "  addonId = \"" <> addonId <> "\";"
                  , "  slug = \"" <> slug <> "\";"
                  , "  fileId = " <> fileId <> ";"
                  , "  filename = \"" <> filename <> "\";"
                  , "  sha256 = \"" <> sha256 <> "\";"
                  , "};"
                  ]

              parsePrefetch :: Aeson.Value -> AesonTypes.Parser (Text, Text)
              parsePrefetch = Aeson.withObject "prefetch" \o ->
                (,) <$> o .: "storePath" <*> o .: "hash"

              parseAddonId :: Aeson.Value -> AesonTypes.Parser Text
              parseAddonId = Aeson.withObject "manifest" \o ->
                (o .: "browser_specific_settings" >>= Aeson.withObject "bss" \bss ->
                  bss .: "gecko" >>= Aeson.withObject "gecko" (.: "id"))
                <|>
                (o .: "applications" >>= Aeson.withObject "apps" \apps ->
                  apps .: "gecko" >>= Aeson.withObject "gecko" (.: "id"))

              parseSlug :: Aeson.Value -> AesonTypes.Parser Text
              parseSlug = Aeson.withObject "addon" (.: "slug")
            '';
          })
        ];
      };

    linux.home = config: {
      programs.firefox.configPath = "${config.xdg.configHome}/mozilla/firefox";

      home.sessionVariables.MOZ_ENABLE_WAYLAND = "1";

      home.persistence."${self.persist}" = {
        directories = [
          ".config/mozilla"
          ".local/share/mozilla"
          ".cache/mozilla/firefox"
        ];
      };
    };

    ifEnabled.linux.security.aide = {
      enabled = config: {
        nx.linux.security.aide.contentDirectoryWatches = [
          ".config/mozilla/native-messaging-hosts"
          ".mozilla/native-messaging-hosts"
        ];
        nx.linux.security.aide.excludePathsRegex = [
          "\\.config/mozilla/native-messaging-hosts/.*\\.socket"
          "\\.mozilla/native-messaging-hosts/.*\\.socket"
        ];
      };
    };

    linux.enabled =
      config:
      lib.mkMerge [
        (lib.mkIf (!(self.user.isStandalone or false)) {
          nx.linux.desktop-modules.desktop-files.entries.firefox = {
            exec = "${pkgs.systemd}/bin/systemd-run --user --collect --quiet /run/current-system/sw/bin/firefox --name firefox %U";
            name = "Firefox";
            icon = "firefox";
            validateIcon = false;
            categories = [
              "Network"
              "WebBrowser"
            ];
            mimeType = [
              "text/html"
              "text/xml"
              "application/xhtml+xml"
              "application/xml"
              "x-scheme-handler/http"
              "x-scheme-handler/https"
              "x-scheme-handler/ftp"
            ];
          };
        })
        {
          nx.linux.monitoring.journal-watcher.ignorePatterns = [
            {
              tag = "firefox";
              string = "Failed to enumerate devices of org\\.freedesktop\\.UPower.*";
              user = true;
              unitless = true;
            }
            {
              tag = "firefox";
              string = "Couldn't map window 0x[0-9a-f]+ as subsurface because its parent is not mapped\\.";
              user = true;
              unitless = true;
            }
            {
              tag = "firefox";
              string = "Error writing selection data: Error writing to file descriptor: Broken pipe";
              user = true;
              unitless = true;
            }
          ];
          nx.apt.hints = [
            "Firefox sandbox: echo 'kernel.apparmor_restrict_unprivileged_userns=0' | sudo tee /etc/sysctl.d/60-nix-userns.conf && sudo sysctl --system"
          ];
        }
      ];

    linux.integrated = config: {
      programs.firefox.package = lib.mkForce null;
      home.file."${defs.binDir}/firefox-wrapper" = {
        text = ''
          #!/bin/sh
          exec /run/current-system/sw/bin/firefox "$@"
        '';
        executable = true;
      };
      home.packages = [
        (pkgs.writeShellScriptBin "firejail-firefox-ls" ''
          exec /run/wrappers/bin/firejail --profile=firefox -- ${pkgs.coreutils}/bin/ls -l "$@"
        '')
      ];
    };

    standalone =
      {
        config,
        syncEnable,
        darkMode,
        sidebar,
        lockedPreferences,
        extraPolicies,
        extensions,
        defaultDownloadsName,
        nextdnsID,
        enableFingerprintingProtection,
        allowDNSRebinding,
        enableNova,
        ...
      }:
      let
        downloadDir = getDownloadDir config self.user.home defaultDownloadsName;
      in
      {
        programs.firefox = {
          policies = mkPolicies {
            inherit
              config
              syncEnable
              darkMode
              sidebar
              lockedPreferences
              extraPolicies
              extensions
              downloadDir
              nextdnsID
              enableFingerprintingProtection
              allowDNSRebinding
              enableNova
              ;
          };
        };
      };

    linux.standalone =
      {
        config,
        syncEnable,
        darkMode,
        sidebar,
        lockedPreferences,
        extraPolicies,
        extensions,
        defaultDownloadsName,
        profileName,
        nextdnsID,
        allowDNSRebinding,
        enableNova,
        ...
      }:
      let
        downloadDir = getDownloadDir config self.user.home defaultDownloadsName;
        hasExternalPasswordManager =
          config.nx.common.passwords.bitwarden.enable || config.nx.common.passwords.keepassxc.enable;
      in
      {
        programs.firefox = {
          package = lib.mkDefault pkgs.firefox;
          profiles.${profileName}.settings = mkPreferenceValues {
            inherit
              config
              darkMode
              downloadDir
              nextdnsID
              allowDNSRebinding
              enableNova
              hasExternalPasswordManager
              ;
          };
        };
        home.file."${defs.binDir}/firefox-wrapper" = {
          text = ''
            #!/bin/sh
            exec ${pkgs.firefox}/bin/firefox "$@"
          '';
          executable = true;
        };
      };

    linux.system =
      {
        config,
        syncEnable,
        darkMode,
        sidebar,
        lockedPreferences,
        extraPolicies,
        extensions,
        firejailXDGAllowedUserDirs,
        firejailExtraRules,
        firejailAllowHomeExec,
        defaultDownloadsName,
        nextdnsID,
        enableFingerprintingProtection,
        allowDNSRebinding,
        enableNova,
        ...
      }:
      let
        ud = config.nx.linux.xdg."user-dirs";
        home = self.user.home;
        validKeys = lib.filter (k: builtins.hasAttr k ud) firejailXDGAllowedUserDirs;
        resolvedDirs = map (k: {
          key = k;
          dir = ud.${k};
        }) validKeys;
        downloadDir = getDownloadDir config home defaultDownloadsName;
      in
      {
        programs.firefox = {
          enable = true;
          policies = mkPolicies {
            inherit
              config
              syncEnable
              darkMode
              sidebar
              lockedPreferences
              extraPolicies
              extensions
              downloadDir
              nextdnsID
              enableFingerprintingProtection
              allowDNSRebinding
              enableNova
              ;
          };
        };

        programs.firejail = {
          enable = true;
          wrappedBinaries.firefox = {
            executable = "${helpers.packageFile args pkgs.firefox "bin/firefox"}";
            profile = "${helpers.packageFile args pkgs.firejail "etc/firejail/firefox.profile"}";
            desktop = "${helpers.packageFile args pkgs.firefox "share/applications/firefox.desktop"}";
          };
        };

        assertions = [
          {
            assertion = lib.length validKeys == lib.length firejailXDGAllowedUserDirs;
            message = "nx.common.browser.firefox.firejailXDGAllowedUserDirs contains invalid user-dirs key(s)!";
          }
        ];

        environment.etc."firejail/firefox.local".text =
          let
            generalRules = [
              "dbus-user.talk org.freedesktop.portal.Desktop"
              "dbus-user.talk org.freedesktop.FileManager1"
              "env GIO_USE_PORTALS=1"
            ];
            screensaverRules = [
              "dbus-user.talk org.freedesktop.ScreenSaver"
            ];
            notificationRules = [
              "dbus-user.talk org.freedesktop.Notifications"
            ];
            luksDataDriveEnabled = self.linux.isModuleEnabled "storage.luks-data-drive";
            luksMountPoint = config.nx.linux.storage."luks-data-drive".mountpoint;
            userDirRules =
              prefix:
              (map (e: "${prefix} ${home}/${e.dir}") resolvedDirs)
              ++ lib.optionals luksDataDriveEnabled (
                map (e: "${prefix} ${luksMountPoint}/${self.host.hostname}/${home}/${e.dir}") resolvedDirs
              );
            homeExecRules = lib.optionals firejailAllowHomeExec (
              [ "ignore noexec \${HOME}" ] ++ userDirRules "noexec"
            );
          in
          lib.concatStringsSep "\n" (
            userDirRules "whitelist"
            ++ generalRules
            ++ screensaverRules
            ++ notificationRules
            ++ homeExecRules
            ++ lib.optionals (helpers.resolveFromHostOrUser config [ "hardware" "gpu" ] null == "nvidia") [
              "private-etc egl"
            ]
            ++ lib.optionals (config.nx.linux.security.yubikey.enable) [
              "ignore noinput"
              "ignore nou2f"
              "ignore private-dev"
            ]
            ++ lib.optionals (config.nx.linux.location.geoclue2.enable || config.hardware.bluetooth.enable) [
              "ignore dbus-system none"
              "dbus-system filter"
            ]
            ++ lib.optionals config.nx.linux.location.geoclue2.enable [
              "dbus-system.talk org.freedesktop.GeoClue2"
            ]
            ++ lib.optionals config.hardware.bluetooth.enable [
              "dbus-system.talk org.bluez"
            ]
            ++ firejailExtraRules
          );

        environment.systemPackages = [
          (pkgs.writeShellScriptBin "firefox-unsafe" ''
            exec ${helpers.packageFile args pkgs.firefox "bin/firefox"} "$@"
          '')
        ];
      };

    darwin.home =
      {
        config,
        syncEnable,
        darkMode,
        profileName,
        sidebar,
        lockedPreferences,
        extraPolicies,
        extensions,
        defaultDownloadsName,
        monospaceFont,
        userContentExcludedDomains,
        ...
      }:
      let
        userCSS = config.nx.common.browser.browser.final.userContentCSS;
      in
      {
        programs.firefox.package = lib.mkForce null;
        home.file."${defs.binDir}/firefox-wrapper" = {
          text = ''
            #!/bin/sh
            exec open -a Firefox "$@"
          '';
          executable = true;
        };

        home.activation."firefox-userContent-copy" = lib.mkIf (userCSS != null) (
          (self.hmLib config).dag.entryAfter [ "linkGeneration" ] ''
            run ${pkgs.writeShellScript "firefox-copy-userContent" ''
              base_dir="$HOME/Library/Application Support/Firefox/Profiles/${profileName}"
              if [[ -d "$base_dir" ]]; then
                css_dir="$base_dir/chrome"
                mkdir -p "$css_dir"
                rm -f "$css_dir/userContent.css"
                rm -f "$css_dir/userContent.css.${self.variables.home-manager-backup-extension}"
                cp "${
                  pkgs.writeText "browser-user-content.css" (mkUserContentCSS {
                    browserUserContent = userCSS;
                    userContentExcludedDomains = builtinUserContentExcludedDomains ++ userContentExcludedDomains;
                  })
                }" "$css_dir/userContent.css"
               fi
            ''} || true
          ''
        );
      };

    darwin.enabled = config: {
      nx.homebrew.casks = [ "firefox" ];
    };

    ifEnabled.linux.desktop.niri.enabled = config: {
      nx.linux.desktop.niri.autoTiler.ignoredAppIds = [ "firefox" ];
    };

    ifEnabled.linux.desktop.niri.home =
      { config, enableNiriKeybinds, ... }:
      let
        isSelectedBrowser = (self.user.settings.browser or null) == "firefox";
        dmenu = config.nx.preferences.desktop.programs.dmenu;
        browserCfg = config.nx.common.browser.browser;

        flattenBookmarks =
          prefix: bookmarks:
          lib.concatMapAttrs (
            name: value:
            let
              fullName = if prefix == "" then name else "${prefix}/${name}";
            in
            if builtins.isString value then
              { "${fullName}" = value; }
            else if builtins.isAttrs value && builtins.length (builtins.attrNames value) > 0 then
              flattenBookmarks fullName value
            else
              { }
          ) bookmarks;

        flattenedBookmarks = flattenBookmarks "" (browserCfg.final.bookmarks // firefoxSpecificBookmarks);
      in
      {
        home.file."${defs.binDir}/firefox-bookmark" = lib.mkIf (niriLauncherEffectivelyEnabled config) (
          let
            namesArgs = lib.escapeShellArgs (map (n: "+${n}") (lib.attrNames flattenedBookmarks));
            caseStatements = lib.concatStringsSep "\n" (
              lib.mapAttrsToList (
                name: url: "    ${lib.escapeShellArg "+${name}"}) firefox ${lib.escapeShellArg url} ;;"
              ) flattenedBookmarks
            );
            launcherCmd = lib.escapeShellArgs (
              helpers.runWithAbsolutePath config dmenu dmenu.dmenuCommand {
                prompt = "Bookmark: ";
                placeholder = "Select a bookmark";
                width = 80;
                lines = 15;
              }
            );
          in
          {
            text = ''
              #!/usr/bin/env bash
              selection=$(printf '%s\n' ${namesArgs} | ${launcherCmd}) || exit 0
              [ -z "$selection" ] && exit 0
              case "$selection" in
              ${caseStatements}
              esac
            '';
            executable = true;
          }
        );

        programs.niri = {
          settings = {
            binds =
              with config.lib.niri.actions;
              lib.optionalAttrs (enableNiriKeybinds && isSelectedBrowser) {
                "Mod+Ctrl+Alt+N" = {
                  action = spawn-sh "firefox";
                  hotkey-overlay.title = "Apps:Browser";
                };
              }
              // lib.optionalAttrs (niriLauncherEffectivelyEnabled config) (
                let
                  searchLauncherCmd = lib.escapeShellArgs (
                    helpers.runWithAbsolutePath config dmenu dmenu.dmenuCommand {
                      prompt = "Web Search: ";
                      placeholder = "Enter search query";
                      width = 60;
                      lines = 0;
                    }
                  );
                  engines = browserCfg.final.searchEngines;
                  defaultEngineKey =
                    if browserCfg.privacySearch then
                      if browserCfg.startpageAsPrivacySearch then "startpage" else "duckduckgo"
                    else
                      "google";
                  nonDefaultKeys = lib.sort (a: b: a < b) (
                    lib.filter (k: k != defaultEngineKey) (lib.attrNames engines)
                  );
                  orderedKeys =
                    (lib.optional (builtins.hasAttr defaultEngineKey engines) defaultEngineKey) ++ nonDefaultKeys;
                  displayName = key: "@${capitalizeFirst key}";
                  engineNamesArgs = lib.escapeShellArgs (map displayName orderedKeys);
                  engineCases = lib.concatStringsSep "\n" (
                    map (
                      key:
                      let
                        parts = lib.splitString "{}" engines.${key}.queryUrl;
                        before = builtins.elemAt parts 0;
                        after = if builtins.length parts > 1 then builtins.elemAt parts 1 else "";
                      in
                      "  ${lib.escapeShellArg (displayName key)}) url_before=${lib.escapeShellArg before} url_after=${lib.escapeShellArg after} ;;"
                    ) orderedKeys
                  );
                  engineLauncherCmd = lib.escapeShellArgs (
                    helpers.runWithAbsolutePath config dmenu dmenu.dmenuCommand {
                      prompt = "Engine: ";
                      placeholder = "Select search engine";
                      width = 40;
                      lines = builtins.length orderedKeys;
                    }
                  );
                in
                {
                  "Mod+Alt+Space" = {
                    action = spawn-sh ''
                      engine=$(printf '%s\n' ${engineNamesArgs} | ${engineLauncherCmd})
                      [ -z "$engine" ] && exit 0
                      case "$engine" in
                      ${engineCases}
                        *) exit 1 ;;
                      esac
                      query=$(echo "" | ${searchLauncherCmd})
                      [ -z "$query" ] && exit 0
                      encoded=$(printf '%s' "$query" | ${helpers.packageFile args pkgs.jq "bin/jq"} -Rr @uri)
                      firefox "$url_before$encoded$url_after"
                    '';
                    hotkey-overlay.title = "Apps:Web Search";
                  };
                  "Mod+Ctrl+Space" = {
                    action = spawn-sh "firefox-bookmark";
                    hotkey-overlay.title = "Apps:Bookmarks";
                  };
                }
              );

            window-rules = [
              {
                matches = [ { app-id = "firefox"; } ];
                open-on-workspace = "2";
                open-focused = false;
                default-column-width = {
                  proportion = 0.67;
                };
              }
            ];
          };
        };
      };
  };
}
