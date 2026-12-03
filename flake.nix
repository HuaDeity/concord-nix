{
  description = "Standalone Concord proxy core for Nix";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    concord-src = {
      url = "github:concord-net/concord/v0.1.0-pre.1";
      flake = false;
    };
  };

  outputs = { nixpkgs, concord-src, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    in {
      packages = nixpkgs.lib.genAttrs systems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          # Concord requires Rust 1.100. This Nixpkgs pin defaults to 1.99.
          rustPlatform = pkgs.makeRustPlatform {
            inherit (pkgs.rustPackages_1_100) cargo rustc;
          };
          caBundle = pkgs.fetchurl {
            url = "https://curl.se/ca/cacert-2026-09-25.pem";
            hash = "sha256-pBtdNWrql6Up/ifg9zFtL52UbXWSdHbPnPG5BjfQBQU=";
          };
          concord = rustPlatform.buildRustPackage (finalAttrs: {
            pname = "concord-proxy";
            version = "0.1.0-pre.1";
            src = concord-src;
            cargoLock.lockFile = "${finalAttrs.src}/Cargo.lock";
            cargoBuildFlags = [ "--locked" "-p" "concord-desktop" ];

            # Build AWS-LC from the crate's bundled source as upstream does.
            dontCargoUseSystemLibs = true;
            env.AWS_LC_SYS_USE_SYSTEM = "0";

            # The BoringSSL build script uses CMake, Git, and bindgen.
            nativeBuildInputs = with pkgs; [
              cmake
              gitMinimal
              rustPlatform.bindgenHook
            ];
            postPatch = ''
              cp ${caBundle} assets/ca-certificates.crt
            '';

            # These CLI tests use temporary files and loopback connections.
            cargoTestFlags = [ "--locked" "-p" "concord-desktop" "--test" "standalone" ];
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
          } // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            # The standalone proxy test binds a localhost socket.
            __darwinAllowLocalNetworking = true;
          });
        in {
          inherit concord;
          default = concord;
        });
    };
}
