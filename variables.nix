{ lib, ... }:
{
  cudaArchitectures = [ ];

  latestLinuxOverride = null; # e.g. "linux_6_16";
  ltsLinuxOverride = null; # e.g. "linux_6_12";

  current-release = "26.11";
  state-version = "26.11";

  experimental-features = [
    "nix-command"
    "flakes"
  ];

  nix-implementation = "nix"; # "nix" | "lix"

  home-manager-backup-extension = "nix-rebuild.backup";

  coreRepoURL = "https://github.com/leahevy/nix-dotfiles.git";
  configRepoURL = "";

  isoManagementSSHKey = null;

  disallowSymlinks = true;

  allowedUnfreePackages = [ ];

  temporarilyAllowedInsecurePackages = [
    "electron-39.8.10"
    "immich-2.7.5"
    "pnpm-9.15.9"
    "python3.13-python-jose-3.5.0"
  ];

  temporarilyAllowedBrokenPackages = {
    "gtk+".broken = "ignore";
  };

  persist = "/persist";

  httpConnections = 15;
  maxSubstitutionJobs = 3;
  connectTimeout = 60;
  stalledDownloadTimeout = 120;
  downloadSpeedMbits = 25;

  unstablePackages = [
    "codex"
    "claude-code"
    "mistral-vibe"
    "beeper"
    "proton-ge-bin"
    "umu-launcher"
  ];
  unstableLinuxPackages = [ ];
  unstableDarwinPackages = [ ];

  nx.config = {
    minEnabledModules = 20;
    security = {
      commitVerification = {
        nxcore = "last"; # "all" | "last" | "none"
        nxconfig = "last"; # "all" | "last" | "none"
      };
    };
  };

  defaultTheme = "season";

  allowedCountriesByGeoIP = [ "de" ];
}
