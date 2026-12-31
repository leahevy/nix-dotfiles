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
  name = "bongocat";

  group = "desktop-modules";
  input = "linux";

  settings = {
    event = null;
    keyboardName = null;
    useKeydVirtual = false;
    output =
      if self ? host && self.host ? displays && self.host.displays ? main then
        self.host.displays.main
      else if self ? user && self.user ? displays && self.user.displays ? main then
        self.user.displays.main
      else
        null;
    package = pkgs.wayland-bongocat;
    xOffset = 665;
    catSize = 160;
    visibleFraction = 0.66;
  };

  module =
    let
      devicePath =
        if self.settings.event != null then
          self.settings.event
        else if self.settings.keyboardName != null then
          "/dev/input/by-id/usb-${
            builtins.replaceStrings [ " " ] [ "_" ] self.settings.keyboardName
          }-event-kbd"
        else if self.settings.useKeydVirtual then
          "auto-keyd"
        else
          null;
    in
    {
      enabled = config: {
        nx.linux.monitoring.journal-watcher.ignorePatterns = [
          {
            tag = "systemd-coredump";
            string = "Process [0-9]+ \\(bongocat\\) of user [0-9]+ dumped core";
          }
          {
            tag = "systemd-coredump";
            string = "Process [0-9]+ \\(bongocat\\) of user [0-9]+ dumped core";
            unitless = true;
          }
          {
            service = "nx-bongocat.service";
            string = "Main process exited, code=dumped, status=6/ABRT";
            user = true;
          }
        ];
        nx.linux.monitoring.journal-watcher.highlightPatterns = [
          {
            service = "nx-bongocat.service";
            string = "Failed with result 'core-dump'\\.";
            user = true;
            mapping = {
              label = "";
              title = "Bongocat";
              message = "Crashed and will restart.";
            };
          }
        ];
        nx.linux.desktop.common.graphicalSessionServices = lib.mkIf (devicePath != null) [ "nx-bongocat" ];
        nx.linux.desktop-modules.swayidle.scriptsOnUnlock = lib.mkIf (devicePath != null) [
          "${self.binDir}/bongocat-restart"
        ];
      };

      system =
        config:
        lib.mkIf (devicePath != null) {
          users.users.${self.host.mainUser.username}.extraGroups = [ "input" ];
        };

      home =
        config:
        let
          displayScale =
            if config.nx.linux.desktop.niri.enable then config.nx.linux.desktop.niri.mainDisplayScale else 1.0;
          isWidescreen = helpers.resolveFromHostOrUser config [ "displays" "mainIsWidescreen" ] false;
          widescreenFactor = if isWidescreen then (3440.0 / 1920.0) else 1.0;
          scaledXOffset = builtins.floor ((1.0 * self.settings.xOffset) * widescreenFactor / displayScale);
          overlayHeight = builtins.floor (self.settings.catSize * self.settings.visibleFraction);
          scaledYOffset = builtins.floor (
            self.settings.catSize * (1.0 - self.settings.visibleFraction) / 2.0
          );

          findKeydScript = pkgs.writeShellScript "find-keyd-device" ''
            for device in /dev/input/event*; do
              device_name=$(cat /sys/class/input/$(basename "$device")/device/name 2>/dev/null || echo "")
              if [[ "$device_name" == *"keyd virtual keyboard"* ]]; then
                echo "$device"
                exit 0
              fi
            done
            exit 1
          '';

          configContent = ''
            cat_x_offset=${builtins.toString scaledXOffset}
            cat_y_offset=${builtins.toString scaledYOffset}
            cat_align=center

            cat_height=${builtins.toString self.settings.catSize}

            overlay_height=${builtins.toString overlayHeight}
            overlay_opacity=0
            overlay_position=bottom
            layer=top

            idle_frame=0
            fps=30
            keypress_duration=120

            idle_sleep_timeout=10

            ${lib.optionalString (self.settings.output != null) "monitor=${self.settings.output}"}

            enable_debug=0
          '';

          startScript = pkgs.writeShellScript "bongocat-start" ''
            timeout=30
            while [ $timeout -gt 0 ] && [ -z "$WAYLAND_DISPLAY" ]; do
              echo "Waiting for Wayland display... ($timeout seconds left)"
              sleep 1
              timeout=$((timeout - 1))
            done

            if [ -z "$WAYLAND_DISPLAY" ]; then
              echo "ERROR: WAYLAND_DISPLAY not set after 30 seconds"
              exit 1
            fi

            echo "Wayland display: $WAYLAND_DISPLAY"

            ${
              if devicePath == "auto-keyd" then
                ''
                  DEVICE=$(${findKeydScript})
                  echo "Using keyd virtual keyboard: $DEVICE"
                ''
              else
                ''
                  DEVICE="${devicePath}"
                ''
            }

            cat > ~/.config/bongocat.conf << EOF
            ${configContent}
            keyboard_device=$DEVICE
            EOF

            exec ${self.settings.package}/bin/bongocat --config ~/.config/bongocat.conf --watch-config
          '';
        in
        lib.mkIf (devicePath != null) {
          home.packages = [ self.settings.package ];

          home.file."${defs.binDir}/bongocat-restart" = {
            text = ''
              #!/usr/bin/env bash
              if ! ${pkgs.systemd}/bin/systemctl --user is-active --quiet nx-bongocat; then
                ${pkgs.systemd}/bin/systemctl --user restart nx-bongocat || true
              fi
            '';
            executable = true;
          };

          systemd.user.services.nx-bongocat = {
            Unit = {
              Description = "Wayland Bongocat";
              StartLimitIntervalSec = 0;
            };

            Service = {
              Type = "exec";
              ExecStart = startScript;
              Restart = "always";
              RestartSec = "30s";
              TimeoutStartSec = 15;
            };

            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
          };
        };
    };
}
