{
  description = "NX Configuration";

  inputs = {
    # -----------------------------------------------------------------------------
    # Library inputs
    # -----------------------------------------------------------------------------

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    flake-utils = {
      url = "github:numtide/flake-utils";
      inputs.systems.follows = "nix-systems";
    };

    flake-compat = {
      url = "github:NixOS/flake-compat";
      flake = false;
    };

    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-systems = {
      url = "github:nix-systems/default";
    };

    nix-systems-linux = {
      url = "github:nix-systems/default-linux";
    };

    nix-systems-darwin = {
      url = "github:nix-systems/default-darwin";
    };

    # -----------------------------------------------------------------------------
    # Own inputs
    # -----------------------------------------------------------------------------

    nix-season-wallpaper = {
      url = "github:leahevy/nix-season-wallpaper";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # -----------------------------------------------------------------------------
    # Forked inputs (require manual sync with upstream)
    # -----------------------------------------------------------------------------

    nix-flatpak = {
      url = "github:leahevy/nix-flatpak/7c7c1739cf476c2f85642f441f967cd91f479d2c"; # v0.8.0
    };

    sops-nix = {
      url = "github:leahevy/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:leahevy/disko/2e99380b326b8007a24c3ab27551a9de8c652e1c"; # HEAD (post-v1.13.0)
      inputs.nixpkgs.follows = "nixpkgs";
    };

    impermanence = {
      url = "github:leahevy/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    lanzaboote = {
      url = "github:leahevy/lanzaboote/c1c5edd31802d181c8aa2c71588995d93425d650"; # v1.2.0
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pre-commit.inputs.flake-compat.follows = "flake-compat";
    };

    nixos-anywhere = {
      url = "github:leahevy/nixos-anywhere/58bdb570377fd6e8b6c59132daa649617d19833e"; # v1.14.0
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixos-stable.follows = "nixpkgs";
      inputs.disko.follows = "disko";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.nixos-images.inputs.nixos-stable.follows = "nixpkgs";
      inputs.nixos-images.inputs.nixos-unstable.follows = "nixpkgs-unstable";
      inputs.nix-vm-test.inputs.nixpkgs.follows = "nixpkgs";
    };

    niri-flake = {
      url = "github:leahevy/niri-flake/nx-patches";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.nixpkgs-stable.follows = "nixpkgs";
    };

    nixos-hardware = {
      url = "github:leahevy/nixos-hardware/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nirimation = {
      url = "github:leahevy/nirimation/main";
      flake = false;
    };

    solarized-everything-css = {
      url = "github:leahevy/solarized-everything-css/master";
      flake = false;
    };

    # -----------------------------------------------------------------------------
    # Core inputs
    # -----------------------------------------------------------------------------

    nixpkgs = {
      url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    };

    nixpkgs-nix = {
      url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";
    };

    nixpkgs-darwin = {
      url = "https://channels.nixos.org/nixpkgs-26.11/nixexprs.tar.zst";
    };

    nixpkgs-unstable = {
      url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";
    };

    # -----------------------------------------------------------------------------
    # Community inputs
    # -----------------------------------------------------------------------------

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.systems.follows = "nix-systems";
      inputs.base16.inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-parts.follows = "flake-parts";
      inputs.systems.follows = "nix-systems";
    };

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    devenv = {
      url = "github:cachix/devenv";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
      inputs.flake-parts.follows = "flake-parts";
      inputs.nixd.inputs.treefmt-nix.follows = "treefmt-nix";
    };

    nixpkgs-python = {
      url = "github:cachix/nixpkgs-python";
      inputs.flake-compat.follows = "flake-compat";
    };

    # -----------------------------------------------------------------------------
    # Rolling-tag inputs (require manual tag bump)
    # -----------------------------------------------------------------------------

    nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi/v1.20260707.1";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.flake-compat.follows = "flake-compat";
      inputs.nixos-images.inputs.nixos-stable.follows = "nixpkgs";
      inputs.nixos-images.inputs.nixos-unstable.follows = "nixpkgs-unstable";
    };

    # -----------------------------------------------------------------------------
    # Third-party inputs (require manual review on update)
    # -----------------------------------------------------------------------------

    mac-app-util = {
      url = "github:hraban/mac-app-util";
      inputs.nixpkgs.follows = "nixpkgs-mac-app-util";
      inputs.systems.follows = "nix-systems-darwin";
      inputs.flake-utils.follows = "flake-utils";
      inputs.flake-compat.follows = "flake-compat";
      inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.cl-nix-lite.inputs.nixpkgs.follows = "nixpkgs-mac-app-util";
      inputs.cl-nix-lite.inputs.treefmt-nix.follows = "treefmt-nix";
      inputs.cl-nix-lite.inputs.flake-parts.follows = "flake-parts";
      inputs.cl-nix-lite.inputs.systems.follows = "nix-systems";
    };

    nixpkgs-mac-app-util = {
      url = "github:NixOS/nixpkgs/af51545ec9a44eadf3fe3547610a5cdd882bc34e";
    };

    nix-plist-manager = {
      url = "github:SushyDev/nix-plist-manager/main";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      inputs.home-manager.follows = "home-manager";
    };
  };

  outputs = inputs: {
    configure =
      {
        config,
        additionalInputs ? { },
      }:
      let
        srcDirs = builtins.attrNames (builtins.readDir ./src);

        localInputs = builtins.listToAttrs (
          map (name: {
            name = name;
            value = builtins.toPath ./src/${name};
          }) srcDirs
        );

        configSelf =
          if builtins.typeOf config == "set" then
            config
          else
            throw "configure: config must be a flake self object!";

        configPath = builtins.toPath configSelf.outPath;

        coreSelf = inputs.self;
        coreIsNewer = coreSelf.lastModified >= configSelf.lastModified;
        newestFlakeSelf = if coreIsNewer then coreSelf else configSelf;
        newestFlake = {
          self = newestFlakeSelf;
          name = if coreIsNewer then "core" else "config";
          date =
            let
              toInt =
                s:
                if builtins.substring 0 1 s == "0" then
                  builtins.fromJSON (builtins.substring 1 1 s)
                else
                  builtins.fromJSON s;
            in
            {
              year = toInt (builtins.substring 0 4 newestFlakeSelf.lastModifiedDate);
              month = toInt (builtins.substring 4 2 newestFlakeSelf.lastModifiedDate);
              day = toInt (builtins.substring 6 2 newestFlakeSelf.lastModifiedDate);
            };
        };

        nxinputs =
          inputs
          // localInputs
          // {
            config = configPath;
            inherit newestFlake;
          };

        lib = nxinputs.nixpkgs.lib;

        variables-base = import ./variables.nix { inherit lib; };
        variables-config = import (nxinputs.config + "/variables.nix") { inherit lib; };

        defs = import (nxinputs.lib + "/defs.nix") { inherit lib; };

        extraInputs = {
          config = nxinputs.config;
        }
        // localInputs
        // additionalInputs;

        funcs = import (nxinputs.lib + "/funcs.nix") {
          inherit lib defs;
          additionalInputs = extraInputs;
        };

        helpers-base = import (nxinputs.lib + "/helpers.nix") {
          inherit lib defs;
          additionalInputs = extraInputs;
        };

        variables = helpers-base.deepMergeComplex {
          base = variables-base;
          override = variables-config;
          forbidNewDeep = true;
        };

        helpers = import (nxinputs.lib + "/helpers.nix") {
          inherit lib defs;
          additionalInputs = extraInputs;
          inherit variables;
        };

        standalone-user-files = builtins.filter (name: !(lib.strings.hasPrefix "." name)) (
          if builtins.pathExists (nxinputs.config + "/profiles/home-standalone") then
            builtins.attrNames (builtins.readDir (nxinputs.config + "/profiles/home-standalone"))
          else
            [ ]
        );
        integrated-user-files = builtins.filter (name: !(lib.strings.hasPrefix "." name)) (
          if builtins.pathExists (nxinputs.config + "/profiles/home-integrated") then
            builtins.attrNames (builtins.readDir (nxinputs.config + "/profiles/home-integrated"))
          else
            [ ]
        );
        host-files = builtins.filter (name: !(lib.strings.hasPrefix "." name)) (
          if builtins.pathExists (nxinputs.config + "/profiles/nixos") then
            builtins.attrNames (builtins.readDir (nxinputs.config + "/profiles/nixos"))
          else
            [ ]
        );

        nixosArchitectures = import nxinputs.nix-systems-linux;
        darwinArchitectures = import nxinputs.nix-systems-darwin;
        allArchitectures = import nxinputs.nix-systems;

        common = import (nxinputs.build + "/builders/common.nix") {
          inherit lib;
          inputs = nxinputs;
          config = nxinputs.config;
          build = nxinputs.build;
          additionalInputs = extraInputs;
          inherit
            variables
            helpers
            defs
            funcs
            host-files
            standalone-user-files
            integrated-user-files
            ;
        };

        nixosBuilder = import (nxinputs.build + "/builders/system/nixos.nix") {
          inherit lib;
          inputs = nxinputs;
          config = nxinputs.config;
          build = nxinputs.build;
          inherit
            variables
            helpers
            defs
            funcs
            common
            host-files
            nixosArchitectures
            ;
        };

        vmBuilder = import (nxinputs.build + "/builders/vm/vm.nix") {
          inherit lib;
          inputs = nxinputs;
          config = nxinputs.config;
          build = nxinputs.build;
          inherit
            variables
            helpers
            defs
            funcs
            common
            host-files
            nixosArchitectures
            ;
        };

        homeManagerBuilder = import (nxinputs.build + "/builders/home/home-standalone.nix") {
          inherit lib;
          inputs = nxinputs;
          config = nxinputs.config;
          build = nxinputs.build;
          inherit
            variables
            helpers
            defs
            funcs
            common
            standalone-user-files
            allArchitectures
            ;
        };

        isoBuilder = import (nxinputs.build + "/builders/iso/iso.nix") {
          inherit lib;
          inputs = nxinputs;
          config = nxinputs.config;
          build = nxinputs.build;
          inherit
            variables
            helpers
            defs
            funcs
            nixosArchitectures
            ;
        };

        packages = lib.genAttrs allArchitectures (system: {
          default = nxinputs.nixpkgs.legacyPackages.${system}.emptyDirectory;
        });
      in
      {
        inherit
          packages
          variables
          allArchitectures
          nixosArchitectures
          darwinArchitectures
          defs
          ;

        inherit (nxinputs) nixpkgs nixpkgs-unstable;

        isoConfigurations = isoBuilder.buildIsoConfigurations;
        nixosConfigurations = nixosBuilder.buildNixOSConfigurations // vmBuilder.buildVmConfigurations;
        homeConfigurations = homeManagerBuilder.buildHomeConfigurations;
      };
  };
}
