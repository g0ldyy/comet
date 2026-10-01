{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.comet;

  stateDir = "/var/lib/comet";

  toEnvValue =
    value:
    if lib.isBool value then
      lib.boolToString value
    else if lib.isList value then
      builtins.toJSON value
    else
      toString value;
in
{
  options.services.comet = {
    enable = lib.mkEnableOption "Comet, a Stremio torrent and debrid search addon";

    package = lib.mkOption {
      type = lib.types.package;
      default = pkgs.comet;
      defaultText = lib.literalExpression "pkgs.comet";
      description = "The Comet package to run.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = ''
        Address to listen on. The default keeps Comet on loopback, for a
        deployment that puts a reverse proxy in front of it.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8000;
      description = "Port to listen on.";
    };

    database.createLocally = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Create a local PostgreSQL database and user named `comet` and connect
        to it over the Unix socket with peer authentication. When false, Comet
        uses its SQLite database in {file}`/var/lib/comet/data`, unless
        {option}`services.comet.settings` points it elsewhere.
      '';
    };

    settings = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.str
          lib.types.int
          lib.types.bool
          (lib.types.listOf lib.types.str)
        ]
      );
      default = { };
      example = {
        SCRAPE_JACKETT = "both";
        JACKETT_URL = "http://127.0.0.1:9117";
        JACKETT_INDEXERS = [
          "1337x"
          "thepiratebay"
        ];
        PUBLIC_BASE_URL = "https://comet.example.com";
      };
      description = ''
        Environment variables for Comet. See
        <https://github.com/g0ldyy/comet/blob/main/.env-sample> for every setting.
        Lists are passed as JSON. Keep secrets such as `JACKETT_API_KEY` and
        `ADMIN_DASHBOARD_PASSWORD` out of here, since this ends up in the Nix
        store; use {option}`services.comet.environmentFile` instead.
      '';
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      example = "/run/secrets/comet";
      description = ''
        Environment file holding settings that must not reach the world-readable
        Nix store, read by systemd as `EnvironmentFile`.
      '';
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open {option}`services.comet.port` in the firewall.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.postgresql = lib.mkIf cfg.database.createLocally {
      enable = true;
      ensureDatabases = [ "comet" ];
      ensureUsers = [
        {
          name = "comet";
          ensureDBOwnership = true;
        }
      ];
    };

    systemd.services.comet = {
      description = "Comet, a Stremio torrent and debrid search addon";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network-online.target"
      ]
      ++ lib.optional cfg.database.createLocally "postgresql.service";
      wants = [ "network-online.target" ];
      requires = lib.optional cfg.database.createLocally "postgresql.service";

      environment = {
        FASTAPI_HOST = cfg.host;
        FASTAPI_PORT = toString cfg.port;
      }
      // lib.optionalAttrs cfg.database.createLocally {
        DATABASE_TYPE = "postgresql";
        DATABASE_URL = "comet@/comet?host=/run/postgresql";
      }
      // lib.mapAttrs (_: toEnvValue) cfg.settings;

      # Comet loads comet/templates and writes data/ relative to its working directory, so the state directory links to the packaged sources.
      preStart = ''
        ln -sfn ${cfg.package}/share/comet/comet ${stateDir}/comet
        mkdir -p ${stateDir}/data
      '';

      serviceConfig = {
        ExecStart = lib.getExe cfg.package;
        EnvironmentFile = lib.mkIf (cfg.environmentFile != null) [ cfg.environmentFile ];
        DynamicUser = true;
        User = "comet";
        Group = "comet";
        StateDirectory = "comet";
        WorkingDirectory = stateDir;
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStartSec = 300;

        CapabilityBoundingSet = "";
        DevicePolicy = "closed";
        LockPersonality = true;
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProcSubset = "pid";
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RemoveIPC = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
        UMask = "0077";
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
