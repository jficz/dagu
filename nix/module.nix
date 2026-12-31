{
  config,
  lib,
  pkgs,
  dagu,
  ...
}:
let
  cfg = config.services.dagu;
in
{
  options.services.dagu = {
    enable = lib.mkEnableOption "Dagu workflow orchestrator (web UI, scheduler, coordinator)";

    package = lib.mkOption {
      type = lib.types.package;
      default = dagu;
      defaultText = lib.literalExpression "dagu";
      description = "The Dagu package to use.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      default = "dagu";
      description = "System user the service runs as.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "dagu";
      description = "System group the service runs as.";
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/dagu";
      description = "Directory for Dagu runtime state (paths.data_dir).";
    };

    dagsDir = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Directory containing DAG definitions (paths.dags_dir); null uses Dagu's default.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address the web server binds to.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "Port the web server listens on.";
    };

    debug = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable debug logging.";
    };

    openFirewall = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the web server port in the firewall.";
    };
  };

  config = lib.mkIf cfg.enable {
    users.users.${cfg.user} = {
      isSystemUser = true;
      group = cfg.group;
    };

    users.groups.${cfg.group} = { };

    systemd.services.dagu = {
      description = "Dagu workflow orchestrator";
      wantedBy = [ "multi-user.target" ];
      # Mirrors upstream's scripts/packaging/linux/dagu.service.
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];

      serviceConfig = {
        Type = "exec";
        ExecStart = "${lib.getExe cfg.package} start-all";
        User = cfg.user;
        Group = cfg.group;
        WorkingDirectory = cfg.dataDir;
        StateDirectory = baseNameOf cfg.dataDir;
        # Upstream keeps only Dagu itself killed, so runs in progress
        # survive restarts and upgrades.
        KillMode = "process";
        Restart = "always";
        RestartSec = "10s";

        Environment = [
          "DAGU_HOME=${cfg.dataDir}"
          "DAGU_DATA_DIR=${cfg.dataDir}"
          "DAGU_HOST=${cfg.host}"
          "DAGU_PORT=${toString cfg.port}"
          "DAGU_DEBUG=${lib.boolToString cfg.debug}"
        ]
        ++ lib.optionals (cfg.dagsDir != null) [ "DAGU_DAGS_DIR=${cfg.dagsDir}" ];

        # Conservative hardening: Dagu spawns user-defined DAG processes, so
        # anything tighter (NoNewPrivileges, PrivateTmp, namespaces) risks
        # breaking legitimate workflows.
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
        RestrictRealtime = true;
      };
    };

    networking.firewall.allowedTCPPorts = lib.mkIf cfg.openFirewall [ cfg.port ];
  };
}
