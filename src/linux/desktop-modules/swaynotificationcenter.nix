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
  name = "swaynotificationcenter";

  group = "desktop-modules";
  input = "linux";

  options = {
    dndAppIds = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "App-ids that automatically enable DnD while focused.";
    };
  };

  module = {
    linux.enabled = config: {
      nx.linux.desktop.common.graphicalSessionServices = [ "swaync" ];
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          string = "sway_notification_center_notification_window_get_latest_notification: code should not be reached";
          user = true;
          unitless = true;
          tag = "swaync";
        }
        {
          string = "Allocation height too small\\. Tried to allocate .* needs at least .*\\.";
          user = true;
          unitless = true;
          tag = "swaync";
        }
        {
          string = "Trying to measure .* for height of .*, but it needs at least .*";
          user = true;
          unitless = true;
          tag = "swaync";
        }
        {
          string = "sway_notification_center_notification_request_dismiss_notification: assertion 'SWAY_NOTIFICATION_CENTER_IS_NOTIFICATION \\(self\\)' failed";
          user = true;
          unitless = true;
          tag = "swaync";
        }
        {
          string = "gdk_surface_get_device_position: assertion 'GDK_IS_SURFACE \\(surface\\)' failed";
          user = true;
          unitless = true;
          tag = "swaync";
        }
        {
          string = "Main process exited, code=dumped, status=11/SEGV";
          user = true;
          service = "swaync.service";
          tag = "systemd";
        }
        {
          string = "Failed with result 'core-dump'\\.";
          user = true;
          service = "swaync.service";
          tag = "systemd";
        }
      ];
    };

    linux.home = config: {
      home.file."${defs.binDir}/scripts/toggle-dnd" = {
        executable = true;
        text = ''
          #!/usr/bin/env bash

          set -euo pipefail

          if [ -f "''${XDG_RUNTIME_DIR:-/tmp}/swaync-auto-dnd-active" ]; then
            exit 0
          fi

          current_state=$(swaync-client -D)

          if [ "$current_state" = "true" ]; then
            swaync-client -d > /dev/null 2>&1
            ${self.notifyUser {
              inherit pkgs;
              title = "Do Not Disturb";
              body = "Notifications enabled";
              icon = "audio-volume-medium";
              urgency = "normal";
              validation = { inherit config; };
            }}
          else
            ${self.notifyUser {
              inherit pkgs;
              title = "Do Not Disturb";
              body = "Notifications disabled";
              icon = "audio-volume-muted";
              urgency = "normal";
              validation = { inherit config; };
            }}
            sleep 5
            if [ -f "''${XDG_RUNTIME_DIR:-/tmp}/swaync-auto-dnd-active" ]; then
              exit 0
            fi
            current_state=$(swaync-client -D)
            if [ "$current_state" = "false" ]; then
              swaync-client -d > /dev/null 2>&1
            fi
          fi
        '';
      };

      services.swaync = {
        enable = true;
        settings =
          let
            primaryOutput =
              if self.host ? displays && self.host.displays ? main then
                self.host.displays.main
              else if self.user ? displays && self.user.displays ? main then
                self.user.displays.main
              else
                "";
          in
          {
            "positionX" = "right";
            "positionY" = "top";
            "control-center-positionX" = "none";
            "control-center-positionY" = "none";
            "control-center-margin-top" = 8;
            "control-center-margin-bottom" = 8;
            "control-center-margin-right" = 8;
            "control-center-margin-left" = 8;
            "control-center-width" = 500;
            "control-center-height" = 1000;
            "fit-to-screen" = false;
            "layer-shell-cover-screen" = true;
            "layer-shell" = true;
            "layer" = "overlay";
            "control-center-layer" = "overlay";
            "cssPriority" = "application";
            "notification-body-image-height" = 100;
            "notification-body-image-width" = 200;
            "notification-inline-replies" = true;
            "ignore-gtk-theme" = false;
            "timeout" = 130;
            "timeout-low" = 130;
            "timeout-critical" = 130;
            "notification-window-width" = 500;
            "keyboard-shortcuts" = true;
            "image-visibility" = "when-available";
            "notification-window-preferred-output" = primaryOutput;
            "transition-time" = 200;
            "hide-on-clear" = true;
            "hide-on-action" = true;
            "script-fail-notify" = true;
            "widgets" = [
              "inhibitors"
              "mpris"
              "notifications"
            ];
            "widget-config" = {
              "notifications" = {
                "vexpand" = false;
              };
              "inhibitors" = {
                "text" = "Inhibitors";
                "button-text" = "Clear All";
                "clear-all-button" = true;
              };
              "title" = {
                "text" = "Notifications";
                "clear-all-button" = false;
                "button-text" = "Clear All";
              };
              "mpris" = {
                "image-size" = 96;
                "image-radius" = 12;
              };
            };
          };

        style = ''
          progress,
          progressbar,
          trough {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .notification.low {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .notification.normal {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .notification.critical {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .notification-content {
            border: 0;
            background: transparent;
          }

          .widget-title > button {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .widget-dnd > switch {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .widget-mpris .widget-mpris-player {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .widget-mpris .widget-mpris-player > box > button {
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .control-center {
            background: rgba(0, 0, 0, 0.95);
            border-radius: 0;
            border: 1px solid rgba(255, 255, 255, 0.15);
          }

          .widgets > .widget,
          .widget-mpris > carouselindicatordots,
          .widget-mpris > box > button {
            background: rgba(0, 0, 0, 0.95);
            border-radius: 0;
            padding: 7px;
            border: 1px solid rgba(255, 255, 255, 0.15);
            color: #ffffff;
          }

          .widgets > .widget-notifications {
            border: none;
          }

          .control-center-list-placeholder {
            padding: 14px;
            color: #ffffff;
          }

          .notification-group {
            background: transparent;
            border-radius: 0;
            border: none;
            padding: 8px;
            margin: 4px 0;
          }

          .notification {
            background: rgba(0, 0, 0, 0.95);
            border-radius: 0;
            border: 1px solid rgba(255, 255, 255, 0.15);
            padding: 12px;
            margin: 4px 0;
            color: #ffffff;
          }

          .widget.widget-mpris {
            background: transparent;
            border-radius: 0;
            padding: 0;
            border: none;
          }

          .widget.widget-mpris > carouselindicatordots {
            padding: 4px;
            padding-left: 4px;
            padding-right: 10px;
            margin: 0;
            margin-top: 7px;
          }

          .widget-mpris > box > button:hover {
            background: rgba(0, 0, 0, 1);
          }

          .widget-mpris-player {
            box-shadow: none;
            border: 1px solid rgba(255, 255, 255, 0.15);
            margin: 0 7px;
          }

          .widget-mpris-player:only-child {
            margin: 0;
          }

          .notification-window {
            background: rgba(0, 0, 0, 0.95);
            border-radius: 0;
            border: 1px solid rgba(255, 255, 255, 0.15);
            margin: 8px;
          }

          .notification-content > box {
            background: transparent;
          }

          .notification-default-action {
            background: transparent;
          }

          .summary {
            font-weight: bold;
            color: #ffffff;
            font-size: 18px;
          }

          .body {
            color: #ffffff;
            font-size: 16px;
          }

          .notification .summary,
          .notification .body {
            padding-left: 16px;
          }

          .control-center-list-placeholder image {
            opacity: 0;
            -gtk-icon-size: 0;
            min-width: 0;
            min-height: 0;
          }
        '';
      };

      systemd.user.services.swaync = {
        Unit = {
          Wants = [ "xdg-desktop-portal.service" ];
          After = [ "xdg-desktop-portal.service" ];
        };
        Service = {
          ExecStartPost = "${pkgs.bash}/bin/bash -c 'sleep 2 && ${pkgs.swaynotificationcenter}/bin/swaync-client -df'";
        };
      };

      programs.niri.settings = lib.mkIf (self.isModuleEnabled "desktop.niri") {
        binds = with config.lib.niri.actions; {
          "Mod+N" = {
            action = spawn "swaync-client" "--close-latest";
            hotkey-overlay.title = "Notifications:Dismiss notification";
          };
          "Mod+M" = {
            action = spawn "swaync-client" "-t" "-sw";
            hotkey-overlay.title = "Notifications:Toggle control center";
          };
          "Mod+Shift+N" = {
            action = spawn "swaync-client" "-C";
            hotkey-overlay.title = "Notifications:Clear all notifications";
          };
          "Mod+Shift+M" = {
            action = spawn-sh "${self.binDir}/scripts/toggle-dnd";
            hotkey-overlay.title = "Notifications:Toggle do not disturb";
          };
        };
      };
    };

    ifEnabled.linux.desktop.niri.home =
      {
        config,
        dndAppIds,
        ...
      }:
      let
        niriBin =
          if self.user.isStandalone then
            pkgs.writeShellScriptBin "niri" ''exec /usr/bin/niri "$@"''
          else
            pkgs.niri;
        dndAppIdsJson = pkgs.writeText "swaync-dnd-app-ids.json" (builtins.toJSON dndAppIds);
        autoDndScript =
          pkgs.writers.writePython3 "swaync-auto-dnd"
            {
              flakeIgnore = [ "E501" ];
            }
            ''
              import json
              import logging
              import subprocess
              import sys
              import time

              import os

              NIRI = "${niriBin}/bin/niri"
              SWAYNC = "${pkgs.swaynotificationcenter}/bin/swaync-client"
              ACTIVE_FLAG = os.path.join(
                  os.environ.get("XDG_RUNTIME_DIR") or "/tmp",
                  "swaync-auto-dnd-active",
              )
              logging.basicConfig(
                  level=logging.INFO,
                  format="%(asctime)s %(levelname)s %(message)s",
                  datefmt="%H:%M:%S",
              )
              log = logging.getLogger("swaync-auto-dnd")


              def wait_for_niri(timeout=30):
                  deadline = time.monotonic() + timeout
                  attempt = 0
                  while time.monotonic() < deadline:
                      attempt += 1
                      r = subprocess.run(
                          [NIRI, "msg", "--json", "outputs"],
                          capture_output=True, text=True,
                      )
                      if r.returncode == 0:
                          try:
                              if len(json.loads(r.stdout)) > 0:
                                  log.info("niri ready after %d attempt(s)", attempt)
                                  return True
                          except json.JSONDecodeError:
                              pass
                      log.info(
                          "waiting for niri (attempt %d, %.0fs remaining)",
                          attempt, deadline - time.monotonic(),
                      )
                      time.sleep(1)
                  return False


              def load_app_ids():
                  with open("${dndAppIdsJson}") as f:
                      return set(json.load(f))


              def get_dnd_state():
                  r = subprocess.run([SWAYNC, "-D"], capture_output=True, text=True)
                  if r.returncode == 0:
                      return r.stdout.strip() == "true"
                  return None


              def main():
                  dnd_app_ids = load_app_ids()
                  log.info("started, DnD app-ids: %s", sorted(dnd_app_ids))
                  if not dnd_app_ids:
                      log.info("no DnD app-ids configured, exiting")
                      sys.exit(0)

                  if not wait_for_niri():
                      log.error("niri not ready after 30s, exiting")
                      sys.exit(1)

                  r = subprocess.run(
                      [NIRI, "msg", "--json", "windows"],
                      capture_output=True, text=True,
                  )
                  windows_by_id = {}
                  if r.returncode == 0:
                      try:
                          windows_by_id = {w["id"]: w for w in json.loads(r.stdout)}
                      except (json.JSONDecodeError, KeyError):
                          pass

                  saved_state = None

                  proc = subprocess.Popen(
                      [NIRI, "msg", "--json", "event-stream"],
                      stdout=subprocess.PIPE,
                      text=True,
                  )

                  for line in proc.stdout:
                      try:
                          event = json.loads(line)
                      except json.JSONDecodeError:
                          continue

                      if "WindowsChanged" in event:
                          windows_by_id = {
                              w["id"]: w for w in event["WindowsChanged"]["windows"]
                          }

                      elif "WindowOpenedOrChanged" in event:
                          w = event["WindowOpenedOrChanged"]["window"]
                          windows_by_id[w["id"]] = w

                      elif "WindowClosed" in event:
                          windows_by_id.pop(event["WindowClosed"]["id"], None)

                      elif "WindowFocusChanged" in event:
                          wid = event["WindowFocusChanged"].get("id")
                          app_id = None
                          if wid is not None:
                              window = windows_by_id.get(wid)
                              app_id = window.get("app_id") if window else None

                          in_dnd = app_id in dnd_app_ids if app_id else False
                          in_session = saved_state is not None

                          if in_dnd and not in_session:
                              saved_state = get_dnd_state()
                              log.info(
                                  "entering DnD session for app-id %s"
                                  " (saved user state: %s)",
                                  app_id, saved_state,
                              )
                              try:
                                  open(ACTIVE_FLAG, "w").close()
                              except OSError:
                                  pass
                              state = get_dnd_state()
                              if state is not True:
                                  subprocess.run([SWAYNC, "-d"], capture_output=True)
                          elif in_dnd and in_session:
                              state = get_dnd_state()
                              if state is not True:
                                  log.info(
                                      "re-enforcing DnD for app-id %s",
                                      app_id,
                                  )
                                  subprocess.run([SWAYNC, "-d"], capture_output=True)
                          elif not in_dnd and in_session:
                              restore_to = saved_state
                              saved_state = None
                              try:
                                  os.unlink(ACTIVE_FLAG)
                              except OSError:
                                  pass
                              state = get_dnd_state()
                              log.info(
                                  "leaving DnD session (focused: %s),"
                                  " restoring user state: %s",
                                  app_id, restore_to,
                              )
                              if restore_to and state is not True:
                                  subprocess.run([SWAYNC, "-d"], capture_output=True)
                              elif not restore_to and state is True:
                                  subprocess.run([SWAYNC, "-d"], capture_output=True)

                  try:
                      os.unlink(ACTIVE_FLAG)
                  except OSError:
                      pass
                  log.error("event stream ended unexpectedly")
                  sys.exit(1)


              if __name__ == "__main__":
                  main()
            '';
      in
      lib.mkIf (dndAppIds != [ ]) {
        systemd.user.services.swaync-auto-dnd = {
          Unit = {
            Description = "swaync auto DnD for focused app-ids";
            PartOf = [ "graphical-session.target" ];
            After = [
              "graphical-session.target"
              "swaync.service"
            ];
            StartLimitIntervalSec = 0;
          };
          Service = {
            ExecStart = "${autoDndScript}";
            Restart = "always";
            RestartSec = "2s";
            Type = "simple";
          };
          Install = {
            WantedBy = [ "graphical-session.target" ];
          };
        };
      };
  };
}
