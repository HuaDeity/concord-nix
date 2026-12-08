{
  description = "Standalone Concord proxy core for Nix";

  inputs.nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

  outputs = { nixpkgs, ... }:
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
    };
}
