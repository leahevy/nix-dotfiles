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
          "$NX_AGENTS_PLANS_DIR is always set by the vibe wrapper to the full repo-scoped plans directory (e.g. ~/.local/share/nx/agents/plans/-home-user--project); it already contains the slug and is the plans dir itself, not a parent. This overrides session start step 2: run exactly this command and nothing else: `mkdir -p $NX_AGENTS_PLANS_DIR/archive && mkdir -p $NX_AGENTS_PLANS_DIR/tmp && ls $NX_AGENTS_PLANS_DIR`. Never wrap it in an if-else, never compute a slug with tr or any other command, never construct the path manually."
          "When a plan is finished or abandoned, move its file into the 'archive' subdirectory of the plans directory instead of deleting it, so only active plans stay at the top level."
          "The 'tmp' subdirectory of the plans directory is a session-spanning scratch area for this project. Use it when you need to create intermediate files that must survive across sessions."
          "Under the agents plans directory (NX_AGENTS_PLANS_DIR), read plan files with the read_file tool and create or change their contents only with the write_file and edit tools, never with sed or shell redirection. Read-only shell commands (ls, rg, grep, cat) are allowed there, for example to find still-open plans. mv and rm are allowed only when every path stays inside the plans directory, for example to archive a finished plan into the archive subdirectory or remove a stale one. Do not run other mutating shell commands against plan files."
          "For one-off scripts and ephemeral working files you will discard within the same session, use the session scratchpad at $VIBE_TMP (/tmp/vibe-<uid>) instead of $NX_AGENTS_PLANS_DIR/tmp. The scratchpad is NOT the plans directory. They are completely separate. Never use the scratchpad path as the plans directory or create archive/tmp subdirectories inside it."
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

        launcherScripts = self.common.dev.agents-harness.exports.buildLauncherScripts {
          agentName = "vibe";
          fjProfileName = "vibe.profile";
          inherit sandboxRunUserDirs sandboxRunDirWhitelist;
        };
        inherit (launcherScripts) wrapperOptionParsingScript commonSetupScript mkSandboxExecBody;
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
