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
  name = "nvidia-setup";

  group = "graphics";
  input = "linux";

  unfree = [
    "nvidia-x11"
    "nvidia-settings"
    "nvidia-persistenced"
    "nvidia-kernel-modules"
  ];

  assertions = [
    {
      assertion = self.host.hardware.gpu != "amd";
      message = "linux.graphics.nvidia-setup cannot be enabled when host.hardware.gpu is set to amd!";
    }
  ];

  settings = {
    withPowerManagement = false;
    disableGspFirmware = false;
    disableDisplayAudio = true;
  };

  module = {
    linux.home = config: {
      home.persistence."${self.persist}" = {
        directories = [
          ".cache/nvidia"
        ];
      };
    };

    enabled = config: {
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          string = "nvidia.*EDID checksum is invalid";
          kernel = true;
        }
        {
          string = "nvidia.*invalid EDID header";
          kernel = true;
        }
        {
          string = "nvidia-modeset:.*Unable to read EDID for display device.*";
          kernel = true;
        }
        {
          string = "nvidia: module license 'NVIDIA' taints kernel";
          kernel = true;
        }
        {
          string = "nvidia: module license taints kernel";
          kernel = true;
        }
        {
          string = "Disabling lock debugging due to kernel taint";
          kernel = true;
        }
        {
          string = "NVRM: loading NVIDIA UNIX x86_64 Kernel Module";
          kernel = true;
        }
        {
          string = "nvidia_uvm: module uses symbols.*from proprietary module nvidia, inheriting taint";
          kernel = true;
        }
        {
          string = "NVRM: GPU at PCI:.*: GPU-.*";
          kernel = true;
        }
        {
          string = "NVRM: Xid \\(PCI:.*\\):.*";
          kernel = true;
        }
        {
          string = "Failed to allocate NVKMS memory for GEM object";
          kernel = true;
        }
      ]
      ++ lib.optionals (self.linux.isModuleEnabled "boot.plymouth") [
        {
          string = "WARNING:.*at drivers/gpu/drm/drm_mode_config\\.c:(520|554) drm_mode_config_cleanup\\+0x";
          kernel = true;
        }
        {
          string = "\\[drm:drm_mode_config_cleanup\\] \\*ERROR\\* connector Unknown-[0-9]+ leaked!";
          kernel = true;
        }
        {
          string = "platform simple-framebuffer\\.0: \\[drm\\] drm_WARN_ON\\(shmem->vmap_use_count\\)";
          kernel = true;
        }
        {
          string = "WARNING:.*at drivers/gpu/drm/drm_gem_shmem_helper\\.c:146 drm_gem_shmem_free\\+0x";
          kernel = true;
        }
      ];
    };

    linux.system = config: {
      hardware.nvidia = {
        package = lib.mkIf (
          self.host.hardware.gpuArchitecture == "pascal"
        ) config.boot.kernelPackages.nvidiaPackages.legacy_580;
        modesetting.enable = true;
        powerManagement = lib.mkIf self.settings.withPowerManagement {
          enable = true;
          finegrained = false;
        };
        nvidiaPersistenced = self.settings.withPowerManagement;
      };

      hardware.graphics = {
        extraPackages = with pkgs; [
          nvidia-vaapi-driver
        ];
      };

      boot.kernelParams = lib.optionals self.settings.disableGspFirmware [
        "nvidia.NVreg_EnableGpuFirmware=0"
      ];

      boot.initrd.kernelModules = lib.optionals (self.linux.isModuleEnabled "boot.plymouth") [
        "nvidia"
        "nvidia_modeset"
        "nvidia_uvm"
        "nvidia_drm"
      ];

      services.udev.extraRules = lib.optionalString self.settings.disableDisplayAudio ''
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x040300", ATTR{remove}="1"
      '';
    };
  };
}
