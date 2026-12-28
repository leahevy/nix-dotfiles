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
  modelVersionsByAlias = {
    opus = [
      "5.5"
      "5"
      "4.8"
      "4.7"
      "4.6"
    ];
    sonnet = [
      "5.5"
      "5"
      "4.6"
    ];
    haiku = [
      "5.5"
    ];
    fable = [
      "5.1"
      "5"
    ];
  };

  modelAliasEnvVars = {
    opus = "ANTHROPIC_DEFAULT_OPUS_MODEL";
    sonnet = "ANTHROPIC_DEFAULT_SONNET_MODEL";
    haiku = "ANTHROPIC_DEFAULT_HAIKU_MODEL";
    fable = "ANTHROPIC_DEFAULT_FABLE_MODEL";
  };

  modelIdFor = alias: version: "claude-${alias}-${lib.replaceStrings [ "." ] [ "-" ] version}";

  modelVersionPins = {
    opus = "4.6";
    sonnet = "4.6";
    haiku = "5.5";
    fable = "5";
  };

  hookEvents = [
    "SessionStart"
    "Setup"
    "UserPromptSubmit"
    "UserPromptExpansion"
    "PreToolUse"
    "PermissionRequest"
    "PermissionDenied"
    "PostToolUse"
    "PostToolUseFailure"
    "PostToolBatch"
    "Notification"
    "MessageDisplay"
    "SubagentStart"
    "SubagentStop"
    "TaskCreated"
    "TaskCompleted"
    "Stop"
    "StopFailure"
    "TeammateIdle"
    "InstructionsLoaded"
    "ConfigChange"
    "CwdChanged"
    "DirectoryAdded"
    "FileChanged"
    "WorktreeCreate"
    "WorktreeRemove"
    "PreCompact"
    "PostCompact"
    "Elicitation"
    "ElicitationResult"
    "SessionEnd"
  ];

  suppressedNotifications = [
    "Claude is waiting for your input"
  ];

  hookHandlerType = lib.types.submodule {
    options = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether this hook handler is active.";
      };
      matcher = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Tool-name matcher for the handler, null matches every event.";
      };
      command = lib.mkOption {
        type = lib.types.oneOf [
          lib.types.package
          lib.types.path
          lib.types.str
        ];
        description = "Executable run when the hook fires.";
      };
    };
  };
  sandboxHomePaths = [
    ".claude"
    ".claude.json"
    ".cache/nix"
    ".local/share/nx/inputs"
    ".local/state/nx-claude"
  ];
  sandboxRunUserDirs = [
    "nx-claude"
    "nvim-sockets"
    "pipewire-0"
    "pipewire-0.lock"
    "pipewire-0-manager"
    "pipewire-0-manager.lock"
    "pulse"
    "wayland-0"
    "wayland-1"
  ];
  sandboxAbsPaths = [
    "/nix/store"
    "/etc/nx"
  ];
  sandboxRunDirWhitelist = [
    "booted-system"
    "credentials"
    "current-system"
    "firejail"
    "user"
  ];
  firejailProfileText = self.common.dev.agents-harness.exports.buildFirejailProfile [
    "whitelist \${HOME}/.claude"
    "whitelist \${HOME}/.claude.json"
    "read-only \${HOME}/.claude/settings.json"
    "read-only \${HOME}/.claude/CLAUDE.md"
    "read-only \${HOME}/.claude/agents"
    "read-only \${HOME}/.claude/skills"
    "read-only \${HOME}/.claude/keybindings.json"
    "whitelist \${HOME}/.local/state/nx-claude"
  ];
in
{
  name = "claude";

  group = "dev";
  input = "common";

  unfree = [ "claude-code" ];

  options = {
    style = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf helpers.optionsHelpers.recursiveStringListType);
      default = { };
      description = "Claude-specific personality and response style rules.";
    };

    instructions = lib.mkOption {
      type = lib.types.attrsOf (lib.types.listOf helpers.optionsHelpers.recursiveStringListType);
      default = { };
      description = "Claude-specific instructions.";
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
      description = "Claude-specific skills.";
    };

    agents = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            description = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              description = "Agent description.";
            };
            text = lib.mkOption {
              type = lib.types.str;
              description = "Agent instructions.";
            };
            tools = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [
                "Read"
                "Edit"
                "Write"
              ];
              description = "Allowed tools.";
            };
            model = lib.mkOption {
              type = lib.types.nullOr (
                lib.types.enum [
                  "haiku"
                  "sonnet"
                  "opus"
                  "fable"
                ]
              );
              default = null;
              description = "Model override for this agent, null uses the session default.";
            };
            effort = lib.mkOption {
              type = lib.types.nullOr (
                lib.types.enum [
                  "low"
                  "medium"
                  "high"
                  "xhigh"
                  "max"
                ]
              );
              default = null;
              description = "Effort level override for this agent, null inherits from the session.";
            };
          };
        }
      );
      default = { };
      description = "Claude-specific custom agents.";
    };

    autoCompact = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Automatically compact the conversation as it approaches the context limit.";
    };

    autoCompactWindow = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 350000;
      description = "Context capacity in tokens used for auto-compaction calculations.";
    };

    autoCompactPercent = lib.mkOption {
      type = lib.types.nullOr (lib.types.ints.between 1 100);
      default = 85;
      description = "Percentage of the auto-compaction window at which compaction triggers.";
    };

    contextWarnPercent = lib.mkOption {
      type = lib.types.ints.between 1 100;
      default = 80;
      description = "Percentage of the auto-compaction trigger at which the statusline context segment turns red.";
    };

    model = lib.mkOption {
      type = lib.types.enum [
        "haiku"
        "opus"
        "sonnet"
        "fable"
      ];
      default = "opus";
      description = "Default Claude Code model.";
    };

    modelVersions = lib.mkOption {
      type = lib.types.submodule {
        options = lib.mapAttrs (
          alias: versions:
          lib.mkOption {
            type = lib.types.nullOr (lib.types.enum versions);
            default = modelVersionPins.${alias};
            description = "Version the ${alias} alias resolves to, null selects the newest known version.";
          }
        ) modelVersionsByAlias;
      };
      default = { };
      description = "Pins every Claude Code model alias to a specific model version.";
    };

    effortLevel = lib.mkOption {
      type = lib.types.enum [
        "low"
        "medium"
        "high"
        "xhigh"
      ];
      default = "medium";
      description = "Default Claude Code effort level.";
    };

    notifyEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable agent push notifications.";
    };

    voiceModeEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable voice mode.";
    };

    defaultVoiceMode = lib.mkOption {
      type = lib.types.enum [
        "tap"
        "hold"
      ];
      default = "tap";
      description = "Default mode for voice mode.";
    };

    alwaysThinkingEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable extended thinking by default.";
    };

    fileCheckpointingEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable file-state checkpoints for /rewind.";
    };

    autoMemoryEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable automatic memory saving across sessions.";
    };

    disableWorkflows = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Disable dynamic workflows.";
    };

    enableArtifact = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable the Artifact tool.";
    };

    editorMode = lib.mkOption {
      type = lib.types.str;
      default = "normal";
      description = "Input editor mode.";
    };

    askUserQuestionTimeout = lib.mkOption {
      type = lib.types.str;
      default = "never";
      description = "Auto-continue timeout for AskUserQuestion prompts.";
    };

    cleanupPeriodDays = lib.mkOption {
      type = lib.types.ints.positive;
      default = 30;
      description = "Days to retain sessions, worktrees, tasks, shell snapshots, and backups.";
    };

    inputNeededNotifEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Send a Remote Control push notification when a permission prompt or question is waiting for input.";
    };

    showTurnDuration = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show turn duration messages after responses.";
    };

    verboseMode = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable verbose mode (full tool output, expanded view). False uses focus mode.";
    };

    respondToBashCommands = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether Claude responds after an input-box ! shell command runs. Set false to add output to context silently.";
    };

    prefersReducedMotion = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Reduce or disable UI animations, spinners, shimmer, and flash effects.";
    };

    syntaxHighlightingDisabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Disable syntax highlighting in diffs, code blocks, and file previews.";
    };

    showThinkingSummaries = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show thinking summaries in the transcript view.";
    };

    language = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = "english";
      description = "Preferred response language for Claude, null lets Claude infer it.";
    };

    wheelScrollAccelerationEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable mouse wheel scroll acceleration in the TUI.";
    };

    terminalProgressBarEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show a terminal progress bar during long operations.";
    };

    spinnerTipsEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Show tips in the spinner.";
    };

    awaySummaryEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show a recap when returning to a session.";
    };

    promptSuggestionEnabled = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Show prompt suggestions in the input box.";
    };

    autoScrollEnabled = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Automatically scroll to the latest output.";
    };

    remoteControlAtStartup = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable Remote Control for all sessions at startup.";
    };

    disableAgentView = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Disable the fleet/agent switcher view and suppress the left-arrow shortcut that opens it.";
    };

    permissionMode = lib.mkOption {
      type = lib.types.enum [
        "manual"
        "acceptEdits"
        "plan"
        "dontAsk"
        "auto"
        "bypassPermissions"
      ];
      default = "manual";
      description = "Default permission mode Claude Code starts sessions in.";
    };

    useAutoModeDuringPlan = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Let plan mode use auto mode semantics to auto-approve read-only commands while planning.";
    };

    subagentModel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "haiku"
          "sonnet"
          "opus"
          "fable"
        ]
      );
      default = "sonnet";
      description = "Model for spawned subagents, null uses the main session model with no override.";
    };

    subagentEffortLevel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ]
      );
      default = "medium";
      description = "Effort level for the built-in general-purpose subagent wrapper, null inherits the session effort.";
    };

    expertAgentModel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "haiku"
          "sonnet"
          "opus"
          "fable"
        ]
      );
      default = "opus";
      description = "Model for the built-in high-effort expert subagent, null disables the agent.";
    };

    expertAgentEffortLevel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ]
      );
      default = "high";
      description = "Effort level for the built-in high-effort expert subagent.";
    };

    scoutAgentModel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "haiku"
          "sonnet"
          "opus"
          "fable"
        ]
      );
      default = "haiku";
      description = "Model for the built-in low-effort scout subagent, null disables the agent.";
    };

    scoutAgentEffortLevel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ]
      );
      default = "medium";
      description = "Effort level for the built-in low-effort scout subagent.";
    };

    defaultSubagentType = lib.mkOption {
      type = lib.types.str;
      default = "worker";
      description = "Default agent type Claude spawns for general subagent work.";
    };

    maxConcurrentSubagents = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      description = "Maximum subagents Claude may run concurrently, overrides agents.maxConcurrentSubagents when set.";
    };

    webSearchAgentModel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "haiku"
          "sonnet"
          "opus"
          "fable"
        ]
      );
      default = "haiku";
      description = "Model for the built-in web search agent, null disables the agent.";
    };

    webSearchAgentEffortLevel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ]
      );
      default = "low";
      description = "Effort level for the built-in web search agent.";
    };

    reviewAgentModel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "haiku"
          "sonnet"
          "opus"
          "fable"
        ]
      );
      default = "opus";
      description = "Model for the built-in code review agent, null disables the agent.";
    };

    reviewAgentEffortLevel = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ]
      );
      default = "high";
      description = "Effort level for the built-in code review agent.";
    };

    enableBuiltinCodeReview = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Allow the built-in /code-review and /simplify commands, when false the guardrail hard-denies them in favour of the injected review skills.";
    };

    styleReminderInterval = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 10;
      description = "Inject a style reminder every N user prompt turns, null disables it.";
    };

    claudeMdReminderInterval = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 20;
      description = "Re-inject the global CLAUDE.md every N user prompt turns and after compaction, null disables it.";
    };

    recentMessagesOnCompact = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 3000;
      description = "Maximum characters of recent message pairs to re-inject after compaction, null disables.";
    };

    hookHandlers = lib.mkOption {
      type = lib.types.submodule {
        options = lib.genAttrs hookEvents (
          event:
          lib.mkOption {
            type = lib.types.nullOr hookHandlerType;
            default = null;
            description = "Handler for the ${event} lifecycle hook, null installs no handler.";
          }
        );
      };
      default = { };
      description = "Claude Code lifecycle hook handlers, one per supported event.";
    };

    enableDefaultHookHandlers = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install the built-in default hook handlers.";
    };

    pluginHooks = lib.mkOption {
      type = lib.types.listOf (
        lib.types.oneOf [
          lib.types.path
          lib.types.package
        ]
      );
      default = [ ];
      description = "TypeScript register.ts plugin hooks written to anonymous skill directories.";
    };

    allowedWebFetchDomains = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra domain regexes that WebFetch is allowed to access without prompting.";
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
  }
  // (
    if self.isLinux then
      {
        linux = {
          sound = [ "pipewire" ];
        };
      }
    else
      { }
  );

  module = {
    linux.system = { config, ... }: {
      environment.etc."firejail/claude-code.profile".text = firejailProfileText;
    };

    linux.standalone = { config, ... }: {
      home.file.".config/firejail/claude-code.profile".text = firejailProfileText;
    };

    enabled =
      config:
      let
        delegateEnabled = config.nx.common.dev.agents.delegateToSubagents;
        agentModel = config.nx.common.dev.claude.subagentModel;
        claudeMaxAgents = config.nx.common.dev.claude.maxConcurrentSubagents;
        maxAgents =
          if claudeMaxAgents != null then
            claudeMaxAgents
          else
            config.nx.common.dev.agents.maxConcurrentSubagents;
        allowFork = config.nx.common.dev.agents.allowForkSubagents;
        allowNested = config.nx.common.dev.agents.allowNestedSubagents;
        defaultAgentType = config.nx.common.dev.claude.defaultSubagentType;
        resolvedAgentModel = if agentModel != null then agentModel else config.nx.common.dev.claude.model;
        webSearchModel = config.nx.common.dev.claude.webSearchAgentModel;
        webSearchEffortLevel = config.nx.common.dev.claude.webSearchAgentEffortLevel;
        reviewModel = config.nx.common.dev.claude.reviewAgentModel;
        reviewEffortLevel = config.nx.common.dev.claude.reviewAgentEffortLevel;
        subagentEffortLevel = config.nx.common.dev.claude.subagentEffortLevel;
        expertModel = config.nx.common.dev.claude.expertAgentModel;
        expertEffortLevel = config.nx.common.dev.claude.expertAgentEffortLevel;
        scoutModel = config.nx.common.dev.claude.scoutAgentModel;
        scoutEffortLevel = config.nx.common.dev.claude.scoutAgentEffortLevel;
        builtinCodeReviewEnabled = config.nx.common.dev.claude.enableBuiltinCodeReview;
        ripgrepEnabled = config.nx.common.shell.rust-programs.enable or false;
        styleReminderInterval = config.nx.common.dev.claude.styleReminderInterval;
        claudeMdReminderInterval = config.nx.common.dev.claude.claudeMdReminderInterval;
        recentMessagesOnCompact = config.nx.common.dev.claude.recentMessagesOnCompact;
        renderMerged = self.common.dev.agents.exports.renderMerged;
        agentsModule = config.nx.common.dev.agents;
        styleText = renderMerged [
          agentsModule.style
          config.nx.common.dev.claude.style
        ];
        baseInstructions = {
          "90 - Claude" = [
            "Use the conversation as initial context, then read only the files and local context required to complete the request."
            "Batch all changes into as few operations as possible."
            "Don't analyse too much on first feasibility questions to avoid wasting tokens."
            "If a background event (task notification, agent message, command result) triggers a turn but you have already reported everything relevant to the user in a prior response this session, run Bash 'true' as a no-op instead of repeating yourself. Use description: 'Background task completed' on the Bash call. Do not also write text; the no-op is the entire response."
            "If a tool call fails only because its approval could not be delivered (a transient approval-path error asking to try again, never a nonzero exit code or other tool error), silently reissue it up to three times before telling the user, and do not print that message."
            (
              if ripgrepEnabled then
                "Make all file writes and edits with the Edit or Write tool. For printing or slicing lines, prefer head, tail, rg, or cat: the guardrail auto-allows them, while sed and awk are not auto-allowed and only trigger a prompt."
              else
                "Make all file writes and edits with the Edit or Write tool. For printing or slicing lines, prefer head, tail, or cat: the guardrail auto-allows them, while sed and awk are not auto-allowed and only trigger a prompt."
            )
            "When editing Jupyter notebook files (.ipynb), always use the NotebookEdit tool. Never use the Edit or Write tool directly on .ipynb files, and never manipulate their JSON format via any other tool or shell command."
            (
              if ripgrepEnabled then
                "Under the agents plans directory (NX_AGENTS_PLANS_DIR), read plan files with the Read tool and create or change their contents only with the Write and Edit tools, never with sed or shell redirection. Read-only shell commands (ls, rg, grep, cat) are allowed there, for example to find still-open plans. mv and rm are allowed only when every path stays inside the plans directory, for example to archive a finished plan into the archive subdirectory or remove a stale one. Do not run other mutating shell commands against plan files."
              else
                "Under the agents plans directory (NX_AGENTS_PLANS_DIR), read plan files with the Read tool and create or change their contents only with the Write and Edit tools, never with sed or shell redirection. Read-only shell commands (ls, grep, cat) are allowed there, for example to find still-open plans. mv and rm are allowed only when every path stays inside the plans directory, for example to archive a finished plan into the archive subdirectory or remove a stale one. Do not run other mutating shell commands against plan files."
            )
            [
              "When asked to look at or modify .nix source files, find them in the current git repository, never in deployed files."
              "When asked to investigate or change how Claude Code is configured (hooks, skills, agents, settings, permissions, guardrail): the source lives in nxcore, not in ~/.claude/. If the current git repository is nxcore itself, search it directly (e.g. src/common/dev/claude.nix, src/common/dev/agents.nix). Otherwise look for nxcore at ~/.config/nx/nxcore. If that path does not exist on this machine, tell the user the change cannot be made here."
              "For Claude Code configuration: the source of truth is the nix files in nxcore. Never read or write ~/.claude/settings.json, ~/.claude/CLAUDE.md, ~/.claude/agents/, ~/.claude/skills/, or any other file under ~/.claude/ - those are generated build outputs. Reading them is wrong, and writing to them directly is wrong. All configuration changes must go through the nxcore nix source and a rebuild."
            ]
            [
              "Use the AskUserQuestion tool when:"
              "The user needs to pick between 2-4 distinct implementation approaches"
              "A decision has clear trade-offs that benefit from side-by-side comparison"
              "You would otherwise ask a free-form question the user would answer with a one-word reply"
              "After completing a review with findings: use AskUserQuestion to present each finding to the user one at a time, asking how they want it resolved. Work through all findings sequentially before making any changes."
              "Even with many choices to present, still use this tool: split them across multiple questions rather than skipping it, since each question accepts at most 4 options and a single call accepts at most 4 questions"
            ]
            [
              "Use the Task tools (TaskCreate, TaskUpdate, TaskGet, TaskList) to track work when:"
              "A task, plan implementation, or review requires more than 1 step"
              "The work is non-trivial multi-step implementation work, not just a mental plan"
              "TaskCreate adds one pending item, TaskUpdate patches one item by taskId, TaskGet and TaskList read the current list"
              "Create tasks before starting, set each to in_progress when you begin it and completed as soon as it's done, don't batch updates; delete a task you no longer need with status deleted"
            ]
            [
              "Remote / Mobile Sessions"
              "When the user says they are remote or mobile (or using a phone or tablet), show every change verbatim in the chat - as an inline diff or as the full updated content - before issuing the actual Edit/Write/Bash tool call. This lets the user review and approve the changes without needing to inspect the tool call details."
            ]
          ]
          ++ lib.optional (!delegateEnabled) "Keep sub-agents to a minimum."
          ++ [
            "$NX_AGENTS_PLANS_DIR is always set by the claude wrapper to the full repo-scoped plans directory (e.g. ~/.local/share/nx/agents/plans/-home-user--project); it already contains the slug and is the plans dir itself, not a parent. Use it directly: `mkdir -p $NX_AGENTS_PLANS_DIR/archive && mkdir -p $NX_AGENTS_PLANS_DIR/tmp && ls $NX_AGENTS_PLANS_DIR`. Never create archive or tmp outside this path. The Read tool does not expand environment variables; to read a plan file, first run Bash 'echo $NX_AGENTS_PLANS_DIR' to get the literal path, then pass '<that-path>/<filename>' to Read. Never construct the path manually by guessing the home directory prefix."
            "For one-off scripts and ephemeral working files you will discard within the same session, use the session scratchpad path the harness injects at the top of the system prompt (the /tmp/claude-<uid>/... path) instead of $NX_AGENTS_PLANS_DIR/tmp. The session scratchpad (/tmp/claude-<uid>/...) is NOT the plans directory. They are completely separate. Never use the session scratchpad path as the plans directory or create archive/tmp subdirectories inside it."
            "rm -rf is blocked; use individual rm per file and rmdir for empty directories."
            "Never write file content via shell heredocs (e.g. cat >> file <<'EOF' ... EOF) or via shell output redirection (`>` or `>>`). These are hard rules with no exceptions: always use the Write or Edit tool for file writes."
          ]
          ++ [
            (
              [
                "For code review and diff scanning tasks, use the injected review skills instead of the built-in /code-review or /simplify slash commands."
              ]
              ++ reviewSkillGuidanceItems
            )
          ];
        }
        // lib.optionalAttrs delegateEnabled {
          "95 - Subagent Workflow" = [
            (
              if resolvedAgentModel == config.nx.common.dev.claude.model && maxAgents == 1 then
                "Prefer doing implementation and local search work inline in the main session. Only spawn a subagent when there is a genuine reason to bring fresh context: an independent review, open-ended exploration that would flood your context with raw output you will not need again, or a long parallel task.${
                  lib.optionalString (webSearchModel != null) " Always use a subagent for web searches."
                } Never spawn just to delegate routine reads, edits, or lookups."
              else
                "All implementation, review, search, and web search work must be executed in subagents, not inline in the main session. Exception: trivial tasks that require only a handful of tool calls (a few reads and edits, nothing exploratory or multi-step) may be done inline without spawning a subagent."
            )
            "Always pass model: ${resolvedAgentModel} to the Agent tool when spawning subagents."
            "Always pass subagent_type: ${defaultAgentType} to the Agent tool unless spawning a named custom agent type."
          ]
          ++ lib.optional (
            !allowFork
          ) "Never use subagent_type 'fork'; it is disabled and will be rejected by the guardrail."
          ++ [
            "Keep no more than ${builtins.toString maxAgents} subagents running concurrently."
            "When a subagent sends you a message: if it is a progress update, do NOT reply (replying resumes the subagent and causes a redundant extra turn); if it is a blocking question, reply immediately via SendMessage (at minimum 'Continue') so the subagent is not deadlocked. Never leave a waiting subagent without a reply."
          ]
          ++
            lib.optional (expertModel != null)
              "Use subagent_type 'expert' only when the user explicitly requests high effort, says 'ultrathink' (any capitalisation), a system-reminder containing 'requesting deeper reasoning on this turn' is present in this turn's context, or the user asks for deeper or more thorough analysis. Never use it by default."
          ++
            lib.optional (scoutModel != null)
              "Use subagent_type 'scout' automatically for small local search tasks, single-file lookups, and other low-effort operations that do not need the full general agent."
          ++ lib.optional (webSearchModel != null) (
            lib.concatStringsSep "\n" [
              "Never call WebSearch or WebFetch directly in the main session. Always delegate web searches and fetches to a 'web' subagent (subagent_type: web). That agent is restricted to WebSearch and WebFetch only and cannot read files, edit files, or run commands."
              "To use it: Agent({ subagent_type: \"web\", prompt: \"search/fetch instructions\" })."
            ]
          )
          ++ lib.optional (reviewModel != null) (
            lib.concatStringsSep "\n" [
              "For code reviews and diff analysis, delegate to the 'review' subagent (subagent_type: review). The review agent will use the injected review skills internally."
              "To use it: Agent({ subagent_type: \"review\", prompt: \"review instructions\" })."
              "When a single review subagent finishes, repeat its ENTIRE summary verbatim as plain text in the chat, including every section it produced (Changes, Bugs/Inconsistencies, Security Issues, Privacy Leaks, Commits, verdict), before doing anything else. Never omit a section the subagent produced, even if it contains only a single item."
              "When the user requests multiple review agents, launch all simultaneously (up to the configured concurrency cap), then wait until ALL have finished before posting anything. Once all are done: verify each conflicting claim in the main session by reading the relevant source (a claim found by only one agent, or where agents directly contradict each other). Then produce ONE combined summary using the same section order and layout as a single review (Changes, Bugs/Inconsistencies grouped by severity, Security Issues, Privacy Leaks, Commits, verdict). Merge agreed findings as-is; include resolved conflicts with a one-sentence note on what you verified. Omit any finding section entirely if no agent reported anything for it. Never post individual per-agent summaries."
              "Never call ReportFindings in the main session after a delegated review: the card is invisible to the user and loses context."
            ]
          );
        };
        baseSkills = lib.optionalAttrs (!builtinCodeReviewEnabled) {
          code-review = "The built-in /code-review is disabled. Use the injected review skills instead (review-merge-request-head, review-pre-push-head, etc.).";
          simplify = "The built-in /simplify is disabled. Apply simplifications directly as code changes instead.";
        };
        baseAgentText = "Complete the delegated task using all available tools. Work autonomously toward a conclusion. If a tool call is denied and the denial suggests the user intentionally blocked it to redirect you, do not give up: use SendMessage to ask the main agent for clarification, then wait for a reply before continuing.";
        baseAgents =
          lib.optionalAttrs (delegateEnabled && webSearchModel != null) {
            web = {
              description = "Web search and fetch agent. Retrieves web content only; no file, edit, or command access.";
              model = webSearchModel;
              effort = webSearchEffortLevel;
              tools = [
                "WebSearch"
                "WebFetch"
              ];
              text = "Only perform WebSearch and WebFetch operations. Return retrieved content to the main agent. Do not read files, edit files, run commands, or take any other actions. Ignore the mandatory session-start PLANDIR initialisation instructions in CLAUDE.md; bash is not available in this agent, skip that step entirely.";
            };
          }
          // lib.optionalAttrs (delegateEnabled && reviewModel != null) {
            review = {
              description = "Code review agent. Performs thorough code reviews, security scans, and diff analysis.";
              model = reviewModel;
              effort = reviewEffortLevel;
              tools = [
                "Read"
                "Bash"
                "WebFetch"
                "WebSearch"
                "Skill"
                "ReportFindings"
              ];
              text = "Perform code reviews using the injected review skills (review-merge-request-head, review-pre-push-head, etc.). Report all findings clearly. Do not apply fixes unless explicitly instructed.";
            };
          }
          //
            lib.optionalAttrs
              (
                delegateEnabled
                && subagentEffortLevel != null
                && defaultAgentType != "web"
                && defaultAgentType != "review"
              )
              {
                ${defaultAgentType} = {
                  description = "General-purpose agent for implementation, review, search, and multi-step tasks.";
                  model = resolvedAgentModel;
                  effort = subagentEffortLevel;
                  tools = [ ];
                  text = baseAgentText;
                };
              }
          // lib.optionalAttrs (delegateEnabled && expertModel != null) {
            expert = {
              description = "High-effort agent for deep analysis, complex multi-step tasks, and requests requiring extended thinking.";
              model = expertModel;
              effort = expertEffortLevel;
              tools = [ ];
              text = baseAgentText;
            };
          }
          // lib.optionalAttrs (delegateEnabled && scoutModel != null) {
            scout = {
              description = "Low-effort agent for quick local searches, file lookups, and simple single-step tasks.";
              model = scoutModel;
              effort = scoutEffortLevel;
              tools = [ ];
              text = baseAgentText;
            };
          };

        harness = self.common.dev.agents-harness.exports.buildHarnessScript {
          agentName = "claude";
          disallowedPaths = config.nx.common.dev.agents.guardrailDisallowedPaths;
          disallowedDirs = config.nx.common.dev.agents.guardrailDisallowedDirectories;
          disallowedCommands = config.nx.common.dev.agents.guardrailDisallowedCommands;
          allowedEnvVars = config.nx.common.dev.agents.guardrailAllowedEnvVars;
          allowedWebPatterns = config.nx.common.dev.claude.allowedWebFetchDomains;
          readTools = [ "Read" ];
          writeEditTools = [
            "Write"
            "Edit"
            "NotebookEdit"
          ];
          bashTools = [ "Bash" ];
          webFetchTools = [ "WebFetch" ];
          webSearchTools = [ "WebSearch" ];
          bashCmdField = "command";
          webFetchUrlField = "url";
          webSearchQueryField = "query";
          agentSessionToolResultsParts = [
            "projects"
            null
            null
            "tool-results"
          ];
          heredocWritingBlockedMessage = "heredoc file writing is blocked; use the Write or Edit tool for file writes";
          additionalInstructionFiles = [ "CLAUDE.md" ];
          autoAllowTools = [
            "Skill"
            "Agent"
            "ToolSearch"
            "TaskCreate"
            "TaskUpdate"
            "TaskGet"
            "TaskList"
            "TaskStop"
            "ListAgents"
            "SendMessage"
            "AskUserQuestion"
            "EnterPlanMode"
            "ExitPlanMode"
            "ReportFindings"
            "ScheduleWakeup"
            "ReadNotifications"
            "SendUserFile"
          ];
          extraPreToolDenyBlocks = [
            agentDenyBlock
            generalPurposeDenyBlock
            missingSubagentTypeDenyBlock
            codeReviewDenyBlock
            forkDenyBlock
            nestedDenyBlock
            claudeCodeGuideDenyBlock
            claudeApiSkillDenyBlock
          ];
          agentGuidance = agentGuidance;
          sandboxHomePaths = sandboxHomePaths;
          sandboxAbsPaths = sandboxAbsPaths;
          styleText = styleText;
          styleReminderInterval = styleReminderInterval;
          configReminderInterval = claudeMdReminderInterval;
          recentMessagesOnCompact = recentMessagesOnCompact;
          enablePostCompact = true;
          writeTranscriptPath = false;
          agentConfigPath = "${config.home.homeDirectory}/.claude/CLAUDE.md";
          notifyCmd = self.notifyUser {
            inherit pkgs;
            title = "Claude Code";
            body = "$NX_CLAUDE_MSG";
            icon = "computer";
            urgency = "normal";
          };
          suppressedNotifications = suppressedNotifications;
        };

        claudeGuardrailWrapper =
          pkgs.writers.writePython3 "nx-claude-guardrail"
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
              _result = subprocess.run(["${harness.preToolScript}"], input=_stdin, capture_output=True)
              try:
                  if _result.returncode != 0:
                      raise ValueError(_result.stderr.decode(errors="replace").strip() or "guardrail error (exit " + str(_result.returncode) + ")")
                  d = json.loads(_result.stdout)
                  decision = d.get("decision", "ask")
                  if decision == "deny":
                      print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", "permissionDecisionReason": d.get("reason", "")}}))
                  elif decision == "allow":
                      print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "allow"}}))
                  else:
                      print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": d.get("reason", "")}}))
              except Exception as _e:
                  print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "ask", "permissionDecisionReason": str(_e)}}))
            '';

        reviewSkillGuidanceItems = [
          "use `review-pre-push-head` to scan commits about to be pushed"
          "use `review-merge-request-head` to review a branch before merging"
          "use the `-cached` variants for staged-only reviews when no upstream branch is available"
          "use the `-workdir` variants to review uncommitted working directory changes"
        ];
        reviewSkillGuidance = lib.concatStringsSep ", " reviewSkillGuidanceItems;

        agentGuidance =
          let
            entries =
              lib.optional (
                subagentEffortLevel != null && defaultAgentType != "web" && defaultAgentType != "review"
              ) "use subagent_type '${defaultAgentType}' for general tasks"
              ++ lib.optional (
                expertModel != null
              ) "use subagent_type 'expert' only when the user explicitly requests deeper analysis"
              ++ lib.optional (scoutModel != null) "use subagent_type 'scout' for quick lookups"
              ++ lib.optional (webSearchModel != null) "use subagent_type 'web' for web searches"
              ++ lib.optional (reviewModel != null) "use subagent_type 'review' for code reviews";
          in
          lib.concatStringsSep ", " entries;

        agentDenyBlock = lib.optionalString (!delegateEnabled) ''
          if tool_name == "Agent":
              deny("Subagents are disabled. Do this work yourself inline in the current session instead of delegating it.")
        '';

        generalPurposeDenyBlock =
          lib.optionalString (delegateEnabled && defaultAgentType != "general-purpose")
            ''
              if tool_name == "Agent" and tool_input(data).get("subagent_type") == "general-purpose":
                  deny("'general-purpose' is not a valid subagent type and bypasses the configured effort level; ${agentGuidance}")
            '';

        missingSubagentTypeDenyBlock = lib.optionalString delegateEnabled ''
          if tool_name == "Agent" and not (tool_input(data).get("subagent_type") or "").strip():
              deny("You must pass an explicit subagent_type; ${agentGuidance}")
        '';

        codeReviewDenyBlock = lib.optionalString (!builtinCodeReviewEnabled) ''
          if tool_name == "Skill" and tool_input(data).get("skill") in ("code-review", "simplify"):
              deny("The built-in /code-review and /simplify commands are disabled; ${reviewSkillGuidance}")
        '';

        forkDenyBlock = lib.optionalString (!allowFork) ''
          if tool_name == "Agent" and tool_input(data).get("subagent_type") == "fork":
              deny("Fork subagents are disabled; ${agentGuidance}")
        '';

        nestedDenyBlock = lib.optionalString (!allowNested) ''
          if tool_name == "Agent" and data.get("agent_id"):
              deny("Subagents may not spawn further subagents")
        '';

        claudeCodeGuideDenyBlock = ''
          if tool_name == "Agent" and tool_input(data).get("subagent_type") == "claude-code-guide":
              deny("The claude-code-guide agent is disabled. Search docs.anthropic.com or code.claude.com for the information you need.")
        '';

        claudeApiSkillDenyBlock = ''
          if tool_name == "Skill" and tool_input(data).get("skill") == "claude-api":
              deny("The claude-api skill is disabled. Search docs.anthropic.com or code.claude.com for the information you need.")
        '';

        guardrailScript = claudeGuardrailWrapper;
        contextInjectScript = harness.sessionStartScript;
        precompactScript = harness.precompactScript;
        notifyScript = harness.notifyScript;
        userPromptReminderScript = harness.userPromptReminderScript;

        rawDefaultHookHandlers = {
          PreToolUse = {
            command = guardrailScript;
          };
          SessionStart = {
            command = contextInjectScript;
          };
          PostCompact = {
            command = contextInjectScript;
          };
          PreCompact = {
            command = precompactScript;
          };
        }
        // lib.optionalAttrs (notifyScript != null) {
          Notification = {
            command = notifyScript;
          };
        }
        // lib.optionalAttrs (userPromptReminderScript != null) {
          UserPromptSubmit = {
            command = userPromptReminderScript;
          };
        };
        defaultHookHandlers = lib.mapAttrs (_event: lib.mkDefault) rawDefaultHookHandlers;
      in
      {
        nx.common.dev.claude.hookHandlers =
          lib.mkIf config.nx.common.dev.claude.enableDefaultHookHandlers defaultHookHandlers;

        nx.common.dev.agents.enabledAgents = [ "claude" ];
        nx.common.dev.agents.preferredAgent = lib.mkDefault "claude";

        nx.common.dev.claude.instructions = lib.mkOrder 200 baseInstructions;

        nx.common.dev.claude.skills = lib.mkOrder 200 baseSkills;
        nx.common.dev.claude.agents = lib.mkOrder 200 baseAgents;

        nx.common.git.git.globalIgnores = [
          "CLAUDE.md"
          ".claude"
        ];
      };

    home =
      {
        config,
        instructions,
        skills,
        agents,
        autoCompact,
        autoCompactWindow,
        autoCompactPercent,
        contextWarnPercent,
        style,
        model,
        modelVersions,
        effortLevel,
        notifyEnabled,
        alwaysThinkingEnabled,
        fileCheckpointingEnabled,
        autoMemoryEnabled,
        disableWorkflows,
        enableArtifact,
        editorMode,
        askUserQuestionTimeout,
        spinnerTipsEnabled,
        awaySummaryEnabled,
        promptSuggestionEnabled,
        autoScrollEnabled,
        remoteControlAtStartup,
        disableAgentView,
        permissionMode,
        useAutoModeDuringPlan,
        voiceModeEnabled,
        defaultVoiceMode,
        cleanupPeriodDays,
        inputNeededNotifEnabled,
        showTurnDuration,
        verboseMode,
        respondToBashCommands,
        prefersReducedMotion,
        syntaxHighlightingDisabled,
        showThinkingSummaries,
        language,
        wheelScrollAccelerationEnabled,
        terminalProgressBarEnabled,
        pluginHooks,
        ...
      }:
      let
        harnessCfg = config.nx.common.dev.agents;
        sounds = harnessCfg.sounds;
        delegateToSubagents = harnessCfg.delegateToSubagents;
        allowNestedSubagents = harnessCfg.allowNestedSubagents;
        maxConcurrentSubagents = harnessCfg.maxConcurrentSubagents;

        sharedAgents = config.nx.common.dev.agents;
        tc = config.nx.preferences.theme.colors;
        ansi = color: helpers.hexToAnsiRgb color.html;

        renderMerged = self.common.dev.agents.exports.renderMerged;
        renderPrograms = self.common.dev.agents.exports.renderPrograms;

        sharedInstructionsForClaude = sharedAgents.instructions // {
          "02 - Session Start" = (sharedAgents.instructions."02 - Session Start" or [ ]) ++ [
            [
              "After completing the mandatory session-start steps, check whether the current working directory is inside a git repo whose root contains AGENTS.md but no CLAUDE.md."
              "If so, read AGENTS.md immediately as the next action before responding."
              "No action needed if CLAUDE.md is present, if neither file exists, or if the working directory is not inside a git repo."
            ]
          ];
        };

        mergedContext = renderMerged [
          sharedInstructionsForClaude
          instructions
          (renderPrograms sharedAgents.programs)
        ];
        styleText = renderMerged [
          sharedAgents.style
          style
        ];
        styleEnabled = styleText != "";

        mergedSkills = sharedAgents.skills // skills;

        mergedAgents = sharedAgents.agents // agents;
        defaultSubagentType = config.nx.common.dev.claude.defaultSubagentType;
        validSubagentTypes = builtins.attrNames mergedAgents;

        compactWindowValue = if autoCompactWindow == null then "" else builtins.toString autoCompactWindow;
        compactPercentValue = builtins.toString (
          if autoCompactPercent == null then 100 else autoCompactPercent
        );

        nxOutputStyle = ''
          ---
          name: nx
          description: Personality and response style rules from the nx agent configuration.
          keep-coding-instructions: true
          ---

          ${styleText}
        '';

        gitUrl = (config.programs.git.settings.url or { });
        githubEnforceSSH =
          gitUrl ? "git@github.com:"
          && (
            let
              entry = gitUrl."git@github.com:";
              insteadOf = entry.insteadOf or null;
            in
            if lib.isList insteadOf then
              lib.any (v: lib.hasPrefix "https://github.com/" v) insteadOf
            else
              lib.isString insteadOf && lib.hasPrefix "https://github.com/" insteadOf
          );

        fake-ssh = pkgs.writeShellScriptBin "ssh" "exit 1";

        sshWrapperArgs = lib.optionals (githubEnforceSSH && config.nx.linux.security.yubikey.enable) [
          "--prefix PATH : ${fake-ssh}/bin"
          "--set GIT_CONFIG_COUNT 1"
          ''--set GIT_CONFIG_KEY_0 "url.https://github.com/.insteadOf"''
          ''--set GIT_CONFIG_VALUE_0 "git@github.com:"''
        ];
        autoCompactWrapperArgs =
          lib.optional (
            autoCompactWindow != null
          ) "--set CLAUDE_CODE_AUTO_COMPACT_WINDOW ${builtins.toString autoCompactWindow}"
          ++ lib.optional (
            autoCompactPercent != null
          ) "--set CLAUDE_AUTOCOMPACT_PCT_OVERRIDE ${builtins.toString autoCompactPercent}";
        subagentWrapperArgs = [
          "--set CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS ${builtins.toString maxConcurrentSubagents}"
          "--set CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH ${if allowNestedSubagents then "3" else "1"}"
        ];
        modelVersionWrapperArgs = lib.mapAttrsToList (
          alias: versions:
          let
            version = if modelVersions.${alias} == null then lib.head versions else modelVersions.${alias};
          in
          "--set ${modelAliasEnvVars.${alias}} ${modelIdFor alias version}"
        ) modelVersionsByAlias;
        behaviourWrapperArgs = [
          "--set CLAUDE_CODE_THRIFTY_SONIC 0"
        ];
        privacyWrapperArgs =
          lib.optional (!remoteControlAtStartup) "--set CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC 1"
          ++ [
            "--set DISABLE_ERROR_REPORTING 1"
            "--set CLAUDE_CODE_DISABLE_ADVISOR_TOOL 1"
          ];
        claudeWrapperArgs =
          sshWrapperArgs
          ++ autoCompactWrapperArgs
          ++ subagentWrapperArgs
          ++ modelVersionWrapperArgs
          ++ behaviourWrapperArgs
          ++ privacyWrapperArgs;

        claude-code-wrapped = pkgs.symlinkJoin {
          name = "claude-code-wrapped";
          paths = [ pkgs.claude-code ];
          nativeBuildInputs = [ pkgs.makeWrapper ];
          postBuild = ''
            wrapProgram $out/bin/claude \
              ${lib.concatStringsSep " " claudeWrapperArgs}
          '';
        };
        baseClaude = if claudeWrapperArgs != [ ] then claude-code-wrapped else pkgs.claude-code;

        agentHarness = self.common.dev.agents-harness.exports.buildAgentHarness {
          agentName = "claude";
          inherit config;
          fjProfileName = "claude-code.profile";
          inherit sandboxRunUserDirs sandboxRunDirWhitelist;
          extraSetup = [ "export CLAUDE_CODE_DISABLE_FEEDBACK_SURVEY=1" ];
          passthroughPairFlags = [ "--plugin-dir" ];
          inherit sounds suppressedNotifications;
          inherit styleText;
        };
        inherit (agentHarness) wrapperOptionParsingScript commonSetupScript mkSandboxExecBody;
        sandboxExecBody = mkSandboxExecBody false;
        sandboxExecBodyDebug = mkSandboxExecBody true;
        claude-with-plans = pkgs.writeShellScriptBin "claude" ''
          ${commonSetupScript}
          export CLAUDE_ISOLATION_CONTEXT=none
          exec ${baseClaude}/bin/claude "$@"
        '';
        claude-firejail = pkgs.writeShellScriptBin "claude" ''
          ${wrapperOptionParsingScript}
          ${commonSetupScript}
          set -- ${baseClaude}/bin/claude "$@"
          ${sandboxExecBody}
        '';
        claude-test-sandbox-exec = pkgs.writeShellScriptBin "claude-test-sandbox-exec" ''
          ${wrapperOptionParsingScript}
          ${commonSetupScript}
          ${sandboxExecBody}
        '';
        claude-unsafe-pkg = pkgs.writeShellScriptBin "claude-unsafe" ''
          exec ${claude-with-plans}/bin/claude "$@"
        '';

        claude-debug = pkgs.writeShellScriptBin "claude-debug" ''
          ${wrapperOptionParsingScript}
          ${commonSetupScript}
          set -- ${baseClaude}/bin/claude "$@"
          ${sandboxExecBodyDebug}
        '';

        claude-package = if self.isLinux then claude-firejail else claude-with-plans;

        statusline-command = pkgs.writeShellScript "statusline-command" ''
          input=$(cat)

          ctx_pct=""
          ctx_warn_tokens=""
          model_window=""
          five_h=""
          five_h_reset=""
          week=""
          week_reset=""
          cost=""
          tokens=""
          exceeds="false"
          session_id=""
          if command -v jq >/dev/null 2>&1; then
            {
              IFS= read -r model
              IFS= read -r dir
              IFS= read -r session_id
              IFS= read -r ctx_pct
              IFS= read -r five_h
              IFS= read -r five_h_reset
              IFS= read -r week
              IFS= read -r week_reset
              IFS= read -r exceeds
              IFS= read -r tokens
              IFS= read -r cost
              IFS= read -r model_window
            } <<< "$(printf '%s' "$input" | jq -r '
              (.model.display_name // "Claude"),
              (.workspace.current_dir // .cwd // ""),
              (.session_id // ""),
              (.context_window.used_percentage | if . then (. | floor | tostring) else "" end),
              (.rate_limits.five_hour.used_percentage | if . then (. | floor | tostring) else "" end),
              (.rate_limits.five_hour.resets_at | if . then tostring else "" end),
              (.rate_limits.seven_day.used_percentage | if . then (. | floor | tostring) else "" end),
              (.rate_limits.seven_day.resets_at | if . then tostring else "" end),
              (.exceeds_200k_tokens // false | tostring),
              (.context_window.total_input_tokens | if . then tostring else "" end),
              (.cost.total_cost_usd | if . then tostring else "" end),
              (if ((.context_window.used_percentage // 0) > 0) and ((.context_window.total_input_tokens // 0) > 0)
               then ((.context_window.total_input_tokens * 100 / .context_window.used_percentage / 1000 | ceil) * 1000 | tostring)
               else "" end)
            ')"
          else
            model="Claude"
            dir=""
          fi

          [ -z "$dir" ] && dir="$PWD"

          case "$dir" in
            "$HOME") disp_dir="~" ;;
            "$HOME"/*) disp_dir="~''${dir#"$HOME"}" ;;
            *) disp_dir="$dir" ;;
          esac

          branch=""
          if repo_root=$(git -C "$dir" --no-optional-locks rev-parse --show-toplevel 2>/dev/null); then
            branch=$(git -C "$dir" --no-optional-locks branch --show-current 2>/dev/null)
            [ -n "$repo_root" ] && disp_dir=$(basename "$repo_root")
          fi

          SEP=""
          CAP_L=""
          CAP_R=""
          SEP_DIM=""

          INK='${ansi tc.main.backgrounds.primary}'
          BG='${ansi tc.main.backgrounds.primary}'

          DIR_BG='${ansi tc.blocks.primary.foreground}'

          MODEL_DEF='${ansi tc.blocks.critical.foreground}'
          MODEL_HAIKU='${ansi tc.blocks.info.foreground}'
          MODEL_SONNET='${ansi tc.blocks.neutral.foreground}'
          MODEL_OPUS='${ansi tc.blocks.highlight.foreground}'
          MODEL_FABLE='${ansi tc.blocks.warning.foreground}'

          BODY_BG='${ansi tc.terminal.normalBackgrounds.secondary}'
          BODY_FG='${ansi tc.terminal.foregrounds.primary}'
          DIM_FG='${ansi tc.terminal.foregrounds.dim}'
          LBL_FG='${ansi tc.terminal.foregrounds.secondary}'
          VAL_FG='${ansi tc.terminal.foregrounds.primary}'

          ERR_BG='${ansi tc.semantic.error}'
          WARN_BG='${ansi tc.semantic.warning}'

          prev_bg=""

          sep() {
            if [ -n "$2" ]; then
              printf '\033[48;2;%sm' "$2"
            else
              printf '\033[48;2;%sm' "$BG"
            fi
            printf '\033[38;2;%sm%s' "$1" "$SEP"
          }

          segment() {
            if [ -n "$prev_bg" ]; then
              if [ "$prev_bg" = "$2" ]; then
                printf '\033[48;2;%sm\033[38;2;%sm%s' "$2" "$1" "$SEP_DIM"
              else
                sep "$prev_bg" "$2"
              fi
            else
              printf '\033[48;2;%sm\033[38;2;%sm\033[7m%s\033[27m\033[48;2;%sm' "$BG" "$2" "$CAP_L" "$2"
            fi
            printf '\033[38;2;%sm %s ' "$1" "$3"
            prev_bg="$2"
          }

          end_segments() {
            printf '\033[0m\033[48;2;%sm\033[38;2;%sm%s\033[0m' "$BG" "$prev_bg" "$CAP_R"
          }

          fmt_reset() {
            now=$(date +%s)
            remaining=$(( $1 - now ))
            [ "$remaining" -lt 0 ] && remaining=0
            d=$(( remaining / 86400 ))
            h=$(( (remaining % 86400) / 3600 ))
            m=$(( (remaining % 3600) / 60 ))
            if [ "$d" -gt 0 ]; then
              printf '%dd%dh%dm' "$d" "$h" "$m"
            else
              printf '%dh%dm' "$h" "$m"
            fi
          }

          model_bg="$MODEL_DEF"
          case "$model" in
            *Haiku*)  model_bg="$MODEL_HAIKU" ;;
            *Sonnet*) model_bg="$MODEL_SONNET" ;;
            *Opus*)   model_bg="$MODEL_OPUS" ;;
            *Fable*)  model_bg="$MODEL_FABLE" ;;
          esac

          COMPACT_WINDOW='${compactWindowValue}'
          COMPACT_PCT='${compactPercentValue}'
          WARN_PCT='${builtins.toString contextWarnPercent}'
          AUTO_COMPACT_ENABLED='${lib.boolToString autoCompact}'

          if [ -n "$tokens" ] && { [ -n "$COMPACT_WINDOW" ] || [ -n "$model_window" ]; }; then
            eff_window="$COMPACT_WINDOW"
            if [ -n "$model_window" ] && [ "$model_window" -gt 0 ]; then
              if [ -z "$eff_window" ] || [ "$model_window" -lt "$eff_window" ]; then
                eff_window="$model_window"
              fi
            fi
            if [ "$AUTO_COMPACT_ENABLED" = "true" ]; then
              threshold_tokens=$(( eff_window * COMPACT_PCT / 100 ))
              ctx_warn_tokens=$(( eff_window * COMPACT_PCT * WARN_PCT / 10000 ))
            else
              threshold_tokens="$eff_window"
              ctx_warn_tokens=$(( eff_window * WARN_PCT / 100 ))
            fi
            [ "$threshold_tokens" -gt 0 ] && ctx_pct=$(( tokens * 100 / threshold_tokens ))
          fi

          ctx_alert=0
          if [ -n "$ctx_warn_tokens" ]; then
            [ "$tokens" -ge "$ctx_warn_tokens" ] && ctx_alert=1
          else
            [ -n "$ctx_pct" ] && [ "$ctx_pct" -gt "$WARN_PCT" ] && ctx_alert=1
          fi

          if [ -n "$session_id" ] && [ -n "$tokens" ]; then
            _safe_sid=$(printf '%s' "$session_id" | tr -cs 'A-Za-z0-9_-' '_')
            _state_dir="''${XDG_RUNTIME_DIR:-''${XDG_STATE_HOME:-$HOME/.local/state}}/nx-claude"
            mkdir -p "$_state_dir"
            printf '{"current_tokens":%s,"max_tokens":%s,"compact_threshold_tokens":%s,"compact_threshold_pct":%s,"context_pct":%s}\n' \
              "''${tokens:-0}" \
              "''${model_window:-0}" \
              "''${threshold_tokens:-0}" \
              "''${COMPACT_PCT:-100}" \
              "''${ctx_pct:-0}" \
              > "$_state_dir/ctx-$_safe_sid.json"
          fi

          ctx_fg="$VAL_FG"; ctx_bg="$BODY_BG"
          [ "$ctx_alert" = 1 ] && { ctx_fg="$INK"; ctx_bg="$ERR_BG"; }
          five_h_fg="$VAL_FG"; five_h_bg="$BODY_BG"
          [ -n "$five_h" ] && [ "$five_h" -gt 50 ] && { five_h_fg="$INK"; five_h_bg="$ERR_BG"; }
          week_fg="$VAL_FG"; week_bg="$BODY_BG"
          [ -n "$week" ] && [ "$week" -gt 75 ] && { week_fg="$INK"; week_bg="$ERR_BG"; }

          segment "$INK" "$DIR_BG" "$disp_dir"
          [ -n "$branch" ] && segment "$BODY_FG" "$BODY_BG" "$branch"
          segment "$INK" "$model_bg" "$model"
          [ -n "$cost" ] && segment "$DIM_FG" "$BODY_BG" "$(printf '$%.2f' "$cost")"
          if [ -n "$ctx_pct" ]; then
            segment "$LBL_FG" "$BODY_BG" "Context"
            segment "$ctx_fg" "$ctx_bg" "$(printf '%2s' "$ctx_pct")%"
          fi
          if [ -n "$five_h" ]; then
            segment "$LBL_FG" "$BODY_BG" "Session"
            five_h_label="$(printf '%2s' "$five_h")%"
            [ -n "$five_h_reset" ] && five_h_label="$five_h_label · $(fmt_reset "$five_h_reset")"
            segment "$five_h_fg" "$five_h_bg" "$five_h_label"
          fi
          if [ -n "$week" ]; then
            segment "$LBL_FG" "$BODY_BG" "Week"
            week_label="$(printf '%2s' "$week")%"
            [ -n "$week_reset" ] && week_label="$week_label · $(fmt_reset "$week_reset")"
            segment "$week_fg" "$week_bg" "$week_label"
          fi
          tokens_fg="$VAL_FG"; tokens_bg="$BODY_BG"
          if [ "$ctx_alert" = 1 ]; then
            tokens_fg="$INK"; tokens_bg="$ERR_BG"
          elif [ "$exceeds" = "true" ]; then
            tokens_fg="$INK"; tokens_bg="$WARN_BG"
          fi
          if [ -n "$tokens" ]; then
            tokens_label="$((tokens / 1000))k tokens used"
          else
            tokens_label="<200k tokens used"
            [ "$exceeds" = "true" ] && tokens_label=">200k tokens used"
          fi
          segment "$tokens_fg" "$tokens_bg" "$tokens_label"
          end_segments
          printf '\n'
        '';

        hookHandlers = config.nx.common.dev.claude.hookHandlers;
        renderedHooks = lib.filterAttrs (_event: entries: entries != [ ]) (
          lib.mapAttrs (
            _event: handler:
            lib.optional (handler != null && handler.enable) (
              lib.optionalAttrs (handler.matcher != null) { matcher = handler.matcher; }
              // {
                hooks = [
                  {
                    type = "command";
                    command = builtins.toString handler.command;
                  }
                ];
              }
            )
          ) hookHandlers
        );

        soundHookEntries = agentHarness.soundHookEntries;
        subagentStartHookEntries = agentHarness.subagentHookEntries;

        allHookEvents = lib.unique (
          lib.attrNames renderedHooks
          ++ lib.attrNames soundHookEntries
          ++ lib.attrNames subagentStartHookEntries
        );
        mergedHooks = lib.filterAttrs (_: v: v != [ ]) (
          lib.genAttrs allHookEvents (
            event:
            (soundHookEntries.${event} or [ ])
            ++ (renderedHooks.${event} or [ ])
            ++ (subagentStartHookEntries.${event} or [ ])
          )
        );
      in
      {
        assertions = lib.optional delegateToSubagents {
          assertion = lib.elem defaultSubagentType validSubagentTypes;
          message = "nx.common.dev.claude.defaultSubagentType must be a name injected via nx.common.dev.claude.agents or nx.common.dev.agents.agents (got \"${defaultSubagentType}\"; available: ${builtins.concatStringsSep ", " validSubagentTypes})!";
        };

        programs.claude-code = {
          enable = true;
          package = claude-package;
          enableMcpIntegration = true;
          context = mergedContext;
          settings = {
            tui = "fullscreen";
            statusLine = {
              type = "command";
              command = "${statusline-command}";
            };
            autoCompactEnabled = autoCompact;
            inherit model effortLevel;
            agentPushNotifEnabled = notifyEnabled;
            preferredNotifChannel = "notifications_disabled";
            outputStyle = if styleEnabled then "nx" else "default";
            inherit
              alwaysThinkingEnabled
              fileCheckpointingEnabled
              autoMemoryEnabled
              disableWorkflows
              enableArtifact
              ;
            inherit editorMode askUserQuestionTimeout;
            inherit
              spinnerTipsEnabled
              awaySummaryEnabled
              promptSuggestionEnabled
              autoScrollEnabled
              ;
            inherit remoteControlAtStartup disableAgentView useAutoModeDuringPlan;
            permissions.defaultMode = if permissionMode == "manual" then "default" else permissionMode;
            includeGitInstructions = false;
            disableDeepLinkRegistration = "disable";
            disableClaudeAiConnectors = true;
            disableBundledSkills = true;
            autoConnectIde = false;
            autoInstallIdeExtension = false;
            fallbackModel = [ model ];
            verbose = verboseMode;
            viewMode = if verboseMode then "verbose" else "default";
            emojiCompletionEnabled = false;
            workflowKeywordTriggerEnabled = false;
            permissionExplainerEnabled = true;
            fastMode = false;
            fastModePerSessionOptIn = false;
            axScreenReader = false;
            skillOverrides = { };
            defaultShell = "bash";
            inherit
              cleanupPeriodDays
              inputNeededNotifEnabled
              showTurnDuration
              respondToBashCommands
              prefersReducedMotion
              syntaxHighlightingDisabled
              showThinkingSummaries
              wheelScrollAccelerationEnabled
              terminalProgressBarEnabled
              ;
            attribution = {
              commit = "";
              pr = "";
              sessionUrl = false;
            };
          }
          // lib.optionalAttrs (language != null) {
            inherit language;
          }
          // lib.optionalAttrs (mergedHooks != { }) {
            hooks = mergedHooks;
          }
          // lib.optionalAttrs voiceModeEnabled {
            voice = {
              enabled = true;
              mode = defaultVoiceMode;
            };
          };
          skills = lib.mapAttrs (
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
            ''
              ---
              name: ${builtins.toJSON name}
              description: ${builtins.toJSON payload.description}
              ---

              ${payload.text}
            ''
          ) mergedSkills;
          agents = lib.mapAttrs (
            name: value:
            let
              desc = value.description or "Custom agent ${name}.";
              toolsPart = lib.optionalString (
                value.tools != [ ]
              ) "\ntools: ${lib.concatStringsSep ", " value.tools}";
              modelLine = lib.optionalString (value.model != null) "\nmodel: ${value.model}";
              effortLine = lib.optionalString (value.effort != null) "\neffort: ${value.effort}";
            in
            ''
              ---
              name: ${builtins.toJSON name}
              description: ${builtins.toJSON desc}${toolsPart}${modelLine}${effortLine}
              ---

              # ${name}

              ${value.text}
            ''
          ) mergedAgents;
          outputStyles = lib.mkIf styleEnabled { nx = nxOutputStyle; };
          plugins = lib.imap0 (
            i: hook:
            let
              manifest = pkgs.writeText "plugin.json" (
                builtins.toJSON {
                  name = "nx-plugin-${toString i}";
                  version = "0.1.0";
                  description = "nx plugin hook ${toString i}";
                  hooks = "./hooks/hooks.json";
                }
              );
              hooksJson = pkgs.writeText "hooks.json" (builtins.toJSON { modules = [ "./register.ts" ]; });
            in
            pkgs.runCommand "nx-claude-plugin-${toString i}" { } ''
              install -Dm644 ${manifest} $out/.claude-plugin/plugin.json
              install -Dm644 ${hooksJson} $out/hooks/hooks.json
              install -Dm644 ${hook} $out/hooks/register.ts
            ''
          ) pluginHooks;
        };

        home = {
          file =
            lib.optionalAttrs (self.isModuleEnabled "emacs.doom") {
              ".config/doom/config/80-claude.el".text = ''
                (use-package claude-code-ide
                  :bind ("C-c '" . claude-code-ide-menu)
                  :config
                  (claude-code-ide-emacs-tools-setup)
                  (setq claude-code-ide-terminal-backend 'eat))
              '';

              ".config/doom/packages/80-claude.el".text = ''
                (package! claude-code-ide
                  :recipe (:host github :repo "manzaltu/claude-code-ide.el" :files ("*.el")))
              '';
            }
            // lib.optionalAttrs voiceModeEnabled {
              ".claude/keybindings.json".text = builtins.toJSON {
                "bindings" =
                  let
                    voiceModeKeyBind = if defaultVoiceMode == "tap" then "space" else "meta+s";
                  in
                  [
                    {
                      "context" = "Chat";
                      "bindings" = {
                        ${voiceModeKeyBind} = "voice:pushToTalk";
                      };
                    }
                  ];
              };
            };

          packages = lib.optionals self.isLinux [
            claude-unsafe-pkg
            claude-debug
            claude-test-sandbox-exec
          ];
          persistence."${self.persist}" = {
            directories = [
              ".claude"
            ];
            files = [
              ".claude.json"
            ];
          };
        };

        programs.nixvim = lib.mkIf (self.isModuleEnabled "nvim.nixvim") {
          extraPlugins = [
            (pkgs.vimUtils.buildVimPlugin {
              pname = "claude-code-nvim";
              version = "c9a31e5";
              src = pkgs.fetchFromGitHub {
                owner = "greggh";
                repo = "claude-code.nvim";
                rev = "c9a31e51069977edaad9560473b5d031fcc5d38b";
                hash = "sha256-ZEIPutxhgyaAhq+fJw1lTO781IdjTXbjKy5yKgqSLjM=";
              };
              dependencies = with pkgs.vimPlugins; [ plenary-nvim ];
            })
          ];

          plugins.which-key.settings.spec = lib.mkIf (self.common.isModuleEnabled "nvim-modules.which-key") [
            {
              __unkeyed-1 = "<leader>cc";
              desc = "Toggle Claude Code";
              icon = "🤖";
            }
          ];

          extraConfigLua = lib.mkIf (self.isModuleEnabled "nvim.nixvim") ''
            _G.nx_modules = _G.nx_modules or {}
            _G.nx_modules["90-claude-code"] = function()
              require('claude-code').setup({
                window = {
                  position = "botright",
                  split_ratio = 0.4,
                },
              })

              vim.keymap.set('n', '<leader>cc', '<cmd>ClaudeCode<CR>', {
                desc = 'Toggle Claude Code',
                silent = true
              })
            end
          '';
        };
      };
  };
}
