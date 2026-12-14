# Concord for Nix

This flake builds the standalone [Concord proxy core](https://github.com/concord-net/concord) with its upstream Rust version and Cargo lockfile. [The package definition](pkgs/concord.nix) pins a Concord tag by its content hash. The build runs Concord's standalone CLI tests and packages the `concord` command for x86-64 Linux, ARM64 Linux, and Apple Silicon macOS.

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
