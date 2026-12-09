self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.concord;
in
{
  options.services.concord = {
    enable = lib.mkEnableOption "the Concord proxy service";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.concord;
      defaultText = lib.literalExpression "inputs.concord.packages.\${pkgs.stdenv.hostPlatform.system}.concord";
      description = "Concord package to run.";
    };

    configFile = lib.mkOption {
      type = lib.types.path;
      example = "/run/secrets/concord.yaml";
      description = ''
        Absolute path to Concord's YAML profile. Use a quoted runtime path for
        a profile containing credentials to keep it out of the Nix store.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    systemd.services.concord = {
      description = "Concord proxy";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      serviceConfig = {
        DynamicUser = true;
        RuntimeDirectory = "concord";
        RuntimeDirectoryMode = "0700";
        StateDirectory = "concord";
        StateDirectoryMode = "0700";
        UMask = "0077";
        LoadCredential = "profile.yaml:${cfg.configFile}";

        # Concord preserves the source mode when copying its working profile.
        ExecStartPre = "${lib.getExe' pkgs.coreutils "install"} -m 0600 %d/profile.yaml \${RUNTIME_DIRECTORY}/profile.yaml";
        ExecStart = "${lib.getExe cfg.package} run -c \${RUNTIME_DIRECTORY}/profile.yaml -d \${STATE_DIRECTORY}";
      };
    };
  };
}
