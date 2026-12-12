# T3 Code

This package tracks the nightly channel of [pingdotgg/t3code](https://github.com/pingdotgg/t3code):
the newest published release, prereleases included.
It reuses the nixpkgs desktop/CLI packaging and resource monitor, with independent
release and dependency pins so updates do not need a full nixpkgs update.

Enable it in a Home Manager configuration:

```nix
dsqr.home.t3code.enable = true;
```

The package supplies the T3 Code desktop app, `t3code-desktop`, and the `t3`
CLI/web server. Its wrappers set `NODE_EXTRA_CA_CERTS` to the host CA bundle so
Finder-launched sessions can use private roots installed through `security.pki`.

The nightly `update-agents` workflow picks up the newest T3 Code release,
nightlies included, and updates the source, pnpm dependency, and resource-monitor
Cargo hashes. `build-agents` then builds and caches the package on Linux and
Apple Silicon macOS.

To update or build this package alone:

```sh
nix run .#update-pins -- t3code
nix build .#t3code
```

Updating these pins does not activate hosts. Rebuild after pulling the update;
downstream flakes such as Stablecore must also update their `nixos-config` input.
