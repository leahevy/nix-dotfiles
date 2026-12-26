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
  name = "firejail";
  description = "Firejail sandbox support";

  group = "security";
  input = "common";

  module = {
    linux.enabled = config: {
      nx.apt.packages = [ "firejail" ];
    };

    linux.system = { config, ... }: {
      programs.firejail.enable = true;
      systemd.tmpfiles.settings."nx-bwrap"."/usr/bin/bwrap"."C+" = {
        argument = "${pkgs.bubblewrap}/bin/bwrap";
        mode = "0755";
        user = "root";
        group = "root";
      };
    };
  };
}
