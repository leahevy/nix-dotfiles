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
  name = "keyring-unlock";

  group = "desktop-modules";
  input = "linux";

  settings = {
    passwordSopsFile = "wallet.pass";
  };

  assertions = [
    {
      assertion = self.settings.passwordSopsFile != "";
      message = "Setting: passwordSopsFile required (sops file should be in profile input secrets)";
    }
  ];

  module = {
    enabled = config: {
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          tag = "gnome-keyring-daemon";
          string = "discover_other_daemon: [0-9]+";
          user = true;
          unitless = true;
        }
      ];
    };

    home = config: {
      services.gnome-keyring.enable = true;

      sops.secrets.${self.settings.passwordSopsFile} = {
        sopsFile = self.userProfile.secretsPath self.settings.passwordSopsFile;
        format = "binary";
        mode = "0400";
      };

      systemd.user.services.nx-keyring-unlock = {
        Unit = {
          Description = "Unlock desktop keyring automatically";
          After = [ "graphical-session.target" ];
          PartOf = [ "graphical-session.target" ];
        };
        Service = {
          Type = "oneshot";
          ExecStart =
            let
              passwordFile = config.sops.secrets.${self.settings.passwordSopsFile}.path;

              unlockScript = pkgs.writeShellScriptBin "unlock-keyring" ''
                #!${pkgs.bash}/bin/bash
                export PATH="${
                  lib.makeBinPath [
                    pkgs.dbus
                    pkgs.gnome-keyring
                    pkgs.systemd
                    pkgs.coreutils
                  ]
                }:$PATH"
                set -euo pipefail

                timeout=30
                while ! systemctl --user is-active dbus.service >/dev/null 2>&1 && [ $timeout -gt 0 ]; do
                  sleep 1
                  timeout=$((timeout - 1))
                done

                if [ $timeout -eq 0 ]; then
                  ${self.notifyUser {
                    inherit pkgs;
                    title = "Keyring Unlock";
                    body = "D-Bus session not ready - keyring unlock skipped";
                    icon = "dialog-error";
                    urgency = "critical";
                  }}
                  exit 0
                fi

                timeout=30
                while ! ${pkgs.dbus}/bin/dbus-send --session --dest=org.freedesktop.DBus --type=method_call --print-reply /org/freedesktop/DBus org.freedesktop.DBus.ListNames >/dev/null 2>&1 && [ $timeout -gt 0 ]; do
                  sleep 1
                  timeout=$((timeout - 1))
                done

                if [ $timeout -eq 0 ]; then
                  ${self.notifyUser {
                    inherit pkgs;
                    title = "Keyring Unlock";
                    body = "D-Bus session services not ready - keyring unlock skipped";
                    icon = "dialog-error";
                    urgency = "critical";
                  }}
                  exit 0
                fi

                echo "Unlocking GNOME Keyring..."
                cat "${passwordFile}" | tr -d '\n\r' | ${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --replace --unlock

                if [ $? -eq 0 ]; then
                  ${self.notifyUser {
                    inherit pkgs;
                    title = "Keyring Unlock";
                    body = "Keyring unlocked successfully";
                    icon = "dialog-password";
                    urgency = "low";
                  }}
                else
                  ${self.notifyUser {
                    inherit pkgs;
                    title = "Keyring Unlock";
                    body = "Keyring unlock failed - passwords will need to be entered manually";
                    icon = "dialog-error";
                    urgency = "critical";
                  }}
                fi
              '';
            in
            "${unlockScript}/bin/unlock-keyring";
          RemainAfterExit = true;
        };
        Install = {
          WantedBy = [ "graphical-session.target" ];
        };
      };
    };
  };
}
