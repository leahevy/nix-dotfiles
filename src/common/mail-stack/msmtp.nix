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
  name = "msmtp";
  group = "mail-stack";
  input = "common";

  error = "Mail stack is broken: kwallet password storage needs migration to gnome-keyring!";

  submodules = {
    common = {
      mail-stack = {
        accounts = true;
      };
    };
  };

  settings = {
    service = "mail-stack";
  };

  module = {
    home =
      config:
      let
        accountsConfig = self.getModuleConfig "mail-stack.accounts";
        accounts = accountsConfig.accounts;
      in
      lib.mkIf (accounts != { }) {
        accounts.email.accounts = lib.mapAttrs (accountKey: account: {
          msmtp = {
            enable = true;
            extraConfig = {
              auth = "on";
              from = account.address;
            };
          };
        }) accounts;

        programs.msmtp.enable = true;
      };
  };
}
