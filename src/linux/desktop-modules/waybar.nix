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
  name = "waybar";

  group = "desktop-modules";
  input = "linux";

  settings = {
    niri = false;
    output = null;
    useConfiguredGUIPrograms = false;
    showBattery = false;
  };

  module = {
    linux.enabled = config: {
      nx.linux.desktop.common.graphicalSessionServices = [ "waybar" ];
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          tag = "waybar";
          string = "Getting layout failed: GDBus\.Error:org\.freedesktop\.DBus\.Error\.UnknownObject: No such object path '/MenuBar'";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Group Properties error: GDBus\.Error:org\.freedesktop\.DBus\.Error\.UnknownObject: No such object path '/MenuBar'";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Unable to replace properties on [0-9]+: GDBus\.Error:org\.freedesktop\.DBus\.Error\.UnknownObject: No such object path '/MenuBar'";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Getting layout failed: GDBus\\.Error:org\\.freedesktop\\.DBus\\.Error\\.UnknownMethod: Method \"GetLayout\" with signature \"iias\" on interface \"com\\.canonical\\.dbusmenu\" doesn't exist";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "dbusmenu_menuitem_send_about_to_show: assertion 'DBUSMENU_IS_MENUITEM\\(mi\\)' failed";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "unhandled exception \\(type std::exception\\) in signal handler:";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Failed to get user state: GDBus\\.Error:org\\.freedesktop\\.DBus\\.Error\\.NoReply: Remote peer disconnected";
          user = true;
          unitless = true;
        }
        {
          service = "waybar.service";
          tag = "systemd";
          string = "Main process exited, code=dumped, status=5/TRAP";
          user = true;
        }
        {
          service = "waybar.service";
          tag = "systemd";
          string = "Failed with result 'core-dump'\.";
          user = true;
        }
        {
          tag = "waybar";
          string = "The child-display variable is set to '\\(null\\)' but there's a menu, odd\\?";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Group Properties error: GDBus\.Error:org\.freedesktop\.DBus\.Error\.NoReply: Remote peer disconnected";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Unable to replace properties on [0-9]+: GDBus\.Error:org\.freedesktop\.DBus\.Error\.NoReply: Remote peer disconnected";
          user = true;
          unitless = true;
        }
        {
          tag = "waybar";
          string = "Error while loading desktop file [^:]+: Key file does not have key .* in group .*";
          user = true;
          unitless = true;
        }
      ];
    };

    home =
      config:
      let
        programsConfig = config.nx.preferences.desktop.programs;
        terminal = programsConfig.additionalTerminal;
        appLauncher = programsConfig.appLauncher;
        terminalRunCmd =
          cmd: lib.escapeShellArgs (helpers.runWithAbsolutePath config terminal terminal.openRunCommand cmd);
        terminalShellCmd =
          cmd:
          lib.escapeShellArgs (helpers.runWithAbsolutePath config terminal terminal.openShellCommand cmd);
        appLauncherCmd = lib.escapeShellArgs (
          helpers.runWithAbsolutePath config appLauncher appLauncher.openCommand [ ]
        );

        mkThemedNixIcon =
          {
            name,
            primary,
            emphasized,
          }:
          pkgs.runCommand name
            {
              nativeBuildInputs = [ pkgs.gnused ];
            }
            ''
              mkdir -p $out/share/icons

              originalIcon="${
                helpers.packageFile args pkgs.nixos-icons "share/icons/hicolor/scalable/apps/nix-snowflake.svg"
              }"

              if sed "s/#699ad7/${primary}/g; \
                      s/#7eb1dd/${emphasized}/g; \
                      s/#7ebae4/${emphasized}/g; \
                      s/#415e9a/${primary}/g; \
                      s/#4a6baf/${emphasized}/g; \
                      s/#5277c3/${emphasized}/g; \
                      s/#637ddf/${primary}/g; \
                      s/#649afa/${emphasized}/g; \
                      s/#719efa/${emphasized}/g; \
                      s/#7363df/${primary}/g; \
                      s/#6478fa/${emphasized}/g" \
                 "$originalIcon" > $out/share/icons/themed-nix-snowflake.svg 2>/dev/null; then
                echo "Themed icon created successfully"
              else
                echo "Falling back to original icon"
                cp "$originalIcon" $out/share/icons/themed-nix-snowflake.svg
              fi
            '';

        themedNixIcon = mkThemedNixIcon {
          name = "themed-nix-snowflake";
          primary = config.nx.preferences.theme.colors.main.foregrounds.primary.html;
          emphasized = config.nx.preferences.theme.colors.main.foregrounds.emphasized.html;
        };

        themedNixIconCentered = mkThemedNixIcon {
          name = "themed-nix-snowflake-centered";
          primary = config.nx.preferences.theme.colors.main.foregrounds.subtle.html;
          emphasized = config.nx.preferences.theme.colors.main.foregrounds.subtle.html;
        };
      in
      {
        stylix.targets.waybar.addCss = false;

        home.packages =
          with pkgs;
          [
            nixos-icons
            lm_sensors
            pavucontrol
          ]
          ++ (lib.optionals (self.isModuleEnabled "bluetooth.bluetooth") [
            pkgs.blueman
          ]);
        services.blueman-applet.enable = lib.mkForce false;

        programs.waybar = {
          enable = true;
          systemd = {
            enable = true;
            targets = [ "graphical-session.target" ];
          };
          settings = {
            mainBar = {
              layer = "bottom";
              position = "top";
              height = 71;
              spacing = 3;
            }
            // lib.optionalAttrs (self.settings.output != null) {
              output = self.settings.output;
            }
            // {

              modules-left = [
                "custom/gap"
              ]
              ++ (lib.optionals self.settings.niri [ "group/workspacesgroup" ])
              ++ [
                "custom/nix"
                "custom/gap"
                "group/systemgroup"
                "custom/arrow"
              ];
              modules-center = [ "group/windowgroup" ];
              modules-right = [
                "group/traygroup"
                "group/statusgroup"
                "group/timegroup"
              ];

            }
            // lib.optionalAttrs self.settings.niri {
              "group/workspacesgroup" = {
                orientation = "horizontal";
                modules = [ "niri/workspaces" ];
              };

              "niri/workspaces" = {
                format = "{name}";
                all-outputs = true;
                current-only = false;
              };

              "group/windowgroup" = {
                orientation = "horizontal";
                modules = [
                  "niri/window"
                  "custom/separator"
                  "niri/window#app-id"
                ];
                drawer = {
                  transition-duration = 500;
                  children-class = "app-id";
                  transition-left-to-right = true;
                  click-to-reveal = true;
                };
              };

              "niri/window" = {
                format = "{title}";
                icon = true;
                icon-size = 24;
                separate-outputs = false;
              };

              "niri/window#app-id" = {
                format = "{app_id}";
                icon = false;
                separate-outputs = false;

              };
            }
            // {
              "custom/nix" =
                if (self.isModuleEnabled "desktop.niri") then
                  {
                    exec = "${self.binDir}/niri-center-mode-status";
                    return-type = "json";
                    interval = "once";
                    signal = 1;
                    class = "nix";
                    on-click = appLauncherCmd;
                    on-click-right = "${self.binDir}/niri-toggle-center-on-focus";
                  }
                else
                  {
                    format = " ";
                    interval = "once";
                    tooltip = false;
                    class = "nix";
                    on-click = appLauncherCmd;
                  };

              "custom/separator" = {
                format = "<b>|</b>";
                interval = "once";
                tooltip = false;
                class = "separator";
              };

              "custom/arrow" = {
                format = "⇒ ";
                interval = "once";
                tooltip = false;
                class = "separator";
              };

              "custom/gap" = {
                format = " ";
                interval = "once";
                tooltip = false;
                class = "gap";
              };

              "group/systemgroup" = {
                orientation = "horizontal";
                modules = [
                  "load"
                  "cpu"
                  "memory"
                  "memory#swap"
                  "disk"
                ]
                ++ (if config.nx.linux.storage."luks-data-drive".enable then [ "disk#2" ] else [ ])
                ++ (if config.nx.linux.storage."luks-data-drive-extra".enable then [ "disk#3" ] else [ ])
                ++ [
                  "temperature"
                  "custom/gap"
                  "systemd-failed-units"
                ];
              };

              "group/traygroup" = {
                orientation = "horizontal";
                modules = [ "tray" ];
              };

              cpu = {
                format = "{usage}% 󰍛";
                interval = 2;
                on-click = terminalRunCmd "htop";
              };

              memory = {
                format = "{percentage}% 󰾆";
                tooltip-format = "RAM: {used:0.1f}G/{total:0.1f}G";
                interval = 2;
                on-click = terminalRunCmd "htop";
              };

              "memory#swap" = {
                format = "{swapPercentage}% 󰓡";
                tooltip-format = "Swap: {swapUsed:0.1f}G/{swapTotal:0.1f}G";
                interval = 2;
                on-click = terminalRunCmd "htop";
              };

              disk = {
                format = "/: {percentage_used}% 󰋊";
                paths = [ "/" ];
                tooltip-format = "Used on /: {used} / {total}";
                interval = 30;
                on-click = terminalShellCmd "echo && df -h | less";
              };

            }
            // lib.optionalAttrs config.nx.linux.storage."luks-data-drive".enable {
              "disk#2" = {
                format = "data: {percentage_used}% 󰆼";
                paths = [ "/data" ];
                tooltip-format = "Used on /data: {used} / {total}";
                interval = 30;
                on-click = terminalShellCmd "echo && df -h | less";
              };
            }
            // lib.optionalAttrs config.nx.linux.storage."luks-data-drive-extra".enable {
              "disk#3" = {
                format = "extra: {percentage_used}% 󰆼";
                paths = [ "/data-extra" ];
                tooltip-format = "Used on /data-extra: {used} / {total}";
                interval = 30;
                on-click = terminalShellCmd "echo && df -h | less";
              };
            }
            // {

              temperature = {
                format = "{temperatureC}°C ";
                thermal-zone = 0;
                on-click = terminalShellCmd "echo && sensors | less";
              };

              load = {
                format = "{load1} 󰾅";
                on-click = terminalRunCmd "htop";
              };

              systemd-failed-units = {
                hide-on-ok = true;
                format = "✗ {nr_failed}";
                format-ok = "";
                system = true;
                user = true;
                on-click = terminalShellCmd ''echo && echo -e "\033[1;32m=== SYSTEM FAILED UNITS ===\033[0m" && echo && systemctl --failed --no-pager && echo && echo && echo && echo && echo -e "\033[1;32m=== USER FAILED UNITS ===\033[0m" && echo && systemctl --user --failed --no-pager && echo && echo && echo && echo "Press any key to exit..." && read -n 1'';
              };

              "group/timegroup" = {
                orientation = "horizontal";
                modules = [ "clock" ];
              };

              clock = {
                format-alt = "󰃭 {:%I:%M %p}";
                format = "󰃭 {:%I:%M %p, %d/%m/%EY}";
                tooltip-format = "<big>{:%Y %B}</big>\n<tt><small>{calendar}</small></tt>";
                calendar = {
                  mode = "year";
                  mode-mon-col = 3;
                  weeks-pos = "left";
                  on-scroll = 1;
                  format = {
                    months = "<span color='${config.nx.preferences.theme.colors.main.foregrounds.emphasized.html}'><b>{}</b></span>";
                    days = "<span color='${config.nx.preferences.theme.colors.main.foregrounds.secondary.html}'><b>{}</b></span>";
                    weeks = "<span color='${config.nx.preferences.theme.colors.main.base.cyan.html}'><b>W{}</b></span>";
                    weekdays = "<span color='${config.nx.preferences.theme.colors.main.base.yellow.html}'><b>{}</b></span>";
                    today = "<span color='${config.nx.preferences.theme.colors.main.foregrounds.primary.html}'><b><u>{}</u></b></span>";
                  };
                };
              };

              "group/statusgroup" = {
                orientation = "horizontal";
                modules = [
                  "privacy"
                  "pulseaudio"
                  "custom/gap"
                  "pulseaudio/slider"
                  "custom/gap"
                ]
                ++ (lib.optionals (self.isModuleEnabled "bluetooth.bluetooth") [
                  "custom/separator"
                  "bluetooth"
                ])
                ++ [
                  "custom/separator"
                  "network"
                  "custom/separator"
                ]
                ++ (lib.optionals self.settings.showBattery [
                  "battery"
                  "custom/separator"
                ]);
              };

              privacy = {
                icon-spacing = 4;
                icon-size = 18;
                transition-duration = 250;
                modules = [
                  {
                    type = "screenshare";
                    tooltip = true;
                    tooltip-icon-size = 24;
                  }
                  {
                    type = "audio-out";
                    tooltip = true;
                    tooltip-icon-size = 24;
                  }
                  {
                    type = "audio-in";
                    tooltip = true;
                    tooltip-icon-size = 24;
                  }
                ];
                ignore-monitor = true;
              };

              pulseaudio = {
                format = "{icon} {volume}%";
                format-muted = "󰖁 Muted";
                format-icons = {
                  headphone = "󰋋";
                  hands-free = "󰋎";
                  headset = "󰋎";
                  phone = "󰄜";
                  portable = "󰄜";
                  car = "󰄋";
                  default = [
                    "󰕿"
                    "󰖀"
                    "󰕾"
                  ];
                };
                on-click = "pavucontrol";
                on-click-right = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
              };

              "pulseaudio/slider" = {
                min = 0;
                max = 100;
                orientation = "horizontal";
              };

              bluetooth = {
                format = "󰂯 {status}";
                format-disabled = "󰂲 Off";
                format-off = "󰂲 Off";
                format-on = "󰂯 On";
                format-connected = "󰂱 {device_alias}";
                format-connected-battery = "󰂱 {device_alias} ({device_battery_percentage}%)";
                format-no-controller = "󰂲 Off";
                tooltip-format = "{controller_alias}\t{controller_address}\n\n{num_connections} connected";
                tooltip-format-connected = "{controller_alias}\t{controller_address}\n\n{num_connections} connected\n\n{device_enumerate}";
                tooltip-format-enumerate-connected = "{device_alias}\t{device_address}";
                tooltip-format-enumerate-connected-battery = "{device_alias}\t{device_address}\t({device_battery_percentage}%)";
                on-click = "blueman-manager";
              };

              network = {
                format-wifi = "󰤨 {signalStrength}%";
                format-ethernet = "󰤨 {ifname}";
                format-linked = "󰤨 {ifname}";
                format-disconnected = "󰤭 Disconnected";
                tooltip-format-wifi = "SSID: {essid}\nStrength: {signalStrength}%";
                on-click = terminalShellCmd ''echo && echo -e "\033[1;32mip addr\033[0m" && echo && ip addr && echo && echo && echo && echo "Press any key to exit..." && read -n 1'';
              }
              // lib.optionalAttrs self.settings.useConfiguredGUIPrograms (
                if programsConfig ? installSystemSettings then
                  {
                    on-click = "kcmshell6 kcm_networkmanagement";
                  }
                else
                  { }
              );

              tray = {
                icon-size = 23;
                show-passive-items = true;
                reverse-direction = true;
                spacing = 10;
              };
            }
            // lib.optionalAttrs self.settings.showBattery {
              battery = {
                states = {
                  warning = 30;
                  critical = 15;
                };
                format = "{icon} {capacity}%";
                format-charging = "󰂄 {capacity}%";
                format-plugged = "󰂄 {capacity}%";
                format-icons = [
                  "󰂎"
                  "󰁺"
                  "󰁻"
                  "󰁼"
                  "󰁽"
                  "󰁾"
                  "󰁿"
                  "󰂀"
                  "󰂁"
                  "󰂂"
                  "󰁹"
                ];
              };
            };
          };

          style =
            let
              background = config.nx.preferences.theme.colors.main.backgrounds.primary.html;
            in
            ''
              * {
                border: none;
                background-color: ${background};
                border-radius: 0px;
                min-height: 0;
                font-size: 18px;
              }

              window#waybar {
                background-color: ${background};
                transition-property: background-color;
                transition-duration: 0.5s;
              }

              .modules-left > widget:first-child > *:not(#workspacesgroup) {
                padding: 4px 5px 4px 5px;
                margin: 0px 5px 0px 4px;
                background-color: ${background};
              }

              #workspacesgroup {
                padding: 0px 0px 0px 0px;
                margin: 0px 2px 0px 2px;
                background-color: ${background};
              }

              .modules-center > widget > *,
              .modules-right > widget > *,
              .modules-left > widget:not(:first-child) > * {
                padding: 4px 5px 4px 5px;
                margin: 0px 0px 0px 0px;
                background-color: ${background};
              }

              #workspaces button {
                padding: 10px 4px 10px 4px;
                margin: 0 0px;
                background-color: ${background};
                color: ${config.nx.preferences.theme.colors.main.foregrounds.subtle.html};
                border-radius: 0px;
                transition: all 0.3s ease;
              }

              #workspaces button * {
                background-color: ${background};
              }

              #workspaces .button {
                background-color: ${background};
              }

              #workspaces .button:hover {
                background-color: ${background};
              }

              #workspaces button.active, #workspaces button.focused, #workspaces button:hover {
                color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
              }

              #workspaces button.urgent label {
                color: ${config.nx.preferences.theme.colors.semantic.warning.html};
              }

              #workspaces:hover {
                background-color: ${background};
              }

              #workspaces button:hover {
                color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
                background-color: rgba(200, 200, 200, 0.05);
              }

              #workspaces {
                border: none;
              }

              #workspaces, #clock,
              #cpu, #memory, #memory.swap, #disk, #disk.2, #disk.3, #systemd-failed-units, #load, #temperature,
              #privacy, #pulseaudio, #bluetooth, #network, #battery, #tray, #window, #window.app-id {
                padding: 12px 12px;
                background-color: ${background};
                border: none;
              }

              #cpu:hover, #memory:hover, #memory.swap:hover, #disk:hover, #disk.2:hover, #disk.3:hover, #systemd-failed-units:hover, #load:hover, #temperature:hover,
              #privacy:hover, #pulseaudio:hover, #bluetooth:hover, #network:hover, #battery:hover {
                background-color: rgba(200, 200, 200, 0.05);
              }

              #workspacesgroup, #systemgroup, #windowgroup, #statusgroup, #timegroup, #traygroup {
                border: 1px solid rgba(0, 0, 0, 0);
                background-color: ${background};
                border: none;
              }

              #workspacesgroup:hover {
                background-color: ${background};
              }

              #systemgroup:hover, #windowgroup:hover, #statusgroup:hover, #timegroup:hover, #traygroup:hover {
                border: 1px solid ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
              }

              #tray menu {
                font-size: 14px;
              }

              #tray menu * {
                font-size: 14px;
              }

              #window, #window.app-id {
                min-width: 50px;
              }

              #window {
                color: ${config.nx.preferences.theme.colors.main.foregrounds.emphasized.html};
              }

              #window.app-id {
                color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
              }

              #battery.warning {
                color: ${config.nx.preferences.theme.colors.semantic.warning.html};
              }

              #systemd-failed-units.ok {
                color: ${config.nx.preferences.theme.colors.semantic.success.html};
              }

              #systemd-failed-units.degraded {
                color: ${config.nx.preferences.theme.colors.semantic.error.html};
              }

              #systemd-failed-units {
                color: ${config.nx.preferences.theme.colors.semantic.error.html};
              }

              #battery.critical {
                color: ${config.nx.preferences.theme.colors.semantic.error.html};
                animation: blink 1s linear infinite;
              }

              #custom-separator {
                color: ${config.nx.preferences.theme.colors.separators.normal.html};
                margin: 0 1px;
                padding: 0 5px;
              }

              #custom-arrow {
                color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
                margin: 0 1px;
                padding: 0 5px;
                font-size: 24px;
              }

              #custom-gap {
                margin: 0 1px;
                padding: 0 1px;
              }

              #custom-nix {
                background-image: url("${themedNixIcon}/share/icons/themed-nix-snowflake.svg");
                background-size: 42px;
                background-repeat: no-repeat;
                background-position: center;
                min-width: 40px;
                color: transparent;
                transition: all 0.3s ease;
              }

              #custom-nix:hover {
                background-color: rgba(100, 150, 255, 0.2);
                border: 1px solid ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
                opacity: 0.8;
              }
              ${lib.optionalString (self.isModuleEnabled "desktop.niri") ''
                #custom-nix.on {
                  background-image: url("${themedNixIconCentered}/share/icons/themed-nix-snowflake.svg");
                }
              ''}

              window#waybar.empty #windowgroup {
                opacity: 0;
                min-width: 0;
                margin: 0;
                padding: 0;
              }


              @keyframes blink {
                to {
                  background-color: rgba(255, 85, 85, 0.2);
                }
              }

              #pulseaudio-slider {
                  padding: 0;
                  margin: 0;
              }
              #pulseaudio-slider slider {
                  min-height: 0px;
                  min-width: 0px;
                  opacity: 0;
                  background-image: none;
                  border: none;
                  box-shadow: none;
                  background-color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
              }
              #pulseaudio-slider trough {
                  min-height: 10px;
                  min-width: 120px;
                  border-radius: 5px;
                  background-color: ${config.nx.preferences.theme.colors.main.backgrounds.tertiary.html};
              }
              #pulseaudio-slider highlight {
                  min-width: 10px;
                  border-radius: 5px;
                  background-color: ${config.nx.preferences.theme.colors.main.foregrounds.primary.html};
              }
            '';
        };

        programs.niri = lib.mkIf (self.isModuleEnabled "desktop.niri") {
          settings.binds = with config.lib.niri.actions; {
            "Mod+Y" = {
              action = spawn-sh "systemctl --user kill -s SIGUSR1 waybar.service";
              hotkey-overlay.title = "UI:Toggle waybar visibility";
            };
            "Mod+Shift+Y" = {
              action = spawn-sh "systemctl --user restart waybar.service";
              hotkey-overlay.title = "UI:Restart waybar";
            };
          };
        };
      };
  };
}
