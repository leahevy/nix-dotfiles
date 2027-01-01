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
  name = "one-password";
  group = "passwords";
  input = "common";

  unfree = [
    "1password"
    "1password-cli"
  ];

  options = {
    enableSSHAgent = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Set SSH_AUTH_SOCK to the 1Password SSH agent socket.";
    };

    installSystem = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Install via NixOS programs modules, which create setgid wrappers.";
    };
  };

  assertions = [
    {
      assertion = !self.isEnabled || !(self.common.isModuleEnabled "passwords.bitwarden");
      message = "common.passwords.one-password and common.passwords.bitwarden cannot both be enabled!";
    }
  ];

  module = {
    darwin.enabled = config: {
      nx.homebrew.casks = [ "1password" ];
    };

    linux.enabled = config: {
      nx.linux.desktop.niri.autostartPrograms = lib.mkIf (self.linux.isModuleEnabled "desktop.niri") [
        "1password --silent"
      ];
    };

    linux.system =
      { config, installSystem, ... }:
      lib.mkIf installSystem {
        programs._1password-gui.enable = true;
        programs._1password.enable = true;
      };

    home =
      {
        config,
        enableSSHAgent,
        installSystem,
        ...
      }:
      {
        home.sessionVariables = lib.mkIf enableSSHAgent {
          SSH_AUTH_SOCK = lib.mkForce "${config.home.homeDirectory}/.1password/agent.sock";
        };

        home.persistence."${self.persist}" = {
          directories = [
            ".config/1Password"
            ".config/op"
          ];
        };

        home.packages =
          lib.optionals (self.isLinux && (!installSystem || self.user.isStandalone)) [
            pkgs._1password-gui
            pkgs._1password-cli
          ]
          ++ lib.optionals self.isDarwin [ pkgs._1password-cli ];
      };

    ifEnabled.linux.desktop.niri.linux.enabled = config: {
      nx.linux.desktop.niri.protectedAppIds = [ "com.onepassword.OnePassword" ];
    };

    ifEnabled.linux.desktop.niri.home = config: {
      programs.niri.settings = {
        binds = with config.lib.niri.actions; {
          "Mod+Ctrl+Alt+K" = lib.mkOverride 101 {
            action = spawn-sh "niri-scratchpad --app-id com.onepassword.OnePassword --all-windows --spawn \"1password --silent\"";
            hotkey-overlay.title = "Apps:1Password";
          };
        };

        window-rules = [
          {
            matches = [ { app-id = "com.onepassword.OnePassword"; } ];
            open-on-workspace = "scratch";
            open-floating = true;
            open-focused = false;
            block-out-from = "screencast";
          }
        ];
      };
    };
  };
}
