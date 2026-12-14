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
  name = "eve-online";
  description = "EVE Online suite with all related modules and settings";

  group = "games";
  input = "linux";

  submodules = {
    linux.games = {
      eve-lens = true;
      eve-rift = true;
      eve-settings-manager = true;
      eve-preview-manager = helpers.getDesktop self != "niri";
      steam = true;
      game-quirks = {
        eveOnline = true;
      };
    };
  };

  options = {
    mainCharacterId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Main EVE Online character ID.";
    };
    additionalCharacterIds = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional EVE Online character IDs.";
    };
    characterDesktopMappings = lib.mkOption {
      type = lib.types.attrsOf lib.types.int;
      default = { };
      description = "Character names mapped to workspace numbers, matched against EVE - <name> window titles.";
    };
  };

  module = {
    ifEnabled.linux.desktop.niri.linux.enabled =
      config:
      let
        mappings = config.nx.linux.games.eve-online.characterDesktopMappings;
      in
      {
        nx.linux.desktop-modules.swaynotificationcenter.dndAppIds = [ "steam_app_8500" ];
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
              hotkey-overlay.title = "EVE:Cycle Characters";
            };
            "Mod+Shift+A" = {
              action = spawn-sh "${eveCharCycleScript} --launcher";
              hotkey-overlay.title = "EVE:Launcher";
            };
          };
        };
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
      in
      {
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
