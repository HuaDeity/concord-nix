{
  buildGoModule,
  go_1_27,
  fetchurl,
  concord-src,
}:

let
  # Concord checks the exact Go toolchain in crates/tsnet/go/go.mod.
  go = go_1_27.overrideAttrs {
    version = "1.27.3";
    src = fetchurl {
      url = "https://go.dev/dl/go1.27.3.src.tar.gz";
      sha256 = "6e7749035cf360f06b2575d162ea79df9fda8ef671889e5c375f8e50777f26bb";
    };
  };
in
(buildGoModule.override { inherit go; }) {
  pname = "concord-tsnet";
  src = concord-src;
  version = concord-src.shortRev or "dirty";
  meta.platforms = [ "x86_64-linux" "aarch64-linux" ];
  modRoot = "crates/tsnet/go";
  vendorHash = "sha256-r0W7pq7sl6md4+2x07+gubofV0d4vA/hqcNqicaMF9g=";
  buildPhase = ''
    runHook preBuild
    bash build.sh linux ${go.GOARCH} "$TMPDIR/lib"
    runHook postBuild
  '';
  installPhase = ''
    install -Dm755 "$TMPDIR/lib/libconcord_tsnet.so" "$out/lib/libconcord_tsnet.so"
  '';
}
