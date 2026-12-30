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
  kde = pkgs.kdePackages;
  gnome = pkgs;

  mkProgram =
    {
      name,
      package ? null,
      openCommand ? null,
      openFileCommand ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
    }:
    let
      nameParts = lib.splitString "." name;
      finalName = lib.last nameParts;
      finalOpenCommand = if openCommand != null then openCommand else [ finalName ];
    in
    {
      inherit
        name
        additionalPackages
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        ;
      package = package;
      openCommand = finalOpenCommand;
      openFileCommand =
        if openFileCommand != null then openFileCommand else (file: finalOpenCommand ++ [ file ]);
      desktopFile = desktopFile;
    };

  mkTerminal =
    {
      name,
      package ? null,
      openCommand ? null,
      openDirectoryCommand ? null,
      openRunCommand ? null,
      openRunPrefix ? null,
      openShellCommand ? null,
      openWithClass ? null,
      openRunWithClass ? null,
      openShellCommandWithClass ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
      execFlag ? null,
      directoryFlag ? null,
      classFlag ? null,
    }:
    let
      nameParts = lib.splitString "." name;
      finalName = lib.last nameParts;
      finalOpenCommand = if openCommand != null then openCommand else [ finalName ];
    in
    {
      inherit
        name
        package
        execFlag
        classFlag
        directoryFlag
        additionalPackages
        desktopFile
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        ;
      openCommand = finalOpenCommand;
      openDirectoryCommand =
        if openDirectoryCommand != null then
          openDirectoryCommand
        else
          (path: finalOpenCommand ++ directoryFlag path);
      openRunCommand =
        if openRunCommand != null then openRunCommand else (cmd: finalOpenCommand ++ execFlag ++ [ cmd ]);
      openRunPrefix = if openRunPrefix != null then openRunPrefix else finalOpenCommand ++ execFlag;
      openShellCommand =
        if openShellCommand != null then
          openShellCommand
        else
          (
            cmd:
            finalOpenCommand
            ++ execFlag
            ++ [
              "sh"
              "-c"
              cmd
            ]
          );
      openWithClass =
        if openWithClass != null then openWithClass else (class: finalOpenCommand ++ classFlag class);
      openRunWithClass =
        if openRunWithClass != null then
          openRunWithClass
        else
          (class: cmd: finalOpenCommand ++ classFlag class ++ execFlag ++ [ cmd ]);
      openShellCommandWithClass =
        if openShellCommandWithClass != null then
          openShellCommandWithClass
        else
          (
            class: cmd:
            finalOpenCommand
            ++ classFlag class
            ++ execFlag
            ++ [
              "sh"
              "-c"
              cmd
            ]
          );
    };

  mkKdeProgram =
    {
      name,
      package ? null,
      openCommand ? null,
      openFileCommand ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
    }:
    let
      nameParts = lib.splitString "." name;
      resolvedPackage = if package != null then package else lib.getAttrFromPath nameParts kde;
      resolvedDesktopFile =
        if desktopFile != null then desktopFile else "org.kde.${lib.last nameParts}.desktop";
    in
    mkProgram {
      inherit
        name
        openCommand
        openFileCommand
        additionalPackages
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        ;
      package = resolvedPackage;
      desktopFile = resolvedDesktopFile;
    };

  mkKdeTerminal =
    {
      name,
      package ? null,
      openCommand ? null,
      openDirectoryCommand ? null,
      openRunCommand ? null,
      openRunPrefix ? null,
      openShellCommand ? null,
      openWithClass ? null,
      openRunWithClass ? null,
      openShellCommandWithClass ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
      execFlag ? [ "-e" ],
      directoryFlag ? (
        path: [
          "--workdir"
          path
        ]
      ),
      classFlag ? (
        class: [
          "-name"
          class
        ]
      ),
    }:
    let
      nameParts = lib.splitString "." name;
      resolvedPackage = if package != null then package else lib.getAttrFromPath nameParts kde;
      resolvedDesktopFile =
        if desktopFile != null then desktopFile else "org.kde.${lib.last nameParts}.desktop";
    in
    mkTerminal {
      inherit
        name
        openCommand
        openDirectoryCommand
        openRunCommand
        openRunPrefix
        openShellCommand
        openWithClass
        openRunWithClass
        openShellCommandWithClass
        additionalPackages
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        execFlag
        directoryFlag
        classFlag
        ;
      package = resolvedPackage;
      desktopFile = resolvedDesktopFile;
    };

  mkGnomeProgram =
    {
      name,
      package ? null,
      openCommand ? null,
      openFileCommand ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
    }:
    let
      nameParts = lib.splitString "." name;
      resolvedPackage = if package != null then package else lib.getAttrFromPath nameParts gnome;
      resolvedDesktopFile =
        if desktopFile != null then desktopFile else "org.gnome.${lib.last nameParts}.desktop";
    in
    mkProgram {
      inherit
        name
        openCommand
        openFileCommand
        additionalPackages
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        ;
      package = resolvedPackage;
      desktopFile = resolvedDesktopFile;
    };

  mkGnomeTerminal =
    {
      name,
      package ? null,
      openCommand ? null,
      openDirectoryCommand ? null,
      openRunCommand ? null,
      openRunPrefix ? null,
      openShellCommand ? null,
      openWithClass ? null,
      openRunWithClass ? null,
      openShellCommandWithClass ? null,
      additionalPackages ? [ ],
      desktopFile ? null,
      dirsToPersist ? [ ],
      filesToPersist ? [ ],
      journalPatternsToIgnore ? [ ],
      journalPatternsToHighlight ? [ ],
      execFlag ? [ "--" ],
      directoryFlag ? (path: [ "--working-directory=${path}" ]),
      classFlag ? (class: [ "--class=${class}" ]),
    }:
    let
      nameParts = lib.splitString "." name;
      resolvedPackage = if package != null then package else lib.getAttrFromPath nameParts gnome;
      resolvedDesktopFile =
        if desktopFile != null then desktopFile else "org.gnome.${lib.last nameParts}.desktop";
    in
    mkTerminal {
      inherit
        name
        openCommand
        openDirectoryCommand
        openRunCommand
        openRunPrefix
        openShellCommand
        openWithClass
        openRunWithClass
        openShellCommandWithClass
        additionalPackages
        dirsToPersist
        filesToPersist
        journalPatternsToIgnore
        journalPatternsToHighlight
        execFlag
        directoryFlag
        classFlag
        ;
      package = resolvedPackage;
      desktopFile = resolvedDesktopFile;
    };

  kdePrograms = {
    wallet = mkKdeProgram {
      name = "kwallet";
      additionalPackages = [
        kde.kwalletmanager
        pkgs.gnome-keyring
        pkgs.seahorse
      ];
      dirsToPersist = [ ".local/share/kwalletd" ];
    };
    fileBrowser = mkKdeProgram {
      name = "pcmanfm";
      package = pkgs.pcmanfm;
      desktopFile = "pcmanfm.desktop";
      dirsToPersist = [
        ".config/libfm"
        ".config/pcmanfm"
      ];
      journalPatternsToIgnore = [
        {
          tag = "pcmanfm";
          string = "terminal ghostty isn't known, consider report it to LibFM developers";
          user = true;
          unitless = true;
        }
        {
          tag = "pcmanfm";
          string = "Theme parsing error: <data>:[0-9]+:[0-9]+: The style property GtkWidget:focus-padding is deprecated.*";
          user = true;
          unitless = true;
        }
        {
          tag = "pcmanfm";
          string = "Theme parsing error: <data>:[0-9]+:[0-9]+: The style property GtkWidget:focus-line-width is deprecated.*";
          user = true;
          unitless = true;
        }
        {
          tag = "pcmanfm";
          string = "gtk_menu_detach\\(\\): menu is not attached";
          user = true;
          unitless = true;
        }
        {
          tag = "pcmanfm";
          string = "gdk_window_get_device_position_double: assertion 'GDK_IS_DEVICE \\(device\\)' failed";
          user = true;
          unitless = true;
        }
        {
          tag = "pcmanfm";
          string = "gdk_wayland_window_handle_configure_popup: assertion 'impl->transient_for' failed";
          user = true;
          unitless = true;
        }
      ];
    };
    archiver = mkKdeProgram {
      name = "ark";
      dirsToPersist = [ ".local/share/ark" ];
      filesToPersist = [ ".config/arkrc" ];
      journalPatternsToIgnore = [
        {
          tag = "ark";
          string = ''Icon theme ".*" not found\.'';
          user = true;
          unitless = true;
        }
        {
          tag = "ark";
          string = ''Failed to check which JobView API is supported ".*"'';
          user = true;
          unitless = true;
        }
        {
          tag = "ark";
          string = ''Couldn't write ".*" \. Disk full\?'';
          user = true;
          unitless = true;
        }
        {
          tag = "ark";
          string = ''Couldn't write to config: ".*"'';
          user = true;
          unitless = true;
        }
        {
          tag = "ark";
          string = ''Couldn't lock global file: ".*"'';
          user = true;
          unitless = true;
        }
      ];
    };
    textEditor = mkKdeProgram {
      name = "kate";
      dirsToPersist = [
        ".config/kate"
        ".local/share/kate"
      ];
      filesToPersist = [
        ".config/katerc"
        ".config/kate-externaltoolspluginrc"
        ".config/katevirc"
      ];
    };
    advancedTextEditor = mkKdeProgram {
      name = "ghostwriter";
      dirsToPersist = [
        ".cache/ghostwriter"
        ".local/share/ghostwriter"
      ];
    };
    terminal = mkKdeTerminal {
      name = "konsole";
      filesToPersist = [ ".config/konsolerc" ];
    };
    additionalTerminal = mkKdeTerminal {
      name = "konsole";
      filesToPersist = [ ".config/konsolerc" ];
    };
    systemSettings = mkKdeProgram {
      name = "systemsettings";
      dirsToPersist = [ ".cache/systemsettings" ];
      filesToPersist = [ ".config/systemsettingsrc" ];
    };
    networkSettings = mkKdeProgram { name = "plasma-nm"; };
    imageViewer = mkKdeProgram {
      name = "gwenview";
      filesToPersist = [ ".config/gwenviewrc" ];
      journalPatternsToIgnore = [
        {
          tag = "gwenview";
          string = "Couldn't write to config: \".*\\.config/gwenviewrc\"";
          user = true;
          unitless = true;
        }
        {
          tag = "gwenview";
          string = "Couldn't write \".*\\.config/gwenviewrc\"";
          user = true;
          unitless = true;
        }
      ];
    };
    imageEditor = mkKdeProgram {
      name = "spectacle";
      filesToPersist = [ ".config/spectaclerc" ];
    };
    paintImageEditor = mkKdeProgram {
      name = "kolourpaint";
      filesToPersist = [ ".config/kolourpaintrc" ];
    };
    pdfViewer = mkKdeProgram {
      name = "okular";
      dirsToPersist = [ ".local/share/okular" ];
      filesToPersist = [ ".config/okularrc" ];
      journalPatternsToIgnore = [
        {
          tag = "okular";
          string = "Couldn't write to config: \".*\\.config/okularrc\"";
          user = true;
          unitless = true;
        }
        {
          tag = "okular";
          string = "Couldn't write \".*\\.config/okularrc\"";
          user = true;
          unitless = true;
        }
        {
          tag = "okular";
          string = "This plugin supports grabbing the mouse only for popup windows";
          user = true;
          unitless = true;
        }
      ];
    };
    videoPlayer = mkKdeProgram { name = "dragon"; };
    musicPlayer = mkKdeProgram {
      name = "elisa";
      dirsToPersist = [
        ".cache/elisa"
        ".local/share/elisa"
      ];
      filesToPersist = [ ".config/elisarc" ];
      journalPatternsToIgnore = [
        {
          tag = "elisa";
          string = "Unsupported option 'foreign_keys = ON'";
          user = true;
          unitless = true;
        }
        {
          tag = "elisa";
          string = "Unsupported option 'locking_mode = EXCLUSIVE'";
          user = true;
          unitless = true;
        }
        {
          tag = "elisa";
          string = ''Couldn't write ".*elisarc"'';
          user = true;
          unitless = true;
        }
        {
          tag = "elisa";
          string = ''Couldn't write to config: ".*elisarc"'';
          user = true;
          unitless = true;
        }
      ];
    };
    emailClient = mkKdeProgram { name = "kmail"; };
    calendar = mkKdeProgram { name = "korganizer"; };
    contacts = mkKdeProgram {
      name = "kaddressbook";
      dirsToPersist = [
        ".config/akonadi"
        ".local/share/akonadi"
      ];
      filesToPersist = [
        ".config/akonadi_contactrc"
        ".config/kaddressbookrc"
      ];
    };
    taskManager = mkKdeProgram { name = "plasma-systemmonitor"; };
    diskUsage = mkKdeProgram { name = "filelight"; };
    calculator = mkKdeProgram { name = "kcalc"; };
    clock = mkKdeProgram {
      name = "kclock";
      dirsToPersist = [ ".cache/kclock" ];
      filesToPersist = [ ".config/kclockrc" ];
    };
    webBrowser = mkKdeProgram { name = "falkon"; };
    dialog = mkKdeProgram { name = "kdialog"; };
    gitGui = mkProgram {
      name = "gitg";
      package = pkgs.gitg;
      desktopFile = "gitg.desktop";
    };
    gamesMine = mkKdeProgram { name = "kmines"; };
    gamesCards = mkKdeProgram { name = "kpat"; };
    sudoku = mkKdeProgram { name = "ksudoku"; };
  };

  gnomePrograms = {
    wallet = mkGnomeProgram {
      name = "gnome-keyring";
    };
    fileBrowser = mkGnomeProgram { name = "nautilus"; };
    archiver = mkGnomeProgram { name = "file-roller"; };
    textEditor = mkGnomeProgram { name = "gedit"; };
    advancedTextEditor = mkGnomeProgram { name = "gnome-text-editor"; };
    terminal = mkGnomeTerminal { name = "gnome-terminal"; };
    additionalTerminal = mkGnomeTerminal { name = "gnome-terminal"; };
    systemSettings = mkGnomeProgram { name = "gnome-control-center"; };
    networkSettings = mkGnomeProgram { name = "gnome-control-center"; };
    imageViewer = mkGnomeProgram { name = "eog"; };
    imageEditor = mkGnomeProgram { name = "gnome-screenshot"; };
    paintImageEditor = mkGnomeProgram { name = "drawing"; };
    pdfViewer = mkGnomeProgram { name = "evince"; };
    videoPlayer = mkGnomeProgram { name = "totem"; };
    musicPlayer = mkGnomeProgram { name = "gnome-music"; };
    emailClient = mkGnomeProgram { name = "geary"; };
    calendar = mkGnomeProgram { name = "gnome-calendar"; };
    contacts = mkGnomeProgram { name = "gnome-contacts"; };
    taskManager = mkGnomeProgram { name = "gnome-system-monitor"; };
    diskUsage = mkGnomeProgram { name = "baobab"; };
    calculator = mkGnomeProgram { name = "gnome-calculator"; };
    clock = mkGnomeProgram { name = "gnome-clocks"; };
    webBrowser = mkGnomeProgram { name = "epiphany"; };
    dialog = mkGnomeProgram { name = "zenity"; };
    gitGui = mkProgram {
      name = "gitg";
      package = pkgs.gitg;
      desktopFile = "gitg.desktop";
    };
    gamesMine = mkGnomeProgram { name = "gnome-mines"; };
    gamesCards = mkGnomeProgram { name = "aisleriot"; };
    sudoku = mkGnomeProgram { name = "gnome-sudoku"; };
  };

  sharedPrograms = {
    drawingProgram = mkProgram {
      name = "gimp";
      package = pkgs.gimp;
      desktopFile = "gimp.desktop";
      dirsToPersist = [
        ".cache/gimp"
        ".config/GIMP"
      ];
    };
  };

  desktopPreference = helpers.getDesktopPreference self;
  isKDE = desktopPreference == "kde";
  isGnome = desktopPreference == "gnome";
  isPlasmaDesktop = helpers.getDesktop self == "kde";
  isGnomeDesktop = helpers.getDesktop self == "gnome";
  isFullDesktop = isPlasmaDesktop || isGnomeDesktop;

  selectedPrograms =
    (
      if isKDE then
        kdePrograms
      else if isGnome then
        gnomePrograms
      else
        gnomePrograms
    )
    // sharedPrograms;

  desktopGschemas =
    pkgs.runCommand "nx-desktop-gschemas"
      {
        nativeBuildInputs = [ pkgs.glib.dev ];
      }
      ''
        mkdir -p $out/share/glib-2.0/schemas
        cp ${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/*/glib-2.0/schemas/*.xml $out/share/glib-2.0/schemas/
        cp ${pkgs.gtk3}/share/gsettings-schemas/*/glib-2.0/schemas/*.xml $out/share/glib-2.0/schemas/
        cp ${pkgs.gtk4}/share/gsettings-schemas/*/glib-2.0/schemas/*.xml $out/share/glib-2.0/schemas/
        glib-compile-schemas $out/share/glib-2.0/schemas
      '';
in
{
  name = "programs";

  group = "desktop-modules";
  input = "linux";

  submodules = {
    linux.gnome.keyring = true;
  };

  assertions = [
    {
      assertion = (self.user.isStandalone or false) || (self.isModuleEnabled "desktop-modules.programs");
      message = "Home desktop-modules.programs requires system desktop-modules.programs to be enabled (unless standalone)!";
    }
  ];

  settings = {
    additionalPackages = [
      pkgs.xdg-desktop-portal
      pkgs.libnotify
    ];
    additionalKDEPackages = [
      kde.qttools
      kde.xdg-desktop-portal-kde
      kde.kcmutils
    ];
    additionalGnomePackages = [
      gnome.xdg-desktop-portal-gnome
      gnome.xdg-desktop-portal-gtk
    ];
    additionalPrograms = [
      pkgs.easytag
      pkgs.popsicle
      (
        if self.user.isStandalone then
          pkgs.writeShellScriptBin "cheese" ''
            if [[ ! -x /snap/bin/cheese ]]; then
              echo "cheese is not installed. Install it with: sudo snap install cheese" >&2
              exit 1
            fi
            exec /snap/bin/cheese "$@"
          ''
        else
          pkgs.cheese
      )
    ];
    additionalDirsToPersist = [
      ".cache/easytag"
      ".config/easytag"
    ];
    additionalFilesToPersist = [ ];
    additionalKDEDirsToPersist = [
      ".local/share/kactivitymanagerd"
      ".local/share/RecentDocuments"
      ".local/share/kscreen"
      ".cache/KDE"
      ".local/share/baloo"
      ".local/share/kwrite"
    ];
    additionalKDEFilesToPersist = [
      ".config/kglobalshortcutsrc"
      ".config/kwinrc"
      ".config/plasmarc"
      ".config/kcminputrc"
      ".config/kscreenlockerrc"
      ".config/kwriterc"
    ];
    additionalGnomeDirsToPersist = [ ];
    additionalGnomeFilesToPersist = [ ];
    installGames = false;
    installSystemSettings = false;
    additionalIconThemes = [ ];
  };

  module = {
    linux.enabled =
      config:
      let
        prefs = config.nx.preferences.desktop.programs;
        getProgramIgnorePatterns =
          program: if program != null then (program.journalPatternsToIgnore or [ ]) else [ ];
        getProgramHighlightPatterns =
          program: if program != null then (program.journalPatternsToHighlight or [ ]) else [ ];

        allIgnorePatterns =
          (getProgramIgnorePatterns prefs.wallet)
          ++ (getProgramIgnorePatterns prefs.fileBrowser)
          ++ (getProgramIgnorePatterns prefs.archiver)
          ++ (getProgramIgnorePatterns prefs.textEditor)
          ++ (getProgramIgnorePatterns prefs.advancedTextEditor)
          ++ (getProgramIgnorePatterns prefs.terminal)
          ++ (getProgramIgnorePatterns prefs.additionalTerminal)
          ++ (getProgramIgnorePatterns prefs.systemSettings)
          ++ (getProgramIgnorePatterns prefs.networkSettings)
          ++ (getProgramIgnorePatterns prefs.imageViewer)
          ++ (getProgramIgnorePatterns prefs.imageEditor)
          ++ (getProgramIgnorePatterns prefs.paintImageEditor)
          ++ (getProgramIgnorePatterns prefs.pdfViewer)
          ++ (getProgramIgnorePatterns prefs.videoPlayer)
          ++ (getProgramIgnorePatterns prefs.musicPlayer)
          ++ (getProgramIgnorePatterns prefs.emailClient)
          ++ (getProgramIgnorePatterns prefs.calendar)
          ++ (getProgramIgnorePatterns prefs.contacts)
          ++ (getProgramIgnorePatterns prefs.taskManager)
          ++ (getProgramIgnorePatterns prefs.diskUsage)
          ++ (getProgramIgnorePatterns prefs.calculator)
          ++ (getProgramIgnorePatterns prefs.clock)
          ++ (getProgramIgnorePatterns prefs.webBrowser)
          ++ (getProgramIgnorePatterns prefs.dialog)
          ++ (getProgramIgnorePatterns prefs.gitGui)
          ++ (getProgramIgnorePatterns prefs.drawingProgram);

        allHighlightPatterns =
          (getProgramHighlightPatterns prefs.wallet)
          ++ (getProgramHighlightPatterns prefs.fileBrowser)
          ++ (getProgramHighlightPatterns prefs.archiver)
          ++ (getProgramHighlightPatterns prefs.textEditor)
          ++ (getProgramHighlightPatterns prefs.advancedTextEditor)
          ++ (getProgramHighlightPatterns prefs.terminal)
          ++ (getProgramHighlightPatterns prefs.additionalTerminal)
          ++ (getProgramHighlightPatterns prefs.systemSettings)
          ++ (getProgramHighlightPatterns prefs.networkSettings)
          ++ (getProgramHighlightPatterns prefs.imageViewer)
          ++ (getProgramHighlightPatterns prefs.imageEditor)
          ++ (getProgramHighlightPatterns prefs.paintImageEditor)
          ++ (getProgramHighlightPatterns prefs.pdfViewer)
          ++ (getProgramHighlightPatterns prefs.videoPlayer)
          ++ (getProgramHighlightPatterns prefs.musicPlayer)
          ++ (getProgramHighlightPatterns prefs.emailClient)
          ++ (getProgramHighlightPatterns prefs.calendar)
          ++ (getProgramHighlightPatterns prefs.contacts)
          ++ (getProgramHighlightPatterns prefs.taskManager)
          ++ (getProgramHighlightPatterns prefs.diskUsage)
          ++ (getProgramHighlightPatterns prefs.calculator)
          ++ (getProgramHighlightPatterns prefs.clock)
          ++ (getProgramHighlightPatterns prefs.webBrowser)
          ++ (getProgramHighlightPatterns prefs.dialog)
          ++ (getProgramHighlightPatterns prefs.gitGui)
          ++ (getProgramHighlightPatterns prefs.drawingProgram);
      in
      {
        nx.apt.hints = [ "Install cheese via snap: sudo snap install cheese" ];

        nx.linux.monitoring.journal-watcher.ignorePatterns = allIgnorePatterns ++ [
          {
            tag = "xdg-desktop-portal-gtk";
            string = "Could not init tracker3 search engine: The name is not activatable";
            unitless = true;
            user = true;
          }
          {
            string = "^object_ref: assertion '!object_already_finalized' failed$";
            unitless = true;
            user = true;
          }
          {
            tag = "ksecretd";
            string = "Using kwallet without parent window!";
            user = true;
            unitless = true;
          }
          {
            string = "Backend call failed: Could not activate remote peer 'org\\.freedesktop\\.impl\\.portal\\.desktop\\.kwallet': unit failed";
            user = true;
            unitless = true;
          }
        ];
        nx.linux.monitoring.journal-watcher.highlightPatterns = allHighlightPatterns;

        nx.preferences.desktop.programs = {
          wallet = lib.mkDefault selectedPrograms.wallet;
          fileBrowser = lib.mkDefault selectedPrograms.fileBrowser;
          archiver = lib.mkDefault selectedPrograms.archiver;
          textEditor = lib.mkDefault selectedPrograms.textEditor;
          advancedTextEditor = lib.mkDefault selectedPrograms.advancedTextEditor;
          terminal = lib.mkDefault selectedPrograms.terminal;
          additionalTerminal = lib.mkDefault selectedPrograms.additionalTerminal;
          systemSettings = lib.mkDefault selectedPrograms.systemSettings;
          networkSettings = lib.mkDefault selectedPrograms.networkSettings;
          imageViewer = lib.mkDefault selectedPrograms.imageViewer;
          imageEditor = lib.mkDefault selectedPrograms.imageEditor;
          paintImageEditor = lib.mkDefault selectedPrograms.paintImageEditor;
          pdfViewer = lib.mkDefault selectedPrograms.pdfViewer;
          videoPlayer = lib.mkDefault selectedPrograms.videoPlayer;
          musicPlayer = lib.mkDefault selectedPrograms.musicPlayer;
          emailClient = lib.mkDefault selectedPrograms.emailClient;
          calendar = lib.mkDefault selectedPrograms.calendar;
          contacts = lib.mkDefault selectedPrograms.contacts;
          taskManager = lib.mkDefault selectedPrograms.taskManager;
          diskUsage = lib.mkDefault selectedPrograms.diskUsage;
          calculator = lib.mkDefault selectedPrograms.calculator;
          clock = lib.mkDefault selectedPrograms.clock;
          webBrowser = lib.mkDefault selectedPrograms.webBrowser;
          dialog = lib.mkDefault selectedPrograms.dialog;
          gitGui = lib.mkDefault selectedPrograms.gitGui;
          drawingProgram = lib.mkDefault selectedPrograms.drawingProgram;
        };
      };

    home =
      config:
      let
        prefs = config.nx.preferences.desktop.programs;

        iconThemeString = config.nx.preferences.theme.icons.primary;
        iconThemePackageName = lib.head (lib.splitString "/" iconThemeString);
        iconThemePackage = lib.getAttr iconThemePackageName pkgs;
        iconThemeName = lib.head (lib.tail (lib.splitString "/" iconThemeString));

        fallbackIconThemeString = config.nx.preferences.theme.icons.fallback;
        fallbackIconThemePackageName = lib.head (lib.splitString "/" fallbackIconThemeString);
        fallbackIconThemePackage = lib.getAttr fallbackIconThemePackageName pkgs;

        getProgramPackages =
          program:
          if program != null && program.package != null then
            [ program.package ] ++ (program.additionalPackages or [ ])
          else
            [ ];

        gamePackages =
          (getProgramPackages selectedPrograms.gamesMine)
          ++ (getProgramPackages selectedPrograms.gamesCards)
          ++ (getProgramPackages selectedPrograms.sudoku);

      in
      {
        home.packages =
          (getProgramPackages prefs.wallet)
          ++ (getProgramPackages prefs.dialog)
          ++ (getProgramPackages prefs.fileBrowser)
          ++ (getProgramPackages prefs.archiver)
          ++ (getProgramPackages prefs.textEditor)
          ++ (getProgramPackages prefs.advancedTextEditor)
          ++ (getProgramPackages prefs.terminal)
          ++ (getProgramPackages prefs.additionalTerminal)
          ++ (lib.optionals self.settings.installSystemSettings (getProgramPackages prefs.systemSettings))
          ++ (lib.optionals self.settings.installSystemSettings (getProgramPackages prefs.networkSettings))
          ++ (getProgramPackages prefs.imageViewer)
          ++ (getProgramPackages prefs.imageEditor)
          ++ (getProgramPackages prefs.paintImageEditor)
          ++ (getProgramPackages prefs.pdfViewer)
          ++ (getProgramPackages prefs.videoPlayer)
          ++ (getProgramPackages prefs.musicPlayer)
          ++ (getProgramPackages prefs.emailClient)
          ++ (getProgramPackages prefs.calendar)
          ++ (getProgramPackages prefs.contacts)
          ++ (getProgramPackages prefs.taskManager)
          ++ (getProgramPackages prefs.diskUsage)
          ++ (getProgramPackages prefs.calculator)
          ++ (getProgramPackages prefs.clock)
          ++ (getProgramPackages prefs.webBrowser)
          ++ (getProgramPackages prefs.gitGui)
          ++ (getProgramPackages prefs.drawingProgram)
          ++ (getProgramPackages prefs.officeSuite)
          ++ (lib.optionals self.settings.installGames gamePackages)
          ++ self.settings.additionalPackages
          ++ self.settings.additionalPrograms
          ++ self.settings.additionalIconThemes
          ++ [
            iconThemePackage
            fallbackIconThemePackage
          ]
          ++ (if isKDE then self.settings.additionalKDEPackages else [ ])
          ++ (if isGnome then self.settings.additionalGnomePackages else [ ])
          ++ config.nx.preferences.desktop.additionalPrograms;

        gtk.iconTheme = lib.mkForce {
          name = iconThemeName;
          package = iconThemePackage;
        };

        services.gnome-keyring.enable = lib.mkForce isGnome;

        xdg.mimeApps = {
          enable = true;
          defaultApplications = {
            "image/jpeg" = prefs.imageViewer.desktopFile;
            "image/jpg" = prefs.imageViewer.desktopFile;
            "image/png" = prefs.imageViewer.desktopFile;
            "image/gif" = prefs.imageViewer.desktopFile;
            "image/webp" = prefs.imageViewer.desktopFile;
            "image/bmp" = prefs.imageViewer.desktopFile;
            "image/tiff" = prefs.imageViewer.desktopFile;
            "image/svg+xml" = prefs.imageViewer.desktopFile;
            "image/avif" = prefs.imageViewer.desktopFile;
            "image/heic" = prefs.imageViewer.desktopFile;
            "image/heif" = prefs.imageViewer.desktopFile;

            "application/pdf" = prefs.pdfViewer.desktopFile;

            "video/mp4" = prefs.videoPlayer.desktopFile;
            "video/avi" = prefs.videoPlayer.desktopFile;
            "video/mkv" = prefs.videoPlayer.desktopFile;
            "video/webm" = prefs.videoPlayer.desktopFile;
            "video/x-msvideo" = prefs.videoPlayer.desktopFile;
            "video/quicktime" = prefs.videoPlayer.desktopFile;
            "video/x-matroska" = prefs.videoPlayer.desktopFile;
            "video/ogg" = prefs.videoPlayer.desktopFile;
            "video/x-ms-wmv" = prefs.videoPlayer.desktopFile;
            "video/3gpp" = prefs.videoPlayer.desktopFile;
            "video/x-flv" = prefs.videoPlayer.desktopFile;

            "audio/mpeg" = prefs.musicPlayer.desktopFile;
            "audio/mp3" = prefs.musicPlayer.desktopFile;
            "audio/ogg" = prefs.musicPlayer.desktopFile;
            "audio/flac" = prefs.musicPlayer.desktopFile;
            "audio/wav" = prefs.musicPlayer.desktopFile;
            "audio/aac" = prefs.musicPlayer.desktopFile;
            "audio/mp4" = prefs.musicPlayer.desktopFile;
            "audio/x-m4a" = prefs.musicPlayer.desktopFile;
            "audio/opus" = prefs.musicPlayer.desktopFile;
            "audio/x-flac" = prefs.musicPlayer.desktopFile;
            "audio/x-wav" = prefs.musicPlayer.desktopFile;
            "audio/vnd.wave" = prefs.musicPlayer.desktopFile;

            "application/zip" = prefs.archiver.desktopFile;
            "application/x-rar-compressed" = prefs.archiver.desktopFile;
            "application/x-tar" = prefs.archiver.desktopFile;
            "application/gzip" = prefs.archiver.desktopFile;
            "application/x-7z-compressed" = prefs.archiver.desktopFile;
            "application/x-bzip2" = prefs.archiver.desktopFile;
            "application/x-xz" = prefs.archiver.desktopFile;
            "application/x-lzma" = prefs.archiver.desktopFile;
            "application/x-zstd" = prefs.archiver.desktopFile;
            "application/x-compressed-tar" = prefs.archiver.desktopFile;
            "application/x-bzip-compressed-tar" = prefs.archiver.desktopFile;
            "application/x-xz-compressed-tar" = prefs.archiver.desktopFile;

            "text/plain" = prefs.textEditor.desktopFile;
            "text/csv" = prefs.textEditor.desktopFile;
            "text/xml" = prefs.textEditor.desktopFile;
            "text/markdown" = prefs.advancedTextEditor.desktopFile;
            "application/x-shellscript" = prefs.textEditor.desktopFile;
            "application/json" = prefs.advancedTextEditor.desktopFile;

            "inode/directory" = prefs.fileBrowser.desktopFile;

            "text/html" = prefs.webBrowser.desktopFile;
            "application/xhtml+xml" = prefs.webBrowser.desktopFile;
            "x-scheme-handler/http" = prefs.webBrowser.desktopFile;
            "x-scheme-handler/https" = prefs.webBrowser.desktopFile;
            "x-scheme-handler/ftp" = prefs.webBrowser.desktopFile;
            "x-scheme-handler/chrome" = prefs.webBrowser.desktopFile;
            "application/x-extension-htm" = prefs.webBrowser.desktopFile;
            "application/x-extension-html" = prefs.webBrowser.desktopFile;
            "application/x-extension-shtml" = prefs.webBrowser.desktopFile;
            "application/x-extension-xhtml" = prefs.webBrowser.desktopFile;
            "application/x-extension-xht" = prefs.webBrowser.desktopFile;
          }
          // lib.optionalAttrs (prefs.emailClient != null) {
            "x-scheme-handler/mailto" = prefs.emailClient.desktopFile;
            "message/rfc822" = prefs.emailClient.desktopFile;
          }
          // lib.optionalAttrs (prefs.calendar != null) {
            "text/calendar" = prefs.calendar.desktopFile;
            "x-scheme-handler/webcal" = prefs.calendar.desktopFile;
          }
          // lib.optionalAttrs (prefs.contacts != null) {
            "text/vcard" = prefs.contacts.desktopFile;
            "text/x-vcard" = prefs.contacts.desktopFile;
          }
          // lib.optionalAttrs (prefs.officeSuite != null) {
            "application/vnd.oasis.opendocument.text" = prefs.officeSuite.desktopFile;
            "application/vnd.oasis.opendocument.spreadsheet" = prefs.officeSuite.desktopFile;
            "application/vnd.oasis.opendocument.presentation" = prefs.officeSuite.desktopFile;
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document" =
              prefs.officeSuite.desktopFile;
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" = prefs.officeSuite.desktopFile;
            "application/vnd.openxmlformats-officedocument.presentationml.presentation" =
              prefs.officeSuite.desktopFile;
            "application/msword" = prefs.officeSuite.desktopFile;
            "application/vnd.ms-excel" = prefs.officeSuite.desktopFile;
            "application/vnd.ms-powerpoint" = prefs.officeSuite.desktopFile;
          };
        };

        xdg.configFile = {
          "menus/applications.menu".text = ''
            <!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN"
             "http://www.freedesktop.org/standards/menu-spec/1.0/menu.dtd">
            <Menu>
              <Name>Applications</Name>
              <Directory>applications.directory</Directory>

              <AppDir>/etc/profiles/per-user/${config.home.username}/share/applications</AppDir>
              <AppDir>/run/current-system/sw/share/applications</AppDir>
              ${lib.optionalString config.nx.linux.software.flatpak.enable ''
                <AppDir>${self.user.home}/.local/share/flatpak/exports/share/applications</AppDir>
                <AppDir>/var/lib/flatpak/exports/share/applications</AppDir>''}

              <Include>
                <All/>
              </Include>
            </Menu>
          '';
        }
        // lib.optionalAttrs isKDE {
          "kdeglobals".text = ''
            [General]
            TerminalApplication=${
              lib.concatStringsSep " " (
                helpers.runWithAbsolutePath config prefs.additionalTerminal prefs.additionalTerminal.openCommand [ ]
              )
            }
            TerminalService=${prefs.additionalTerminal.desktopFile}
          '';
        };

        xdg.portal = lib.mkIf (self.user.isStandalone or false) {
          enable = true;
          extraPortals = [
            pkgs.xdg-desktop-portal-gtk
            pkgs.xdg-desktop-portal-gnome
          ]
          ++ (lib.optionals isKDE [
            pkgs.kdePackages.xdg-desktop-portal-kde
          ]);
          config = {
            common = {
              default =
                if isPlasmaDesktop then
                  [ "kde" ]
                else if isGnomeDesktop then
                  [ "gnome" ]
                else if isKDE then
                  [ "kde" ]
                else
                  [ "gtk" ];
              "org.freedesktop.impl.portal.Secret" =
                if isPlasmaDesktop then
                  [ "kde" ]
                else if isGnomeDesktop then
                  [ "gnome" ]
                else if isKDE then
                  [ "kde" ]
                else
                  [ "gnome" ];
              "org.freedesktop.impl.portal.Location" = "gtk";
            }
            // lib.optionalAttrs (!isFullDesktop) {
              "org.freedesktop.impl.portal.Access" = "gtk";
              "org.freedesktop.impl.portal.Settings" = "gtk";
              "org.freedesktop.impl.portal.ScreenCast" = "gnome";
              "org.freedesktop.impl.portal.FileChooser" = "gtk";
            };
          };
        };

        home.persistence."${self.persist}" =
          let
            getProgramDirs = program: if program != null then (program.dirsToPersist or [ ]) else [ ];
            getProgramFiles = program: if program != null then (program.filesToPersist or [ ]) else [ ];

            allProgramDirs =
              (getProgramDirs prefs.wallet)
              ++ (getProgramDirs prefs.fileBrowser)
              ++ (getProgramDirs prefs.archiver)
              ++ (getProgramDirs prefs.textEditor)
              ++ (getProgramDirs prefs.advancedTextEditor)
              ++ (getProgramDirs prefs.terminal)
              ++ (getProgramDirs prefs.additionalTerminal)
              ++ (lib.optionals self.settings.installSystemSettings (getProgramDirs prefs.systemSettings))
              ++ (getProgramDirs prefs.imageViewer)
              ++ (getProgramDirs prefs.imageEditor)
              ++ (getProgramDirs prefs.paintImageEditor)
              ++ (getProgramDirs prefs.pdfViewer)
              ++ (getProgramDirs prefs.videoPlayer)
              ++ (getProgramDirs prefs.musicPlayer)
              ++ (getProgramDirs prefs.emailClient)
              ++ (getProgramDirs prefs.calendar)
              ++ (getProgramDirs prefs.contacts)
              ++ (getProgramDirs prefs.taskManager)
              ++ (getProgramDirs prefs.diskUsage)
              ++ (getProgramDirs prefs.calculator)
              ++ (getProgramDirs prefs.clock)
              ++ (getProgramDirs prefs.webBrowser)
              ++ (getProgramDirs prefs.gitGui)
              ++ (getProgramDirs prefs.drawingProgram)
              ++ (getProgramDirs prefs.officeSuite);

            allProgramFiles =
              (getProgramFiles prefs.wallet)
              ++ (getProgramFiles prefs.fileBrowser)
              ++ (getProgramFiles prefs.archiver)
              ++ (getProgramFiles prefs.textEditor)
              ++ (getProgramFiles prefs.advancedTextEditor)
              ++ (getProgramFiles prefs.terminal)
              ++ (getProgramFiles prefs.additionalTerminal)
              ++ (lib.optionals self.settings.installSystemSettings (getProgramFiles prefs.systemSettings))
              ++ (getProgramFiles prefs.imageViewer)
              ++ (getProgramFiles prefs.imageEditor)
              ++ (getProgramFiles prefs.paintImageEditor)
              ++ (getProgramFiles prefs.pdfViewer)
              ++ (getProgramFiles prefs.videoPlayer)
              ++ (getProgramFiles prefs.musicPlayer)
              ++ (getProgramFiles prefs.emailClient)
              ++ (getProgramFiles prefs.calendar)
              ++ (getProgramFiles prefs.contacts)
              ++ (getProgramFiles prefs.taskManager)
              ++ (getProgramFiles prefs.diskUsage)
              ++ (getProgramFiles prefs.calculator)
              ++ (getProgramFiles prefs.clock)
              ++ (getProgramFiles prefs.webBrowser)
              ++ (getProgramFiles prefs.gitGui)
              ++ (getProgramFiles prefs.drawingProgram)
              ++ (getProgramFiles prefs.officeSuite);
          in
          {
            directories = [
              ".config/dconf"
              ".local/share/applications"
              ".config/libaccounts-glib"
              ".config/htop"
              ".config/btop"
              ".config/pulse"
            ]
            ++ allProgramDirs
            ++ self.settings.additionalDirsToPersist
            ++ (if isKDE then self.settings.additionalKDEDirsToPersist else [ ])
            ++ (if isGnome then self.settings.additionalGnomeDirsToPersist else [ ]);

            files = [
              ".local/share/user-places.xbel"
            ]
            ++ allProgramFiles
            ++ self.settings.additionalFilesToPersist
            ++ (if isKDE then self.settings.additionalKDEFilesToPersist else [ ])
            ++ (if isGnome then self.settings.additionalGnomeFilesToPersist else [ ]);
          };

        home.file.".config/kwalletrc".text =
          if isPlasmaDesktop then
            ''
              [Wallet]
              First Use=false
            ''
          else
            ''
              [Wallet]
              Enabled=false
            '';
      };

    linux.system = config: {
      services.gnome.gnome-keyring.enable = lib.mkForce isGnome;

      programs.dconf.enable = true;

      environment.sessionVariables.GSETTINGS_SCHEMA_DIR = "${desktopGschemas}/share/glib-2.0/schemas";

      xdg.portal = {
        enable = true;
        extraPortals =
          with pkgs;
          [
            xdg-desktop-portal-gtk
            xdg-desktop-portal-gnome
          ]
          ++ lib.optionals isKDE [
            kdePackages.xdg-desktop-portal-kde
          ];
        config = {
          common = {
            default =
              if isPlasmaDesktop then
                [ "kde" ]
              else if isGnomeDesktop then
                [ "gnome" ]
              else if isKDE then
                [ "kde" ]
              else
                [ "gtk" ];
            "org.freedesktop.impl.portal.Secret" =
              if isPlasmaDesktop then
                [ "kwallet" ]
              else if isGnomeDesktop then
                [ "gnome-keyring" ]
              else if isKDE then
                [ "kwallet" ]
              else
                [ "gnome-keyring" ];
            "org.freedesktop.impl.portal.Location" = "gtk";
          }
          // lib.optionalAttrs (!isFullDesktop) {
            "org.freedesktop.impl.portal.Access" = "gtk";
            "org.freedesktop.impl.portal.Settings" = "gtk";
            "org.freedesktop.impl.portal.ScreenCast" = "gnome";
            "org.freedesktop.impl.portal.FileChooser" = "gtk";
          };
        };
      };
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri = {
        settings = {
          window-rules = [
            {
              matches = [
                {
                  app-id = "org.kde.kwalletmanager";
                }
              ];
              default-column-width = {
                proportion = 0.5;
              };
            }
          ];
        };
      };
    };
  };
}
