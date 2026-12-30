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
  pinnedNixpkgsRev = "f164193f910272090c0756d3da443c72030b1652";
  pinnedNixpkgsVibeVersion = "3.2.9";
  pinnedNixpkgsSrc = builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/${pinnedNixpkgsRev}.tar.gz";
    sha256 = "sha256-o5AX4lfETDhHuN+TwtYnnd5z00BnB2HBLhwaYFyqDBQ=";
  };

  firejailProfileText = self.common.dev.agents-harness.exports.buildFirejailProfile [
    "whitelist \${HOME}/.vibe"
    "read-only \${HOME}/.vibe/AGENTS.md"
    "read-only \${HOME}/.vibe/skills"
  ];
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

    defaultModel = lib.mkOption {
      type = lib.types.enum [
        "mistral-5-0-flash"
        "mistral-5-0-nano"
        "mistral-medium-3.5"
        "mistral-large-4-0"
        "zai-glm-5-3"
        "zai-glm-5-3-flash"
        "deepseek-v4-1-flash-1017"
        "local"
      ];
      default = "mistral-5-0-flash";
      description = "Default model used by Vibe.";
    };

    autoCompactThreshold = lib.mkOption {
      type = lib.types.int;
      default = 175000;
      description = "Global token count at which Vibe triggers context compaction.";
    };

    maxSubagents = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      description = "Total subagent cap per session, null uses Vibe's built-in default.";
    };

    showThinkingNodes = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show thinking trace blocks in the Vibe UI.";
    };

    collapseTurnDetails = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Collapse tool call detail blocks in the Vibe UI.";
    };

    showSubagentStatusList = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show the subagent status list in the Vibe UI.";
    };

    enableStickyPrompt = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Keep the input box visible while scrolling in the Vibe UI.";
    };

    cursorBlink = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable cursor blinking in the Vibe UI.";
    };

    autoCopyToClipboard = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Automatically copy code blocks to the clipboard.";
    };

    voiceModeEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable voice mode in Vibe.";
    };

    agentsMdReminderInterval = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 20;
      description = "Re-inject AGENTS.md every N turns via pre_agent hook, null disables.";
    };

    allowedWebFetchDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra domain regexes the guardrail allows without prompting.";
    };
  };

  submodules = {
    common = {
      dev = [
        "agents"
        "agents-harness"
      ];
      security = [ "firejail" ];
    };
  };

  module = {
    overlays = [
      (final: prev: {
        mistral-vibe =
          let
            needsPin = lib.versionOlder prev.mistral-vibe.version pinnedNixpkgsVibeVersion;
            pinnedPkgs = import pinnedNixpkgsSrc { system = prev.stdenv.hostPlatform.system; };
            base = if needsPin then pinnedPkgs else prev;
            ourExt = _: pyPrev: {
              jsonpath-python = pyPrev.jsonpath-python.overridePythonAttrs (_: {
                doCheck = false;
              });
            };
            pkgFn = import "${base.path}/pkgs/by-name/mi/mistral-vibe/package.nix";
            useNewInterface = (builtins.functionArgs pkgFn) ? python3Packages;
            python3 = base.python3 // {
              override =
                args:
                base.python3.override (
                  if args ? packageOverrides then
                    args // { packageOverrides = lib.composeExtensions ourExt args.packageOverrides; }
                  else
                    args // { packageOverrides = ourExt; }
                );
            };
          in
          if useNewInterface then base.mistral-vibe else base.mistral-vibe.override { inherit python3; };
      })
    ];

    enabled = config: {
      nx.flakeInputs.extra =
        lib.mkIf
          (lib.versionOlder
            self.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.mistral-vibe.version
            pinnedNixpkgsVibeVersion
          )
          [
            {
              name = "nixpkgs-vibe-pin";
              source = pinnedNixpkgsSrc;
            }
          ];
      nx.common.dev.agents.enabledAgents = [ "vibe" ];
      nx.common.dev.agents.preferredAgent = lib.mkForce "vibe";

      nx.common.dev.vibe.instructions = lib.mkOrder 200 {
        "90 - Vibe" = [
          "$NX_AGENTS_PLANS_DIR is always set by the vibe wrapper to the full repo-scoped plans directory (e.g. ~/.local/share/nx/agents/plans/-home-user--project); it already contains the slug and is the plans dir itself, not a parent. This overrides session start step 2: run exactly this command and nothing else: `mkdir -p $NX_AGENTS_PLANS_DIR/archive && mkdir -p $NX_AGENTS_PLANS_DIR/tmp && ls $NX_AGENTS_PLANS_DIR`. Never wrap it in an if-else, never compute a slug with tr or any other command, never construct the path manually."
          "Under the agents plans directory (NX_AGENTS_PLANS_DIR), read plan files with the read_file tool and create or change their contents only with the write_file and edit tools, never with sed or shell redirection. Read-only shell commands (ls, rg, grep, cat) are allowed there, for example to find still-open plans. mv and rm are allowed only when every path stays inside the plans directory, for example to archive a finished plan into the archive subdirectory or remove a stale one. Do not run other mutating shell commands against plan files."
          "For one-off scripts and ephemeral working files you will discard within the same session, use the session scratchpad at $VIBE_TMP (/tmp/vibe-<uid>) instead of $NX_AGENTS_PLANS_DIR/tmp. The scratchpad is NOT the plans directory. They are completely separate. Never use the scratchpad path as the plans directory or create archive/tmp subdirectories inside it."
          "When performing web searches, do NOT append a year to the query unless the user's request explicitly involves a specific year. If the current year is genuinely needed to form the search (e.g. for release notes, changelogs, or time-sensitive lookups), first run `date +%Y` via bash_tool to get the real current year, then use that value in the query. Never use a year from training data."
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
        defaultModel,
        autoCompactThreshold,
        maxSubagents,
        showThinkingNodes,
        collapseTurnDetails,
        showSubagentStatusList,
        enableStickyPrompt,
        cursorBlink,
        autoCopyToClipboard,
        voiceModeEnabled,
        agentsMdReminderInterval,
        allowedWebFetchDomains,
        ...
      }:
      let
        sharedAgents = config.nx.common.dev.agents;
        resolvedMaxSubagents = lib.max (
          if maxSubagents != null then maxSubagents else sharedAgents.maxConcurrentSubagents
        ) sharedAgents.maxConcurrentSubagents;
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

        notifyCmd = self.notifyUser {
          inherit pkgs;
          title = "Vibe";
          body = "$NX_VIBE_MSG";
          icon = "computer";
          urgency = "normal";
        };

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
            active_model = defaultModel;
            auto_compact_threshold = autoCompactThreshold;
            show_thinking_nodes = showThinkingNodes;
            collapse_turn_details = collapseTurnDetails;
            show_subagent_status_list = showSubagentStatusList;
            enable_sticky_prompt = enableStickyPrompt;
            cursor_blink = cursorBlink;
            voice_mode_enabled = voiceModeEnabled;
            disable_selection_animation = false;
            enable_subagents = sharedAgents.maxConcurrentSubagents > 0;
            max_subagents = resolvedMaxSubagents;
            max_concurrent_subagents = sharedAgents.maxConcurrentSubagents;
            theme = "ansi-dark";
            autocopy_to_clipboard = autoCopyToClipboard;
            include_commit_signature = false;
            enable_telemetry = false;
            default_approval_policy = "ask";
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

        harnessResult = self.common.dev.agents-harness.exports.buildAgentHarness {
          agentName = "vibe";
          inherit config;
          suppressedNotifications = [
            "needs your approval to run"
            "^Vibe finished its turn$"
          ];
          fjProfileName = "vibe.profile";
          sounds = sharedAgents.sounds;
          soundEventsDisabledByDefault = [
            "StopFailure"
            "Notification"
            "PermissionDenied"
            "PostToolUseFailure"
            "TaskCompleted"
            "PreCompact"
            "PostCompact"
            "Elicitation"
          ];
          hookSounds = {
            ask = "PermissionRequest";
            allow = "PermissionRequest";
          };
          readTools = [ "read_file" ];
          writeEditTools = [
            "write_file"
            "edit"
          ];
          bashTools = [
            "bash"
            "git_bash"
            "process_start"
          ];
          webFetchTools = [
            "web_fetch"
            "open_url"
          ];
          webSearchTools = [ "web_search" ];
          bashCmdField = "command";
          webFetchUrlField = "url";
          webSearchQueryField = "query";
          agentSessionToolResultsParts = [
            "logs"
            "session"
            "unified"
            null
            "tool-results"
          ];
          inherit notifyCmd;
          agentConfigPath = "${self.user.home}/.vibe/AGENTS.md";
          configReminderInterval = agentsMdReminderInterval;
          allowedWebPatterns = allowedWebFetchDomains;
          heredocWritingBlockedMessage = "heredoc file writing is blocked; use the write_file or edit tool for file writes";
          writeTranscriptPath = true;
        };
        inherit (harnessResult) wrapperOptionParsingScript commonSetupScript mkSandboxExecBody;

        vibeGuardrailWrapper =
          pkgs.writers.writePython3 "nx-vibe-guardrail"
            {
              flakeIgnore = [
                "E501"
                "E302"
                "E305"
              ];
            }
            ''
              import json
              import subprocess
              import sys
              _stdin = sys.stdin.buffer.read()
              _result = subprocess.run(["${harnessResult.preToolScript}"], input=_stdin, capture_output=True)
              try:
                  d = json.loads(_result.stdout)
                  decision = d.get("decision", "ask")
                  reason = d.get("reason") or ""
                  if decision == "deny":
                      out = {"decision": "deny", "reason": reason}
                      if reason:
                          out["system_message"] = "🔴 " + reason
                      print(json.dumps(out))
                  else:
                      prefix = "🟢 " if decision == "allow" else "🟡 "
                      out = {"decision": "allow"}
                      if reason:
                          out["system_message"] = prefix + reason
                      print(json.dumps(out))
              except Exception as e:
                  msg = "guardrail error: " + str(e)
                  print(json.dumps({"decision": "deny", "reason": msg, "system_message": "🔴 " + msg}))
            '';

        vibeSessionWrapper =
          pkgs.writers.writePython3 "nx-vibe-session"
            {
              flakeIgnore = [
                "E501"
                "E302"
                "E305"
              ];
            }
            ''
              import json
              import subprocess
              import sys
              _stdin = sys.stdin.buffer.read()
              _result = subprocess.run(["${harnessResult.sessionStartScript}"], input=_stdin, capture_output=True)
              text = _result.stdout.decode("utf-8", errors="replace").strip()
              if text:
                  print(json.dumps({"additional_context": text}))
            '';

        vibePromptReminderWrapper =
          if harnessResult.userPromptReminderScript != null then
            pkgs.writers.writePython3 "nx-vibe-prompt-reminder"
              {
                flakeIgnore = [
                  "E501"
                  "E302"
                  "E305"
                ];
              }
              ''
                import json
                import subprocess
                import sys
                _stdin = sys.stdin.buffer.read()
                _result = subprocess.run(["${harnessResult.userPromptReminderScript}"], input=_stdin, capture_output=True)
                text = _result.stdout.decode("utf-8", errors="replace").strip()
                if text:
                    print(json.dumps({"hook_specific_output": {"additional_context": text}}))
              ''
          else
            null;

        vibeEventSoundMap = { };

        hooksTomlText = ''
          [[hooks]]
          name = "guardrail"
          type = "pre_tool"
          command = "${vibeGuardrailWrapper}"
          strict = true

          [[hooks]]
          name = "session-context"
          type = "session_start"
          command = "${vibeSessionWrapper}"

        ''
        + lib.optionalString (harnessResult.notifyScript != null) ''
          [[hooks]]
          name = "notification-desktop"
          type = "notification"
          command = "${harnessResult.notifyScript}"

        ''
        + lib.optionalString (vibePromptReminderWrapper != null) ''
          [[hooks]]
          name = "prompt-reminder"
          type = "pre_agent"
          command = "${vibePromptReminderWrapper}"

        ''
        + lib.concatStrings (
          lib.mapAttrsToList (
            vibeEvent: generalEvent:
            lib.optionalString (harnessResult.soundHookEntries ? ${generalEvent}) ''
              [[hooks]]
              name = "sound-${vibeEvent}"
              type = "${vibeEvent}"
              command = "${harnessResult.soundScript} ${generalEvent}"

            ''
          ) vibeEventSoundMap
        );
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

        home.file = lib.mkMerge [
          (lib.mkIf (mergedContext != "") {
            ".vibe/AGENTS.md".text = mergedContext;
          })
          (lib.mkIf (hooksTomlText != "") {
            ".vibe/hooks.toml".text = hooksTomlText;
          })
        ];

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
