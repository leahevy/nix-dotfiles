{
  lib,
  defs,
  additionalInputs,
  variables ? { },
}:
rec {
  # Returns if building for native or compatible architecture
  isHostArchitecture = throw "isHostArchitecture must be overridden by localHelpers (processHostProfile/processStandaloneUserProfile)";

  # Import NixOS helpers from nixpkgs (e.g. escapeSystemdPath).
  importNixOSLibrary =
    { config, pkgs }: import (pkgs.path + "/nixos/lib/utils.nix") { inherit lib config pkgs; };

  # Strips the string value to empty while preserving its Nix string context. Returns "" for null.
  # Usage: convertToEmptyString $STRING
  convertToEmptyString = s: if s == null then "" else builtins.substring 0 0 s;

  # Null-safe value selection
  # Usage: ifSet $VALUE $DEFAULT
  ifSet = value: default: if value != null then value else default;

  # Resolve a nested attribute path from config.host first, then config.user, then a default.
  # Accepts either a config or a self object (detected via _nx_self = true).
  # Usage: resolveFromHostOrUser config [ "displays" "mainIsWidescreen" ] true
  # Usage: resolveFromHostOrUser self [ "displays" "mainIsWidescreen" ] true
  resolveFromHostOrUser =
    configOrSelf: attrPath: default:
    if configOrSelf._nx_self or false then
      if (configOrSelf.host or null) != null && lib.hasAttrByPath attrPath (configOrSelf.host or { }) then
        lib.getAttrFromPath attrPath (configOrSelf.host or { })
      else if
        (configOrSelf.user or null) != null && lib.hasAttrByPath attrPath (configOrSelf.user or { })
      then
        lib.getAttrFromPath attrPath (configOrSelf.user or { })
      else
        default
    else if
      configOrSelf.nx.profile ? host
      && configOrSelf.nx.profile.host != null
      && lib.hasAttrByPath attrPath configOrSelf.nx.profile.host
    then
      lib.getAttrFromPath attrPath configOrSelf.nx.profile.host
    else if
      configOrSelf.nx.profile ? user
      && configOrSelf.nx.profile.user != null
      && lib.hasAttrByPath attrPath configOrSelf.nx.profile.user
    then
      lib.getAttrFromPath attrPath configOrSelf.nx.profile.user
    else
      default;

  # Resolve a nested attribute path from config.host only, else return default.
  # Accepts either a config or a self object (detected via _nx_self = true).
  # Usage: resolveFromHost config [ "system" "vmsDataPath" ] null
  # Usage: resolveFromHost self [ "system" "vmsDataPath" ] null
  resolveFromHost =
    configOrSelf: attrPath: default:
    if configOrSelf._nx_self or false then
      if lib.hasAttrByPath attrPath (configOrSelf.host or { }) then
        lib.getAttrFromPath attrPath (configOrSelf.host or { })
      else
        default
    else if
      configOrSelf.nx.profile ? host
      && configOrSelf.nx.profile.host != null
      && lib.hasAttrByPath attrPath configOrSelf.nx.profile.host
    then
      lib.getAttrFromPath attrPath configOrSelf.nx.profile.host
    else
      default;

  # Resolve a nested attribute path from config.user only, else return default.
  # Accepts either a config or a self object (detected via _nx_self = true).
  # Usage: resolveFromUser config [ "deploymentMode" ] "develop"
  # Usage: resolveFromUser self [ "deploymentMode" ] "develop"
  resolveFromUser =
    configOrSelf: attrPath: default:
    if configOrSelf._nx_self or false then
      if configOrSelf.user != null && lib.hasAttrByPath attrPath (configOrSelf.user or { }) then
        lib.getAttrFromPath attrPath (configOrSelf.user or { })
      else
        default
    else if
      configOrSelf.nx.profile ? user
      && configOrSelf.nx.profile.user != null
      && lib.hasAttrByPath attrPath configOrSelf.nx.profile.user
    then
      lib.getAttrFromPath attrPath configOrSelf.nx.profile.user
    else
      default;

  # Whether a desktop environment is configured on the host or the standalone user.
  # Accepts either a config or a self object (detected via _nx_self = true).
  # Usage: hasDesktop config
  # Usage: hasDesktop self
  hasDesktop =
    configOrSelf:
    resolveFromHost configOrSelf [ "settings" "system" "desktop" ] null != null
    || resolveFromUser configOrSelf [ "settings" "desktop" ] null != null;

  # Whether no desktop environment is configured (headless / server).
  # Usage: isHeadless config / isHeadless self
  isHeadless = configOrSelf: !(hasDesktop configOrSelf);

  # Resolve the configured desktop environment (host system desktop takes precedence,
  # then the standalone user desktop). Returns null when none is set.
  # Usage: getDesktop config / getDesktop self
  getDesktop =
    configOrSelf:
    let
      hostDesktop = resolveFromHost configOrSelf [ "settings" "system" "desktop" ] null;
    in
    if hostDesktop != null then
      hostDesktop
    else
      resolveFromUser configOrSelf [ "settings" "desktop" ] null;

  # Resolve the configured machine type (desktop, tablet, laptop, convertible, server)
  # Usage: getMachineType config / getMachineType self
  getMachineType =
    configOrSelf:
    let
      hostDesktop = resolveFromHost configOrSelf [ "settings" "system" "machineType" ] null;
    in
    if hostDesktop != null then
      hostDesktop
    else
      resolveFromUser configOrSelf [ "settings" "machineType" ] null;

  # Resolve the effective desktop tooling preference. A full desktop (gnome or kde) forces its
  # own tooling so apps and portals match the running session, other desktops fall back to the
  # profile's desktopPreference.
  # Usage: getDesktopPreference config / getDesktopPreference self
  getDesktopPreference =
    configOrSelf:
    let
      desktop = getDesktop configOrSelf;
    in
    if desktop == "gnome" || desktop == "kde" then
      desktop
    else
      resolveFromUser configOrSelf [ "settings" "desktopPreference" ] "kde";

  # Like getDesktopPreference but returns the given fallback when there is no desktop at all
  # (headless / server), instead of a desktop tooling preference.
  # Usage: getDesktopPreferenceWithFallback config "none" / getDesktopPreferenceWithFallback self "none"
  getDesktopPreferenceWithFallback =
    configOrSelf: fallback:
    if hasDesktop configOrSelf then getDesktopPreference configOrSelf else fallback;

  # Validate an email address (RFC 5321 subset sufficient for config validation)
  # Usage: isValidEmail $email
  isValidEmail =
    email:
    let
      e = if email == null then "" else toString email;
    in
    e != "" && builtins.match "[a-zA-Z0-9._%+\\-]+@[a-zA-Z0-9.\\-]+\\.[a-zA-Z]{2,}" e != null;

  # Validate SSH public key format
  # Usage: validateSSHPublicKey $key
  validateSSHPublicKey =
    key:
    let
      k = if key == null then "" else toString key;
    in
    k != ""
    && (
      builtins.match "(ssh-ed25519|sk-ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp(256|384|521)|sk-ecdsa-sha2-nistp(256|384|521))(@[a-zA-Z0-9._-]+)? [A-Za-z0-9+/=]+( .*)?" k
      != null
    );

  # Validate an age public key string
  # Usage: verifyAgeKey $key
  verifyAgeKey =
    key:
    let
      k = if key == null then "" else toString key;
    in
    builtins.match "^age1[02-9ac-hj-np-z]{58}$" k != null;

  buildSopsAssertions =
    profileType: config:
    let
      publicKey = resolveFromHostOrUser config [ "sopsPublicKey" ] null;
      secretNames = builtins.attrNames (config.sops.secrets or { });
      defaultSopsFile = config.sops.defaultSopsFile or null;
      referencedFiles = lib.unique (
        builtins.filter (file: file != null) (
          map (
            secretName:
            let
              secret = config.sops.secrets.${secretName};
            in
            if secret ? sopsFile then secret.sopsFile else defaultSopsFile
          ) secretNames
        )
      );
      fileContainsRecipient =
        file:
        let
          content = builtins.readFile file;
          yamlRecipient = "recipient: ${publicKey}";
          jsonRecipient = "\"recipient\": \"${publicKey}\"";
        in
        lib.hasInfix yamlRecipient content || lib.hasInfix jsonRecipient content;
    in
    [
      {
        assertion = verifyAgeKey publicKey;
        message = "${profileType}.sopsPublicKey must be a valid age public key!";
      }
    ]
    ++ map (file: {
      assertion = builtins.pathExists file && fileContainsRecipient file;
      message = ''
        SOPS file '${toString file}' is missing the required age key!
        Required key: ${publicKey}
      '';
    }) referencedFiles;

  # Return the public key string for a given string, a nix store path, or a path object
  # Usage: sshPublicKeyToString $key
  sshPublicKeyToString =
    raw:
    lib.trim (
      if builtins.isPath raw || lib.hasPrefix "/nix/store/" raw then builtins.readFile raw else raw
    );

  # Validate an SSH private key string
  # Usage: validateSSHPrivateKey $key
  validateSSHPrivateKey =
    key:
    let
      k = if key == null then "" else toString key;
      begin = "-----BEGIN OPENSSH PRIVATE KEY-----";
      end = "-----END OPENSSH PRIVATE KEY-----";
      stripTrailingNewlines =
        s:
        let
          s1 = lib.removeSuffix "\n" s;
          s2 = lib.removeSuffix "\r" s1;
        in
        if s2 == s then s else stripTrailingNewlines s2;
      normalized = stripTrailingNewlines k;
    in
    k != "" && lib.strings.hasPrefix begin k && lib.strings.hasSuffix end normalized;

  # Check if the current deployment mode is in the given list of modes. Throws on invalid mode names.
  # Accepts either a config or a self object (detected via _nx_self = true).
  # Usage: isDeploymentMode config [ "local" "develop" ]
  # Usage: isDeploymentMode self [ "managed" ]
  isDeploymentMode =
    configOrSelf: modes:
    let
      validModes = [
        "managed"
        "server"
        "local"
        "develop"
      ];
      invalid = builtins.filter (m: !(builtins.elem m validModes)) modes;
      current = resolveFromHostOrUser configOrSelf [ "deploymentMode" ] "develop";
    in
    if invalid != [ ] then
      throw "isDeploymentMode: invalid mode(s): [${builtins.concatStringsSep ", " invalid}]. Allowed: [${builtins.concatStringsSep ", " validModes}]!"
    else
      builtins.elem current modes;

  # Deep-merge values with list concatenation and type checks.
  # Usage: deepMergeComplex { base = $BASE; override = $OVERRIDE; forbidNewRoot = $BOOL; forbidNewAny = $BOOL;  forbidNewDeep = $BOOL;}
  deepMergeComplex =
    {
      base,
      override,
      forbidNewRoot ? false,
      forbidNewAny ? false,
      forbidNewDeep ? false,
    }:
    let
      forbidRoot = forbidNewRoot || forbidNewAny;

      typeTag =
        value:
        if value == null then
          "null"
        else if lib.isDerivation value then
          "derivation"
        else
          builtins.typeOf value;

      renderPath = path: if path == [ ] then "<root>" else lib.concatStringsSep "." path;

      mergeAt =
        path: a: b:
        if a == null && b == null then
          null
        else if a == null then
          b
        else if b == null then
          a
        else if typeTag a != typeTag b then
          throw "Type mismatch while deep-merging at '${renderPath path}': ${typeTag a} vs ${typeTag b}!"
        else if lib.isDerivation a then
          b
        else if builtins.isList a then
          a ++ b
        else if builtins.isAttrs a then
          let
            newKeys = lib.filter (key: !(builtins.hasAttr key a)) (builtins.attrNames b);
            mustRejectNewKeys = forbidNewAny || (forbidRoot && path == [ ]) || (forbidNewDeep && path != [ ]);
          in
          if mustRejectNewKeys && newKeys != [ ] then
            throw "New attribute(s) introduced while deep-merging at '${renderPath path}': ${lib.concatStringsSep ", " newKeys}!"
          else
            lib.foldl' (
              acc: key:
              acc
              // {
                ${key} =
                  if builtins.hasAttr key acc then mergeAt (path ++ [ key ]) acc.${key} b.${key} else b.${key};
              }
            ) a (builtins.attrNames b)
        else
          b;
    in
    mergeAt [ ] base override;

  # Deep-merge values with list concatenation and type checks.
  # Usage: deepMerge $BASE $OVERRIDE
  deepMerge = base: override: deepMergeComplex { inherit base override; };

  # Wraps a when-condition check value to invert the comparison.
  # Usage: helpers.mkNot value
  mkNot = value: {
    __nxNot = true;
    inherit value;
  };

  # Resolve flake input path from input name
  # Usage: resolveInputFromInput $INPUT
  resolveInputFromInput =
    input:
    if additionalInputs ? ${input} then
      additionalInputs.${input}
    else
      throw "Unknown input '${input}'. Available inputs: ${builtins.toString (builtins.attrNames additionalInputs)}";

  dynamicLocalDevelopmentInputs =
    let
      configAbs = if additionalInputs ? config then toString additionalInputs.config else null;
      isLocal = configAbs != null && !(lib.hasPrefix "/nix/store/" configAbs);
      configRel = defs.localDevelopmentInputs.config or null;
      mkEntry =
        name:
        if isLocal && configRel != null && additionalInputs ? ${name} then
          let
            inputAbs = toString additionalInputs.${name};
            suffix = builtins.substring (builtins.stringLength configAbs) (-1) inputAbs;
          in
          {
            ${name} = configRel + suffix;
          }
        else
          { };
    in
    (mkEntry "profile") // (mkEntry "userProfile");

  allLocalDevelopmentInputs = defs.localDevelopmentInputs // dynamicLocalDevelopmentInputs;

  # Check if input is local development input for live editing.
  # Only valid when called from within the module evaluation context (funcs.nix / moduleFuncs.nix),
  # not on the global helpers instance.
  # Usage: isLocalDevelopmentInput $INPUTPATH $INPUT
  isLocalDevelopmentInput = inputPath: input: allLocalDevelopmentInputs ? ${input};

  # Get local filesystem source path for development input.
  # Only valid when called from within the module evaluation context (funcs.nix / moduleFuncs.nix),
  # not on the global helpers instance.
  # Usage: getLocalSourcePath $INPUT
  getLocalSourcePath =
    input:
    if allLocalDevelopmentInputs ? ${input} then
      allLocalDevelopmentInputs.${input}
    else
      throw "Input '${input}' is not a local development input and has no source path";

  # Determine profile type based on user standalone setting
  # Usage: profileTypeForUser $USER
  profileTypeForUser =
    user: if (user.isStandalone or false) then "home-standalone" else "home-integrated";

  # Check if architecture is Linux
  # Usage: isLinuxArch $ARCHITECTURE
  isLinuxArch = architecture: lib.strings.hasSuffix "-linux" architecture;

  # Check if architecture is Darwin/macOS
  # Usage: isDarwinArch $ARCHITECTURE
  isDarwinArch = architecture: lib.strings.hasSuffix "-darwin" architecture;

  # Check if architecture is x86_64
  # Usage: isX86_64Arch $ARCHITECTURE
  isX86_64Arch = architecture: lib.strings.hasPrefix "x86_64-" architecture;

  # Check if architecture is AArch64 (ARM64)
  # Usage: isAARCH64Arch $ARCHITECTURE
  isAARCH64Arch = architecture: lib.strings.hasPrefix "aarch64-" architecture;

  # Create symlink to absolute path
  # Usage: symlink $CONFIG $SUBPATH
  symlink =
    config: subpath:
    if (variables.disallowSymlinks or false) && lib.hasInfix ".config/nx" subpath then
      throw "Symlinks into .config/nx are forbidden (variables.disallowSymlinks = true)!"
    else
      config.lib.file.mkOutOfStoreSymlink subpath;

  # Create symlink to path relative to home directory
  # Usage: symlinkToHomeDirPath $CONFIG $SUBPATH
  symlinkToHomeDirPath =
    config: subpath:
    if (variables.disallowSymlinks or false) && lib.hasPrefix ".config/nx" subpath then
      throw "Symlinks into .config/nx are forbidden (variables.disallowSymlinks = true)!"
    else
      config.lib.file.mkOutOfStoreSymlink (config.home.homeDirectory + "/" + subpath);

  # Validate required options are not null with error messages
  # Usage: assertNotNull $PROFILETYPE $OBJ $REQUIREDPATHS
  assertNotNull =
    profileType: obj: requiredPaths:
    let
      getNestedValue =
        path: obj:
        let
          parts = lib.splitString "." path;
          getValue =
            obj: parts:
            if parts == [ ] then
              obj
            else if builtins.hasAttr (builtins.head parts) obj then
              getValue (obj.${builtins.head parts}) (builtins.tail parts)
            else
              null;
        in
        getValue obj parts;

      checkPath =
        path:
        let
          value = getNestedValue path obj;
          fullPath = "${profileType}.${path}";
        in
        {
          assertion = value != null;
          message = "Required option '${fullPath}' cannot be null. Please set a value in your profile configuration.";
        };
    in
    map checkPath requiredPaths;

  # Convert a lowercase hexadecimal string to an integer.
  # Usage: hexToInt "deadbeef"
  hexToInt =
    h:
    let
      digit =
        c:
        {
          "0" = 0;
          "1" = 1;
          "2" = 2;
          "3" = 3;
          "4" = 4;
          "5" = 5;
          "6" = 6;
          "7" = 7;
          "8" = 8;
          "9" = 9;
          "a" = 10;
          "b" = 11;
          "c" = 12;
          "d" = 13;
          "e" = 14;
          "f" = 15;
        }
        .${c};
    in
    lib.foldl' (acc: d: acc * 16 + d) 0 (map digit (lib.stringToCharacters h));

  # Convert an html hex color to its decimal red, green, and blue channels.
  # Usage: hexToRgb "#59a6ef" -> { r = 89; g = 166; b = 239; }
  hexToRgb =
    hex:
    let
      h = lib.toLower (lib.removePrefix "#" hex);
    in
    {
      r = hexToInt (builtins.substring 0 2 h);
      g = hexToInt (builtins.substring 2 2 h);
      b = hexToInt (builtins.substring 4 2 h);
    };

  # Convert an html hex color to the semicolon-separated channel string used by
  # 24-bit ANSI SGR escapes (38;2;R;G;Bm and 48;2;R;G;Bm) in shell scripts.
  # Usage: hexToAnsiRgb "#59a6ef" -> "89;166;239"
  hexToAnsiRgb =
    hex:
    let
      rgb = hexToRgb hex;
    in
    "${toString rgb.r};${toString rgb.g};${toString rgb.b}";

  # Generate a UUID from a given text input
  # Usage: generateUUID $TEXT
  generateUUID =
    text:
    let
      hash = builtins.hashString "sha256" text;
    in
    "${builtins.substring 0 8 hash}-${builtins.substring 8 4 hash}-${builtins.substring 12 4 hash}-${builtins.substring 16 4 hash}-${builtins.substring 20 12 hash}";

  isValidUUID =
    str:
    builtins.match "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}" str
    != null;

  isValidIPv4 =
    addr:
    let
      parts = lib.splitString "." addr;
      inRange =
        n:
        let
          v = lib.toInt n;
        in
        v >= 0 && v <= 255;
    in
    builtins.match "[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}" addr != null
    && builtins.length parts == 4
    && builtins.all inRange parts;

  isValidIPv6 =
    addr:
    let
      onlyValidChars = builtins.match "[0-9a-fA-F:.]*" addr != null;
      hasColon = lib.hasInfix ":" addr;
      dcParts = lib.splitString "::" addr;
      numDC = builtins.length dcParts;
      isHexGroup = g: builtins.match "[0-9a-fA-F]{1,4}" g != null;

      validateGroups =
        groups:
        let
          n = builtins.length groups;
          lastG = if n > 0 then builtins.elemAt groups (n - 1) else "";
          lastIsIPv4 = n > 0 && isValidIPv4 lastG;
          prefixGroups = lib.take (n - 1) groups;
          effectiveCount = if lastIsIPv4 then n + 1 else n;
        in
        {
          valid =
            if n == 0 then
              true
            else if lastIsIPv4 then
              builtins.all isHexGroup prefixGroups
            else
              builtins.all isHexGroup groups;
          count = effectiveCount;
        };

      noDC =
        let
          r = validateGroups (lib.splitString ":" addr);
        in
        r.valid && r.count == 8;

      withDC =
        let
          leftStr = builtins.head dcParts;
          rightStr = builtins.elemAt dcParts 1;
          lr = validateGroups (if leftStr == "" then [ ] else lib.splitString ":" leftStr);
          rr = validateGroups (if rightStr == "" then [ ] else lib.splitString ":" rightStr);
        in
        lr.valid && rr.valid && (lr.count + rr.count) < 8;
    in
    onlyValidChars && hasColon && numDC <= 2 && ((numDC == 1 && noDC) || (numDC == 2 && withDC));

  isValidIP = addr: isValidIPv4 addr || isValidIPv6 addr;

  # Get absolute path to file in any input
  # Usage: getInputFilePath $INPUT $SUBPATH
  getInputFilePath = input: subPath: input + "/" + subPath;

  # Get relative path string to file in input
  # Usage: getInputFilePathRel $INPUTNAME $SUBPATH
  getInputFilePathRel =
    inputName: subPath:
    if isLocalDevelopmentInput null inputName then
      (getLocalSourcePath inputName) + "/" + subPath
    else
      throw "Cannot get relative path for non-local input '${inputName}'";

  # Create symlink to file in any input; not allowed for core inputs
  # Usage: symlinkInputFile $CONFIG $INPUTNAME $SUBPATH
  symlinkInputFile =
    config: inputName: subPath:
    if variables.disallowSymlinks or false then
      throw "Symlinks are globally forbidden (variables.disallowSymlinks = true) ${inputName}: ${subPath}!"
    else if builtins.elem inputName defs.coreInputs then
      throw "Symlinks to core inputs are not allowed (input '${inputName}')."
    else if (config.nx.global.deploymentMode or "develop") == "managed" then
      throw "Symlinks are not allowed in managed deployment mode  (${inputName}: ${subPath})!"
    else if isLocalDevelopmentInput null inputName then
      symlink config ((getLocalSourcePath inputName) + "/" + subPath)
    else
      throw "Cannot create symlink for non-local input '${inputName}'";

  # Validate systemd unit references in configuration
  # Usage: validateSystemdReferences { config, architecture, context, osConfig ? {} }
  validateSystemdReferences =
    {
      config,
      architecture,
      context,
      host ? false,
      osConfig ? { },
    }:
    let
      isLinux = isLinuxArch architecture;

      systemdConfig = if context == "system" then config.systemd or { } else config.systemd.user or { };

      osSystemdUserConfig =
        if context == "user" && osConfig != { } && isLinux then osConfig.systemd.user or { } else { };

      extractSystemdReferences =
        config:
        let
          extractFromAttr =
            attr:
            if builtins.isString attr then
              if lib.hasSuffix ".service" attr then
                [ attr ]
              else if lib.hasSuffix ".target" attr then
                [ attr ]
              else if lib.hasSuffix ".timer" attr then
                [ attr ]
              else
                [ ]
            else if builtins.isList attr then
              lib.flatten (map extractFromAttr attr)
            else if builtins.isAttrs attr then
              lib.flatten (lib.mapAttrsToList (_: v: extractFromAttr v) attr)
            else
              [ ];

          currentSystemdConfig =
            if context == "system" then config.systemd or { } else config.systemd.user or { };

          extractFromService =
            service:
            if context == "system" then
              extractFromAttr (service.after or [ ])
              ++ extractFromAttr (service.requires or [ ])
              ++ extractFromAttr (service.wants or [ ])
              ++ extractFromAttr (service.wantedBy or [ ])
            else
              extractFromAttr (service.Unit.After or [ ])
              ++ extractFromAttr (service.Unit.Requires or [ ])
              ++ extractFromAttr (service.Unit.Wants or [ ])
              ++ extractFromAttr (service.Install.WantedBy or [ ]);

          extractFromTimer =
            timer:
            if context == "system" then
              extractFromAttr (timer.wantedBy or [ ])
            else
              extractFromAttr (timer.Install.WantedBy or [ ]);

          serviceRefs = lib.flatten (
            lib.mapAttrsToList (_: service: extractFromService service) (currentSystemdConfig.services or { })
          );
          timerRefs = lib.flatten (
            lib.mapAttrsToList (_: timer: extractFromTimer timer) (currentSystemdConfig.timers or { })
          );
        in
        lib.unique (serviceRefs ++ timerRefs);

      validateReferences =
        references:
        let
          genericUnits = [
            "basic.target"
            "default.target"
            "network.target"
            "paths.target"
            "shutdown.target"
            "sockets.target"
            "timers.target"
          ];

          userUnits = [
            "graphical-session.target"
            "niri.service"
            "xdg-desktop-portal.service"
          ];

          baseSystemUnits = [
            "bluetooth.target"
            "graphical.target"
            "halt.target"
            "kexec.target"
            "network-online.target"
            "network-pre.target"
            "nss-lookup.target"
            "nss-user-lookup.target"
            "poweroff.target"
            "reboot.target"
            "suspend-then-hibernate.target"
            "sysinit.target"
            "systemd-sysusers.service"
            "systemd-tmpfiles-setup.service"
            "suspend.target"
            "hibernate.target"
            "hybrid-sleep.target"
            "sleep.target"
          ];

          gdmWeakReferenceUnits = [
            "acpid.service"
            "autovt@tty1.service"
            "rc-local.service"
            "systemd-machined.service"
          ];

          activeExcludes =
            (if config.services.displayManager.gdm.enable or false then gdmWeakReferenceUnits else [ ])
            ++ lib.optionals (!lib.isAttrs host || !host.settings.networking.useNetworkManager) [
              "resolvconf.service"
            ]
            ++ lib.optionals (!(config.boot.plymouth.enable or false)) [
              "plymouth-quit.service"
              "plymouth-start.service"
            ];

          userServices =
            if context == "system" then
              map (user: "user@${toString user.uid}.service") (builtins.attrValues (config.users.users or { }))
            else
              [ ];

          systemUnits = baseSystemUnits ++ userServices;

          knownUnits = genericUnits ++ (if context == "system" then systemUnits else userUnits);

          isKnownUnit = ref: builtins.elem ref knownUnits;
          checkReference =
            ref:
            if isKnownUnit ref then
              true
            else if lib.hasSuffix ".service" ref then
              let
                unitName = lib.removeSuffix ".service" ref;
              in
              (systemdConfig.services or { }) ? ${unitName} || (osSystemdUserConfig.services or { }) ? ${unitName}
            else if lib.hasSuffix ".target" ref then
              let
                unitName = lib.removeSuffix ".target" ref;
              in
              (systemdConfig.targets or { }) ? ${unitName} || (osSystemdUserConfig.targets or { }) ? ${unitName}
            else if lib.hasSuffix ".timer" ref then
              let
                unitName = lib.removeSuffix ".timer" ref;
              in
              (systemdConfig.timers or { }) ? ${unitName} || (osSystemdUserConfig.timers or { }) ? ${unitName}
            else
              true;

          invalidRefs = builtins.filter (ref: !(checkReference ref)) references;
          invalidRefsWithoutExcludes = builtins.filter (ref: !(lib.elem ref activeExcludes)) invalidRefs;
        in
        {
          assertion = invalidRefsWithoutExcludes == [ ];
          message = "Systemd ${context} units referenced but not found: ${builtins.concatStringsSep ", " invalidRefsWithoutExcludes}";
        };

      systemdRefs = extractSystemdReferences config;
    in
    if isLinux && systemdRefs != [ ] then [ (validateReferences systemdRefs) ] else [ ];

  # Create MacOS .app application bundle
  # Usage: createTerminalDarwinApp pkgs { name, terminalApp, execArgs, icon ? null }
  createTerminalDarwinApp =
    pkgs:
    {
      name,
      terminalApp,
      execArgs,
      icon ? null,
    }:
    let
      minimizedAppName = lib.strings.toLower (lib.strings.replaceStrings [ " " "/" ] [ "-" "-" ] name);
      infoPlist = ''
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
          <dict>
            <key>CFBundleName</key><string>${name}</string>
            <key>CFBundleIdentifier</key><string>org.nx.${minimizedAppName}</string>
            <key>CFBundleExecutable</key><string>launcher</string>
            <key>CFBundleIconFile</key><string>app.icns</string>
            <key>CFBundlePackageType</key><string>APPL</string>
            <key>CFBundleVersion</key><string>0.1</string>
          </dict>
        </plist>
      '';

      launcher = ''
        #!/usr/bin/env bash
        source ~/.nix-profile/etc/profile.d/hm-session-vars.sh 2>/dev/null || true
        /usr/bin/open -na "${terminalApp}" --args -e ${execArgs}
      '';
    in
    pkgs.runCommand "${minimizedAppName}-darwin-app"
      {
        buildInputs = [ ];
        passthru.appName = "${name}.app";
      }
      ''
        mkdir -p "$out/Applications/${name}.app/Contents/"{MacOS,Resources}

        echo '${infoPlist}' > "$out/Applications/${name}.app/Contents/Info.plist"

        echo '${launcher}' > "$out/Applications/${name}.app/Contents/MacOS/launcher"
        chmod +x "$out/Applications/${name}.app/Contents/MacOS/launcher"

        ${
          if (icon != null) then
            ''
              cp "${icon}" "$out/Applications/${name}.app/Contents/Resources/app.icns"
            ''
          else
            ''
              if [ -f "${pkgs.alacritty}/Applications/Alacritty.app/Contents/Resources/alacritty.icns" ]; then
                cp "${pkgs.alacritty}/Applications/Alacritty.app/Contents/Resources/alacritty.icns" \
                   "$out/Applications/${name}.app/Contents/Resources/app.icns"
              else
                touch "$out/Applications/${name}.app/Contents/Resources/app.icns"
              fi
            ''
        }
      '';

  # Parse semantic version string to list of integers (minimum 3 components)
  # Usage: parseVersion "3.6a" -> [3 6 0]
  parseVersion =
    versionStr:
    let
      extractLeadingDigits =
        str:
        let
          chars = lib.stringToCharacters str;
          isDigit =
            c:
            builtins.elem c [
              "0"
              "1"
              "2"
              "3"
              "4"
              "5"
              "6"
              "7"
              "8"
              "9"
            ];
          takeWhileDigit =
            chars:
            if chars == [ ] then
              [ ]
            else if isDigit (builtins.head chars) then
              [ (builtins.head chars) ] ++ (takeWhileDigit (builtins.tail chars))
            else
              [ ];
          digitChars = takeWhileDigit chars;
        in
        if digitChars == [ ] then "0" else lib.concatStrings digitChars;

      stripPrerelease =
        str:
        let
          dashPos = lib.strings.splitString "-" str;
          plusPos = lib.strings.splitString "+" (builtins.head dashPos);
        in
        builtins.head plusPos;

      coreVersion = stripPrerelease versionStr;
      parts = lib.splitString "." coreVersion;
      cleanParts = map (part: lib.toInt (extractLeadingDigits part)) parts;
      minComponents = 3;
      paddingNeeded = lib.max 0 (minComponents - (builtins.length cleanParts));
      padding = lib.genList (_: 0) paddingNeeded;
    in
    if versionStr == "" then throw "Cannot parse empty version string" else cleanParts ++ padding;

  # Compare two version lists element by element
  # Usage: compareVersions [3 3 5] [4 2 2] -> -1 (less), 0 (equal), 1 (greater)
  compareVersions =
    v1: v2:
    let
      maxLen = lib.max (builtins.length v1) (builtins.length v2);
      padVersion =
        v: len:
        let
          currentLen = builtins.length v;
          padding = lib.genList (_: 0) (len - currentLen);
        in
        v ++ padding;

      v1Padded = padVersion v1 maxLen;
      v2Padded = padVersion v2 maxLen;

      compareElements =
        i:
        if i >= maxLen then
          0
        else
          let
            e1 = builtins.elemAt v1Padded i;
            e2 = builtins.elemAt v2Padded i;
          in
          if e1 < e2 then
            -1
          else if e1 > e2 then
            1
          else
            compareElements (i + 1);
    in
    compareElements 0;

  # Select package from stable or unstable based on version predicate
  # Usage: usePackageByVersionCheck args "tmuxinator" (version: compareVersions (parseVersion version) (parseVersion "3.3.7") >= 0)
  usePackageByVersionCheck =
    args: pkgName: predicate:
    let
      unstablePkgs = (args.pkgs or { }).unstable or { };

      stablePkg = args.pkgs.${pkgName} or null;
      unstablePkg = unstablePkgs.${pkgName} or null;

      hasStable = stablePkg != null;
      hasUnstable = unstablePkg != null;
      stableHasVersion = hasStable && stablePkg ? version;
      unstableHasVersion = hasUnstable && unstablePkg ? version;

      evaluatePackage =
        pkg: hasVersion:
        if !hasVersion then
          {
            acceptable = false;
            canCompare = false;
          }
        else
          let
            evalResult = builtins.tryEval (predicate pkg.version);
          in
          if evalResult.success then
            {
              acceptable = evalResult.value;
              canCompare = true;
            }
          else
            {
              acceptable = false;
              canCompare = false;
            };

      stableEval = evaluatePackage stablePkg stableHasVersion;
      unstableEval = evaluatePackage unstablePkg unstableHasVersion;

      result =
        if !hasStable && !hasUnstable then
          throw "Package '${pkgName}' not found in stable or unstable"
        else if !hasUnstable then
          if !stableEval.canCompare then
            throw "Package '${pkgName}' version cannot be parsed in stable and unstable is not available"
          else if stableEval.acceptable then
            stablePkg
          else
            throw "Package '${pkgName}' in stable does not meet version requirement and unstable is not available"
        else if !hasStable then
          if !unstableEval.canCompare then
            unstablePkg
          else if unstableEval.acceptable then
            unstablePkg
          else
            throw "Package '${pkgName}' in unstable does not meet version requirement"
        else if !stableEval.canCompare then
          throw "Package '${pkgName}' version cannot be parsed in stable"
        else if stableEval.acceptable then
          stablePkg
        else if !unstableEval.canCompare then
          unstablePkg
        else if unstableEval.acceptable then
          unstablePkg
        else
          throw "Package '${pkgName}' does not meet version requirement in stable or unstable";
    in
    result;

  # Select package that meets minimum version requirement
  # Usage: requireMinimumPackageVersion args "tmuxinator" "3.3.7"
  requireMinimumPackageVersion =
    args: pkgName: minVersion:
    let
      minVersionParsed = parseVersion minVersion;
      predicate =
        version:
        let
          currentVersionParsed = parseVersion version;
          comparison = compareVersions currentVersionParsed minVersionParsed;
        in
        comparison >= 0;
    in
    usePackageByVersionCheck args pkgName predicate;

  # Select package within version range (min inclusive, max exclusive)
  # Usage: requirePackageVersionInRange args "tmuxinator" "3.0.0" "4.0.0"
  requirePackageVersionInRange =
    args: pkgName: minVersion: maxVersion:
    let
      minVersionParsed = parseVersion minVersion;
      maxVersionParsed = parseVersion maxVersion;
      predicate =
        version:
        let
          currentVersionParsed = parseVersion version;
          minComparison = compareVersions currentVersionParsed minVersionParsed;
          maxComparison = compareVersions currentVersionParsed maxVersionParsed;
        in
        minComparison >= 0 && maxComparison < 0;
    in
    usePackageByVersionCheck args pkgName predicate;

  # Use pkgs.<pkgName> if it meets minVersion, otherwise return fallbackPkg.
  # Usage: packageWithMinVersionOrFallback args "docker" "29.0.0" pkgs.docker_29
  packageWithMinVersionOrFallback =
    args: pkgName: minVersion: fallbackPkg:
    let
      minVersionParsed = parseVersion minVersion;
      pkg = args.pkgs.${pkgName} or null;
      meetsVersion =
        if pkg == null || !(pkg ? version) then
          false
        else
          let
            evalResult = builtins.tryEval (compareVersions (parseVersion pkg.version) minVersionParsed >= 0);
          in
          evalResult.success && evalResult.value;
    in
    if meetsVersion then pkg else fallbackPkg;

  # Return a preferences program slot or throw a legible error when unset
  # Usage: requirePreferenceProgram config "dmenu" "Enable linux.desktop-modules.fuzzel"
  requirePreferenceProgram =
    config: slot: hint:
    let
      program = config.nx.preferences.desktop.programs.${slot};
    in
    if program == null then
      throw "No '${slot}' program is configured in nx.preferences.desktop.programs! ${hint}!"
    else
      program;

  # Prepend absolute path to binary in command list or function result
  # Respects commandIsAbsolute flag (returns unchanged if true)
  # Usage: runWithAbsolutePath config textEditor textEditor.openCommand []
  # Usage: runWithAbsolutePath config textEditor textEditor.openFileCommand file
  runWithAbsolutePath =
    config: program: function: args:
    let
      isCallable = builtins.isFunction function || (builtins.isAttrs function && function ? __functor);
      result = if isCallable then function args else function;
    in
    if program.commandIsAbsolute or false then
      result
    else
      let
        basePath =
          if program.localBin or false then
            config.home.homeDirectory + "/" + defs.binDir + "/"
          else if program.package == null then
            throw "program ${program.name} must have a package or commandIsAbsolute set!"
          else
            program.package + "/bin/";
      in
      if builtins.isList result then
        [ (basePath + (builtins.head result)) ] ++ (builtins.tail result)
      else
        basePath + result;

  # Returns terminal.openRunPrefix with absolute path if program.needsTerminal is true, else empty list
  # Usage: (terminalPrefixIf config textEditor) ++ textEditor.openCommand ++ [ "{file}" ]
  terminalPrefixIf =
    config: program:
    if program.needsTerminal or false then
      let
        terminal = config.nx.preferences.desktop.programs.terminal;
      in
      runWithAbsolutePath config terminal terminal.openRunPrefix [ ]
    else
      [ ];

  # Returns additionalTerminal.openRunPrefix with absolute path if program.needsTerminal is true, else empty list
  # Usage: (additionalTerminalPrefixIf config textEditor) ++ textEditor.openCommand ++ [ "{file}" ]
  additionalTerminalPrefixIf =
    config: program:
    if program.needsTerminal or false then
      let
        terminal = config.nx.preferences.desktop.programs.additionalTerminal;
      in
      runWithAbsolutePath config terminal terminal.openRunPrefix [ ]
    else
      [ ];

  # Runs a command with class and double-quoted cmd argument for shell variable expansion
  # Usage: runWithClassAndQuotedCmd config class "command with $var"
  runWithClassAndQuotedCmd =
    config: class: cmd:
    let
      terminal = config.nx.preferences.desktop.programs.terminal;
      baseList =
        (runWithAbsolutePath config terminal terminal.openWithClass class)
        ++ terminal.execFlag
        ++ [
          "sh"
          "-c"
        ];
      escapedPrefix = lib.escapeShellArgs baseList;
      escapedCmd = builtins.replaceStrings [ "\"" ] [ "\\\"" ] cmd;
    in
    escapedPrefix + " \"" + escapedCmd + "\"";

  icons = {
    # Checks that the icon name is registered in config.nx.lib.icons and returns it.
    # When no icons are declared or no desktop is configured, returns name without validation.
    # Usage: getIcon config "icon-name"
    getIcon =
      config: name:
      let
        declared = config.nx.lib.icons;
        flat = lib.concatMap (e: if builtins.isList e then e else [ e ]) declared;
        hasDesktop =
          (config.host.settings.system.desktop or null) != null
          || (config.user.settings.desktop or null) != null;
      in
      if declared == [ ] || !hasDesktop || builtins.elem name flat then
        name
      else
        builtins.throw "nx icons: '${name}' not found in config.nx.lib.icons";

    # Splits pattern on '|', returns the pattern if any icon was found in config.nx.lib.icons.
    # When no icons are declared or no desktop is configured, returns the first name in the pattern.
    # Usage: searchIcon config "icon-pattern"
    searchIcon =
      config: pattern:
      let
        declared = config.nx.lib.icons;
        flat = lib.concatMap (e: if builtins.isList e then e else [ e ]) declared;
        hasDesktop =
          (config.host.settings.system.desktop or null) != null
          || (config.user.settings.desktop or null) != null;
        names = lib.splitString "|" pattern;
        result = lib.findFirst (name: builtins.elem name flat) null names;
      in
      if declared == [ ] || !hasDesktop || result != null then
        pattern
      else
        builtins.throw "nx icons: no icon found for '${pattern}' in config.nx.lib.icons";
  };

  # Converts a systemlog logger level to a notify-send level.
  # Usage: loggerLevelToNotifyLevel "info"
  loggerLevelToNotifyLevel =
    level:

    if level == "info" then
      "normal"
    else if level == "warning" then
      "normal"
    else if level == "err" || level == "error" then
      "critical"
    else
      throw "loggerLevelToNotifyLevel: unknown level '${level}'";

  # Build-time checked reference to a file inside a package.
  # Usage: packageFile $PKGS_OR_ARGS $PKG $PATH
  packageFile =
    pkgsOrArgs: pkg: path:
    if !lib.isDerivation pkg then
      throw "helpers.packageFile: pkg must be a derivation!"
    else if !builtins.isString path || path == "" then
      throw "helpers.packageFile: path must be a non-empty string!"
    else
      let
        resolvedPkgs = if pkgsOrArgs ? runCommand then pkgsOrArgs else pkgsOrArgs.pkgs;
        cleanPath = lib.removePrefix "/" path;
        checker = resolvedPkgs.runCommand "package-file-${pkg.name}" { } ''
          src="${pkg}/${cleanPath}"
          if [ ! -e "$src" ]; then
            echo "helpers.packageFile: path '${cleanPath}' does not exist in package '${pkg.name}'!" >&2
            parent=$(dirname "$src")
            while [ ! -d "$parent" ] && [ "$parent" != "/" ]; do
              parent=$(dirname "$parent")
            done
            if [ -d "$parent" ]; then
              echo "  nearest existing parent '$parent' contains:" >&2
              ls "$parent" 2>/dev/null | while read -r f; do
                echo "  - $f" >&2
              done
            fi
            exit 1
          fi
          touch "$out"
        '';
      in
      "${pkg}/${cleanPath}" + convertToEmptyString "${checker}";

  optionsHelpers = {
    recursiveStringListType =
      let
        isValid =
          x:
          if lib.isString x then
            true
          else if lib.isList x && x != [ ] then
            builtins.all isValid x
          else
            false;
      in
      lib.types.mkOptionType {
        name = "recursiveStringList";
        description = "string or non-empty nested list of strings";
        check = isValid;
        merge = lib.options.mergeOneOption;
      };
  };

  nextNixOSRelease =
    release:
    let
      parts = lib.splitString "." release;
      year = lib.toInt (builtins.elemAt parts 0);
      month = builtins.elemAt parts 1;
      nextYear = if month == "11" then year + 1 else year;
      nextMonth = if month == "11" then "05" else "11";
    in
    "${toString nextYear}.${nextMonth}";

  # Returns the letter-to-color palette for a given theme tint name.
  # Palettes avoid the tint hue; falls back to a neutral rainbow set.
  # Usage: helpers.hostLetterColors "blue"
  hostLetterColors =
    tint:
    if tint == "blue" then
      {
        _ = "#FFFFFF";
        a = "#C567E4";
        b = "#DA67E4";
        c = "#E467DA";
        d = "#E467C5";
        e = "#E467B0";
        f = "#E4679C";
        g = "#E46787";
        h = "#E46774";
        i = "#E47467";
        j = "#E48767";
        k = "#E49C67";
        l = "#E4B067";
        m = "#E4C567";
        n = "#E4DA67";
        o = "#DAE467";
        p = "#C5E467";
        q = "#B0E467";
        r = "#9CE467";
        s = "#87E467";
        t = "#74E467";
        u = "#67E474";
        v = "#67E487";
        w = "#67E49C";
        x = "#67E4B0";
        y = "#67E4C5";
        z = "#67E4DA";
      }
    else if tint == "green" then
      {
        _ = "#FFFFFF";
        a = "#67E4DA";
        b = "#67DAE4";
        c = "#67C5E4";
        d = "#67B0E4";
        e = "#679CE4";
        f = "#6787E4";
        g = "#6774E4";
        h = "#7467E4";
        i = "#8767E4";
        j = "#9C67E4";
        k = "#B067E4";
        l = "#C567E4";
        m = "#DA67E4";
        n = "#E467DA";
        o = "#E467C5";
        p = "#E467B0";
        q = "#E4679C";
        r = "#E46787";
        s = "#E46774";
        t = "#E47467";
        u = "#E48767";
        v = "#E49C67";
        w = "#E4B067";
        x = "#E4C567";
        y = "#E4DA67";
        z = "#DAE467";
      }
    else if tint == "red" then
      {
        _ = "#FFFFFF";
        a = "#E4DA67";
        b = "#DAE467";
        c = "#C5E467";
        d = "#B0E467";
        e = "#9CE467";
        f = "#87E467";
        g = "#74E467";
        h = "#67E474";
        i = "#67E487";
        j = "#67E49C";
        k = "#67E4B0";
        l = "#67E4C5";
        m = "#67E4DA";
        n = "#67DAE4";
        o = "#67C5E4";
        p = "#67B0E4";
        q = "#679CE4";
        r = "#6787E4";
        s = "#6774E4";
        t = "#7467E4";
        u = "#8767E4";
        v = "#9C67E4";
        w = "#B067E4";
        x = "#C567E4";
        y = "#DA67E4";
        z = "#E467DA";
      }
    else if tint == "yellow" then
      {
        _ = "#FFFFFF";
        a = "#74E467";
        b = "#67E474";
        c = "#67E487";
        d = "#67E49C";
        e = "#67E4B0";
        f = "#67E4C5";
        g = "#67E4DA";
        h = "#67DAE4";
        i = "#67C5E4";
        j = "#67B0E4";
        k = "#679CE4";
        l = "#6787E4";
        m = "#6774E4";
        n = "#7467E4";
        o = "#8767E4";
        p = "#9C67E4";
        q = "#B067E4";
        r = "#C567E4";
        s = "#DA67E4";
        t = "#E467DA";
        u = "#E467C5";
        v = "#E467B0";
        w = "#E4679C";
        x = "#E46787";
        y = "#E46774";
        z = "#E47467";
      }
    else
      {
        _ = "#FFFFFF";
        a = "#E05252";
        b = "#E07352";
        c = "#E09652";
        d = "#E0B752";
        e = "#E0D552";
        f = "#C9E052";
        g = "#ACE052";
        h = "#89E052";
        i = "#68E052";
        j = "#52E05D";
        k = "#52E07E";
        l = "#52E09E";
        m = "#52E0BF";
        n = "#52E0E0";
        o = "#52BFE0";
        p = "#86BDEB";
        q = "#86A5EB";
        r = "#868DEB";
        s = "#9A86EB";
        t = "#B486EB";
        u = "#AC52E0";
        v = "#C952E0";
        w = "#E052D6";
        x = "#E052B7";
        y = "#E05296";
        z = "#E05273";
      };

  # Returns the host identifier color as a CSS hex string.
  # Reads the active theme tint from config.nx.preferences.theme and the
  # machine identifier from self. Call only from home/system context functions.
  # Usage: helpers.hostColor config self
  hostColor =
    config: self:
    let
      tint = lib.attrByPath [ "nx" "preferences" "theme" "tint" ] null config;
      identifier =
        if self.user.isStandalone then
          self.user.username
        else
          resolveFromHost self [ "hostname" ] self.user.username;
      firstLetter = lib.toLower (builtins.substring 0 1 identifier);
      colors = hostLetterColors tint;
    in
    colors.${firstLetter} or colors._;

  isModulesOnlyInput = inputName: builtins.elem inputName defs.modulesOnlyInputs;

  allModuleInputsToScan =
    let
      extraInputNames = builtins.filter (name: !(builtins.elem name defs.moduleInputsToScan)) (
        builtins.attrNames additionalInputs
      );
    in
    defs.moduleInputsToScan ++ extraInputNames;

  buildModuleDir =
    inputName: groupName: moduleName:
    if isModulesOnlyInput inputName then
      "${groupName}/${moduleName}"
    else
      "modules/${groupName}/${moduleName}";

  buildModuleFilePath =
    inputPath: inputName: groupName: moduleName:
    if isModulesOnlyInput inputName then
      inputPath + "/${groupName}/${moduleName}.nix"
    else
      inputPath + "/modules/${groupName}/${moduleName}.nix";

  getDiskoResumeDevices =
    diskoDevices:
    let
      lvmVgs = diskoDevices.lvm_vg or { };
      disks = diskoDevices.disk or { };

      fromLvm = lib.flatten (
        lib.mapAttrsToList (
          vgName: vg:
          lib.mapAttrsToList (
            lvName: lv:
            if (lv.content.type or "") == "swap" && (lv.content.resumeDevice or false) == true then
              [ "/dev/${vgName}/${lvName}" ]
            else
              [ ]
          ) (vg.lvs or { })
        ) lvmVgs
      );

      fromDiskPartitions = lib.flatten (
        lib.mapAttrsToList (
          _diskName: disk:
          let
            partitions = disk.content.partitions or { };
          in
          lib.mapAttrsToList (
            _partName: part:
            let
              isSwap = (part.content.type or "") == "swap";
              wantsResume = (part.content.resumeDevice or false) == true;
              partDevice = part.device or null;
            in
            if isSwap && wantsResume && partDevice != null then [ partDevice ] else [ ]
          ) partitions
        ) disks
      );
    in
    builtins.filter (d: d != null) (fromLvm ++ fromDiskPartitions);

  getDiskoLuksDeviceNames =
    diskoDevices:
    let
      disks = diskoDevices.disk or { };

      fromDiskPartitions = lib.flatten (
        lib.mapAttrsToList (
          _diskName: disk:
          let
            partitions = disk.content.partitions or { };
          in
          lib.mapAttrsToList (
            _partName: part:
            if (part.content.type or "") == "luks" && (part.content.name or null) != null then
              [ part.content.name ]
            else
              [ ]
          ) partitions
        ) disks
      );
    in
    builtins.filter (n: n != null) fromDiskPartitions;
}
