# Concord for Nix

This flake builds the standalone [Concord proxy core](https://github.com/concord-net/concord) from a pinned source revision with its upstream Rust version and Cargo lockfile. It packages the `concord` command for x86-64 and ARM64 Linux.

The source input tracks Concord's `main` branch, with each build pinned by `flake.lock`. To update, run `nix flake update concord-src`, set `version` to match the new snapshot, and build the package to run the upstream standalone CLI tests.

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
