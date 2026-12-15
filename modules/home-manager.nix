self:
{ config, lib, pkgs, ... }:

let
  cfg = config.services.concord;
  system = pkgs.stdenv.hostPlatform.system;
  profile = lib.hm.strings.escapeSystemdExecArg cfg.configFile;
in
{
  options.services.concord = {
    enable = lib.mkEnableOption "the Concord user service";
    package = lib.mkPackageOption self.packages.${system} "concord" {
      pkgsText = "inputs.concord.packages.${system}";
    };
    configFile = lib.mkOption {
      type = lib.types.path;
      example = "/home/alice/.config/concord/config.yaml";
      description = ''
        Absolute path to a user-readable Concord YAML profile. Use a quoted
        runtime path to keep credentials out of the Nix store.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      (lib.hm.assertions.assertPlatform "services.concord" pkgs lib.platforms.linux)
    ];

    home.packages = [ cfg.package ];
    systemd.user.services.concord = {
      Unit.Description = "Concord proxy";
      Service = {
        StateDirectory = "concord";
        StateDirectoryMode = "0700";
        UMask = "0077";
        ExecStart = "${lib.getExe cfg.package} run -c ${profile} -d \${STATE_DIRECTORY}";
      };
      Install.WantedBy = [ "default.target" ];
    };
  };
}
