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
  name = "agents-harness";
  group = "dev";
  input = "common";

  description = "Shared guardrail and hook harness for all agent CLIs.";

  assertions = [ ];

  exports =
    exportArgs@{
      lib,
      pkgs,
      helpers,
      ...
    }:
    let
      autoDenyReasons = [
        "find with side-effecting action"
        "nix store traversal is blocked"
      ];

      forbiddenCommandWords = [
        "sudo"
        "mkfs"
        "dmesg"
        "pkill"
        "poweroff"
        "reboot"
      ];

      defaultBakedWebDomains = [
        "github.com"
        "docs.github.com"
        "gist.github.com"
        "api.github.com"
        "raw.githubusercontent.com"
        "gitlab.com"
        "nixos.wiki"
        "wiki.nixos.org"
        "discourse.nixos.org"
        "mynixos.com"
        "wiki.archlinux.org"
        "hackage.haskell.org"
        "haskell.org"
        "docs.anthropic.com"
        "code.claude.com"
        "platform.claude.com"
        "claude.com"
        "search.nixos.org"
        "nixos.org"
        "nix.dev"
        "man7.org"
        "systemd.io"
        "freedesktop.org"
        "docs.python.org"
        "doc.rust-lang.org"
        "docs.rs"
        "pkg.go.dev"
        "nix-community.github.io"
        "docs.renovatebot.com"
        "opencode.ai"
        "learn.chatgpt.com"
        "platform.openai.com"
        "docs.mistral.ai"
        "api-docs.deepseek.com"
      ];

      getPythonHookLib =
        { agentName }:
        ''
          import json
          import sys
          import os
          import re
          import shutil
          import subprocess
          from datetime import datetime

          HOME = os.path.expanduser("~")
          GIT = "${pkgs.git}/bin/git"


          def load(strict=False):
              try:
                  _raw = sys.stdin.read() or "{}"
                  debug_log("input", _raw)
                  return json.loads(_raw)
              except Exception:
                  if strict:
                      deny("guardrail could not parse the hook input")
                  return {}


          def emit(obj):
              json.dump(obj, sys.stdout)
              notify("emit")
              sys.exit(0)


          def deny(reason, event=None):
              debug_log("deny", reason)
              notify("deny")
              emit({"decision": "deny", "reason": reason})


          def ask(reason, event=None):
              debug_log("ask", reason)
              notify("ask")
              emit({"decision": "ask", "reason": reason})


          def allow(reason, event=None):
              debug_log("allow", reason)
              notify("allow")
              emit({"decision": "allow", "reason": reason})


          def context(text, event="session_start"):
              debug_log("context", event)
              sys.stdout.write(text + "\n")
              notify("context")
              sys.exit(0)


          def tool_input(data):
              ti = data.get("tool_input")
              return ti if isinstance(ti, dict) else {}


          def tool_path(data):
              ti = tool_input(data)
              return ti.get("file_path") or ti.get("path") or ti.get("notebook_path")


          def resolve(cwd, path):
              if not os.path.isabs(path):
                  path = os.path.join(cwd, path)
              return os.path.normpath(path)


          def under(path, base):
              return path == base or path.startswith(base + os.sep)


          def matches(text, patterns):
              return any(re.search(pattern, text) for pattern in patterns)


          def run(cmd, cwd):
              try:
                  result = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=5)
                  return result.stdout.strip()
              except Exception:
                  return ""


          def state_dir():
              base = os.environ.get("XDG_RUNTIME_DIR") or os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local", "state")
              path = os.path.join(base, "nx-${agentName}")
              os.makedirs(path, exist_ok=True)
              return path


          def safe_id(session_id):
              return re.sub(r"[^A-Za-z0-9_-]", "_", session_id or "default")


          def pointer_path(session_id):
              return os.path.join(state_dir(), "precompact-last-" + safe_id(session_id))


          def snapshot(src, session_id):
              if not src or not os.path.isfile(src):
                  return None
              directory = state_dir()
              dest = os.path.join(directory, "precompact-" + datetime.now().strftime("%Y%m%d-%H%M%S") + "-" + safe_id(session_id) + ".jsonl")
              shutil.copyfile(src, dest)
              with open(pointer_path(session_id), "w") as handle:
                  handle.write(dest + "\n")
              return dest


          def project_tree(root, max_depth=6, max_dirs=1000):
              root = os.path.abspath(root)
              dirs_out = []
              truncated = False
              for current, dirs, files in os.walk(root):
                  rel = os.path.relpath(current, root)
                  depth = 0 if rel == "." else rel.count(os.sep) + 1
                  dirs[:] = sorted(d for d in dirs if depth == 0 or not d.startswith("."))
                  if depth >= max_depth:
                      dirs[:] = []
                  if rel != "." and any(not f.startswith(".") for f in files):
                      if len(dirs_out) >= max_dirs:
                          truncated = True
                          break
                      dirs_out.append(rel + os.sep)
              dirs_out.sort()
              if truncated:
                  dirs_out.append("... (more entries omitted, limit " + str(max_dirs) + " reached)")
              return "\n".join(dirs_out)


          def full_files(root, max_depth=10, max_files=5000):
              root = os.path.abspath(root)
              files_out = []
              for current, dirs, files in os.walk(root):
                  rel = os.path.relpath(current, root)
                  depth = 0 if rel == "." else rel.count(os.sep) + 1
                  dirs[:] = sorted(d for d in dirs if not d.startswith("."))
                  if depth >= max_depth:
                      dirs[:] = []
                  prefix = "" if rel == "." else rel + os.sep
                  for name in sorted(f for f in files if not f.startswith(".")):
                      if len(files_out) >= max_files:
                          return None
                      files_out.append(prefix + name)
              files_out.sort()
              return "\n".join(files_out)


          def shallow_files(root, max_file_depth=1):
              root = os.path.abspath(root)
              files_out = []
              for current, dirs, files in os.walk(root):
                  rel = os.path.relpath(current, root)
                  depth = 0 if rel == "." else rel.count(os.sep) + 1
                  dirs[:] = sorted(d for d in dirs if not d.startswith("."))
                  if depth >= max_file_depth:
                      dirs[:] = []
                  if depth > max_file_depth:
                      continue
                  prefix = "" if rel == "." else rel + os.sep
                  for name in sorted(f for f in files if not f.startswith(".")):
                      files_out.append(prefix + name)
              files_out.sort()
              return "\n".join(files_out)


          _DEBUG = bool(os.environ.get("NX_${lib.strings.toUpper agentName}_DEBUG"))
          _DEBUG_PATH = os.path.join(
              os.environ.get("XDG_STATE_HOME") or os.path.join(HOME, ".local", "state"),
              "nx-${agentName}",
              "debug-" + os.environ.get("NX_${lib.strings.toUpper agentName}_DEBUG_TS", "unknown") + ".log",
          ) if _DEBUG else None


          def debug_log(tag, text=""):
              if not _DEBUG:
                  return
              try:
                  _line = json.dumps({"ts": datetime.now().strftime("%Y-%m-%dT%H:%M:%S"), "pid": os.getpid(), "hook": os.path.basename(sys.argv[0]), "tag": tag, "data": text}) + "\n"
                  with open(_DEBUG_PATH, "a") as _fh:
                      _fh.write(_line)
              except Exception:
                  pass
        '';

      mkPythonHook =
        hookLib: name: body:
        pkgs.writers.writePython3 name {
          flakeIgnore = [
            "E501"
            "E302"
            "E303"
            "E305"
            "E128"
            "E131"
            "E231"
            "W293"
            "W503"
          ];
        } (hookLib + body);

      buildFirejailProfile =
        extraLines:
        let
          fjPrivateEtc =
            if self.user.isStandalone then
              "ssl,nx,machine-id,nix,resolv.conf,nsswitch.conf,hosts,passwd,group,hostname,localtime,locale.conf,login.defs,protocols,alsa,pipewire,fonts"
            else
              "ssl,nx,machine-id,nix";
        in
        lib.concatStringsSep "\n" (
          extraLines
          ++ [
            "whitelist \${HOME}/.cache/nix"
            "whitelist \${HOME}/${defs.binDir}/mcp-neovim-server-wrapper"
            "whitelist \${HOME}/.local/share/nx/inputs"
            "read-only \${HOME}/.local/share/nx/inputs"
            "dbus-user filter"
            "dbus-user.talk org.freedesktop.Notifications"
            "private-dev"
            "private-etc ${fjPrivateEtc}"
            "private-tmp"
            "blacklist /var"
            (if !self.user.isStandalone then "blacklist /persist" else "# standalone: no /persist")
            "blacklist /root"
            "blacklist /sys"
            "blacklist /boot"
            "blacklist /srv"
          ]
        );

      buildSoundHookEntries =
        {
          agentName,
          config,
          sounds ? {
            enable = false;
            sink = null;
            hooks = { };
          },
          suppressedNotifications ? [ ],
          disabledByDefault ? [
            "Stop"
            "Notification"
          ],
        }:
        let
          agentNameUpper = lib.strings.toUpper agentName;
          soundFileMap = {
            Stop = "message-new-instant.oga";
            StopFailure = "dialog-warning.oga";
            Notification = "dialog-information.oga";
            PermissionRequest = "dialog-information.oga";
            PermissionDenied = "dialog-warning.oga";
            PostToolUseFailure = "dialog-warning.oga";
            TaskCompleted = "message-new-instant.oga";
            PreCompact = "dialog-information.oga";
            PostCompact = "message-new-instant.oga";
            Elicitation = "dialog-information.oga";
          };
          activeSoundHooks = lib.optionalAttrs sounds.enable (
            lib.filterAttrs (
              event: _: (sounds.hooks.${event} or false) && !(lib.elem event disabledByDefault)
            ) soundFileMap
          );
          resolvedSoundSink =
            if sounds.sink == null || !self.isLinux then
              null
            else
              let
                pipewireCfg = config.nx.linux.sound.pipewire;
              in
              if sounds.sink == "headset" then pipewireCfg.headsetSinkID else pipewireCfg.speakerSinkID;
          soundFilePaths = lib.mapAttrs (
            _event: file:
            helpers.packageFile exportArgs pkgs.sound-theme-freedesktop
              "share/sounds/freedesktop/stereo/${file}"
          ) soundFileMap;
          playCmd =
            event:
            let
              soundPath = soundFilePaths.${event};
              playArgs =
                if self.isLinux then
                  [ "${pkgs.pipewire}/bin/pw-play" ]
                  ++ lib.optionals (resolvedSoundSink != null) [
                    "--target"
                    resolvedSoundSink
                  ]
                  ++ [ soundPath ]
                else
                  [
                    "${pkgs.sox}/bin/play"
                    "-q"
                    soundPath
                  ];
            in
            "exec " + lib.escapeShellArgs playArgs;
          cases = lib.concatStringsSep "\n  " (
            lib.mapAttrsToList (
              event: _file:
              let
                playLine = playCmd event;
              in
              if event == "Notification" && suppressedNotifications != [ ] then
                ''
                  ${event})
                      _input=$(cat)
                      _msg=$(printf '%s' "$_input" | ${pkgs.jq}/bin/jq -r '.message // ""' 2>/dev/null || true)
                      case "$_msg" in
                        ${lib.concatMapStringsSep "\n      " (m: "\"${m}\") exit 0 ;;") suppressedNotifications}
                      esac
                      ${playLine}
                      ;;''
              else
                "${event}) ${playLine} ;;"
            ) activeSoundHooks
          );
          soundScriptBody =
            if !sounds.enable || activeSoundHooks == { } then
              "exit 0"
            else
              ''
                _event="$1"
                if [ -n "''${NX_${agentNameUpper}_DEBUG:-}" ]; then
                  _dbg_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/nx-${agentName}"
                  _dbg_ts="''${NX_${agentNameUpper}_DEBUG_TS:-unknown}"
                  mkdir -p "$_dbg_dir" 2>/dev/null || true
                  printf '{"ts":"%s","pid":"%s","hook":"sound","tag":"sound","data":"%s"}\n' "$(date '+%Y-%m-%dT%H:%M:%S' 2>/dev/null)" "$$" "$_event" >> "$_dbg_dir/sound-$_dbg_ts.log" 2>/dev/null || true
                fi
                case "$_event" in
                  ${cases}
                  *) exit 0 ;;
                esac
              '';
          soundScript = pkgs.writeShellScript "nx-${agentName}-sound" soundScriptBody;
        in
        {
          entries = lib.mapAttrs (event: _file: [
            {
              hooks = [
                {
                  type = "command";
                  command = "${soundScript} ${event}";
                }
              ];
            }
          ]) activeSoundHooks;
          inherit soundScript;
        };

      buildSubagentStartHookEntries =
        {
          agentName,
          delegateEnabled ? false,
          allowNested ? false,
          styleText ? "",
        }:
        let
          hasStyleText = styleText != "";
          subagentStartParts = [
            (
              "You are a subagent. Your work should be self-contained and drive toward a conclusion without user interaction."
              + lib.optionalString (!allowNested) " You may not spawn further subagents yourself."
            )
          ]
          ++ lib.optional delegateEnabled (
            lib.concatStringsSep "\n" [
              "Communicating with the main agent via SendMessage to \"main\":"
              "- Progress updates or findings: send and continue working. Do not wait for a reply."
              "- Blocking uncertainty you cannot resolve alone: send and wait. The main agent will reply to unblock you."
            ]
          )
          ++ lib.optional hasStyleText ("Output style (nx):\n\n" + styleText);
          subagentStartContext = lib.concatStringsSep "\n\n" subagentStartParts;
          subagentStartScript =
            pkgs.writers.writePython3 "nx-${agentName}-subagent-start"
              {
                flakeIgnore = [
                  "E501"
                  "E302"
                  "E305"
                ];
              }
              ''
                import json
                import sys
                json.dump({"hookSpecificOutput": {"hookEventName": "SubagentStart", "additionalContext": ${builtins.toJSON subagentStartContext}}}, sys.stdout)
                sys.exit(0)
              '';
        in
        {
          SubagentStart = [
            {
              hooks = [
                {
                  type = "command";
                  command = builtins.toString subagentStartScript;
                }
              ];
            }
          ];
        };

      defaultSandboxRunUserDirs = [
        "nvim-sockets"
        "pipewire-0"
        "pipewire-0.lock"
        "pipewire-0-manager"
        "pipewire-0-manager.lock"
        "pulse"
        "wayland-0"
        "wayland-1"
      ];

      defaultSandboxRunDirWhitelist = [
        "booted-system"
        "credentials"
        "current-system"
        "firejail"
        "user"
      ];

      buildLauncherScripts =
        {
          agentName,
          fjProfileName,
          sandboxRunUserDirs ? defaultSandboxRunUserDirs,
          sandboxRunDirWhitelist ? defaultSandboxRunDirWhitelist,
          agentStateDir ? ".local/state/nx-${agentName}",
          extraSetup ? [ ],
          passthroughPairFlags ? [ ],
        }:
        let
          agentNameUpper = lib.strings.toUpper agentName;
          fjBin = if self.user.isStandalone then "/usr/bin/firejail" else "/run/wrappers/bin/firejail";
          fjProfile =
            if self.user.isStandalone then
              "$HOME/.config/firejail/${fjProfileName}"
            else
              "/etc/firejail/${fjProfileName}";
          runWhitelists = lib.concatMapStrings (
            d: "              --whitelist=\"/run/user/\$_uid/${d}\" \\\n"
          ) ([ "nx-${agentName}" ] ++ sandboxRunUserDirs);
          extraSetupStr = lib.concatStringsSep "\n" extraSetup;
          passthroughPairCases = lib.concatMapStrings (flag: ''
            ${flag})
              _passthrough_args+=("$1" "$2")
              shift 2
              ;;
          '') passthroughPairFlags;
        in
        {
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
                      /etc/*|/dev/*|/tmp/*|/var/*|/root/*|/sys/*|/boot/*|/srv/*|/persist/*)
                        printf '\033[1;31m\033[1mError: --add-dir %s: path is managed by the firejail profile\033[0m\n' "$1" >&2 ; exit 1 ;;
                      /*/*) _extra_wl_args+=("--whitelist=$1") ; _extra_dirs+=("$1") ;;
                      *) printf '\033[1;31m\033[1mError: --add-dir %s: top-level system paths are managed by the firejail profile\033[0m\n' "$1" >&2 ; exit 1 ;;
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
                  printf 'Usage: ${agentName} [WRAPPER OPTIONS] [-- ${agentNameUpper} OPTIONS...]\n'
                  printf '\n'
                  printf 'Wrapper options:\n'
                  printf '  --add-dir DIR, -D DIR  Add DIR to the firejail sandbox whitelist\n'
                  printf '  --help         Show this help\n'
                  printf '\n'
                  printf 'Separate wrapper options from ${agentName} options with --.\n'
                  exit 0
                  ;;
                ${passthroughPairCases}--)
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
            _deduped=()
            for _d in "''${_extra_dirs[@]}"; do
              _skip=0
              for _o in "''${_extra_dirs[@]}"; do
                [[ "$_d" == "$_o" ]] && continue
                [[ "$_d" == "$_o"/* ]] && { _skip=1; break; }
              done
              if [[ $_skip -eq 0 ]]; then
                _dup=0
                for _e in "''${_deduped[@]}"; do [[ "$_d" == "$_e" ]] && { _dup=1; break; }; done
                [[ $_dup -eq 0 ]] && _deduped+=("$_d")
              fi
            done
            _extra_dirs=("''${_deduped[@]}")
            _extra_wl_args=()
            for _d in "''${_extra_dirs[@]}"; do _extra_wl_args+=("--whitelist=$_d"); done
            if [[ ''${#_extra_dirs[@]} -gt 0 ]]; then
              printf -v ${agentNameUpper}_SANDBOX_EXTRA_DIRS '%s:' "''${_extra_dirs[@]}"
              ${agentNameUpper}_SANDBOX_EXTRA_DIRS="''${${agentNameUpper}_SANDBOX_EXTRA_DIRS%:}"
              export ${agentNameUpper}_SANDBOX_EXTRA_DIRS
            fi
          '';

          commonSetupScript = ''
            if [ "$EUID" -eq 0 ]; then
              printf "\033[1;31m\033[1mError: ${agentName} must not be run as root.\033[0m\n" >&2
              exit 1
            fi
            if ! ${pkgs.git}/bin/git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
              printf "\033[1;31m\033[1mError: ${agentName} must be run from inside a git repository.\033[0m\n" >&2
              exit 1
            fi
            if [ -z "''${NX_AGENTS_PLANS_DIR:-}" ]; then
              slug="''${PWD//[\/.]/-}"
              NX_AGENTS_PLANS_DIR="$HOME/.local/share/nx/agents/plans/$slug"
            fi
            mkdir -p "$NX_AGENTS_PLANS_DIR/archive"
            mkdir -p "$NX_AGENTS_PLANS_DIR/tmp"
            ${lib.optionalString (agentStateDir != null) ''mkdir -p "$HOME/${agentStateDir}"''}
            ${lib.optionalString self.isLinux ''
              mkdir -p "''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}/nx-${agentName}"
              mkdir -p "''${XDG_RUNTIME_DIR:-/run/user/$(${pkgs.coreutils}/bin/id -u)}/nvim-sockets"
            ''}
            export NX_AGENTS_PLANS_DIR
            ${extraSetupStr}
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
              printf "\033[1;31m\033[1mError: refusing to sandbox with home dir as git root; use ${agentName}-unsafe\033[0m\n" >&2
              exit 1
            fi
            export ${agentNameUpper}_ISOLATION_CONTEXT=sandbox
            ${lib.optionalString debug ''
              export NX_${agentNameUpper}_DEBUG=1
              export NX_${agentNameUpper}_DEBUG_TS=$(date +%Y%m%dT%H%M%S)
            ''}
            _uid=$(id -u)
            mkdir -p "/tmp/${agentName}-$_uid"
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
                --whitelist="/tmp/${agentName}-$_uid" \
                ${lib.optionalString (agentStateDir != null) ''--whitelist="$HOME/${agentStateDir}" \''}
                "''${_extra_wl_args[@]}" \
                ${runWhitelists}              $_data_bl $_run_bl \
                -- "$@"
            else
              exec ${fjBin} ${lib.optionalString (!debug) "--quiet"} \
                --profile=${fjProfile} \
                --whitelist="$git_root" \
                --whitelist="$NX_AGENTS_PLANS_DIR" \
                --whitelist="/tmp/${agentName}-$_uid" \
                ${lib.optionalString (agentStateDir != null) ''--whitelist="$HOME/${agentStateDir}" \''}
                "''${_extra_wl_args[@]}" \
                ${runWhitelists}              $_data_bl $_run_bl \
                -- "$@"
            fi
          '';
        };

      buildHarnessScript =
        {
          agentName,
          disallowedPaths,
          disallowedDirs,
          disallowedCommands,
          allowedEnvVars,
          bakedWebDomains ? defaultBakedWebDomains,
          allowedWebPatterns ? [ ],
          extraPreToolDenyBlocks ? [ ],
          autoAllowTools ? [ ],
          heredocWritingBlockedMessage ? "",
          additionalInstructionFiles ? [ ],
          agentGuidance ? "",
          sandboxHomePaths ? [ ],
          sandboxAbsPaths ? [ ],
          styleText ? "",
          styleReminderInterval ? null,
          configReminderInterval ? null,
          recentMessagesOnCompact ? null,
          enablePostCompact ? false,
          writeTranscriptPath ? false,
          agentConfigPath ? null,
          notifyCmd ? null,
          suppressedNotifications ? [ ],
          soundScript ? null,
          hookSounds ? { },
          readTools ? [ ],
          writeEditTools ? [ ],
          bashTools ? [ ],
          webFetchTools ? [ ],
          webSearchTools ? [ ],
          bashCmdField ? "",
          webFetchUrlField ? "",
          webSearchQueryField ? "",
          agentConfigHome ? null,
          agentSessionToolResultsParts ? null,
        }:
        let
          validHookSoundKeys = [
            "emit"
            "ask"
            "deny"
            "allow"
            "context"
          ];
          notifyDef =
            let
              hookSoundKeys = builtins.attrNames hookSounds;
              unknownKeys = builtins.filter (k: !builtins.elem k validHookSoundKeys) hookSoundKeys;
              conflictingKeys = builtins.filter (
                k:
                builtins.elem k [
                  "ask"
                  "deny"
                  "allow"
                ]
              ) hookSoundKeys;
            in
            if unknownKeys != [ ] then
              throw "hookSounds contains unknown key(s): ${lib.concatStringsSep ", " unknownKeys}; allowed: ${lib.concatStringsSep ", " validHookSoundKeys}!"
            else if builtins.elem "emit" hookSoundKeys && conflictingKeys != [ ] then
              throw "hookSounds: 'emit' cannot be combined with ${lib.concatStringsSep ", " conflictingKeys} (would fire two sounds per decision)!"
            else if hookSounds == { } || soundScript == null then
              ''
                def notify(action):
                    pass


              ''
            else
              let
                soundMap = lib.concatStringsSep ", " (
                  lib.mapAttrsToList (action: event: ''"${action}": "${event}"'') hookSounds
                );
              in
              ''
                def notify(action):
                    _sounds = {${soundMap}}
                    _sound = _sounds.get(action)
                    if _sound:
                        debug_log("sound", action)
                        try:
                            import subprocess as _sp
                            _sp.Popen(["${soundScript}", _sound], stdout=_sp.DEVNULL, stderr=_sp.DEVNULL, start_new_session=True)
                        except Exception:
                            pass


              '';
          agentNameUpper = lib.strings.toUpper agentName;
          hookLib = getPythonHookLib { inherit agentName; };
          agentConfigHomeRel = if agentConfigHome != null then agentConfigHome else ".${agentName}";
          toolResultsCheck =
            if agentSessionToolResultsParts == null then
              ""
            else
              let
                parts = agentSessionToolResultsParts;
                len = builtins.length parts;
                indexChecks = lib.filter (s: s != "") (
                  lib.imap0 (
                    i: part: if part == null then "" else "_rel[${builtins.toString i}] == ${builtins.toJSON part}"
                  ) parts
                );
                lenCheck = "len(_rel) >= ${builtins.toString len}";
                allChecks = [ lenCheck ] ++ indexChecks;
              in
              lib.concatStringsSep " and " allChecks;

          guardrailBody = ''
            NXCONFIG = os.path.join(HOME, ".config", "nx", "nxconfig")
            AGENT_TMP = os.path.realpath(os.path.join("/tmp", "${agentName}-" + str(os.getuid())))
            AGENT_HOME = os.path.realpath(os.path.join(HOME, "${agentConfigHomeRel}"))
            READ_TOOLS = set(${builtins.toJSON readTools})
            WRITE_TOOLS = set(${builtins.toJSON writeEditTools})
            BASH_TOOLS = set(${builtins.toJSON bashTools})
            WEBFETCH_TOOLS = set(${builtins.toJSON webFetchTools})
            WEBSEARCH_TOOLS = set(${builtins.toJSON webSearchTools})
            BASH_CMD_FIELD = ${builtins.toJSON bashCmdField}
            WEBFETCH_URL_FIELD = ${builtins.toJSON webFetchUrlField}
            WEBSEARCH_QUERY_FIELD = ${builtins.toJSON webSearchQueryField}


            def tool_in(name, s):
                return name in s or name.rsplit(".", 1)[-1] in s


            NX_INPUT_ROOTS = [
                "/etc/nx/inputs",
                os.path.join(HOME, ".local", "share", "nx", "inputs"),
            ]

            def nxconfig_allowed(target):
                base = os.path.basename(target)
                return target.endswith(".md") or base in ("flake.nix", "flake.lock")
            SECRET_DIRS = [
                os.path.join(HOME, ".ssh"),
                os.path.join(HOME, ".gnupg"),
                os.path.join(HOME, ".config", "sops-nix", "secrets"),
                os.path.join(HOME, ".config", "sops"),
            ]
            SECRET_FILE = re.compile(r"(\.pem|\.key|\.age|/id_rsa|/id_ed25519|/id_ecdsa|/\.env(\.|$))")
            EXTRA_PATH_DENY = ${builtins.toJSON disallowedPaths}
            EXTRA_CMD_DENY = ${builtins.toJSON disallowedCommands}
            EXTRA_DIR_DENY = [os.path.normpath(os.path.expanduser(d)) for d in ${builtins.toJSON disallowedDirs}]
            ISOLATION = os.environ.get("${agentNameUpper}_ISOLATION_CONTEXT", "none")
            _SANDBOX_HOME_PATHS = ${builtins.toJSON sandboxHomePaths}
            _SANDBOX_ABS_PATHS = ${builtins.toJSON sandboxAbsPaths}
            _SANDBOX_EXTRA_DIRS = [
                os.path.normpath(d)
                for d in os.environ.get("${agentNameUpper}_SANDBOX_EXTRA_DIRS", "").split(":")
                if d
            ]
            BASE_ALLOWED_ENV_VARS = ["PWD"]
            EXTRA_ALLOWED_ENV_VARS = ${builtins.toJSON allowedEnvVars}
            FORBIDDEN_COMMANDS = ${builtins.toJSON forbiddenCommandWords}
            AGENT_TMP_VAR_NAME = "${agentNameUpper}_TMP"

            GREP_FAMILY = ("grep", "egrep", "fgrep")
            READONLY_FILTERS = GREP_FAMILY + (
                "rg", "tree", "sort", "head", "tail", "wc", "cut", "cat",
                "nl", "tac", "rev", "uniq", "comm", "column", "fmt", "fold",
                "ls", "tr", "jq", "yq", "date", "basename", "dirname", "printf", "diff",
                "test", "which",
            )

            OPERATORS = frozenset(['&&', '||', ';'])

            FIND_ACTION_FLAGS = frozenset([
                '-exec', '-execdir', '-ok', '-okdir', '-delete',
                '-fprintf', '-fprint', '-fprint0', '-fls',
            ])

            def _tokenize(cmd):
                import shlex
                try:
                    lex = shlex.shlex(cmd, posix=True)
                    lex.whitespace_split = False
                    lex.whitespace = ' \t'
                    lex.wordchars += '-./=~%@+:,*?'
                    lex.commenters = ""
                    raw = list(lex)
                except ValueError:
                    return None
                merged, i = [], 0
                while i < len(raw):
                    if raw[i] in ('&', '|') and i + 1 < len(raw) and raw[i + 1] == raw[i]:
                        merged.append(raw[i] * 2)
                        i += 2
                    else:
                        merged.append(raw[i])
                        i += 1
                return merged

            def _split_on(tokens, ops):
                parts, cur = [], []
                for tok in tokens:
                    if tok in ops:
                        if cur:
                            parts.append(cur)
                        cur = []
                    else:
                        cur.append(tok)
                if cur:
                    parts.append(cur)
                return parts

            def _strip_safe_redirects(tokens):
                FD = ('1', '2')
                COMBINED_FD_REDIRECTS = frozenset(['>&1', '>&2', '1>&1', '1>&2', '2>&1', '2>&2'])
                result, i, n = [], 0, len(tokens)
                while i < n:
                    tok = tokens[i]
                    if tok in COMBINED_FD_REDIRECTS:
                        i += 1
                        continue
                    if tok == '>' and i + 1 < n and tokens[i + 1] == '/dev/null':
                        i += 2
                        continue
                    if ((tok.isdigit() or tok == '&') and i + 2 < n
                            and tokens[i + 1] == '>' and tokens[i + 2] == '/dev/null'):
                        i += 3
                        continue
                    if (tok == '>' and i + 2 < n
                            and tokens[i + 1] == '&' and tokens[i + 2] in FD):
                        i += 3
                        continue
                    if (tok in FD and i + 3 < n
                            and tokens[i + 1] == '>' and tokens[i + 2] == '&' and tokens[i + 3] in FD):
                        i += 4
                        continue
                    result.append(tok)
                    i += 1
                return result

            def _check_forbidden(tokens):
                if tokens is None:
                    return
                forbidden = set(FORBIDDEN_COMMANDS)
                for seg in _split_on(tokens, OPERATORS | {'|', '&'}):
                    while seg and seg[0] == 'command':
                        seg = seg[1:]
                    if seg and seg[0] in forbidden:
                        deny(seg[0] + " is blocked")

            def preprocess_cmd(cmd):
                parts = []
                for line in cmd.split('\n'):
                    s = line.strip()
                    if s and not s.startswith('#'):
                        parts.append(s)
                return ' ; '.join(parts)

            def is_readonly_listing(tokens, _depth=0):
                if tokens is None:
                    return "command could not be parsed"
                if _depth > 3:
                    ask("dev run --shell nesting too deep to analyse safely; manual review required")

                def _expand_allowed_vars(toks):
                    _ALLOWED = {"NX_AGENTS_PLANS_DIR": NX_AGENTS_PLANS_DIR}
                    for _var in BASE_ALLOWED_ENV_VARS + EXTRA_ALLOWED_ENV_VARS:
                        _val = cwd if _var == "PWD" else os.environ.get(_var)
                        if _val:
                            _ALLOWED[_var] = _val
                    result, i = [], 0
                    while i < len(toks):
                        tok = toks[i]
                        if tok == '$' and i + 1 < len(toks):
                            nxt = toks[i + 1]
                            for var, val in _ALLOWED.items():
                                if nxt == var:
                                    result.append(val)
                                    i += 2
                                    break
                                if nxt.startswith(var + '/'):
                                    result.append(val + nxt[len(var):])
                                    i += 2
                                    break
                            else:
                                result.append(tok)
                                i += 1
                        elif tok.startswith('$'):
                            suffix = tok[1:]
                            for var, val in _ALLOWED.items():
                                if suffix == var or suffix.startswith(var + '/'):
                                    result.append(val + suffix[len(var):])
                                    break
                            else:
                                result.append(tok)
                            i += 1
                        else:
                            result.append(tok)
                            i += 1
                    return result

                tokens = _expand_allowed_vars(tokens)
                tokens = _strip_safe_redirects(tokens)
                if re.search(r'[A-Za-z_][A-Za-z_0-9]*=[^\s;|&]+\s*[;&|].*\$[A-Za-z_{]', cmd):
                    deny("inline shell variable assignment followed by variable use is blocked; write literal values directly instead")
                if '$' in tokens:
                    ask("command contains an unexpanded shell variable; write literal values directly instead")

                def _in_allowed_root(tok):
                    part = tok.split("=", 1)[-1] if "=" in tok else tok
                    normalized = os.path.normpath(os.path.expanduser(part))
                    resolved = os.path.realpath(normalized)
                    if under(resolved, AGENT_TMP):
                        return True
                    if any(under(normalized, r) for r in NX_INPUT_ROOTS):
                        return True
                    if any(under(resolved, d) or under(normalized, d) for d in EXTRA_DIR_DENY):
                        deny("access to disallowed directory in shell command: " + resolved)
                    if any(under(resolved, s) or under(normalized, s) for s in SECRET_DIRS):
                        deny("access to secret directory in shell command: " + resolved)
                    if SECRET_FILE.search(resolved):
                        deny("access to secret material in shell command: " + resolved)
                    if under(resolved, NX_AGENTS_PLANS_DIR):
                        return True
                    if not cwd_root:
                        return False
                    if under(resolved, AGENT_HOME):
                        _rel = resolved[len(AGENT_HOME):].lstrip(os.sep).split(os.sep)
                        ${lib.optionalString (agentSessionToolResultsParts != null) ''
                          if ${toolResultsCheck}:
                                          return True
                        ''}
                        ask("access to ~/.${agentName} requires review: " + resolved)
                    try:
                        parent = resolved if os.path.isdir(resolved) else os.path.dirname(resolved)
                        r = subprocess.run([GIT, "-C", parent, "rev-parse", "--show-toplevel"],
                                           capture_output=True, text=True, timeout=3)
                        git_root = r.stdout.strip()
                        if git_root:
                            git_root = os.path.realpath(git_root)
                            nxconfig_norm = os.path.realpath(NXCONFIG)
                            if not (under(git_root, nxconfig_norm) or git_root == nxconfig_norm):
                                if not any(under(git_root, d) or git_root == d for d in EXTRA_DIR_DENY):
                                    if under(resolved, git_root):
                                        return True
                    except Exception:
                        pass
                    if ISOLATION == "sandbox":
                        _home = os.path.expanduser("~")
                        _nxcore = os.path.join(_home, ".config", "nx", "nxcore")
                        _sb = (
                            ([cwd_root] if cwd_root else [])
                            + [NX_AGENTS_PLANS_DIR]
                            + [os.path.join(_home, p) for p in _SANDBOX_HOME_PATHS]
                            + _SANDBOX_ABS_PATHS
                            + ([_nxcore] if os.path.isdir(_nxcore) else [])
                            + _SANDBOX_EXTRA_DIRS
                        )
                        if not any(under(resolved, r) or resolved == r for r in _sb):
                            _add_dir = resolved
                            while os.path.splitext(os.path.basename(_add_dir))[1] and os.path.dirname(_add_dir) != _add_dir:
                                _add_dir = os.path.dirname(_add_dir)
                            _add_dir_noext = _add_dir
                            while _add_dir != os.sep and not os.path.exists(_add_dir):
                                _add_dir = os.path.dirname(_add_dir)
                            if _add_dir == os.sep or os.path.dirname(_add_dir) == os.sep or _add_dir == HOME:
                                _add_dir = _add_dir_noext
                            deny(
                                "path " + resolved + " is not accessible in the firejail sandbox. "
                                "Tell the user they can add the path with: ${agentName} --add-dir " + _add_dir + ". "
                                "For full host access, the user can restart this session with ${agentName}-unsafe."
                            )
                    return False

                def _check_part(part):
                    if not part:
                        return "empty command segment"
                    pipe_stages = _split_on(part, {'|'})
                    if not pipe_stages or not pipe_stages[0]:
                        return "empty pipe segment"
                    lead_tokens = pipe_stages[0]
                    lead_cmd = lead_tokens[0]
                    lead = ' '.join(lead_tokens)
                    if lead_cmd != 'git' and any(tok in ('{', '}') for tok in lead_tokens):
                        return "shell metacharacter in command"
                    if lead_cmd != 'git' and any('..' in tok for tok in lead_tokens):
                        return "path traversal (..) in command"
                    if lead_cmd in ('true', 'false', 'echo', 'pwd'):
                        pass
                    elif lead_cmd == 'git':
                        if not re.match(r"^git(\s+(--no-pager|-C\s+\S+))*\s+(ls-files|log|status|check-ignore|diff|show|rev-parse)\b", lead):
                            return "git subcommand not in allowlist"
                        _lead_stripped = re.sub(r'\s+-c\s+diff\.external=(?=\s|$)', ' ', lead)
                        if re.search(r"(^|\s)(-c|--config|--exec-path|--git-dir|--work-tree|--namespace|--bare|--output)(=|\s|$)", _lead_stripped):
                            return "git command with unsafe flags"
                        for _gi, _gtok in enumerate(lead_tokens):
                            if _gtok == '-C' and _gi + 1 < len(lead_tokens):
                                _cpath = os.path.realpath(os.path.expanduser(lead_tokens[_gi + 1]))
                                if under(_cpath, os.path.realpath(NXCONFIG)) or _cpath == os.path.realpath(NXCONFIG):
                                    return "git -C pointing at nxconfig is blocked"
                                if any(under(_cpath, d) or _cpath == d for d in EXTRA_DIR_DENY):
                                    return "git -C pointing at disallowed directory: " + lead_tokens[_gi + 1]
                        if re.search(r'\b(diff|show)\b', lead):
                            if not re.search(r"(^|\s)--no-ext-diff(\s|$)", lead):
                                if run([GIT, "-C", cwd, "config", "diff.external"], cwd):
                                    deny("diff.external is configured; add --no-ext-diff to use built-in diff")
                    elif lead_cmd == 'fd':
                        for tok in lead_tokens[1:]:
                            if tok in ('-x', '-X') or re.match(r"^(--exec|--exec-batch)(=|$)", tok):
                                return "fd with exec flag"
                            if re.match(r"^[/~]", tok) or re.search(r"=[/~]", tok):
                                resolved = os.path.normpath(os.path.expanduser(tok.split("=", 1)[-1] if "=" in tok else tok))
                                if under(resolved, "/nix/store") or resolved == "/nix/store":
                                    return "nix store traversal is blocked"
                                if not _in_allowed_root(tok):
                                    return "absolute path not under a recognised git root: " + tok
                    elif lead_cmd in READONLY_FILTERS:
                        for tok in lead_tokens[1:]:
                            if re.match(r"^[/~]", tok) or re.search(r"=[/~]", tok):
                                if not _in_allowed_root(tok):
                                    return "absolute path not under a recognised git root: " + tok
                        if lead_cmd not in GREP_FAMILY:
                            for tok in lead_tokens[1:]:
                                if re.match(r"^(-o|-O|--output|--output-file|--out-file)(=|$)", tok):
                                    return "output redirection flag in read-only command"
                        if lead_cmd == 'rg':
                            for tok in lead_tokens[1:]:
                                if re.match(r"^(--pre|--pre-glob|--hostname-bin)(=|$)", tok):
                                    return "rg with exec flag"
                        if lead_cmd == 'yq':
                            for tok in lead_tokens[1:]:
                                if re.match(r"^(-i|--in-place)(=|$)", tok):
                                    return "yq with in-place flag"
                    elif lead_cmd == 'command':
                        if len(lead_tokens) >= 2:
                            return _check_part(part[1:])
                        return "bare command builtin"
                    elif lead_cmd == 'time':
                        if len(lead_tokens) >= 2:
                            return _check_part(part[1:])
                        return "bare time builtin"
                    elif lead_cmd == 'cd':
                        if len(lead_tokens) < 2:
                            return "cd to home directory is not allowed"
                        resolved = os.path.realpath(os.path.expanduser(lead_tokens[1]))
                        if resolved == HOME:
                            return "cd to home directory is not allowed"
                        if under(resolved, AGENT_HOME):
                            ask("cd to ~/.${agentName} requires review: " + resolved)
                        if not under(resolved, AGENT_TMP):
                            git_root = run([GIT, "-C", cwd, "rev-parse", "--show-toplevel"], cwd)
                            if not (git_root and under(resolved, os.path.realpath(git_root))):
                                return "cd to path outside current project: " + lead_tokens[1]
                    elif lead_cmd == 'nix':
                        if lead_tokens[1:3] != ['flake', 'prefetch']:
                            return "nix subcommand not in allowlist: " + ' '.join(lead_tokens[1:3])
                        for tok in lead_tokens[3:]:
                            if tok.startswith('--'):
                                continue
                            if re.match(r'^github:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)?$', tok):
                                continue
                            return "unexpected argument in nix flake prefetch: " + tok
                    elif re.match(r'^[A-Z_][A-Z0-9_]*=', lead_cmd):
                        rest = part[:]
                        env_vars = {}
                        while rest and re.match(r'^[A-Z_][A-Z0-9_]*=', rest[0]):
                            k, _, v = rest[0].partition('=')
                            env_vars[k] = v
                            rest = rest[1:]
                        if not rest:
                            return "env var with no command"
                        if rest[:3] != ['nix', 'flake', 'prefetch']:
                            return "unrecognised env-var-prefixed command: " + (rest[0] if rest else "")
                        for k, v in env_vars.items():
                            if k == 'XDG_CACHE_HOME':
                                if not (v == '/tmp' or v.startswith('/tmp/')):
                                    return "XDG_CACHE_HOME must be under /tmp: " + v
                            else:
                                return "unexpected env var for nix flake prefetch: " + k
                        for tok in rest[3:]:
                            if tok.startswith('--'):
                                continue
                            if re.match(r'^github:[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(/[A-Za-z0-9_.-]+)?$', tok):
                                continue
                            return "unexpected argument in nix flake prefetch: " + tok
                    elif lead_cmd == 'find':
                        for tok in lead_tokens[1:]:
                            if tok in FIND_ACTION_FLAGS:
                                return "find with side-effecting action: " + tok
                            if re.match(r"^[/~]", tok):
                                resolved = os.path.normpath(os.path.expanduser(tok))
                                if under(resolved, "/nix/store") or resolved == "/nix/store":
                                    return "nix store traversal is blocked"
                                if not _in_allowed_root(tok):
                                    return "absolute path not under a recognised git root: " + tok
                    elif lead_cmd == 'mv':
                        mv_paths = [tok for tok in lead_tokens[1:] if not tok.startswith('-')]
                        if not mv_paths:
                            return "mv with no paths"

                        def _mv_in_allowed(tok):
                            r = os.path.normpath(
                                os.path.join(cwd, tok) if not os.path.isabs(tok) and not tok.startswith('~')
                                else os.path.expanduser(tok)
                            )
                            return under(r, NX_AGENTS_PLANS_DIR) or under(r, AGENT_TMP)
                        if not all(_mv_in_allowed(tok) for tok in mv_paths):
                            return "mv outside plans directory or temp: review required"
                    elif lead_cmd in ('mkdir', 'rmdir'):
                        for tok in lead_tokens[1:]:
                            if tok.startswith('-'):
                                continue
                            resolved = os.path.normpath(
                                os.path.join(cwd, tok) if not os.path.isabs(tok) and not tok.startswith('~')
                                else os.path.expanduser(tok)
                            )
                            if not under(resolved, cwd) and not under(resolved, NX_AGENTS_PLANS_DIR) and not under(resolved, AGENT_TMP):
                                return lead_cmd + " outside current directory: " + tok
                    elif lead_cmd == 'systemctl':
                        if not re.match(r"^systemctl(\s+(-[a-zA-Z]+|--[a-zA-Z0-9=-]+))*\s+(status|cat|show|is-active|is-enabled|is-failed|get-default|list-units|list-timers|list-sockets|list-jobs|list-unit-files)\b", lead):
                            return "systemctl subcommand not in allowlist"
                    elif lead_cmd == 'date':
                        if re.search(r"(^|\s)(-[a-zA-Z]*s|--(set)(=|\s|$))", lead):
                            return "date with clock-setting flag (-s/--set) is blocked"
                    elif lead_cmd == 'journalctl':
                        if re.search(r"(^|\s)(--vacuum-(size|time|files)|--rotate|--flush|--sync|--dmesg)\b", lead):
                            return "journalctl with mutating flag"
                        if re.search(r"(^|\s)-(?!-)[a-zA-Z]*k", lead):
                            return "journalctl with kernel flag"
                    elif lead_cmd == 'dev':
                        sub = lead_tokens[1:2]
                        if not sub:
                            return "bare dev command"
                        if sub[0] != 'run':
                            return "dev subcommand not in allowlist: " + sub[0]
                        run_args = lead_tokens[2:]
                        if not run_args:
                            return "dev run with no command"
                        if run_args[0] == '--shell':
                            if len(run_args) != 2:
                                return "dev run --shell expects exactly one argument"
                            inner_cmd = preprocess_cmd(run_args[1])
                            inner_tokens = _tokenize(inner_cmd)
                            return is_readonly_listing(inner_tokens, _depth + 1)
                        else:
                            return _check_part(run_args)
                    else:
                        return "command not auto-allowed, review required: " + lead_cmd
                    for stage in pipe_stages[1:]:
                        if not stage:
                            return "empty pipe segment"
                        tool = stage[0]
                        if tool == "xargs":
                            XARGS_BLOCKED = re.compile(
                                r'^(-a|--arg-file|-[iI]|--replace|-o|--open-tty|-p|--interactive|--process-slot-var)(=|$)'
                            )
                            XARGS_TAKES_ARG = frozenset(['-d', '-E', '-e', '-I', '-L', '-l', '-n', '-P', '-s'])
                            xargs_cmd = None
                            xargs_args = stage[1:]
                            xi = 0
                            while xi < len(xargs_args):
                                tok = xargs_args[xi]
                                if XARGS_BLOCKED.match(tok):
                                    return "xargs with unsafe flag: " + tok
                                if tok.startswith('-') and not tok.startswith('--') and tok[1:2] in XARGS_TAKES_ARG:
                                    xi += 2
                                    continue
                                if tok.startswith('--') and '=' not in tok:
                                    xi += 1
                                    continue
                                if tok.startswith('-'):
                                    xi += 1
                                    continue
                                xargs_cmd = tok
                                break
                            if xargs_cmd is None:
                                return "xargs with no command"
                            if xargs_cmd not in READONLY_FILTERS:
                                return "xargs command not in read-only set: " + xargs_cmd
                            xargs_sub = xargs_args[xi + 1:]
                            for tok in xargs_sub:
                                if tok in ('{', '}'):
                                    return "shell metacharacter in command"
                                if '..' in tok:
                                    return "path traversal (..) in command"
                                if re.match(r"^[/~]", tok) or re.search(r"=[/~]", tok):
                                    if not _in_allowed_root(tok):
                                        return "absolute path not under a recognised git root: " + tok
                            if xargs_cmd not in GREP_FAMILY:
                                for tok in xargs_sub:
                                    if re.match(r"^(-o|-O|--output|--output-file|--out-file)(=|$)", tok):
                                        return "output redirection flag in read-only command"
                            if xargs_cmd == 'rg':
                                for tok in xargs_sub:
                                    if re.match(r"^(--pre|--pre-glob|--hostname-bin)(=|$)", tok):
                                        return "rg with exec flag"
                            if xargs_cmd == 'yq':
                                for tok in xargs_sub:
                                    if re.match(r"^(-i|--in-place)(=|$)", tok):
                                        return "yq with in-place flag"
                            continue
                        if tool not in READONLY_FILTERS:
                            return "pipe filter not auto-allowed, review required: " + tool
                        for tok in stage[1:]:
                            if tok in ('{', '}'):
                                return "shell metacharacter in command"
                            if '..' in tok:
                                return "path traversal (..) in command"
                            if re.match(r"^[/~]", tok) or re.search(r"=[/~]", tok):
                                if not _in_allowed_root(tok):
                                    return "absolute path not under a recognised git root: " + tok
                        if tool not in GREP_FAMILY:
                            for tok in stage[1:]:
                                if re.match(r"^(-o|-O|--output|--output-file|--out-file)(=|$)", tok):
                                    return "output redirection flag in read-only command"
                        if tool == 'rg':
                            for tok in stage[1:]:
                                if re.match(r"^(--pre|--pre-glob|--hostname-bin)(=|$)", tok):
                                    return "rg with exec flag"
                        if tool == 'yq':
                            for tok in stage[1:]:
                                if re.match(r"^(-i|--in-place)(=|$)", tok):
                                    return "yq with in-place flag"
                    return None

                BLOCKING_TOKENS = frozenset(['<', '>', '`', '(', ')', '&', '$'])
                for tok in tokens:
                    if tok in OPERATORS or tok == '|':
                        continue
                    if tok in BLOCKING_TOKENS:
                        return "shell metacharacter in command"
                for part in _split_on(tokens, OPERATORS):
                    reason = _check_part(part)
                    if reason is not None:
                        return reason
                return None

            data = load(strict=True)

            cwd = data.get("cwd") or os.getcwd()
            cwd_root = run([GIT, "-C", cwd, "rev-parse", "--show-toplevel"], cwd)
            NX_AGENTS_PLANS_DIR = os.environ.get("NX_AGENTS_PLANS_DIR") or os.path.join(HOME, ".local", "share", "nx", "agents", "plans", cwd.replace("/", "-").replace(".", "-"))
            path = tool_path(data)
            tool_name = data.get("tool_name") or ""
            cmd = (tool_input(data).get(BASH_CMD_FIELD) or "") if tool_in(tool_name, BASH_TOOLS) else ""
            url = (tool_input(data).get(WEBFETCH_URL_FIELD) or "") if tool_in(tool_name, WEBFETCH_TOOLS) else ""

            BAKED_WEB_DOMAINS = set(${builtins.toJSON bakedWebDomains})
            ALLOWED_WEB_PATTERNS = ${builtins.toJSON allowedWebPatterns}

            ${lib.concatStringsSep "\n" extraPreToolDenyBlocks}
            ${lib.optionalString (webSearchTools != [ ]) ''
              if tool_in(tool_name, WEBSEARCH_TOOLS):
                  query = tool_input(data).get(WEBSEARCH_QUERY_FIELD) or ""
                  if re.search(r"/\.config/nx/nxconfig|\.\./nxconfig", query):
                      ask("WebSearch query references nxconfig: " + query)
                  if SECRET_FILE.search(query):
                      ask("WebSearch query contains a secret file path: " + query)
                  allow("WebSearch")
            ''}

            if tool_in(tool_name, WEBFETCH_TOOLS) and url:
                try:
                    from urllib.parse import urlparse
                    domain = urlparse(url).netloc.lower()
                    if domain.startswith("www."):
                        domain = domain[4:]
                except Exception:
                    domain = ""
                if domain and (domain in BAKED_WEB_DOMAINS or any(re.search(p, domain) for p in ALLOWED_WEB_PATTERNS)):
                    allow("WebFetch to allowed domain: " + domain)
                else:
                    ask("WebFetch to unrecognised domain: " + domain)

            AGENT_INSTRUCTION_FILES = frozenset(["AGENTS.md"] + ${builtins.toJSON additionalInstructionFiles})
            if path:
                target = resolve(cwd, path)
                if (tool_in(tool_name, READ_TOOLS | WRITE_TOOLS)
                        and os.path.basename(target) in AGENT_INSTRUCTION_FILES
                        and cwd_root
                        and os.path.realpath(target) == os.path.join(cwd_root, os.path.basename(target))):
                    allow("agent instruction file in current repo root: " + target)
                if under(target, NXCONFIG):
                    real_target = os.path.realpath(target)
                    if nxconfig_allowed(target) and not any(under(real_target, s) for s in SECRET_DIRS) and not SECRET_FILE.search(real_target):
                        allow("nxconfig markdown or flake file: " + target)
                    else:
                        deny("access to nxconfig is off-limits: " + target)
                if tool_in(tool_name, READ_TOOLS) and any(under(target, r) for r in NX_INPUT_ROOTS):
                    allow("read from nx inputs")
                if under(os.path.realpath(target), AGENT_TMP):
                    allow("access to ${agentName} temp directory")
                if any(under(target, d) for d in EXTRA_DIR_DENY):
                    if tool_in(tool_name, READ_TOOLS) and under(target, "/nix/store"):
                        ask("reading from nix store: " + target)
                    deny("access to disallowed directory: " + target)
                if any(under(target, secret) for secret in SECRET_DIRS):
                    deny("access to secret material is blocked: " + target)
                if SECRET_FILE.search(target):
                    deny("access to secret material is blocked: " + target)
                if tool_in(tool_name, READ_TOOLS | WRITE_TOOLS) and under(target, NX_AGENTS_PLANS_DIR):
                    allow("access to the agents plans dir")
                for pattern in EXTRA_PATH_DENY:
                    if re.search(pattern, target):
                        deny("path denied by guardrailDisallowedPaths: " + target)
                if ISOLATION == "sandbox" and tool_in(tool_name, READ_TOOLS | WRITE_TOOLS):
                    _home = os.path.expanduser("~")
                    _nxcore = os.path.join(_home, ".config", "nx", "nxcore")
                    _sandbox_roots = (
                        ([cwd_root] if cwd_root else [])
                        + [NX_AGENTS_PLANS_DIR]
                        + [os.path.join(_home, p) for p in _SANDBOX_HOME_PATHS]
                        + _SANDBOX_ABS_PATHS
                        + ([_nxcore] if os.path.isdir(_nxcore) else [])
                        + _SANDBOX_EXTRA_DIRS
                    )
                    if not any(under(target, r) or target == r for r in _sandbox_roots):
                        deny(
                            "path " + target + " is not accessible in the firejail sandbox. "
                            "Tell the user they can add the path with: ${agentName} --add-dir " + target + ". "
                            "For full host access, the user can restart this session with ${agentName}-unsafe."
                        )
                ${lib.optionalString (readTools != [ ]) ''
                  if tool_in(tool_name, READ_TOOLS):
                          real_target = os.path.realpath(target)
                          if cwd_root and under(real_target, os.path.realpath(cwd_root)):
                              allow("read within project")
                          _rel = real_target[len(AGENT_HOME):].lstrip(os.sep).split(os.sep) if under(real_target, AGENT_HOME) else []
                          ${lib.optionalString (agentSessionToolResultsParts != null) "if ${toolResultsCheck}:"}
                              ${lib.optionalString (
                                agentSessionToolResultsParts != null
                              ) "allow(\"read from agent tool-results directory\")"}
                          try:
                              parent = real_target if os.path.isdir(real_target) else os.path.dirname(real_target)
                              r = subprocess.run([GIT, "-C", parent, "rev-parse", "--show-toplevel"],
                                                 capture_output=True, text=True, timeout=3)
                              raw = r.stdout.strip()
                              if raw and cwd_root:
                                  git_root = os.path.realpath(raw)
                                  nxconfig_norm = os.path.realpath(NXCONFIG)
                                  if not (under(git_root, nxconfig_norm) or git_root == nxconfig_norm):
                                      if not any(under(git_root, d) or git_root == d for d in EXTRA_DIR_DENY):
                                          allow("read within git repo")
                          except Exception:
                              pass
                ''}
                if not tool_in(tool_name, READ_TOOLS):
                    ask("unhandled path operation; review before allowing: " + target)

            if cmd:
                for pattern in EXTRA_CMD_DENY:
                    if re.search(pattern, cmd):
                        deny("command denied by guardrailDisallowedCommands")
                cmd = preprocess_cmd(cmd)
                tokens = _tokenize(cmd)
                _check_forbidden(tokens)
                if re.search(r"(^|[;&|()\s])rm\s", cmd) and re.search(r"-\w*r\w*f|-\w*f\w*r|-r\b.*-f\b|-f\b.*-r\b", cmd):
                    deny("rm -rf is blocked; use individual rm per file and rmdir for empty directories")
                if re.search(r"\brg\b[^|&;\n]*\s(-(?!-)\w*r\w*|--replace\b)", cmd):
                    deny("rg -r/--replace rewrites match output; remove the flag (rg is already recursive by default)")
                if re.search(r'\brg\b[^;#\n]*\\\|', cmd):
                    deny("rg \\| is grep syntax; use bare | for alternation: rg 'foo|bar' not rg 'foo\\|bar'")
                if re.search(r'(?<![<])<<(?!<)', cmd):
                    if re.search(r'(?<![<])>(?!&)', cmd):
                        deny(${builtins.toJSON heredocWritingBlockedMessage} or "heredoc file writing is blocked")
                    else:
                        ask("command contains a heredoc")
                for _seg in re.split(r'&&|\|\||;', cmd):
                    if re.search(r"\bgit\b.*\bpush\b", _seg) and re.search(r"(--force(\W|$)|\s-f(\s|$))", _seg) and not re.search(r"--force-with-lease", _seg):
                        deny("git push --force is blocked")
                    if re.search(r"\bgit\b.*\b(commit|push|pull|fetch)\b", _seg):
                        deny("git commit, push, pull and fetch are blocked")
                if re.search(r"(^|[;&|()\s])(ssh|scp|rsync)\b(?!-)", cmd):
                    deny("ssh, scp and rsync are blocked")
                if re.search(r"\bdd\s.*of=/dev/", cmd):
                    deny("writing with dd to a block device is blocked")
                if re.search(r'\bpython3?\b[^|&;]*\s-c\b', cmd):
                    deny("python inline scripts are blocked; use jq/yq/rg and dedicated tools instead")
                if re.search(r"(curl|wget)[^|]*\|[^|]*(sh|bash|python3?|perl|ruby|node)", cmd):
                    deny("piping a download into a shell or interpreter is blocked")
                if re.search(r"/\.config/nx/nxconfig|\.\./nxconfig", cmd):
                    _cp_to_nxconfig_md = bool(re.fullmatch(
                        r'command\s+cp\s+(-f\s+)*[^/\s;&|`$<>(){}\n]+\.md\s+(\.\./nxconfig|[^/\s;&|`$<>(){}\n]+/\.config/nx/nxconfig)/[^/\s;&|`$<>(){}\n]+\.md',
                        cmd.strip(),
                        re.ASCII
                    ))
                    if _cp_to_nxconfig_md:
                        ask("cp of local .md file into nxconfig: " + cmd)
                    else:
                        deny("referencing nxconfig from a shell command is blocked")
                META = frozenset(['<', '>', '`', '(', ')', '$', '{', '}'])
                if tokens and not any(t in META for t in tokens):
                    for _tok in tokens[1:]:
                        if not _tok.startswith('-') and ('/' in _tok or _tok.startswith('~') or _tok.startswith('.') or '*' in _tok or '?' in _tok):
                            if ('*' in _tok or '?' in _tok) and SECRET_FILE.search(_tok):
                                deny("access to secret material in shell command: " + _tok)
                            _p = os.path.normpath(os.path.expanduser(_tok))
                            _r = os.path.realpath(_p)
                            if any(under(_p, r) for r in NX_INPUT_ROOTS):
                                continue
                            if any(under(_r, d) or under(_p, d) for d in EXTRA_DIR_DENY):
                                if not under(_r, AGENT_TMP):
                                    deny("access to disallowed directory in shell command: " + _r)
                            if any(under(_r, s) or under(_p, s) for s in SECRET_DIRS):
                                deny("access to secret directory in shell command: " + _r)
                            if SECRET_FILE.search(_r) and not under(_r, AGENT_TMP):
                                deny("access to secret material in shell command: " + _r)
                mutation_parts = _split_on(tokens, OPERATORS | {'|', '&'}) if tokens else []
                if len(mutation_parts) == 1:
                    seg = mutation_parts[0]
                    while seg and seg[0] == 'command':
                        seg = seg[1:]
                    META = frozenset(['<', '>', '`', '(', ')', '$', '{', '}'])
                    if seg and seg[0] in ('mv', 'rm', 'touch'):
                        _eseg, _i = [], 0
                        while _i < len(seg):
                            if seg[_i] == '$' and _i + 1 < len(seg) and (
                                seg[_i + 1] == 'NX_AGENTS_PLANS_DIR'
                                or seg[_i + 1].startswith('NX_AGENTS_PLANS_DIR/')
                            ):
                                _eseg.append(NX_AGENTS_PLANS_DIR + seg[_i + 1][len('NX_AGENTS_PLANS_DIR'):])
                                _i += 2
                            elif seg[_i] == '$' and _i + 1 < len(seg) and (
                                seg[_i + 1] == AGENT_TMP_VAR_NAME
                                or seg[_i + 1].startswith(AGENT_TMP_VAR_NAME + '/')
                            ):
                                _eseg.append(AGENT_TMP + seg[_i + 1][len(AGENT_TMP_VAR_NAME):])
                                _i += 2
                            else:
                                _eseg.append(seg[_i])
                                _i += 1
                        if not any(t in META for t in _eseg):
                            path_toks = [t for t in _eseg[1:] if not t.startswith('-')]
                            if path_toks and all(
                                under(resolve(cwd, os.path.expanduser(p)), NX_AGENTS_PLANS_DIR)
                                or under(resolve(cwd, os.path.expanduser(p)), AGENT_TMP)
                                for p in path_toks
                            ):
                                allow("mv/rm/touch confined to the agents plans dir or session scratchpad")
                if re.search(r'\$\(|`', cmd):
                    ask("command contains a subshell substitution")
                reason = is_readonly_listing(tokens)
                if reason is None:
                    allow("read-only file listing")
                AUTO_DENY_REASONS = ${builtins.toJSON autoDenyReasons}
                if reason and any(reason.startswith(p) for p in AUTO_DENY_REASONS):
                    deny(reason)
                if re.search(r"(?<!\|)\|(?!\|)", cmd):
                    ask(reason or "this command contains a pipe, review it before allowing")
                if reason:
                    ask(reason)
            if tool_name in set(${builtins.toJSON autoAllowTools}):
                allow(tool_name + " invocation")
            if not path and not cmd:
                ask("unhandled tool call; review before allowing: " + tool_name)
          '';

          guardrailBodyValidated = builtins.deepSeq [
            (lib.throwIf (
              bashTools != [ ] && bashCmdField == ""
            ) "buildHarnessScript: bashTools is non-empty but bashCmdField is not set!")
            (lib.throwIf (
              webFetchTools != [ ] && webFetchUrlField == ""
            ) "buildHarnessScript: webFetchTools is non-empty but webFetchUrlField is not set!")
            (lib.throwIf (
              webSearchTools != [ ] && webSearchQueryField == ""
            ) "buildHarnessScript: webSearchTools is non-empty but webSearchQueryField is not set!")
            (lib.throwIf (
              readTools != [ ] && agentSessionToolResultsParts == null
            ) "buildHarnessScript: readTools is non-empty but agentSessionToolResultsParts is not set!")
          ] guardrailBody;

          hasStyle = styleText != "" && styleReminderInterval != null;
          hasMdReminder = configReminderInterval != null;
          hasStyleText = styleText != "";

          isolationDesc = "firejail sandbox (project repo + nxcore + ~/.${agentName} + nx inputs only; /etc and /var restricted; D-Bus filtered to notifications). If the user explicitly grants access to a path or says they have added it to the sandbox, attempt the access directly - do not preemptively refuse. The guardrail enforces the actual boundary; do not second-guess it.";

          contextBody = ''
            data = load()
            event = data.get("hook_event_name") or "SessionStart"
            cwd = data.get("cwd") or os.getcwd()

            if event == "SessionStart":
                try:
                    _cutoff = datetime.now().timestamp() - 7 * 86400
                    _sd = state_dir()
                    for _fname in os.listdir(_sd):
                        _fpath = os.path.join(_sd, _fname)
                        if os.path.isfile(_fpath) and os.path.getmtime(_fpath) < _cutoff:
                            os.remove(_fpath)
                except Exception:
                    pass

            _isolation = os.environ.get("${agentNameUpper}_ISOLATION_CONTEXT", "none")
            _isolation_map = {
                "sandbox": ${builtins.toJSON isolationDesc},
            }
            _isolation_label = _isolation_map.get(_isolation, "none (full host access)")
            sections = ["=== Session Context ===\nDate: " + datetime.now().strftime("%Y-%m-%d %H:%M") + "\nSession context: " + _isolation_label]

            if run([GIT, "-C", cwd, "rev-parse", "--is-inside-work-tree"], cwd) == "true":
                git_lines = ["Branch: " + run([GIT, "-C", cwd, "branch", "--show-current"], cwd)]
                status = run([GIT, "-C", cwd, "status", "--porcelain"], cwd)
                if status:
                    git_lines.append(status)
                sections.append("\n".join(git_lines))

            ENABLE_POST_COMPACT = ${if enablePostCompact then "True" else "False"}

            if not ENABLE_POST_COMPACT or event != "PostCompact":
                full = full_files(cwd)
                if full is not None and len(full) <= 3500:
                    sections.append("Project files (COMPLETE list of every file, full paths, dotfiles excluded):\n" + full)
                else:
                    sections.append("Project directories (COMPLETE list of every dir containing files, dotfiles excluded, root dotdirs included):\n" + project_tree(cwd))
                    sections.append("Files in the top two levels only (repo root and one level deep; this is NOT the full file list, deeper files are omitted, use the directory list above to locate them):\n" + shallow_files(cwd))

            ${lib.optionalString enablePostCompact ''
              last = pointer_path(data.get("session_id"))
              if event == "PostCompact" and os.path.isfile(last):
                  with open(last) as handle:
                      sections.append("=== Pre-Compact Snapshot ===\n" + handle.read().strip() + "\n(Do not read this file in full with Read or cat - it may be very large. Use head, tail, or jq with line limits if inspection is needed.)")
            ''}
            ${lib.optionalString (hasStyleText && enablePostCompact) ''
              if event == "PostCompact":
                  _style_text = ${builtins.toJSON styleText}
                  if _style_text:
                      sections.append("=== Style Reminder ===\n\n" + _style_text + "\n\nApply these rules immediately to all your responses, without exception.")
            ''}
            ${lib.optionalString (hasConfigReminder && enablePostCompact) ''
              if event == "PostCompact":
                  _md_path = ${builtins.toJSON agentConfigPath}
                  try:
                      with open(_md_path) as fh:
                          _agent_md = fh.read().strip()
                      if _agent_md:
                          sections.append("=== Global ${builtins.baseNameOf agentConfigPath} ===\n\n" + _agent_md)
                  except Exception:
                      pass
            ''}
            ${lib.optionalString (recentMessagesOnCompact != null && enablePostCompact) ''
              RECENT_MSGS_LIMIT = ${builtins.toString recentMessagesOnCompact}
              if event == "PostCompact" and os.path.isfile(last):
                  _snap_path = ""
                  try:
                      with open(last) as fh:
                          _snap_path = fh.read().strip()
                  except Exception:
                      pass
                  if _snap_path and os.path.isfile(_snap_path):
                      def _extract_text(content):
                          if isinstance(content, str):
                              return content.strip()
                          parts = []
                          stubs = []
                          for block in (content or []):
                              if isinstance(block, dict):
                                  if block.get("type") == "text":
                                      t = (block.get("text") or "").strip()
                                      if t:
                                          parts.append(t)
                                  elif block.get("type") == "tool_use":
                                      stubs.append("[tool call: " + (block.get("name") or "unknown") + "]")
                          return "\n".join(parts) if parts else "\n".join(stubs)
                      _raw = []
                      try:
                          with open(_snap_path) as fh:
                              for _line in fh:
                                  try:
                                      _obj = json.loads(_line)
                                      _msg = _obj.get("message")
                                      if _msg and _msg.get("role") in ("user", "assistant"):
                                          _text = _extract_text(_msg.get("content") or [])
                                          if (
                                              _text
                                              and not _text.startswith("[Request interrupted")
                                              and not _text.startswith("<task-notification")
                                              and not (_msg["role"] == "user" and _text.startswith("/"))
                                              and not _text.startswith("[Your previous response had no visible output")
                                          ):
                                              _raw.append((_msg["role"], _text))
                                  except Exception:
                                      continue
                      except Exception:
                          pass
                      _group_starts = []
                      for _gi, (_gr, _gt) in enumerate(_raw):
                          if _gr == "user" and (_gi == 0 or _raw[_gi - 1][0] != "user"):
                              _group_starts.append(_gi)
                      _selected = []
                      _total_chars = 0
                      for _gk in range(len(_group_starts) - 1, -1, -1):
                          _gs = _group_starts[_gk]
                          _ge = _group_starts[_gk + 1] if _gk + 1 < len(_group_starts) else len(_raw)
                          _group = _raw[_gs:_ge]
                          _gc = sum(len(_gt) for _, _gt in _group)
                          if _total_chars + _gc > RECENT_MSGS_LIMIT and _selected:
                              break
                          _selected.insert(0, _group)
                          _total_chars += _gc
                      if _selected:
                          _merged = []
                          for _group in _selected:
                              for _gr, _gt in _group:
                                  if _merged and _merged[-1][0] == _gr:
                                      _sep = "\n" if _gt.startswith("[") and _merged[-1][1].split("\n")[-1].startswith("[") else "\n\n"
                                      _merged[-1] = (_gr, _merged[-1][1] + _sep + _gt)
                                  else:
                                      _merged.append((_gr, _gt))
                          _lines = []
                          for _gr, _gt in _merged:
                              _label = "**User**" if _gr == "user" else "**Assistant**"
                              _lines.append(_label + "\n\n" + _gt)
                          sections.append("=== Recent Messages ===\n\n" + "\n\n---\n\n".join(_lines))
            ''}
            ${lib.optionalString ((hasStyle || hasMdReminder) && enablePostCompact) ''
              if event == "PostCompact":
                  _sid = data.get("session_id") or "default"
                  _counter_file = os.path.join(state_dir(), "style-turn-" + safe_id(_sid))
                  try:
                      with open(_counter_file, "w") as fh:
                          fh.write("0\n")
                  except Exception:
                      pass
            ''}
            if not ENABLE_POST_COMPACT or event == "PostCompact":
                _plans_dir = os.environ.get("NX_AGENTS_PLANS_DIR", "")
                if _plans_dir and os.path.isdir(_plans_dir):
                    _active_plans = [
                        f for f in os.listdir(_plans_dir)
                        if f.endswith(".md") and os.path.isfile(os.path.join(_plans_dir, f))
                    ]
                    if _active_plans:
                        _plan_list = "\n".join("- " + p for p in sorted(_active_plans))
                        sections.append(
                            "=== Active Plans ===\n\n"
                            "The following plan files exist in " + _plans_dir + ":\n\n" + _plan_list + "\n\n"
                            "Only read a plan file if its name appears in the session context above (recent messages or pre-compact snapshot). "
                            "Do not read plan files speculatively or because they exist. "
                            "If a plan you were working on is named above, read it on your next turn before continuing."
                        )

            ${lib.optionalString writeTranscriptPath ''
              _transcript = data.get("transcript_path") or ""
              _sid = data.get("session_id") or ""
              if _transcript and _sid:
                  try:
                      _tp_dest = os.path.join(state_dir(), "transcript-" + safe_id(_sid))
                      with open(_tp_dest, "w") as fh:
                          fh.write(_transcript + "\n")
                  except Exception:
                      pass
            ''}

            context("\n\n".join(sections), event)
          '';

          precompactBody = ''
            data = load()
            snapshot(data.get("transcript_path"), data.get("session_id"))
          '';

          notifyBody = ''
            NOTIFY_CMD = ${builtins.toJSON notifyCmd}

            SUPPRESSED_MESSAGES = set(${builtins.toJSON suppressedNotifications})

            data = load()
            message = data.get("message") or ""
            if not message:
                sys.exit(0)
            if message in SUPPRESSED_MESSAGES:
                debug_log("notify_suppressed", message)
                sys.exit(0)

            debug_log("notify_send", message)
            subprocess.run(NOTIFY_CMD, shell=True, env=dict(os.environ, NX_${agentNameUpper}_MSG=message))
          '';

          hasConfigReminder = agentConfigPath != null && configReminderInterval != null;
          hasUserPromptReminder = hasStyle || hasConfigReminder;

          userPromptReminderBody = ''
            ${lib.optionalString hasStyle "STYLE_TEXT = ${builtins.toJSON styleText}"}
            ${lib.optionalString (
              styleReminderInterval != null
            ) "STYLE_INTERVAL = ${builtins.toString styleReminderInterval}"}
            ${lib.optionalString hasConfigReminder "AGENT_MD_INTERVAL = ${builtins.toString configReminderInterval}"}
            ${lib.optionalString hasConfigReminder "AGENT_MD_PATH = ${builtins.toJSON agentConfigPath}"}

            data = load()
            session_id = data.get("session_id") or "default"
            counter_file = os.path.join(state_dir(), "style-turn-" + safe_id(session_id))

            try:
                with open(counter_file) as fh:
                    count = int(fh.read().strip())
            except Exception:
                count = 0

            count += 1
            with open(counter_file, "w") as fh:
                fh.write(str(count) + "\n")

            sections = []

            ctx_file = os.path.join(state_dir(), "ctx-" + safe_id(session_id) + ".json")
            try:
                with open(ctx_file) as fh:
                    ctx = json.load(fh)
                current = ctx.get("current_tokens", 0)
                compact_threshold = ctx.get("compact_threshold_tokens", 0)
                compact_pct = ctx.get("compact_threshold_pct", 100)
                ctx_pct = ctx.get("context_pct", 0)
                max_tokens = ctx.get("max_tokens", 0)
                if current > 0:
                    token_line = "Context: " + str(current) + " tokens used"
                    if compact_threshold > 0:
                        remaining = compact_threshold - current
                        token_line += " (" + str(ctx_pct) + "% toward compaction at " + str(compact_threshold) + " / " + str(compact_pct) + "% of " + str(max_tokens) + ")"
                        token_line += ", " + str(remaining) + " tokens remaining before auto-compact"
                    sections.append(token_line)
                    if ctx_pct >= (max(compact_pct * 42 // 100, 35) if compact_pct > 0 else 36):
                        sections.append(
                            "Context notice: " + str(ctx_pct) + "% of the compaction threshold is used. "
                            "Compaction will not happen immediately but can occur at any point from here. "
                            "Keep all active plans, task lists, and notes current as you work: "
                            "reflect any new findings, decisions, or progress in them as each change happens, "
                            "so nothing is lost if compaction occurs."
                        )
            except Exception:
                pass

            ${lib.optionalString hasStyle ''
              if count % STYLE_INTERVAL == 0:
                  sections.append("Style reminder (periodic re-injection every " + str(STYLE_INTERVAL) + " turns):\n\n" + STYLE_TEXT + "\n\nApply these rules immediately to all your responses, without exception.")
            ''}
            ${lib.optionalString hasConfigReminder ''
              if count % AGENT_MD_INTERVAL == 0:
                  try:
                      with open(AGENT_MD_PATH) as fh:
                          agent_md = fh.read().strip()
                      if agent_md:
                          sections.append("Global ${builtins.baseNameOf agentConfigPath} re-injection (periodic, every " + str(AGENT_MD_INTERVAL) + " turns):\n\n" + agent_md)
                  except Exception:
                      pass
            ''}

            if sections:
                debug_log("reminder_inject", str(len(sections)) + " sections")
                sys.stdout.write("\n\n".join(sections) + "\n")
            else:
                debug_log("reminder_skip", "")
            sys.exit(0)
          '';

        in
        {
          inherit getPythonHookLib;
          preToolScript = mkPythonHook hookLib "nx-${agentName}-guardrail" (
            notifyDef + guardrailBodyValidated
          );
          sessionStartScript = mkPythonHook hookLib "nx-${agentName}-context" (notifyDef + contextBody);
          precompactScript =
            if enablePostCompact then
              mkPythonHook hookLib "nx-${agentName}-precompact" (notifyDef + precompactBody)
            else
              null;
          notifyScript =
            if notifyCmd != null then
              mkPythonHook hookLib "nx-${agentName}-notify" (notifyDef + notifyBody)
            else
              null;
          userPromptReminderScript =
            if hasUserPromptReminder then
              mkPythonHook hookLib "nx-${agentName}-prompt-reminder" (notifyDef + userPromptReminderBody)
            else
              null;
        };

      buildAgentHarness =
        {
          agentName,
          config,
          fjProfileName,
          sandboxRunUserDirs ? defaultSandboxRunUserDirs,
          sandboxRunDirWhitelist ? defaultSandboxRunDirWhitelist,
          agentStateDir ? ".local/state/nx-${agentName}",
          extraSetup ? [ ],
          passthroughPairFlags ? [ ],
          sounds ? {
            enable = false;
            sink = null;
            hooks = { };
          },
          suppressedNotifications ? [ ],
          soundEventsDisabledByDefault ? [
            "Stop"
            "Notification"
          ],
          styleText ? "",
          hookSounds ? { },
          bakedWebDomains ? defaultBakedWebDomains,
          allowedWebPatterns ? [ ],
          extraPreToolDenyBlocks ? [ ],
          autoAllowTools ? [ ],
          heredocWritingBlockedMessage ? "",
          additionalInstructionFiles ? [ ],
          agentGuidance ? "",
          sandboxHomePaths ? [ ],
          sandboxAbsPaths ? [ ],
          styleReminderInterval ? null,
          configReminderInterval ? null,
          recentMessagesOnCompact ? null,
          enablePostCompact ? false,
          writeTranscriptPath ? false,
          agentConfigPath ? null,
          notifyCmd ? null,
          readTools ? [ ],
          writeEditTools ? [ ],
          bashTools ? [ ],
          webFetchTools ? [ ],
          webSearchTools ? [ ],
          bashCmdField ? "",
          webFetchUrlField ? "",
          webSearchQueryField ? "",
          agentConfigHome ? null,
          agentSessionToolResultsParts ? null,
        }:
        let
          agentsCfg = config.nx.common.dev.agents;
          launcherResult = buildLauncherScripts {
            inherit
              agentName
              fjProfileName
              sandboxRunUserDirs
              sandboxRunDirWhitelist
              agentStateDir
              extraSetup
              passthroughPairFlags
              ;
          };
          soundResult = buildSoundHookEntries {
            inherit
              agentName
              config
              sounds
              suppressedNotifications
              ;
            disabledByDefault = soundEventsDisabledByDefault;
          };
          subagentResult = buildSubagentStartHookEntries {
            inherit agentName styleText;
            delegateEnabled = agentsCfg.delegateToSubagents;
            allowNested = agentsCfg.allowNestedSubagents;
          };
          harnessScripts = buildHarnessScript {
            inherit
              agentName
              styleText
              suppressedNotifications
              hookSounds
              bakedWebDomains
              allowedWebPatterns
              extraPreToolDenyBlocks
              autoAllowTools
              heredocWritingBlockedMessage
              additionalInstructionFiles
              agentGuidance
              sandboxHomePaths
              sandboxAbsPaths
              styleReminderInterval
              configReminderInterval
              recentMessagesOnCompact
              enablePostCompact
              writeTranscriptPath
              agentConfigPath
              notifyCmd
              readTools
              writeEditTools
              bashTools
              webFetchTools
              webSearchTools
              bashCmdField
              webFetchUrlField
              webSearchQueryField
              agentConfigHome
              agentSessionToolResultsParts
              ;
            disallowedPaths = agentsCfg.guardrailDisallowedPaths;
            disallowedDirs = agentsCfg.guardrailDisallowedDirectories;
            disallowedCommands = agentsCfg.guardrailDisallowedCommands;
            allowedEnvVars = agentsCfg.guardrailAllowedEnvVars;
            soundScript = soundResult.soundScript;
          };
        in
        {
          inherit (launcherResult) wrapperOptionParsingScript commonSetupScript mkSandboxExecBody;
          soundHookEntries = soundResult.entries;
          soundScript = soundResult.soundScript;
          subagentHookEntries = subagentResult;
          inherit hookSounds;
          inherit (harnessScripts)
            preToolScript
            sessionStartScript
            precompactScript
            notifyScript
            userPromptReminderScript
            ;
        };
    in
    {
      inherit
        buildFirejailProfile
        buildAgentHarness
        ;
    };

  module = {
    enabled = config: {
      nx.common.dev.agents.guardrailDisallowedDirectories = [
        "/nix/store"
        "/dev"
        "/etc"
        "/usr"
        "/var"
      ];
    };

    linux.enabled = config: {
      nx.common.dev.agents.guardrailDisallowedDirectories = [
        "/boot"
        "/root"
        "/run"
        "/proc"
        "/sys"
      ];
    };

    darwin.enabled = config: {
      nx.common.dev.agents.guardrailDisallowedDirectories = [
        "/System"
        "/Library"
        "/private"
      ];
    };
  };
}
