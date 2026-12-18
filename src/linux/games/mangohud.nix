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
  name = "mangohud";
  description = "MangoHud Vulkan overlay";

  group = "games";
  input = "linux";

  module = {
    home = { config, ... }: {
      programs.mangohud.enable = true;
    };
  };
}
