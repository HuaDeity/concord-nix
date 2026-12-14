self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.concord;
  system = pkgs.stdenv.hostPlatform.system;
  capabilities = lib.optional cfg.tunMode "CAP_NET_ADMIN";
in
{
  options.services.concord = {
    enable = lib.mkEnableOption "the Concord proxy service";

    tunMode = lib.mkEnableOption ''
      network administration for Concord to create a TUN interface and manage routes.
      Enable TUN separately in the YAML profile
    '';

    package = lib.mkPackageOption self.packages.${system} "concord" {
      pkgsText = "inputs.concord.packages.${system}";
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
    # Concord uses resolvectl for per-link DNS when auto-route is active.
    security.polkit = lib.mkIf (cfg.tunMode && config.services.resolved.enable) {
      enable = lib.mkDefault true;
      extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (subject.system_unit !== "concord.service" || subject.user !== "concord") return;
          if ([
            "org.freedesktop.resolve1.set-domains",
            "org.freedesktop.resolve1.set-default-route",
            "org.freedesktop.resolve1.set-dns-servers",
            "org.freedesktop.resolve1.revert"
          ].indexOf(action.id) >= 0) return polkit.Result.YES;
        });
      '';
    };

    systemd.services.concord = {
      description = "Concord proxy";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      serviceConfig = {
        DynamicUser = true;
        RuntimeDirectory = "concord";
        RuntimeDirectoryMode = "0700";
        AmbientCapabilities = capabilities;
        CapabilityBoundingSet = capabilities;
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
