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
  fjPrivateEtc =
    if self.user.isStandalone then
      "ssl,nx,machine-id,nix,resolv.conf,nsswitch.conf,hosts,passwd,group,hostname,localtime,locale.conf,login.defs,protocols,alsa,pipewire,fonts"
    else
      "ssl,nx,machine-id,nix";
  firejailProfileText = ''
    whitelist ''${HOME}/.vibe
    read-only ''${HOME}/.vibe/AGENTS.md
    read-only ''${HOME}/.vibe/skills
    whitelist ''${HOME}/.cache/nix
    whitelist ''${HOME}/${defs.binDir}/mcp-neovim-server-wrapper
    whitelist ''${HOME}/.local/share/nx/inputs
    read-only ''${HOME}/.local/share/nx/inputs
    dbus-user filter
    dbus-user.talk org.freedesktop.Notifications
    private-dev
    private-etc ${fjPrivateEtc}
    private-tmp
    blacklist /var
    ${if !self.user.isStandalone then "blacklist /persist" else "# standalone: no /persist"}
    blacklist /root
    blacklist /sys
    blacklist /boot
    blacklist /srv
  '';
in
{
  name = "vibe";
  description = "Mistral Vibe CLI coding assistant";

  group = "dev";
  input = "common";

  unfree = [
    "textual-speedups"
  ];

  options = {
    style = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf helpers.optionsHelpers.recursiveStringListType);
      default = { };
      description = "Mistral Vibe-specific style rules merged on top of shared agent style rules.";
    };

    instructions = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf helpers.optionsHelpers.recursiveStringListType);
      default = { };
      description = "Mistral Vibe-specific instructions merged on top of shared agent instructions.";
    };

    skills = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.either lib.types.str (
          lib.types.submodule {
            options = {
              description = lib.mkOption {
                type = lib.types.nullOr lib.types.str;
                default = null;
                description = "Skill description.";
              };
              text = lib.mkOption {
                type = lib.types.str;
                description = "Skill instructions.";
              };
            };
          }
        )
      );
      default = { };
      description = "Mistral Vibe-specific skills merged with shared agent skills.";
    };

    defaultAgent = lib.mkOption {
      type = lib.types.enum [
        "default"
        "plan"
        "accept-edits"
        "auto-approve"
      ];
      default = "default";
      description = "Default agent mode controlling tool approval behavior.";
    };
  };

  submodules = {
    common = {
      dev = [ "agents" ];
      security = [ "firejail" ];
    };
  };

  module = {
    overlays = [
      (final: prev: {
        mistral-vibe =
          let
            ourExt = _: pyPrev: {
              jsonpath-python = pyPrev.jsonpath-python.overridePythonAttrs (_: {
                doCheck = false;
              });
            };
            pkgFn = import "${prev.path}/pkgs/by-name/mi/mistral-vibe/package.nix";
            useNewInterface = (builtins.functionArgs pkgFn) ? python3Packages;
            python3 = prev.python3 // {
              override =
                args:
                prev.python3.override (
                  if args ? packageOverrides then
                    args // { packageOverrides = lib.composeExtensions ourExt args.packageOverrides; }
                  else
                    args // { packageOverrides = ourExt; }
                );
            };
          in
          if useNewInterface then prev.mistral-vibe else prev.mistral-vibe.override { inherit python3; };
      })
    ];

    enabled = config: {
      nx.common.dev.agents.enabledAgents = [ "vibe" ];

      nx.common.dev.vibe.instructions = lib.mkOrder 200 {
        "90 - Vibe" = [
          "$NX_AGENTS_PLANS_DIR is always set by the vibe wrapper to the full repo-scoped plans directory (e.g. ~/.local/share/nx/agents/plans/-home-user--project); it already contains the slug and is the plans dir itself, not a parent. Use it directly: `mkdir -p $NX_AGENTS_PLANS_DIR/archive && mkdir -p $NX_AGENTS_PLANS_DIR/tmp && ls $NX_AGENTS_PLANS_DIR`. Never create archive or tmp outside this path."
          "When a plan is finished or abandoned, move its file into the 'archive' subdirectory of the plans directory instead of deleting it, so only active plans stay at the top level."
          "The 'tmp' subdirectory of the plans directory is a session-spanning scratch area for this project. Use it when you need to create intermediate files that must survive across sessions."
        ];
      };
    };

    linux.system = { config, ... }: {
      environment.etc."firejail/vibe.profile".text = firejailProfileText;
    };

    linux.standalone = { config, ... }: {
      home.file.".config/firejail/vibe.profile".text = firejailProfileText;
    };

    home =
      {
        config,
        style,
        instructions,
        skills,
        defaultAgent,
        ...
      }:
      let
        sharedAgents = config.nx.common.dev.agents;
        renderMerged = self.common.dev.agents.exports.renderMerged;
        renderPrograms = self.common.dev.agents.exports.renderPrograms;

        mergedContext = renderMerged [
          sharedAgents.style
          style
          sharedAgents.instructions
          instructions
          (renderPrograms sharedAgents.programs)
        ];

        mergedSkills = sharedAgents.skills // skills;

        mcpServersList = lib.mapAttrsToList (
          name: cfg:
          {
            inherit name;
          }
          // lib.optionalAttrs (!(cfg ? transport)) { transport = "stdio"; }
          // cfg
          // {
            env = {
              HOME = self.user.home;
            }
            // (cfg.env or { });
          }
        ) sharedAgents.mcpServers;

        nixSettings = (pkgs.formats.json { }).generate "vibe-nix-settings.json" (
          {
            default_agent = defaultAgent;
            enable_telemetry = false;
            skill_paths = [ "${self.user.home}/.vibe/skills" ];
            mcp_servers = mcpServersList;
          }
          // (
            if lib.versionOlder pkgs.mistral-vibe.version "3" then
              { enable_auto_update = false; }
            else
              { enable_update_checks = false; }
          )
        );

        python = pkgs.python3.withPackages (p: [ p.tomli-w ]);

        mergeScript = pkgs.writeScript "vibe-merge-config" ''
          #!${python}/bin/python3
          import json, os, tomllib, tomli_w

          cfg_path = os.path.join(os.environ['HOME'], '.vibe', 'config.toml')

          with open('${nixSettings}') as f:
              nix = json.load(f)

          if os.path.islink(cfg_path):
              os.unlink(cfg_path)

          if os.path.exists(cfg_path):
              with open(cfg_path, 'rb') as f:
                  existing = tomllib.load(f)
              merged = existing | nix
          else:
              merged = nix

          with open(cfg_path, 'wb') as f:
              tomli_w.dump(merged, f)
        '';

        skillStoreFiles = lib.mapAttrs (
          name: value:
          let
            payload =
              if lib.isString value then
                {
                  description = "Custom skill ${name}.";
                  text = value;
                }
              else
                {
                  description = value.description or "Custom skill ${name}.";
                  text = value.text;
                };
          in
          pkgs.writeText "vibe-skill-${name}.md" ''
            ---
            name: ${builtins.toJSON name}
            description: ${builtins.toJSON payload.description}
            ---

            ${payload.text}
          ''
        ) mergedSkills;

        skillsScript = pkgs.writeShellScript "vibe-materialize-skills" ''
          skills_dir="$HOME/.vibe/skills"
          mkdir -p "$skills_dir"
          find "$skills_dir" -mindepth 2 -maxdepth 2 -name 'SKILL.md' -delete
          find "$skills_dir" -mindepth 1 -maxdepth 1 -type d -empty -delete

          ${lib.concatStringsSep "\n" (
            lib.mapAttrsToList (name: storeFile: ''
              mkdir -p "$skills_dir/${name}"
              cp -f ${storeFile} "$skills_dir/${name}/SKILL.md"
            '') skillStoreFiles
          )}
        '';

        sandboxRunUserDirs = [
          "nvim-sockets"
          "pipewire-0"
          "pipewire-0.lock"
          "pipewire-0-manager"
          "pipewire-0-manager.lock"
          "pulse"
          "wayland-0"
          "wayland-1"
        ];
        sandboxRunDirWhitelist = [
          "booted-system"
          "credentials"
          "current-system"
          "firejail"
          "user"
        ];

        fjBin = if self.user.isStandalone then "/usr/bin/firejail" else "/run/wrappers/bin/firejail";
        fjProfile =
          if self.user.isStandalone then
            "$HOME/.config/firejail/vibe.profile"
          else
            "/etc/firejail/vibe.profile";

        runWhitelists = lib.concatMapStrings (
          d: "              --whitelist=\"/run/user/\$_uid/${d}\" \\\n"
        ) sandboxRunUserDirs;

        commonSetupScript = ''
          if [ "$EUID" -eq 0 ]; then
            printf "\033[1;31m\033[1mError: vibe must not be run as root.\033[0m\n" >&2
            exit 1
          fi
          if ! ${pkgs.git}/bin/git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
            printf "\033[1;31m\033[1mError: vibe must be run from inside a git repository.\033[0m\n" >&2
            exit 1
          fi
          if [ -z "''${NX_AGENTS_PLANS_DIR:-}" ]; then
            slug="''${PWD//[\/.]/-}"
            NX_AGENTS_PLANS_DIR="$HOME/.local/share/nx/agents/plans/$slug"
          fi
          mkdir -p "$NX_AGENTS_PLANS_DIR/archive"
          mkdir -p "$NX_AGENTS_PLANS_DIR/tmp"
          mkdir -p "$HOME/.vibe"
          ${lib.optionalString self.isLinux ''
            mkdir -p "''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}/nvim-sockets"
          ''}
          export NX_AGENTS_PLANS_DIR
        '';

        wrapperOptionParsingScript = ''
          _extra_wl_args=()
          _extra_dirs=()
          _passthrough_args=()
          while [[ $# -gt 0 ]]; do
            case "$1" in
              --add-dir|-D)
                shift
                if [[ $# -eq 0 ]]; then
                  printf '\033[1;31m\033[1mError: --add-dir requires a directory argument\033[0m\n' >&2
                  exit 1
                fi
                _expanded="''${1/#\~/$HOME}"
                _current=$(${pkgs.coreutils}/bin/realpath -sm "$_expanded")
                _normalized="$_current"
                _seen_links=("$_current")
                _add_extra_dir() {
                  case "$1" in
                    /nix|/nix/*) ;;
                    *) _extra_wl_args+=("--whitelist=$1") ; _extra_dirs+=("$1") ;;
                  esac
                }
                _fail_outside_home() {
                  printf '\033[1;31mError:\033[0m --add-dir %s: symlink %s -> %s escapes $HOME\n\033[1mUse real path:\033[0m %s\n' \
                    "$1" "$2" "$3" "$4" >&2
                  exit 1
                }
                _add_extra_dir "$_current"
                while [ -L "$_current" ]; do
                  _prev_current="$_current"
                  _link=$(${pkgs.coreutils}/bin/readlink "$_current")
                  [[ "$_link" != /* ]] && _link="$(${pkgs.coreutils}/bin/dirname "$_current")/$_link"
                  _current=$(${pkgs.coreutils}/bin/realpath -sm "$_link")
                  _loop=0
                  for _s in "''${_seen_links[@]}"; do [[ "$_s" == "$_current" ]] && { _loop=1; break; }; done
                  [[ $_loop -eq 1 ]] && break
                  if [[ ("$_prev_current" == "$HOME" || "$_prev_current" == "$HOME"/*) && "$_current" != "$HOME" && "$_current" != "$HOME"/* ]]; then
                    _fail_outside_home "$1" "$_prev_current" "$_current" "$(${pkgs.coreutils}/bin/realpath -m "$_expanded")"
                  fi
                  _seen_links+=("$_current")
                  _add_extra_dir "$_current"
                done
                _fully_resolved=$(${pkgs.coreutils}/bin/realpath -m "$_expanded")
                _loop=0
                for _s in "''${_seen_links[@]}"; do [[ "$_s" == "$_fully_resolved" ]] && { _loop=1; break; }; done
                [[ $_loop -eq 0 ]] && _add_extra_dir "$_fully_resolved"
                if [[ "$_normalized" != "$_fully_resolved" ]]; then
                  _p="$_normalized"
                  while [[ "$_p" != "/" && "$_p" != "." ]]; do
                    _p=$(${pkgs.coreutils}/bin/dirname "$_p")
                    [[ "$_p" == "/" ]] && break
                    if [ -L "$_p" ]; then
                      _p_target=$(${pkgs.coreutils}/bin/realpath -m "$_p")
                      if [[ "$_p_target" != "$HOME" && "$_p_target" != "$HOME"/* ]]; then
                        _fail_outside_home "$1" "$_p" "$_p_target" "$_fully_resolved"
                      fi
                      _loop=0
                      for _s in "''${_seen_links[@]}"; do [[ "$_s" == "$_p" ]] && { _loop=1; break; }; done
                      if [[ $_loop -eq 0 ]]; then
                        _seen_links+=("$_p")
                        _add_extra_dir "$_p"
                      fi
                    fi
                  done
                fi
                shift
                ;;
              --help|-h)
                printf 'Usage: vibe [WRAPPER OPTIONS] [-- VIBE OPTIONS...]\n'
                printf '\n'
                printf 'Wrapper options:\n'
                printf '  --add-dir DIR, -D DIR  Add DIR to the firejail sandbox whitelist\n'
                printf '  --help         Show this help\n'
                printf '\n'
                printf 'Separate wrapper options from Vibe options with --.\n'
                exit 0
                ;;
              --)
                shift
                _passthrough_args+=("$@")
                break
                ;;
              *)
                _passthrough_args+=("$1")
                shift
                ;;
            esac
          done
          set -- "''${_passthrough_args[@]}"
          if [[ ''${#_extra_dirs[@]} -gt 0 ]]; then
            printf -v VIBE_SANDBOX_EXTRA_DIRS '%s:' "''${_extra_dirs[@]}"
            VIBE_SANDBOX_EXTRA_DIRS="''${VIBE_SANDBOX_EXTRA_DIRS%:}"
            export VIBE_SANDBOX_EXTRA_DIRS
          fi
        '';

        mkSandboxExecBody = debug: ''
          ${lib.optionalString self.user.isStandalone ''
            if [ ! -x /usr/bin/firejail ]; then
              printf "\033[1;31m\033[1mError: firejail not found; run: nx install\033[0m\n" >&2
              exit 1
            fi
          ''}
          git_root=$(${pkgs.git}/bin/git rev-parse --show-toplevel 2>/dev/null)
          if [ -z "$git_root" ]; then
            git_root="$PWD"
          fi
          if [ "$git_root" = "$HOME" ]; then
            printf "\033[1;31m\033[1mError: refusing to sandbox with home dir as git root; use vibe-unsafe\033[0m\n" >&2
            exit 1
          fi
          export VIBE_ISOLATION_CONTEXT=sandbox
          _uid=$(id -u)
          mkdir -p "/tmp/vibe-$_uid"
          _rpath=$(realpath "$git_root" 2>/dev/null || printf '%s' "$git_root")
          _data_bl="--blacklist=/data"
          case "$_rpath" in
            /data|/data/*) _data_bl="" ;;
            *)
              for _ed in "''${_extra_dirs[@]}"; do
                case "$_ed" in
                  /data|/data/*) _data_bl="" ; break ;;
                esac
              done
              ;;
          esac
          _run_bl=""
          for _d in /run/*/; do
            _n="''${_d%/}"
            _n="''${_n##*/}"
            case "$_n" in
              ${lib.concatStringsSep "|" sandboxRunDirWhitelist}) ;;
              *)
                if [ ! -L "/run/$_n" ]; then
                  _run_bl="$_run_bl --blacklist=/run/$_n"
                fi
                ;;
            esac
          done
          if [ -d "$HOME/.config/nx/nxcore" ] && [ "$git_root" != "$HOME/.config/nx/nxcore" ]; then
            exec ${fjBin} ${lib.optionalString (!debug) "--quiet"} \
              --profile=${fjProfile} \
              --whitelist="$git_root" \
              --whitelist="$NX_AGENTS_PLANS_DIR" \
              --whitelist="$HOME/.config/nx/nxcore" \
              --read-only="$HOME/.config/nx/nxcore" \
              --whitelist="/tmp/vibe-$_uid" \
              "''${_extra_wl_args[@]}" \
              ${runWhitelists}              $_data_bl $_run_bl \
              -- "$@"
          else
            exec ${fjBin} ${lib.optionalString (!debug) "--quiet"} \
              --profile=${fjProfile} \
              --whitelist="$git_root" \
              --whitelist="$NX_AGENTS_PLANS_DIR" \
              --whitelist="/tmp/vibe-$_uid" \
              "''${_extra_wl_args[@]}" \
              ${runWhitelists}              $_data_bl $_run_bl \
              -- "$@"
          fi
        '';
        sandboxExecBody = mkSandboxExecBody false;
        sandboxExecBodyDebug = mkSandboxExecBody true;

        vibe-plain = pkgs.writeShellScriptBin "vibe" ''
          ${commonSetupScript}
          export VIBE_ISOLATION_CONTEXT=none
          exec ${pkgs.mistral-vibe}/bin/vibe "$@"
        '';

        vibe-firejail = pkgs.writeShellScriptBin "vibe" ''
          ${wrapperOptionParsingScript}
          ${commonSetupScript}
          set -- ${pkgs.mistral-vibe}/bin/vibe "$@"
          ${sandboxExecBody}
        '';

        vibe-unsafe-pkg = pkgs.writeShellScriptBin "vibe-unsafe" ''
          exec ${vibe-plain}/bin/vibe "$@"
        '';

        vibe-debug = pkgs.writeShellScriptBin "vibe-debug" ''
          ${wrapperOptionParsingScript}
          ${commonSetupScript}
          set -- ${pkgs.mistral-vibe}/bin/vibe "$@"
          ${sandboxExecBodyDebug}
        '';

        vibe-package = if self.isLinux then vibe-firejail else vibe-plain;
      in
      {
        home.packages = [
          vibe-package
        ]
        ++ lib.optionals self.isLinux [
          vibe-unsafe-pkg
          vibe-debug
        ];

        home.file = lib.mkIf (mergedContext != "") {
          ".vibe/AGENTS.md".text = mergedContext;
        };

        home.activation = {
          mergeVibeConfig = (self.hmLib config).dag.entryAfter [ "writeBoundary" ] ''
            run mkdir -p "$HOME/.vibe"
            run ${mergeScript} || echo "vibe: config merge failed (non-fatal)" >&2
          '';
          materializeVibeSkills = (self.hmLib config).dag.entryAfter [ "writeBoundary" ] ''
            run ${skillsScript} || echo "vibe: skill materialization failed (non-fatal)" >&2
          '';
        };

        home.persistence."${self.persist}" = {
          directories = [ ".vibe" ];
        };
      };
  };
}
