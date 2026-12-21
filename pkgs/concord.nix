{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  rustPackages_1_100,
  cmake,
  gitMinimal,
  systems,
}:

let
  # Concord requires Rust 1.100. This Nixpkgs pin defaults to 1.99.
  inherit (rustPackages_1_100) rustPlatform;
  caBundle = fetchurl {
    url = "https://curl.se/ca/cacert-2026-09-25.pem";
    hash = "sha256-pBtdNWrql6Up/ifg9zFtL52UbXWSdHbPnPG5BjfQBQU=";
  };
in
rustPlatform.buildRustPackage ({
  pname = "concord-proxy";
  version = "0.1.1";

  src = fetchFromGitHub {
    owner = "concord-net";
    repo = "concord";
    tag = "v0.1.1+3";
    hash = "sha256-V/K8Lrfhw3JV3mN5k7OjaNe0g5injjuaxn7ujqJBA20=";
  };

  cargoHash = "sha256-tZ/OpqNh1pRK9Fpj8j4wU5p5qlOB1o1UHO0PJQj9+UE=";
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
