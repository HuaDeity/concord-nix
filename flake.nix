{
  description = "Standalone Concord proxy core for Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    concord-src = {
      url = "github:concord-net/concord/main";
      flake = false;
    };
  };

  outputs = { nixpkgs, concord-src, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
    in {
      packages = nixpkgs.lib.genAttrs systems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          rustPlatform = pkgs.makeRustPlatform {
            inherit (pkgs.rustPackages_1_100) cargo rustc;
          };
          caBundle = pkgs.fetchurl {
            url = "https://curl.se/ca/cacert-2026-09-25.pem";
            hash = "sha256-pBtdNWrql6Up/ifg9zFtL52UbXWSdHbPnPG5BjfQBQU=";
          };
          concord = rustPlatform.buildRustPackage {
            pname = "concord-proxy";
            version = "0.1.0-pre-2026-11-29";
            src = concord-src;
            cargoLock.lockFile = "${concord-src}/Cargo.lock";
            cargoBuildFlags = [ "-p" "concord-desktop" ];
            dontUseCmakeConfigure = true;
            dontUseNinjaBuild = true;
            dontUseNinjaCheck = true;
            dontUseNinjaInstall = true;
            dontCargoUseSystemLibs = true;
            nativeBuildInputs = with pkgs; [
              cmake
              gitMinimal
              ninja
              nasm
              perl
              pkg-config
              rustPlatform.bindgenHook
            ];
            env = {
              CFLAGS = "-DNDEBUG";
              CXXFLAGS = "-DNDEBUG";
            };
            postPatch = ''
              cp ${caBundle} assets/ca-certificates.crt
            '';

            # These CLI tests use temporary files and loopback connections.
            cargoTestFlags = [ "-p" "concord-desktop" "--test" "standalone" ];
            doInstallCheck = true;
            installCheckPhase = ''
              runHook preInstallCheck
              "$out/bin/concord" run --help >/dev/null
              runHook postInstallCheck
            '';

            meta = {
              description = "Rust proxy core with Clash profile support";
              homepage = "https://github.com/concord-net/concord";
              license = pkgs.lib.licenses.gpl3Plus;
              mainProgram = "concord";
              platforms = systems;
            };
          };
        in {
          inherit concord;
          default = concord;
        });
    };
}
