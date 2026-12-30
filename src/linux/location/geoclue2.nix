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
  name = "geoclue2";

  group = "location";
  input = "linux";

  settings = {
    enableWifi = false;
    enableCellular = false;
    enableNMEA = false;
    withDemoAgent = true;
    baseWhitelistedAgents = [
      "org.qutebrowser.qutebrowser"
      "firefox"
    ];
    additionalWhitelistedAgents = [ ];
    baseWhitelistedSystemAgents = [ ];
    additionalWhitelistedSystemAgents = [ ];
    staticAccuracy = 100;
  };

  module = {
    enabled = config: {
      nx.linux.monitoring.journal-watcher.ignorePatterns = [
        {
          service = "geoclue.service";
          tag = "geoclue";
          string = "Unknown IP source method '\\(null\\)', disabling source";
        }
      ];
    };

    system =
      config:
      let
        allWhitelistedAgents =
          self.settings.baseWhitelistedAgents ++ self.settings.additionalWhitelistedAgents;
        allWhitelistedSystemAgents =
          self.settings.baseWhitelistedSystemAgents ++ self.settings.additionalWhitelistedSystemAgents;
        userUid = toString config.users.users.${self.host.mainUser.username}.uid;

        generateUserAppConfig =
          agents:
          lib.listToAttrs (
            map (agent: {
              name = agent;
              value = {
                isAllowed = true;
                isSystem = false;
                users = [ userUid ];
              };
            }) agents
          );

        generateSystemAppConfig =
          agents:
          lib.listToAttrs (
            map (agent: {
              name = agent;
              value = {
                isAllowed = true;
                isSystem = true;
              };
            }) agents
          );

        userAppConfig = generateUserAppConfig allWhitelistedAgents;
        systemAppConfig = generateSystemAppConfig allWhitelistedSystemAgents;
        mergedAppConfig = userAppConfig // systemAppConfig;

        onlyStaticEnabled =
          !(self.settings.enableWifi || self.settings.enableCellular || self.settings.enableNMEA);
      in
      {
        services.geoclue2 = {
          enable = true;
          enableWifi = self.settings.enableWifi;
          enable3G = self.settings.enableCellular;
          enableCDMA = self.settings.enableCellular;
          enableModemGPS = self.settings.enableCellular;
          enableNmea = self.settings.enableNMEA;
          enableDemoAgent = lib.mkDefault self.settings.withDemoAgent;
          enableStatic = onlyStaticEnabled;
          staticLatitude = self.host.location.latitude;
          staticLongitude = self.host.location.longitude;
          staticAltitude = self.host.location.altitude;
          staticAccuracy = self.settings.staticAccuracy;
          appConfig = mergedAppConfig;
        };

      };
  };
}
