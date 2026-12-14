# Concord for Nix

This flake builds the standalone [Concord proxy core](https://github.com/concord-net/concord) with its upstream Rust toolchain and Cargo lockfile. It runs Concord's standalone CLI tests and packages the `concord` command for x86-64 Linux, ARM64 Linux, and Apple Silicon macOS.

## Nightly and release builds

The default branch tracks Concord’s `main`. [flake.lock](flake.lock) pins the source and Nixpkgs. The package version is the short Concord commit ID.

The [nightly workflow](.github/workflows/update.yml) runs at 00:00 UTC or on demand. It opens or refreshes a pull request when either input changes. Automatic merging requires all three native builds and the x86-64 NixOS service test to pass. Changes to the upstream Rust toolchain or CA bundle action require manual review. After merging, CI publishes the builds to Cachix.

If your flake names this input `concord`, run `nix flake update concord` in your own project to pick up a new snapshot. To test another upstream revision without changing your lock file, run this in a checkout of this repository.

```sh
nix build .#concord --override-input concord-src github:concord-net/concord/main
```

The [release branch](https://github.com/HuaDeity/concord-nix/tree/release) preserves the tag-based package at `v0.1.0-pre.1`. Use `github:HuaDeity/concord-nix/release` for that snapshot. The nightly workflow leaves it unchanged.

## Linux desktop integrations

Build the Tailscale shared library with `nix build .#concord-tsnet`. For a desktop client, use
`concord.override { productName = "FlClash"; withTsnet = true; }` to embed the library hash.
Bundle the matching `core.tsnet/lib/libconcord_tsnet.so` alongside the resulting core, where
`core` is the overridden package. The standalone build keeps its upstream defaults.
When updating Concord, check the Go version and vendor hash in [tsnet.nix](pkgs/tsnet.nix).

## Run

```sh
nix run github:HuaDeity/concord-nix -- run -c ./config.yaml
```

Use an existing Clash profile, or start with this local proxy profile.

```yaml
mixed-port: 7890
allow-lan: false
rules:
  - MATCH,DIRECT
```

Validate a profile with `nix run github:HuaDeity/concord-nix -- -t -c ./config.yaml`. For an IPv4-only LAN listener, enable `allow-lan` and set the top-level `bind-address` to `"0.0.0.0"`.

## Install

Run `nix profile install github:HuaDeity/concord-nix`, or use `packages.<system>.concord` from this flake as an input in a Nix configuration. Flakes and the Nix command must be enabled.

## NixOS service

Add `inputs.concord.url = "github:HuaDeity/concord-nix";` to your flake and include `inputs.concord.nixosModules.default` in your NixOS host's module list.

```nix
services.concord = {
  enable = true;
  configFile = "/run/secrets/concord.yaml";
};
```

Use a quoted runtime path for a private Concord YAML profile to keep credentials out of the Nix store. The file can be readable only by root. Systemd loads it at startup, so restart `concord.service` after editing the source file. A SIGHUP alone would reread the old snapshot.

The service runs as a dynamic user and stores its working profile, provider caches and geodata in `/var/lib/concord`. It grants no extra network capabilities. Ordinary HTTP and SOCKS listeners such as port 7890 work without them. TUN and privileged ports may require additional permissions.
