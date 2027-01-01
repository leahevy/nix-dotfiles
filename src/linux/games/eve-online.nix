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
  icon = pkgs.fetchurl {
    url = "https://upload.wikimedia.org/wikipedia/commons/3/36/EVEOnlineLogo.png?download";
    name = "eve-online-logo.png";
    hash = "sha256-xri0sUDhvIoyyHCTw8hQRGxAKkVr8q1kX3RAi9Mpxwg=";
  };
  iconSync =
    pkgs.runCommand "eve-online-sync-icon.png"
      {
        nativeBuildInputs = [ pkgs.imagemagick ];
      }
      ''
        dims=$(${lib.getExe' pkgs.imagemagick "convert"} ${icon} -format "%wx%h" info:)
        imgW=$(printf '%s' "$dims" | cut -dx -f1)
        imgH=$(printf '%s' "$dims" | cut -dx -f2)
        halfH=$(( imgH / 2 ))
        ${lib.getExe' pkgs.imagemagick "convert"} \
          ${icon} \
          \( -background '#1a1a2e' \
             -fill '#FF0000' \
             -font "${helpers.packageFile args pkgs.hack-font "share/fonts/truetype/Hack-Regular.ttf"}" \
             -pointsize 300 \
             label:'SYNC' \
             -filter Lanczos \
             -resize "$imgW"x"$halfH"! \) \
          -gravity South -composite \
          $out
      '';
in
{
  name = "eve-online";
  description = "EVE Online suite with all related modules and settings";

  group = "games";
  input = "linux";

  submodules = {
    linux.games = {
      mangohud = true;
      eve-lens = true;
      eve-rift = true;
      eve-settings-manager = true;
      eve-pyfa = true;
      eve-preview-manager = helpers.getDesktop self != "niri";
      umu = true;
    };
  };

  options = {
    prefixPath = lib.mkOption {
      type = lib.types.str;
      default = "~/.local/share/eve-prefix";
      description = "WINEPREFIX path. Leading ~ is expanded to the user home directory.";
    };
    launcherDownloadUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://launcher.ccpgames.com/eve-online/release/win32/x64/eve-online-latest+Setup.exe";
      description = "Download URL for the EVE Online installer exe.";
    };
    launcherHash = lib.mkOption {
      type = lib.types.str;
      default = "sha256-YBQ8zZNPIsqgClL3mPCkqPYMW8+wYlvwcurqVo9d/LQ=";
      description = "SHA256 hash of the EVE Online installer exe.";
    };
    usePinnedProtonGE = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Use a pinned nixpkgs revision for proton-ge-bin instead of the flake nixpkgs.";
    };
    pinnedNixpkgsProtonGERev = lib.mkOption {
      type = lib.types.str;
      default = "1b2b640957b2ac357ee27ffec0dced59b6578763";
      description = "nixpkgs git revision to fetch proton-ge-bin from when usePinnedProtonGE is true.";
    };
    pinnedNixpkgsProtonGEHash = lib.mkOption {
      type = lib.types.str;
      default = "14dqsz1z3l48q2cmng4rp7191p11vavxky2534kla4hq6ml19097";
      description = "SHA256 hash of the pinned nixpkgs tarball.";
    };
    mainCharacterId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Main EVE Online character ID.";
    };
    eveDataPath = lib.mkOption {
      type = lib.types.str;
      default = "Fenris Creations/EVE";
      description = "Path to EVE shared cache directory relative to drive_c inside the Wine prefix.";
    };
    eveLogsPath = lib.mkOption {
      type = lib.types.str;
      default = "users/steamuser/Documents/EVE/logs";
      description = "Path to EVE game logs directory relative to drive_c inside the Wine prefix.";
    };
    eveLauncherLogsPath = lib.mkOption {
      type = lib.types.str;
      default = "users/steamuser/AppData/Roaming/EVE Online/logs";
      description = "Path to EVE launcher logs directory relative to drive_c inside the Wine prefix.";
    };
    eveSettingsPath = lib.mkOption {
      type = lib.types.str;
      default = "users/steamuser/AppData/Local/CCP/EVE";
      description = "Path to EVE settings parent directory relative to drive_c inside the Wine prefix.";
    };
    eveSettingsDirName = lib.mkOption {
      type = lib.types.str;
      default = "c_fenris_creations_eve_tq_tranquility";
      description = "Name of the per-server settings subdirectory inside eveSettingsPath.";
    };
    eveSettingsProfile = lib.mkOption {
      type = lib.types.str;
      default = "Default";
      description = "EVE settings profile name used as the settings_<profile> subdirectory.";
    };
    mainAccountId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Main EVE Online account ID used for settings sync.";
    };
    characterDesktopMappings = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      default = { };
      description = "Character names mapped to workspace numbers, matched against EVE - <name> window titles.";
    };
    autostart = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Autostart EVE Online launcher on login, skipping launch if not yet installed.";
    };
    keepAwake = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Suppress swayidle lock and monitor-off timeouts while EVE Online is focused.";
    };
    applyProtonSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Inject Proton sync settings into the launcher environment.";
    };
    applyDXVKSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Inject DXVK settings into the launcher environment.";
    };
    fpsLimit = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = 60;
      description = "MangoHud FPS cap injected into the launcher environment. Set to null to disable.";
    };
    showMangoHud = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show the MangoHud overlay instead of running it hidden.";
    };
    autoSync = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run settings sync automatically after the launcher exits normally.";
    };
    syncOnStart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Run settings sync before launch if EVE is already installed.";
    };
    backupCount = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = "Maximum backups to keep per namespace (before-, after-, manual-).";
    };
  };

  module = {
    ifEnabled.linux.desktop.niri.linux.enabled =
      config:
      let
        eveOpts = config.nx.linux.games.eve-online;
        mappings = eveOpts.characterDesktopMappings;
      in
      {
        nx.linux.desktop.niri.autostartProgramsDirect = lib.optionals eveOpts.autostart [
          "eve-online-ifinstalled"
        ];
        nx.linux.desktop-modules.swaynotificationcenter.dndAppIds = [ "steam_app_8500" ];
        nx.linux.desktop-modules.swayidle.noLockAppIds = lib.mkIf eveOpts.keepAwake [ "steam_app_8500" ];
        nx.linux.desktop.niri.protectedAppIds = [ "steam_app_8500" ];
        nx.linux.desktop.niri.lateWindowRules = [
          {
            match = {
              app-id = "steam_app_8500";
              title = "EVE Launcher";
            };
            apply.workspace = "4";
          }
          {
            match = {
              app-id = "steam_app_8500";
              title = "EVE";
            };
            apply.workspace = "4";
          }
        ]
        ++ lib.mapAttrsToList (name: ws: {
          match = {
            app-id = "steam_app_8500";
            title = "EVE - ${name}";
          };
          apply.workspace = toString ws;
          reapply = true;
        }) mappings
        ++ [
          {
            match.app-id = "steam_app_8500";
            apply.workspace = "4";
          }
        ];
      };

    ifEnabled.linux.desktop.niri.home =
      config:
      let
        niriBin =
          if self.user.isStandalone then
            pkgs.writeShellScriptBin "niri" ''exec /usr/bin/niri "$@"''
          else
            pkgs.niri;
        eveCharCycleScript =
          pkgs.writers.writePython3 "eve-char-cycle"
            {
              flakeIgnore = [ "E501" ];
            }
            ''
              import json
              import subprocess
              import sys

              NIRI = "${niriBin}/bin/niri"


              def focus_window(wid):
                  subprocess.run([NIRI, "msg", "action", "focus-window", "--id", str(wid)])


              def main():
                  launcher_mode = "--launcher" in sys.argv
                  result = subprocess.run(
                      [NIRI, "msg", "--json", "windows"],
                      capture_output=True, text=True,
                  )
                  if result.returncode != 0:
                      sys.exit(1)
                  all_eve = [w for w in json.loads(result.stdout) if w.get("app_id") == "steam_app_8500" and w.get("title")]
                  if launcher_mode:
                      launcher = next((w for w in all_eve if w.get("title") == "EVE Launcher"), None)
                      if launcher:
                          focus_window(launcher["id"])
                      sys.exit(0)
                  ws_result = subprocess.run(
                      [NIRI, "msg", "--json", "workspaces"],
                      capture_output=True, text=True,
                  )
                  ws_idx = {}
                  if ws_result.returncode == 0:
                      for ws in json.loads(ws_result.stdout):
                          ws_idx[ws["id"]] = ws["idx"]
                  char_windows = [w for w in all_eve if w.get("title") != "EVE Launcher"]
                  windows = char_windows if char_windows else all_eve
                  if not windows:
                      sys.exit(0)
                  windows.sort(key=lambda w: ws_idx.get(w.get("workspace_id"), 9999))
                  focused_idx = next(
                      (i for i, w in enumerate(windows) if w.get("is_focused")), -1,
                  )
                  next_idx = (focused_idx + 1) % len(windows)
                  focus_window(windows[next_idx]["id"])


              if __name__ == "__main__":
                  main()
            '';
      in
      {
        programs.niri.settings = {
          window-rules = [
            {
              matches = [ { app-id = "^steam_app_8500$"; } ];
              open-focused = false;
            }
          ];
          binds = with config.lib.niri.actions; {
            "Mod+A" = {
              action = spawn "${eveCharCycleScript}";
              hotkey-overlay.title = "EVE:EVE: Cycle Characters";
            };
            "Mod+Shift+A" = {
              action = spawn-sh "${eveCharCycleScript} --launcher";
              hotkey-overlay.title = "EVE:EVE: Launcher";
            };
          };
        };
      };

    home =
      {
        config,
        prefixPath,
        eveSettingsPath,
        eveSettingsDirName,
        eveSettingsProfile,
        launcherDownloadUrl,
        mainCharacterId,
        mainAccountId,
        autostart,
        launcherHash,
        usePinnedProtonGE,
        pinnedNixpkgsProtonGERev,
        pinnedNixpkgsProtonGEHash,
        applyProtonSettings,
        applyDXVKSettings,
        fpsLimit,
        showMangoHud,
        autoSync,
        syncOnStart,
        backupCount,
        ...
      }:
      let
        niriBin =
          if self.user.isStandalone then
            "/usr/bin/niri"
          else if config.nx.linux.desktop.niri.enable then
            "${pkgs.niri}/bin/niri"
          else
            null;
        resolvedPrefix =
          if lib.hasPrefix "~/" prefixPath then
            "${self.user.home}${lib.removePrefix "~" prefixPath}"
          else
            prefixPath;
        protonPkg =
          if usePinnedProtonGE then
            (import (builtins.fetchTarball {
              url = "https://github.com/NixOS/nixpkgs/archive/${pinnedNixpkgsProtonGERev}.tar.gz";
              sha256 = pinnedNixpkgsProtonGEHash;
            }) { system = pkgs.stdenv.hostPlatform.system; }).proton-ge-bin
          else
            pkgs.proton-ge-bin;
        installerPkg = pkgs.fetchurl {
          url = launcherDownloadUrl;
          hash = launcherHash;
        };
        launcherScript = pkgs.writeShellScriptBin "eve-online" ''
          set -euo pipefail
          ${lib.optionalString (!(lib.hasPrefix (self.user.home + "/") resolvedPrefix)) ''
            _data_root=$(printf '%s' "${resolvedPrefix}" | ${pkgs.coreutils}/bin/cut -d/ -f1-2)
            if [ ! -d "$_data_root" ]; then
              printf 'ERROR: data root does not exist: %s\n' "$_data_root" >&2
              exit 1
            fi
            if [ -z "$(${pkgs.coreutils}/bin/ls -A "$_data_root" 2>/dev/null)" ]; then
              printf 'ERROR: data root is empty (drive not ready?): %s\n' "$_data_root" >&2
              exit 1
            fi
            _check_dir="${resolvedPrefix}"
            while [ ! -d "$_check_dir" ] && [ "$_check_dir" != "/" ] && [ -n "$_check_dir" ]; do
              _check_dir=$(${pkgs.coreutils}/bin/dirname "$_check_dir")
            done
            if [ ! -w "$_check_dir" ]; then
              printf 'ERROR: cannot write to %s\n' "$_check_dir" >&2
              exit 1
            fi
          ''}
          WINEPREFIX="${resolvedPrefix}"
          PROTONPATH="${protonPkg.steamcompattool}"
          GAMEID="umu-8500"
          export WINEPREFIX PROTONPATH GAMEID
          ${lib.optionalString applyProtonSettings ''
            export PROTON_NO_ESYNC=1
            export PROTON_NO_FSYNC=1
          ''}${lib.optionalString applyDXVKSettings ''
            export DXVK_STATE_CACHE=0
            export DXVK_LOG_PATH=none
          ''}${
            lib.optionalString (fpsLimit != null) ''
              export MANGOHUD=1
              export MANGOHUD_CONFIG=${
                lib.optionalString (!showMangoHud) "no_display,"
              }fps_limit=${toString fpsLimit}
            ''
          }
          _terminated=0
          trap '_terminated=1' TERM INT
          if [ ! -f "$WINEPREFIX/drive_c/users/steamuser/AppData/Local/eve-online/eve-online.exe" ]; then
            printf 'EVE Online launcher not found, running installer...\n'
            mkdir -p "$WINEPREFIX"
            exec ${pkgs.umu-launcher}/bin/umu-run "${installerPkg}"
          fi
          ${lib.optionalString syncOnStart ''
            ${syncSettingsScript}/bin/eve-online-sync-settings --auto --prefix before- || true
          ''}
          ${pkgs.umu-launcher}/bin/umu-run "$WINEPREFIX/drive_c/users/steamuser/AppData/Local/eve-online/eve-online.exe" "$@"
          _ec=$?
          ${lib.optionalString autoSync ''
            if [ "$_terminated" -eq 0 ]; then
              if [ "$_terminated" -eq 0 ]; then
                ${syncSettingsScript}/bin/eve-online-sync-settings --auto --prefix after- || true
              fi
            fi
          ''}
          exit "$_ec"
        '';
        syncSettingsScript = pkgs.writeShellScriptBin "eve-online-sync-settings" ''
          set -euo pipefail
          _auto=0
          _prefix="manual-"
          while [ "$#" -gt 0 ]; do
            case "$1" in
              --auto) _auto=1 ;;
              --prefix) _prefix="$2"; shift ;;
            esac
            shift
          done
          profileDir="${resolvedPrefix}/drive_c/${eveSettingsPath}/${eveSettingsDirName}/settings_${eveSettingsProfile}"
          charCount=0
          userCount=0
          syncError=""

          eveRunning=0
          if ${pkgs.procps}/bin/pgrep -f 'eve-online\.exe' > /dev/null 2>&1; then
            eveRunning=1
          fi
          ${lib.optionalString (niriBin != null) ''
            if [ -n "$NIRI_SOCKET" ]; then
              if ${niriBin} msg --json windows 2>/dev/null \
                 | ${pkgs.jq}/bin/jq -e \
                     'any(.[]; .app_id == "steam_app_8500" and (.title // "") != "" and .title != "EVE Launcher")' \
                     > /dev/null 2>&1; then
                eveRunning=1
              else
                eveRunning=0
              fi
            fi
          ''}
          if [ "$eveRunning" -eq 1 ]; then
            printf 'EVE Online is currently running. Close it before syncing settings.\n'
            if [ "$_auto" -eq 0 ]; then
              ${self.notifyUser {
                inherit pkgs;
                title = "EVE Sync";
                body = "EVE Online is running. Close it before syncing settings.";
                icon = "dialog-error";
                urgency = "critical";
              }}
            fi
            exit 1
          fi

          if [ ! -d "$profileDir" ]; then
            printf 'Profile directory not found: %s\n' "$profileDir"
            if [ "$_auto" -eq 0 ]; then
              ${self.notifyUser {
                inherit pkgs;
                title = "EVE Sync";
                body = "Profile directory not found";
                icon = "dialog-error";
                urgency = "critical";
              }}
            fi
            exit 1
          fi

          ${lib.optionalString (mainCharacterId != null || mainAccountId != null) ''
            backupDir="${self.user.home}/.local/share/eve-settings-backup"
            mkdir -p "$backupDir"
            while IFS= read -r f; do
              base=$(basename "$f")
              command mv "$f" "$backupDir/manual-$base"
            done < <(find "$backupDir" -maxdepth 1 -name '*.zip' ! -name 'manual-*' ! -name 'before-*' ! -name 'after-*' 2>/dev/null)
            backupFile="$backupDir/$_prefix$(date '+%Y-%m-%d_%H-%M-%S').zip"
            mapfile -t backupFiles < <(find "$profileDir" -maxdepth 1 \( -regextype posix-extended -regex '.*/core_(char|user)_[0-9]+\.dat' -o -name 'core_public__.yaml' \))
            if [ "''${#backupFiles[@]}" -gt 0 ]; then
              ${pkgs.zip}/bin/zip -j "$backupFile" "''${backupFiles[@]}" > /dev/null
              printf 'Backup created: %s\n' "$backupFile"
              while IFS= read -r old; do
                rm -f "$old"
              done < <(ls -1t "$backupDir/$_prefix"*.zip 2>/dev/null | tail -n +${toString (backupCount + 1)})
            fi
          ''}

          ${lib.optionalString (mainCharacterId != null) ''
            charSrc="$profileDir/core_char_${mainCharacterId}.dat"
            if [ ! -f "$charSrc" ]; then
              printf 'Main character file not found: %s\n' "$charSrc"
              syncError="Main character file not found."
            elif [ ! -s "$charSrc" ]; then
              printf 'Main character file is empty, skipping: %s\n' "$charSrc"
              syncError="Main character file is empty."
            else
              charCount=0
              while IFS= read -r dest; do
                destBase=$(basename "$dest")
                [[ "$destBase" =~ ^core_char_[0-9]+\.dat$ ]] || continue
                destId=$(printf '%s' "$destBase" | cut -d_ -f3 | cut -d. -f1)
                printf 'Copying character %s to %s\n' "${mainCharacterId}" "$destId"
                cp -f "$charSrc" "$dest"
                charCount=$((charCount + 1))
              done < <(find "$profileDir" -maxdepth 1 -name 'core_char_[0-9]*.dat' ! -name 'core_char_${mainCharacterId}.dat')
              printf 'Synced character settings to %s other character(s).\n' "$charCount"
            fi
          ''}
          ${lib.optionalString (mainAccountId != null) ''
            userSrc="$profileDir/core_user_${mainAccountId}.dat"
            if [ ! -f "$userSrc" ]; then
              printf 'Main account file not found: %s\n' "$userSrc"
              if [ -z "$syncError" ]; then syncError="Main account file not found."; fi
            elif [ ! -s "$userSrc" ]; then
              printf 'Main account file is empty, skipping: %s\n' "$userSrc"
              if [ -z "$syncError" ]; then syncError="Main account file is empty."; fi
            else
              userCount=0
              while IFS= read -r dest; do
                destBase=$(basename "$dest")
                [[ "$destBase" =~ ^core_user_[0-9]+\.dat$ ]] || continue
                destId=$(printf '%s' "$destBase" | cut -d_ -f3 | cut -d. -f1)
                printf 'Copying account %s to %s\n' "${mainAccountId}" "$destId"
                cp -f "$userSrc" "$dest"
                userCount=$((userCount + 1))
              done < <(find "$profileDir" -maxdepth 1 -name 'core_user_[0-9]*.dat' ! -name 'core_user_${mainAccountId}.dat')
              printf 'Synced account settings to %s other account(s).\n' "$userCount"
            fi
          ''}
          ${lib.optionalString (mainCharacterId == null) ''
            printf 'mainCharacterId not configured, skipping character sync.\n'
          ''}
          ${lib.optionalString (mainAccountId == null) ''
            printf 'mainAccountId not configured, skipping account sync.\n'
          ''}

          if [ -n "$syncError" ]; then
            if [ "$_auto" -eq 0 ]; then
              ${self.notifyUser {
                inherit pkgs;
                title = "EVE Sync";
                body = "$syncError";
                icon = "dialog-error";
                urgency = "critical";
              }}
            fi
            exit 1
          fi
          if [ "$_auto" -eq 0 ] || [ "$charCount" -gt 0 ] || [ "$userCount" -gt 0 ]; then
            _charTotal=$((charCount + 1))
            _userTotal=$((userCount + 1))
            ${self.notifyUser {
              inherit pkgs;
              title = "EVE Sync";
              body = "Synced $_charTotal character(s), $_userTotal account(s).";
              icon = "dialog-information";
              urgency = "normal";
            }}
          fi
        '';
        steamDataPath =
          if config.nx.linux.storage."luks-data-drive".enable then
            "${
              config.nx.linux.storage."luks-data-drive".mountpoint
            }/${self.host.hostname}${self.user.home}/${config.nx.linux.games.steam.dataSubPath}"
          else
            null;
        steamPfxRoot =
          if steamDataPath != null then
            "${steamDataPath}/.steam/steam/steamapps/compatdata/8500/pfx"
          else
            "${self.user.home}/.steam/steam/steamapps/compatdata/8500/pfx";
        migrateSettingsScript = pkgs.writeShellScriptBin "eve-online-migrate-settings-from-steam" ''
          set -euo pipefail
          srcDir="${steamPfxRoot}/drive_c/${eveSettingsPath}/c_ccp_eve_tq_tranquility/settings_${eveSettingsProfile}"
          destDir="${resolvedPrefix}/drive_c/${eveSettingsPath}/${eveSettingsDirName}/settings_${eveSettingsProfile}"

          if [ ! -d "$srcDir" ]; then
            printf 'Source not found: %s\n' "$srcDir"
            exit 1
          fi

          count=$(find "$srcDir" -maxdepth 1 \( -name '*.dat' -o -name 'core_public__.yaml' \) | wc -l)
          if [ "$count" -eq 0 ]; then
            printf 'No .dat files found in source: %s\n' "$srcDir"
            exit 1
          fi

          if [ ! -d "${resolvedPrefix}/drive_c/${eveSettingsPath}/${eveSettingsDirName}" ]; then
            printf 'Destination base folder not found: %s\n' "${resolvedPrefix}/drive_c/${eveSettingsPath}/${eveSettingsDirName}"
            exit 1
          fi

          printf 'Source:      %s\n' "$srcDir"
          printf 'Destination: %s\n' "$destDir"
          printf 'Files:       %s .dat file(s)\n' "$count"
          printf 'Press Enter to abort, type y or Y and Enter to proceed: '
          read -r answer
          if [ "$answer" != "y" ] && [ "$answer" != "Y" ]; then
            printf 'Aborted.\n'
            exit 0
          fi

          mkdir -p "$destDir"
          copied=0
          while IFS= read -r f; do
            base=$(basename "$f")
            [[ "$base" =~ ^core_(char|user)_[0-9]+\.dat$|^core_public__\.yaml$ ]] || continue
            printf 'Copying %s\n' "$base"
            cp -f "$f" "$destDir/"
            copied=$((copied + 1))
          done < <(find "$srcDir" -maxdepth 1 \( -name '*.dat' -o -name 'core_public__.yaml' \))
          printf 'Migrated %s .dat file(s) to %s\n' "$copied" "$destDir"
        '';
        resetPrefixScript = pkgs.writeShellScriptBin "eve-online-reset-prefix" ''
          set -euo pipefail
          WINEPREFIX="${resolvedPrefix}"
          if [ ! -d "$WINEPREFIX/drive_c" ]; then
            printf 'No prefix found at %s\n' "$WINEPREFIX"
            exit 0
          fi
          rm -rf "$WINEPREFIX/drive_c"
          printf 'Prefix reset. Run eve-online to reinstall.\n'
        '';
        ifInstalledScript = pkgs.writeShellScriptBin "eve-online-ifinstalled" ''
          if [ ! -f "${resolvedPrefix}/drive_c/users/steamuser/AppData/Local/eve-online/eve-online.exe" ]; then
            exit 0
          fi
          exec ${launcherScript}/bin/eve-online "$@"
        '';
      in
      {
        home.packages = [
          launcherScript
          resetPrefixScript
          migrateSettingsScript
          syncSettingsScript
        ]
        ++ lib.optional autostart ifInstalledScript;
        xdg.dataFile."icons/hicolor/256x256/apps/eve-online.png".source = icon;
        xdg.dataFile."icons/hicolor/256x256/apps/eve-online-sync.png".source = iconSync;
        xdg.desktopEntries = {
          eve-online = {
            name = "EVE Online";
            exec = "${launcherScript}/bin/eve-online %U";
            icon = "eve-online";
            terminal = false;
            categories = [ "Game" ];
          };
          eve-online-sync-settings = {
            name = "EVE Online (Sync Settings)";
            exec = "${syncSettingsScript}/bin/eve-online-sync-settings";
            icon = "eve-online-sync";
            terminal = false;
            categories = [ "Game" ];
          };
        };
      };

    integrated =
      {
        config,
        prefixPath,
        ...
      }:
      let
        resolvedPrefixIntegrated =
          if lib.hasPrefix "~/" prefixPath then
            "${self.user.home}${lib.removePrefix "~" prefixPath}"
          else
            prefixPath;
        isHomePrefixPath = lib.hasPrefix (self.user.home + "/") resolvedPrefixIntegrated;
      in
      {
        home.persistence."${self.persist}".directories = [
          ".local/share/eve-settings-backup"
        ]
        ++ lib.optional isHomePrefixPath (lib.removePrefix (self.user.home + "/") resolvedPrefixIntegrated);
      };

    enabled =
      config:
      let
        characterId = config.nx.linux.games.eve-online.mainCharacterId;
        zkillboardUrl =
          if characterId != null then
            "https://zkillboard.com/character/${characterId}/"
          else
            "https://zkillboard.com";
        eveOpts = config.nx.linux.games.eve-online;
      in
      {
        nx.flakeInputs.extra = lib.mkIf eveOpts.usePinnedProtonGE [
          {
            name = "nixpkgs-proton-ge-pin-eve";
            source = builtins.fetchTarball {
              url = "https://github.com/NixOS/nixpkgs/archive/${eveOpts.pinnedNixpkgsProtonGERev}.tar.gz";
              sha256 = eveOpts.pinnedNixpkgsProtonGEHash;
            };
          }
        ];
        nx.linux.sound.pipewire.rules.speaker.nodeNames = [ "exefile.exe" ];
        nx.common.browser.browser.bookmarks = {
          "Games" = {
            "EVE Online" = {
              "Official" = {
                "Account" = "https://secure.eveonline.com/account";
                "Store" = "https://store.eveonline.com/";
                "Status" = "https://status.eveonline.com/";
                "Apps" = "https://developers.eveonline.com/authorized-apps";
              };
              "Community" = {
                "Zkillboard" = zkillboardUrl;
                "Gatecheck" = "https://eve-gatecheck.space/eve/";
                "EVE Scout" = "https://www.eve-scout.com/#/";
                "EVE-University Wiki" = "https://wiki.eveuniversity.org/Main_Page";
                "Dotlan" = "https://evemaps.dotlan.net/route";
                "PI Planner" = "https://evepitool.com/";
                "Nexum" = "https://eve-nexum.com";
                "Anoikis" = "https://anoik.is/systems";
                "LP Store" = "https://www.fuzzwork.co.uk/lpstore";
              };
            };
          };
        };
      };
  };
}
