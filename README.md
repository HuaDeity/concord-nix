# Concord for Nix

This flake builds the standalone [Concord proxy core](https://github.com/concord-net/concord) with its upstream Rust toolchain and Cargo lockfile. It runs Concord's standalone CLI tests and packages the `concord` command for x86-64 Linux, ARM64 Linux, and Apple Silicon macOS.

## Nightly and release builds

The default branch tracks Concord’s `main`. [flake.lock](flake.lock) pins the source and Nixpkgs. The package version is the short Concord commit ID.

The [nightly workflow](.github/workflows/update.yml) runs at 00:00 UTC, on changes to the updater, or on demand. It refreshes the EasyTier Git hash from Concord’s `Cargo.lock` and includes any hash changes in the same pull request as the nightly inputs. Automatic merging requires all three native builds and the x86-64 NixOS service test to pass. Changes to the upstream Rust toolchain or CA bundle action require manual review. After merging, CI publishes the builds to Cachix.

If your flake names this input `concord`, run `nix flake update concord` in your own project to pick up a new snapshot. To test another upstream revision without changing your lock file, run this in a checkout of this repository.

```sh
nix build .#concord --override-input concord-src github:concord-net/concord/main
```

The [release workflow](https://github.com/HuaDeity/concord-nix/actions/workflows/release.yml) checks daily at 00:00 UTC for the [latest stable GitHub release](https://github.com/concord-net/concord/releases/latest). It skips prereleases and tags without a published release. It updates the source and Cargo hashes and merges into `release` after CI passes. Changes to the upstream Rust toolchain or CA bundle action require review. Use `github:HuaDeity/concord-nix/release` to follow stable builds.

## Linux desktop integrations

Current Concord revisions implement Tailscale in Rust. Older FlClash pins with `crates/tsnet/go` still expose a separate library. For those revisions, build the Tailscale shared library with `nix build .#concord-tsnet`. For a desktop client, use
`concord.override { productName = "FlClash"; withTsnet = true; }` to embed the library hash.
Bundle the matching `core.tsnet/lib/libconcord_tsnet.so` alongside the resulting core, where
`core` is the overridden package. The standalone build keeps its upstream defaults.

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

## Home Manager service

On Linux, import `inputs.concord.homeManagerModules.default` in Home Manager to install Concord and run it as your user.

```nix
{ config, ... }:
{
  services.concord = {
    enable = true;
    configFile = "${config.xdg.configHome}/concord/config.yaml";
  };
}
```

Supply a private, user-readable YAML file at that path. Keep TUN disabled. The service stores working data in `$XDG_STATE_HOME/concord` (normally `~/.local/state/concord`). Restart it after profile changes with `systemctl --user restart concord`.

For TUN or a system-wide proxy, use the NixOS service instead. Enabling both services with the same listeners causes port conflicts.

## NixOS service

Add `inputs.concord.url = "github:HuaDeity/concord-nix";` to your flake and include `inputs.concord.nixosModules.default` in your NixOS host's module list.

```nix
services.concord = {
  enable = true;
  configFile = "/run/secrets/concord.yaml";
};
```

Use a quoted runtime path for a private Concord YAML profile to keep credentials out of the Nix store. The file can be readable only by root. Systemd loads it at startup, so restart `concord.service` after editing the source file. A SIGHUP alone would reread the old snapshot.

The service runs as a dynamic user and stores its working profile, provider caches and geodata in `/var/lib/concord`. Ordinary HTTP and SOCKS listeners such as port 7890 need no extra privileges.

### Optional TUN mode

Add this setting to your NixOS configuration to let Concord create a TUN interface and manage routes.

```nix
services.concord.tunMode = true;
```

Enable TUN in the YAML profile supplied to `configFile`.

```yaml
tun:
  device: tun-concord
  enable: true
  auto-route: true
  auto-detect-interface: true
```

The NixOS option defaults to `false`. Enabling it grants `CAP_NET_ADMIN` to the service, which allows changes to host networking. Only use a trusted profile. The YAML controls routing and DNS. Automatic routing can redirect traffic across the system. To return to ordinary proxy mode, disable TUN in the profile and turn off `tunMode`.

If `services.resolved.enable` is already set, TUN mode also enables Polkit by default. A rule lets the Concord service set per-link DNS servers, domains and the default DNS route, and revert those settings on shutdown. The module does not enable systemd-resolved itself.

The example uses a name starting with `tun` because NixOS’s default dhcpcd configuration ignores `tun*` devices. This prevents DHCP from clearing the TUN interface’s DNS routing domain.
