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
  name = "luks-data-drive";

  group = "storage";
  input = "linux";

  options = {
    uuid = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "UUID of the LUKS2 encrypted device.";
    };
    fsType = lib.mkOption {
      type = lib.types.str;
      default = "btrfs";
      description = "Filesystem type of the encrypted volume.";
    };
    fsOptions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "compress=zstd"
        "noatime"
      ];
      description = "Mount options for the encrypted volume.";
    };
    createXDGDirs = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Create XDG base directories on the data drive.";
    };
    xdgDirs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "desktop"
        "documents"
        "downloads"
        "music"
        "pictures"
        "public"
        "templates"
        "videos"
        "data"
        "develop"
      ];
      description = "XDG directories to create on the data drive.";
    };
    mountpoint = lib.mkOption {
      type = lib.types.str;
      default = "/data";
      description = "Mountpoint for the encrypted volume.";
    };
    mappedName = lib.mkOption {
      type = lib.types.str;
      default = "cryptdata";
      description = "Name for the LUKS mapper device.";
    };
    keyfileSecretName = lib.mkOption {
      type = lib.types.str;
      default = "luks-cryptdata-keyfile";
      description = "SOPS secret name for the LUKS keyfile.";
    };
  };

  assertions = [
    {
      assertion = self.isPhysical;
      message = "Configuration cannot be build as VM as it uses module luks-data-drive";
    }
  ];

  module = {
    ifEnabled.linux.security.aide = {
      enabled =
        config:
        lib.mkIf (self ? host) {
          nx.linux.security.aide.skipPaths = [
            "${
              config.nx.linux.storage."luks-data-drive".mountpoint
            }/${self.host.hostname}${self.host.mainUser.home}"
          ];
          nx.linux.security.aide.contentDirectoryWatches = [
            config.nx.linux.storage."luks-data-drive".mountpoint
          ];
        };
    };

    linux.home =
      {
        config,
        mountpoint,
        ...
      }:
      {
        systemd.user.services.nx-luks-data-drive-ready = {
          Unit = {
            Description = "Wait for LUKS data drive structure to be available";
          };
          Install = {
            WantedBy = [ "default.target" ];
          };
          Service = {
            Type = "oneshot";
            RemainAfterExit = true;
            ExecStart =
              let
                dataPath = "${mountpoint}/${self.host.hostname}${self.user.home}";
                waitScript = pkgs.writeShellScript "wait-for-luks-data" ''
                  echo "Waiting for LUKS data structure at ${dataPath}..."
                  timeout=60
                  elapsed=0
                  while [ ! -d "${dataPath}" ] && [ $elapsed -lt $timeout ]; do
                    ${pkgs.coreutils}/bin/sleep 1
                    elapsed=$((elapsed + 1))
                  done
                  if [ ! -d "${dataPath}" ]; then
                    echo "ERROR: LUKS data structure not available after $timeout seconds"
                    exit 1
                  fi
                  echo "LUKS data structure is available at ${dataPath}"
                '';
              in
              "${waitScript}";
          };
        };
      };

    linux.system =
      {
        config,
        uuid,
        fsType,
        fsOptions,
        createXDGDirs,
        xdgDirs,
        mountpoint,
        mappedName,
        keyfileSecretName,
        ...
      }:
      {
        assertions = [
          {
            assertion = uuid != null;
            message = "UUID for crypted device must be set!";
          }
        ];

        sops.secrets."${keyfileSecretName}" = {
          format = "binary";
          sopsFile = self.profile.secretsPath "${keyfileSecretName}";
          mode = "0400";
          owner = "root";
          group = "root";
        };

        systemd.services."nx-unlock-${mappedName}" = {
          description = "Unlock ${mappedName}";
          wantedBy = [ "local-fs.target" ];
          after = [
            "dev-disk-by\\x2duuid-${lib.replaceStrings [ "-" ] [ "\\x2d" ] uuid}.device"
          ];
          requisite = [
            "dev-disk-by\\x2duuid-${lib.replaceStrings [ "-" ] [ "\\x2d" ] uuid}.device"
          ];

          script = ''
            if [ ! -e /dev/mapper/${mappedName} ]; then
              ${pkgs.cryptsetup}/bin/cryptsetup open UUID=${uuid} ${mappedName} \
                --key-file ${config.sops.secrets."${keyfileSecretName}".path}
            fi
          '';

          preStop = ''
            ${pkgs.cryptsetup}/bin/cryptsetup close ${mappedName} || true
          '';

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        };

        systemd.services."nx-mount-${mappedName}" = {
          description = "Mount ${mappedName} to ${mountpoint}";
          wantedBy = [ "local-fs.target" ];
          after = [ "nx-unlock-${mappedName}.service" ];
          requisite = [ "nx-unlock-${mappedName}.service" ];

          script =
            let
              fsOptionsStr = lib.concatStringsSep "," fsOptions;
            in
            ''
              if ! ${pkgs.util-linux}/bin/mountpoint -q ${mountpoint}; then
                mkdir -p ${mountpoint}
                ${pkgs.util-linux}/bin/mount -t ${fsType} -o ${fsOptionsStr} /dev/mapper/${mappedName} ${mountpoint}
              fi
            '';

          preStop = ''
            if ${pkgs.util-linux}/bin/mountpoint -q ${mountpoint}; then
              ${pkgs.util-linux}/bin/umount ${mountpoint} || true
            fi
          '';

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        };

        systemd.services."nx-setup-data-structure" = {
          description = "Setup data directory structure";
          wantedBy = [
            "local-fs.target"
            "user@${toString config.users.users.${self.host.mainUser.username}.uid}.service"
          ];
          after = [ "nx-mount-${mappedName}.service" ];
          wants = [ "nx-mount-${mappedName}.service" ];
          before = [ "user@${toString config.users.users.${self.host.mainUser.username}.uid}.service" ];

          script =
            let
              userHomePath = self.host.mainUser.home;
              pathParts = lib.filter (x: x != "") (lib.splitString "/" userHomePath);
              createIntermediateDirs = lib.concatMapStrings (
                i:
                let
                  partialPath = "/" + lib.concatStringsSep "/" (lib.take i pathParts);
                in
                ''
                  mkdir -p "${mountpoint}/${self.host.hostname}${partialPath}"
                  chown root:root "${mountpoint}/${self.host.hostname}${partialPath}"
                  chmod 755 "${mountpoint}/${self.host.hostname}${partialPath}"
                ''
              ) (lib.range 1 ((lib.length pathParts) - 1));
            in
            ''
              if ! ${pkgs.util-linux}/bin/mountpoint -q ${mountpoint}; then
                echo "ERROR: ${mountpoint} is not a mountpoint, refusing to create directories"
                exit 1
              fi

              mkdir -p "${mountpoint}/${self.host.hostname}"
              chown root:root "${mountpoint}/${self.host.hostname}"
              chmod 755 "${mountpoint}/${self.host.hostname}"

              ${createIntermediateDirs}

              mkdir -p "${mountpoint}/${self.host.hostname}${userHomePath}"
              chown ${self.host.mainUser.username}:${self.host.mainUser.username} "${mountpoint}/${self.host.hostname}${userHomePath}"
              chmod 700 "${mountpoint}/${self.host.hostname}${userHomePath}"
            '';

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        };

        systemd.services."nx-setup-xdg-dirs" = lib.mkIf createXDGDirs {
          description = "Setup XDG directories";
          wantedBy = [ "local-fs.target" ];
          after = [ "nx-setup-data-structure.service" ];
          wants = [ "nx-setup-data-structure.service" ];

          script =
            let
              userHomePath = self.host.mainUser.home;
            in
            ''
              if ! ${pkgs.util-linux}/bin/mountpoint -q ${mountpoint}; then
                echo "ERROR: ${mountpoint} is not a mountpoint, refusing to create directories"
                exit 1
              fi

              ${lib.concatMapStrings (dir: ''
                mkdir -p "${mountpoint}/${self.host.hostname}${userHomePath}/${dir}"
                chown ${self.host.mainUser.username}:${self.host.mainUser.username} "${mountpoint}/${self.host.hostname}${userHomePath}/${dir}"
                chmod 755 "${mountpoint}/${self.host.hostname}${userHomePath}/${dir}"
              '') xdgDirs}
            '';

          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
        };
      };
  };
}
