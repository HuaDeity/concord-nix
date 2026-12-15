{
  description = "Standalone Concord proxy core for Nix";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

  nixConfig = {
    extra-substituters = [ "https://huadeity.cachix.org" ];
    extra-trusted-public-keys = [
      "huadeity.cachix.org-1:p5RSl+yBzqtjWQZI3gRpvSd7nZXjtscNVAtb1nDo1As="
    ];
  };

  outputs = { self, nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    in {
      packages = nixpkgs.lib.genAttrs systems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          concord = pkgs.callPackage ./pkgs/concord.nix { inherit systems; };
        in {
          inherit concord;
          default = concord;
        });

      nixosModules.default = import ./modules/concord.nix self;
      homeManagerModules.default = import ./modules/home-manager.nix self;

      checks.x86_64-linux.concord-service = import ./tests/concord-service.nix {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        concordModule = self.nixosModules.default;
      };
    };
}
