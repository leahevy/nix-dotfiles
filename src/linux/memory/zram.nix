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
  name = "zram";

  group = "memory";
  input = "linux";

  disableOnTestingVM = true;

  options = {
    algorithm = lib.mkOption {
      type = lib.types.str;
      default = "zstd";
      description = "Compression algorithm used by zram.";
    };
    memoryPercent = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "Percentage of RAM to allocate for the zram swap device. Null derives it: 25 for desktop, 50 for server and managed.";
    };
    swappiness = lib.mkOption {
      type = lib.types.nullOr lib.types.int;
      default = null;
      description = "vm.swappiness value. Null derives it: 10 for desktop, 60 for server and managed.";
    };
  };

  module = {
    linux.system =
      {
        config,
        algorithm,
        memoryPercent,
        swappiness,
        ...
      }:
      let
        deploymentMode = config.nx.global.deploymentMode;
        isServer = deploymentMode == "server" || deploymentMode == "managed";
        resolvedSwappiness =
          if swappiness != null then
            swappiness
          else if isServer then
            60
          else
            10;
        resolvedMemoryPercent =
          if memoryPercent != null then
            memoryPercent
          else if isServer then
            50
          else
            25;
      in
      {
        assertions = [
          {
            assertion = memoryPercent == null || (memoryPercent >= 1 && memoryPercent <= 85);
            message = "zram memoryPercent must be in range 1-85!";
          }
          {
            assertion = swappiness == null || (swappiness >= 0 && swappiness <= 200);
            message = "zram swappiness must be in range 0-200!";
          }
        ];
        zramSwap = {
          enable = true;
          algorithm = algorithm;
          memoryPercent = resolvedMemoryPercent;
          priority = 10;
          swapDevices = 1;
        };
        boot.kernel.sysctl."vm.swappiness" = resolvedSwappiness;
      };
  };
}
