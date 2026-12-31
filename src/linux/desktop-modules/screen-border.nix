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
  name = "screen-border";

  group = "desktop-modules";
  input = "linux";

  description = "Screen border overlay drawn at all output edges via layer shell.";

  options = {
    thickness = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "Explicit border thickness in logical pixels, overrides all derived values.";
    };
    color = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Explicit border color as a CSS hex string, overrides host and niri colors.";
    };
    useNiriThickness = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Derive thickness from niri border width when niri is enabled.";
    };
    useNiriColor = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Derive color from niri active border color when niri is enabled.";
    };
    useHostColor = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Derive color from the machine identifier initial, taking precedence over niri color.";
    };
    bottomBarOnly = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Draw only a thick bottom strip instead of a full four-sided frame.";
    };
    alpha = lib.mkOption {
      type = lib.types.float;
      default = 1.0;
      description = "Opacity of host-color strips in full-frame mode.";
    };
    darkOverlayAlpha = lib.mkOption {
      type = lib.types.float;
      default = 0.0;
      description = "Opacity of a black overlay blended over the bottom strip color to darken it.";
    };
  };

  module = {
    enabled = config: {
      nx.linux.desktop.common.graphicalSessionServices = [ "nx-screen-border" ];
    };

    home =
      {
        config,
        thickness,
        color,
        useNiriThickness,
        useNiriColor,
        useHostColor,
        bottomBarOnly,
        alpha,
        darkOverlayAlpha,
        ...
      }:
      let
        defaultThickness = 4;
        defaultColor = "#ffffff";

        toRgba =
          hex: a:
          let
            rgb = helpers.hexToRgb hex;
          in
          "rgba(${toString rgb.r}, ${toString rgb.g}, ${toString rgb.b}, ${toString a})";

        effectiveThickness =
          if thickness != null then
            thickness
          else if config.nx.linux.desktop.niri.enable && useNiriThickness then
            lib.max 1 (
              if bottomBarOnly then
                config.programs.niri.settings.layout.border.width * 2 - 1
              else
                config.programs.niri.settings.layout.border.width * 3 / 4
            )
          else
            defaultThickness;

        separatorThickness = if bottomBarOnly then topThickness else 2;

        topThickness =
          if bottomBarOnly then
            if config.nx.linux.desktop.niri.enable && useNiriThickness then
              lib.max 1 (config.programs.niri.settings.layout.border.width / 2)
            else
              defaultThickness
          else
            effectiveThickness;

        showTopBar = bottomBarOnly && config.nx.linux.desktop-modules.waybar.enable;

        allCss =
          (
            if bottomBarOnly then
              "window.bottom-strip { background-color: black; } window.top-strip { background-color: ${effectiveColor}; }"
            else
              "window.bottom-strip { background-color: ${toRgba effectiveColor alpha}; background-image: linear-gradient(rgba(0,0,0,${toString darkOverlayAlpha}), rgba(0,0,0,${toString darkOverlayAlpha})); } window.top-strip { background-color: ${toRgba effectiveColor alpha}; background-image: linear-gradient(rgba(0,0,0,${toString darkOverlayAlpha}), rgba(0,0,0,${toString darkOverlayAlpha})); }"
          )
          + " .border-top-line { background-color: ${effectiveColor}; }";

        activeEdgesPy =
          if bottomBarOnly then
            if showTopBar then "['bottom', 'top']" else "['bottom']"
          else
            "['top', 'bottom', 'left', 'right']";

        hostColor = helpers.hostColor config self;

        effectiveColor =
          if color != null then
            color
          else if useHostColor then
            hostColor
          else if config.nx.linux.desktop.niri.enable && useNiriColor then
            config.programs.niri.settings.layout.border.active.color
          else
            defaultColor;

        borderPy = pkgs.writeText "nx-screen-border.py" ''
          #!${pkgs.python3}/bin/python3
          import gi
          gi.require_version('Gtk4LayerShell', '1.0')
          gi.require_version('Gtk', '4.0')
          from gi.repository import Gtk4LayerShell
          from gi.repository import Gtk, Gdk

          BOTTOM_THICKNESS = ${toString effectiveThickness}
          TOP_THICKNESS = ${toString topThickness}
          BOTTOM_ONLY = ${if bottomBarOnly then "True" else "False"}

          EDGE_CFG = {
              'top':    ([Gtk4LayerShell.Edge.TOP, Gtk4LayerShell.Edge.LEFT, Gtk4LayerShell.Edge.RIGHT], 1, TOP_THICKNESS),
              'bottom': ([Gtk4LayerShell.Edge.BOTTOM, Gtk4LayerShell.Edge.LEFT, Gtk4LayerShell.Edge.RIGHT], 1, BOTTOM_THICKNESS),
              'left':   ([Gtk4LayerShell.Edge.LEFT, Gtk4LayerShell.Edge.TOP, Gtk4LayerShell.Edge.BOTTOM], BOTTOM_THICKNESS, 1),
              'right':  ([Gtk4LayerShell.Edge.RIGHT, Gtk4LayerShell.Edge.TOP, Gtk4LayerShell.Edge.BOTTOM], BOTTOM_THICKNESS, 1),
          }

          ACTIVE_EDGES = ${activeEdgesPy}

          strips = {}


          def make_strip(monitor, edge):
              anchors, w, h = EDGE_CFG[edge]
              win = Gtk.Window()
              win.set_decorated(False)
              Gtk4LayerShell.init_for_window(win)
              Gtk4LayerShell.set_monitor(win, monitor)
              Gtk4LayerShell.set_layer(win, Gtk4LayerShell.Layer.BOTTOM)
              Gtk4LayerShell.set_exclusive_zone(win, 0)
              for a in anchors:
                  Gtk4LayerShell.set_anchor(win, a, True)
              win.set_default_size(w, h)
              win.add_css_class('top-strip' if edge == 'top' else 'bottom-strip')
              if edge == 'bottom' and BOTTOM_ONLY:
                  box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
                  line = Gtk.Box()
                  line.set_size_request(-1, ${toString separatorThickness})
                  line.add_css_class('border-top-line')
                  fill = Gtk.Box()
                  fill.set_vexpand(True)
                  fill.set_hexpand(True)
                  box.append(line)
                  box.append(fill)
                  win.set_child(box)
              win.present()
              return win


          def monitor_key(m):
              return m.get_connector() or str(id(m))


          def add_monitor(monitor):
              key = monitor_key(monitor)
              strips[key] = [make_strip(monitor, e) for e in ACTIVE_EDGES]
              print(f'added border on {key}', flush=True)


          def remove_monitor(monitor):
              key = monitor_key(monitor)
              for win in strips.pop(key, []):
                  if win:
                      win.destroy()
              print(f'removed border on {key}', flush=True)


          def sync(model, active):
              current = {}
              for i in range(model.get_n_items()):
                  m = model.get_item(i)
                  current[monitor_key(m)] = m
              for k, m in list(active.items()):
                  if k not in current:
                      remove_monitor(m)
                      del active[k]
              for k, m in current.items():
                  if k not in active:
                      active[k] = m
                      add_monitor(m)


          def main():
              app = Gtk.Application(application_id='org.nx.screen-border')

              def on_activate(app):
                  display = Gdk.Display.get_default()
                  css = Gtk.CssProvider()
                  css.load_from_string('${allCss}')
                  Gtk.StyleContext.add_provider_for_display(
                      display, css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
                  )
                  app.hold()
                  model = display.get_monitors()
                  active = {}
                  sync(model, active)
                  model.connect('items-changed', lambda m, *_: sync(m, active))

              app.connect('activate', on_activate)
              app.run([])


          if __name__ == '__main__':
              main()
        '';

        borderScript = pkgs.python3Packages.buildPythonApplication {
          pname = "nx-screen-border";
          version = "0.1";
          format = "other";

          nativeBuildInputs = [
            pkgs.gobject-introspection
            pkgs.wrapGAppsHook4
          ];

          buildInputs = [
            pkgs.gtk4
            pkgs.gtk4-layer-shell
          ];

          propagatedBuildInputs = [
            pkgs.python3Packages.pygobject3
          ];

          makeWrapperArgs = [
            "--set"
            "LD_PRELOAD"
            "${helpers.packageFile args pkgs.gtk4-layer-shell "lib/libgtk4-layer-shell.so"}"
          ];

          dontUnpack = true;

          installPhase = ''
            runHook preInstall
            install -Dm755 ${borderPy} $out/bin/nx-screen-border
            runHook postInstall
          '';
        };
      in
      {
        home.packages = [ borderScript ];

        systemd.user.services.nx-screen-border = {
          Unit = {
            Description = "Screen border overlay";
            StartLimitIntervalSec = 0;
          };
          Service = {
            Type = "exec";
            ExecStart = "${borderScript}/bin/nx-screen-border";
            Restart = "on-failure";
            RestartSec = "5s";
            Environment = [ "GSK_RENDERER=gl" ];
          };
          Install = {
            WantedBy = [ "graphical-session.target" ];
          };
        };
      };
  };
}
