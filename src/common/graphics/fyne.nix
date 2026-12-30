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
  name = "fyne";
  description = "Fyne GUI toolkit persistence";

  group = "graphics";
  input = "common";

  module = {
    home =
      { config, ... }:
      {
        home.persistence."${self.persist}" = {
          directories = [
            ".config/fyne"
            ".cache/fyne"
          ];
        };
      };
  };
}
