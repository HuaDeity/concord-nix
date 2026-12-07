{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  makeRustPlatform,
  rustPackages_1_100,
  cmake,
  gitMinimal,
  systems,
}:

let
  # Concord requires Rust 1.100. This Nixpkgs pin defaults to 1.99.
  rustPlatform = makeRustPlatform {
    inherit (rustPackages_1_100) cargo rustc;
  };
  caBundle = fetchurl {
    url = "https://curl.se/ca/cacert-2026-09-25.pem";
    hash = "sha256-pBtdNWrql6Up/ifg9zFtL52UbXWSdHbPnPG5BjfQBQU=";
  };
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "concord-proxy";
  version = "0.1.0-pre.1";

  src = fetchFromGitHub {
    owner = "concord-net";
    repo = "concord";
    tag = "v${finalAttrs.version}";
    hash = "sha256-tpYOSdODV6BVSOmTL2+f8F3wuyEE2vY0mGsOpRjQHk4=";
  };

  # nix-update refreshes this copy of upstream's lockfile with the source.
  cargoLock.lockFile = ./concord-Cargo.lock;
  cargoBuildFlags = [ "--locked" "-p" "concord-desktop" ];

  # Build AWS-LC from the crate's bundled source as upstream does.
  dontCargoUseSystemLibs = true;
  env.AWS_LC_SYS_USE_SYSTEM = "0";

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
} // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
  # The standalone proxy test binds a localhost socket.
  __darwinAllowLocalNetworking = true;
})
