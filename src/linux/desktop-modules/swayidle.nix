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
  name = "swayidle";

  group = "desktop-modules";
  input = "linux";

  options = {
    noLockAppIds = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "App-ids that automatically suppress idle lock and monitor-off while focused.";
    };
    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.swaylock;
      description = "Screen locker package to use.";
    };
    commandline = lib.mkOption {
      type = lib.types.str;
      default = "swaylock --daemonize";
      description = "Command line used to invoke the screen locker.";
    };
    autoLockOnLogin = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to lock the session once on login.";
    };
    baseTimeoutSeconds = lib.mkOption {
      type = lib.types.int;
      default = 600;
      description = "Idle seconds before the screen locks.";
    };
    turnOnMonitorsCommand = lib.mkOption {
      type = lib.types.str;
      default = "true";
      description = "Command to turn monitors back on when resuming from the monitor off timeout.";
    };
    turnOffMonitorsCommand = lib.mkOption {
      type = lib.types.str;
      default = "true";
      description = "Command to turn monitors off after twice the base idle timeout.";
    };
    scriptsOnLock = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Commands to run when the session locks or before sleep.";
    };
    scriptsOnUnlock = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Commands to run when the session unlocks or after resume.";
    };
  };

  module = {
    linux.enabled = config: {
      nx.linux.desktop.common.graphicalSessionServices = [ "swayidle" ];
    };

    ifEnabled.linux.desktop.niri.home =
      {
        config,
        noLockAppIds,
        ...
      }:
      let
        toggleSwayidleScript = pkgs.writeShellScript "toggle-swayidle" ''
          #!/usr/bin/env bash
          DISABLE_FILE="''${XDG_RUNTIME_DIR:-/tmp}/.nx-no-swayidle"

          if [[ -f "$DISABLE_FILE" ]]; then
            rm "$DISABLE_FILE"
            ${self.notifyUser {
              inherit pkgs;
              title = "Swayidle";
              body = "Timeout commands enabled";
              icon = "system-suspend";
              urgency = "normal";
              validation = { inherit config; };
            }}
          else
            touch "$DISABLE_FILE"
            ${self.notifyUser {
              inherit pkgs;
              title = "Swayidle";
              body = "Timeout commands disabled";
              icon = "system-lock-screen";
              urgency = "normal";
              validation = { inherit config; };
            }}
          fi
        '';
        niriBin =
          if self.user.isStandalone then
            pkgs.writeShellScriptBin "niri" ''exec /usr/bin/niri "$@"''
          else
            pkgs.niri;
        noLockAppIdsJson = pkgs.writeText "swayidle-no-lock-app-ids.json" (builtins.toJSON noLockAppIds);
        autoNoLockScript =
          pkgs.writers.writePython3 "swayidle-auto-no-lock"
            {
              flakeIgnore = [ "E501" ];
            }
            ''
              import json
              import logging
              import os
              import subprocess
              import sys
              import time

              NIRI = "${niriBin}/bin/niri"
              AUTO_FLAG = os.path.join(
                  os.environ.get("XDG_RUNTIME_DIR") or "/tmp",
                  ".nx-no-swayidle-auto",
              )
              logging.basicConfig(
                  level=logging.INFO,
                  format="%(asctime)s %(levelname)s %(message)s",
                  datefmt="%H:%M:%S",
              )
              log = logging.getLogger("swayidle-auto-no-lock")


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
                  with open("${noLockAppIdsJson}") as f:
                      return set(json.load(f))


              def set_inhibit(active):
                  if active:
                      try:
                          open(AUTO_FLAG, "w").close()
                      except OSError:
                          pass
                  else:
                      try:
                          os.unlink(AUTO_FLAG)
                      except OSError:
                          pass


              def main():
                  no_lock_app_ids = load_app_ids()
                  log.info("started, no-lock app-ids: %s", sorted(no_lock_app_ids))
                  if not no_lock_app_ids:
                      log.info("no app-ids configured, exiting")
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

                  inhibiting = False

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

                          should_inhibit = app_id in no_lock_app_ids if app_id else False

                          if should_inhibit and not inhibiting:
                              log.info("inhibiting lock for app-id %s", app_id)
                              inhibiting = True
                              set_inhibit(True)
                          elif not should_inhibit and inhibiting:
                              log.info("releasing lock inhibit (focused: %s)", app_id)
                              inhibiting = False
                              set_inhibit(False)

                  set_inhibit(False)
                  log.error("event stream ended unexpectedly")
                  sys.exit(1)


              if __name__ == "__main__":
                  main()
            '';
      in
      lib.mkMerge [
        {
          programs.niri.settings.binds = with config.lib.niri.actions; {
            "Mod+T" = {
              action = spawn-sh (toString toggleSwayidleScript);
              hotkey-overlay.title = "UI:Toggle swayidle timeouts";
            };
          };
        }
        (lib.mkIf (noLockAppIds != [ ]) {
          systemd.user.services.swayidle-auto-no-lock = {
            Unit = {
              Description = "swayidle auto lock inhibit for focused app-ids";
              PartOf = [ "graphical-session.target" ];
              After = [
                "graphical-session.target"
                "swayidle.service"
              ];
              StartLimitIntervalSec = 0;
            };
            Service = {
              ExecStart = "${autoNoLockScript}";
              ExecStopPost = "${pkgs.coreutils}/bin/rm -f %t/.nx-no-swayidle-auto";
              Restart = "always";
              RestartSec = "2s";
              Type = "simple";
            };
            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
          };
        })
      ];

    home =
      {
        config,
        package,
        commandline,
        autoLockOnLogin,
        baseTimeoutSeconds,
        turnOnMonitorsCommand,
        turnOffMonitorsCommand,
        scriptsOnLock,
        scriptsOnUnlock,
        ...
      }:
      let
        theme = config.nx.preferences.theme;

        colorReplacements = {
          "<RING_COLOR>" = "${lib.removePrefix "#" theme.colors.main.backgrounds.primary.html}55";
          "<INSIDE_WRONG_COLOR>" = lib.removePrefix "#" theme.colors.main.backgrounds.primary.html;
          "<TEXT_WRONG_COLOR>" = lib.removePrefix "#" theme.colors.semantic.error.html;
          "<INSIDE_VER_COLOR>" = lib.removePrefix "#" theme.colors.main.backgrounds.primary.html;
          "<TEXT_VER_COLOR>" = lib.removePrefix "#" theme.colors.semantic.success.html;
          "<RING_VER_COLOR>" = lib.removePrefix "#" theme.colors.semantic.success.html;
          "<RING_WRONG_COLOR>" = lib.removePrefix "#" theme.colors.semantic.error.html;
          "<RING_CLEAR_COLOR>" = lib.removePrefix "#" theme.colors.main.base.blue.html;
          "<TEXT_CLEAR_COLOR>" = lib.removePrefix "#" theme.colors.main.base.blue.html;
          "<INSIDE_CLEAR_COLOR>" = lib.removePrefix "#" theme.colors.main.backgrounds.primary.html;
        };

        replaceColorPlaceholders =
          str:
          builtins.foldl' (
            acc: placeholderColor:
            builtins.replaceStrings [ placeholderColor ] [ colorReplacements.${placeholderColor} ] acc
          ) str (builtins.attrNames colorReplacements);

        resolvedCommandline = replaceColorPlaceholders commandline;

        unreplacedPlaceholders = builtins.match ".*<[A-Z_]+>.*" resolvedCommandline;
        commandlineValidated =
          if unreplacedPlaceholders != null then
            throw "swayidle: commandline contains unreplaced placeholders: ${resolvedCommandline}"
          else
            resolvedCommandline;

        resolvedPackage =
          if self.user.isStandalone then
            pkgs.writeShellScriptBin "swaylock" ''exec /usr/bin/swaylock "$@"''
          else
            package;

        wrapTimeoutCommand =
          command:
          pkgs.writeShellScript "swayidle-timeout-wrapper" ''
            #!/usr/bin/env bash
            if [[ ! -f "''${XDG_RUNTIME_DIR:-/tmp}/.nx-no-swayidle" ]] && \
               [[ ! -f "''${XDG_RUNTIME_DIR:-/tmp}/.nx-no-swayidle-auto" ]]; then
              ${command}
            fi
          '';
      in
      {
        home.packages =
          with pkgs;
          [
            swayidle
          ]
          ++ [ package ];

        home.file."${defs.binDir}/scripts/swaylock-wrapper-daemon" = {
          executable = true;
          text = ''
            #!/usr/bin/env bash
            exec "${self.binDir}/scripts/swaylock-wrapper" "$@" &
          '';
        };

        home.file."${defs.binDir}/scripts/swaylock-wrapper" = {
          executable = true;
          text = ''
            #!/usr/bin/env bash

            set -euo pipefail

            UNLOCK_TIME_FILE="''${XDG_RUNTIME_DIR:-/tmp}/swaylock_unlock_time"
            SCRIPT_NAME="swaylock-wrapper"

            echo "swaylock-wrapper called with args: $*"

            if ${pkgs.procps}/bin/pgrep -f "$SCRIPT_NAME" | grep -v "$$" >/dev/null 2>&1; then
                echo "Another swaylock-wrapper instance is running, skipping"
                exit 0
            fi

            if [[ -f "$UNLOCK_TIME_FILE" ]]; then
                LAST_UNLOCK=$(${pkgs.coreutils}/bin/cat "$UNLOCK_TIME_FILE" 2>/dev/null || echo "0")
                CURRENT_TIME=$(${pkgs.coreutils}/bin/date +%s)
                TIME_DIFF=$((CURRENT_TIME - LAST_UNLOCK))

                if [[ $TIME_DIFF -lt 5 ]]; then
                    echo "Last unlock was $TIME_DIFF seconds ago, skipping lock"
                    exit 0
                fi
            fi

            if ${pkgs.procps}/bin/pgrep -x "swaylock" >/dev/null 2>&1; then
                echo "swaylock already running, skipping redundant launch"
                exit 0
            fi

            echo "Starting swaylock: $*"

            ALREADY_LOCKED="no"
            for _lock_session in $(${pkgs.systemd}/bin/loginctl show-user "$(${pkgs.coreutils}/bin/id -u)" -p Sessions --value 2>/dev/null); do
                if [[ "$(${pkgs.systemd}/bin/loginctl show-session "$_lock_session" -p LockedHint --value 2>/dev/null)" == "yes" ]]; then
                    ALREADY_LOCKED="yes"
                    break
                fi
            done

            if [[ "$ALREADY_LOCKED" != "yes" ]]; then
                ${pkgs.systemd}/bin/loginctl lock-session || true
            fi

            "$@"
            echo "swaylock command returned with exit code: $?"

            ${pkgs.coreutils}/bin/sleep 0.8

            if ${pkgs.procps}/bin/pgrep -x "swaylock" >/dev/null 2>&1; then
                echo "swaylock process found, starting monitoring..."
            else
                echo "No swaylock process found after startup"
                exit 1
            fi

            echo "Monitoring for swaylock process..."
            while ${pkgs.procps}/bin/pgrep -x "swaylock" >/dev/null 2>&1; do
                ${pkgs.coreutils}/bin/sleep 1
            done

            echo "swaylock process disappeared, recording unlock time..."
            ${pkgs.coreutils}/bin/date +%s > "$UNLOCK_TIME_FILE"
            echo "Unlock detected, recorded timestamp: $(${pkgs.coreutils}/bin/cat "$UNLOCK_TIME_FILE")"
            ${pkgs.systemd}/bin/loginctl unlock-session || true
          '';
        };

        services.swayidle =
          let
            wrapperCommand = "${self.binDir}/scripts/swaylock-wrapper-daemon ${resolvedPackage}/bin/${commandlineValidated}";
            wrappedLockCommand = toString (wrapTimeoutCommand wrapperCommand);
            wrappedMonitorOffCommand = toString (
              wrapTimeoutCommand (lib.concatStringsSep ";" [ turnOffMonitorsCommand ])
            );
            lockEventScript = pkgs.writeShellScript "swayidle-lock-event" ''
              LOCK_TRIGGER_TIME_FILE="''${XDG_RUNTIME_DIR:-/tmp}/swaylock_lock_trigger_time"
              CURRENT_TIME=$(${pkgs.coreutils}/bin/date +%s)

              if [[ -f "$LOCK_TRIGGER_TIME_FILE" ]]; then
                  LAST_TRIGGER=$(${pkgs.coreutils}/bin/cat "$LOCK_TRIGGER_TIME_FILE" 2>/dev/null || echo 0)
                  TIME_DIFF=$((CURRENT_TIME - LAST_TRIGGER))

                  if [[ $TIME_DIFF -lt 2 ]]; then
                      exit 0
                  fi
              fi

              ${pkgs.coreutils}/bin/date +%s > "$LOCK_TRIGGER_TIME_FILE"
              ${wrapperCommand}
              ${lib.concatMapStringsSep "\n" (cmd: "${cmd} || true") scriptsOnLock}
            '';
            unlockEventScript = pkgs.writeShellScript "swayidle-unlock-event" ''
              ${lib.concatMapStringsSep "\n" (cmd: "${cmd} || true") scriptsOnUnlock}
            '';
          in
          {
            enable = true;
            systemdTargets = [ "graphical-session.target" ];
            timeouts = [
              {
                timeout = baseTimeoutSeconds;
                command = wrappedLockCommand;
              }
              {
                timeout = baseTimeoutSeconds * 2;
                command = wrappedMonitorOffCommand;
                resumeCommand = turnOnMonitorsCommand;
              }
            ];
            events = {
              before-sleep = toString lockEventScript;
              lock = toString lockEventScript;
              unlock = toString unlockEventScript;
              after-resume = toString unlockEventScript;
            };
          };

        systemd.user.services.nx-lock-on-login = lib.mkIf autoLockOnLogin {
          Unit = {
            Description = "Lock screen once on login";
            After = [
              "graphical-session.target"
              "niri.service"
              "swayidle.service"
              "nx-swaybg.service"
            ];
            Wants = [
              "niri.service"
              "swayidle.service"
              "nx-swaybg.service"
            ];
          };

          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStartPre = [
              "/bin/sh -c 'for i in {1..30}; do ${
                if self.user.isStandalone then "/usr/bin/niri" else "${pkgs.niri}/bin/niri"
              } msg workspaces >/dev/null 2>&1 && exit 0 || sleep 1; done; exit 1'"
              "/bin/sh -c 'sleep 2'"
            ];
            ExecStart = "loginctl lock-session";
          };

          Install = {
            WantedBy = [ "graphical-session.target" ];
          };
        };
      };
  };
}
