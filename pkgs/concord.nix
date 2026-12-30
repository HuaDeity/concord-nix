{
  lib,
  stdenv,
  concord-src,
  fetchurl,
  rustPackages_1_100,
  cmake,
  gitMinimal,
  systems,
  productName ? null,
  withTsnet ? false,
  callPackage,
  # Desktop clients can pin tsnet to the dependencies of their own Concord revision.
  tsnet ? callPackage ./tsnet.nix { inherit concord-src; },
}:

let
  # Older FlClash pins still use the separate Go library.
  hasTsnet = stdenv.hostPlatform.isLinux && builtins.pathExists "${concord-src}/crates/tsnet/go/go.mod";
  lockFile = "${concord-src}/Cargo.lock";
  # Concord requires Rust 1.100. Keep the toolchain aligned with upstream.
  inherit (rustPackages_1_100) rustPlatform;
  caBundle = fetchurl {
    url = "https://curl.se/ca/cacert-2026-09-25.pem";
    hash = "sha256-pBtdNWrql6Up/ifg9zFtL52UbXWSdHbPnPG5BjfQBQU=";
  };
in
rustPlatform.buildRustPackage ({
  pname = "concord-proxy";
  version = concord-src.shortRev or "dirty";
  src = concord-src;

  cargoLock = {
    inherit lockFile;
    # FlClash still pins a Concord revision without EasyTier.
    outputHashes = lib.optionalAttrs
      (lib.hasInfix "git+https://github.com/EasyTier/EasyTier" (builtins.readFile lockFile))
      (lib.importJSON ./cargo-git-hashes.json);
  };
  cargoBuildFlags = [ "--locked" "-p" "concord-desktop" ];

  # Build AWS-LC from the crate's bundled source as upstream does.
  dontCargoUseSystemLibs = true;
  env = { AWS_LC_SYS_USE_SYSTEM = "0"; }
    // lib.optionalAttrs (productName != null) { CONCORD_PRODUCT_NAME = productName; };

  passthru = { inherit caBundle; } // lib.optionalAttrs hasTsnet {
    inherit tsnet;
  };

  # The BoringSSL build script uses CMake, Git, and bindgen.
  nativeBuildInputs = [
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
    license = lib.licenses.gpl3Plus;
    mainProgram = "concord";
    platforms = systems;
  };
} // lib.optionalAttrs (withTsnet && hasTsnet) {
  preBuild = ''
    export CONCORD_TSNET_SHA256="$(sha256sum ${tsnet}/lib/libconcord_tsnet.so | cut -d ' ' -f1)"
  '';
} // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
  # The standalone proxy test binds a localhost socket.
  __darwinAllowLocalNetworking = true;
})
