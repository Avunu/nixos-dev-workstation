# nixos-dev-workstation

nixos-dev-workstation is a NixOS module, `devWorkstation`, that host
repositories import to set up a development workstation. It also provides
`lib.mkHost`, which builds a machine's configuration from a host repository,
and the installer and secrets tooling that comes with it: the `nix run`
wizard, an installer ISO and agenix.

## What's included

- **Desktop**: niri with the Noctalia shell, which is nixos-micro-desktop's default. Nautilus, with Ghostty as its open-in-terminal app.
- **Development**: VS Code, Git, Bun, Python with uv, GitHub Desktop, Podman Desktop, docker-compose, nixfmt, and direnv with nix-direnv.
- **Productivity**: Google Chrome, LibreOffice, Obsidian, Inkscape, GIMP and VLC.
- **Containers**: Podman, with `dockerCompat` and `dockerSocket` enabled.
- **System**: nix-ld and AppImage support.
- **SSH**: `SSH_AUTH_SOCK` points at `~/.bitwarden-ssh-agent.sock`, and the Bitwarden desktop app is installed.
- **VPN**: `devWorkstation.enableVpn`, off by default, adds the NetworkManager VPN plugins.
- **Remote access**: the Tailscale daemon, on by default. See [Remote access](docs/remote-access.md).
- **Noctalia plugins**: the workstation's own, in `noctalia-plugins/`, linked at `/run/current-system/sw/share/noctalia-plugins`. Today that is the [meeting recorder](docs/rakazo.md#turn-on-meeting-recording) bar button, installed when meeting recording is on.
- **Rakazo**: the desktop app, command-line client and Beeper connector from rakazo-nix, off until a host turns them on. See [Rakazo on a workstation](docs/rakazo.md).
- **File sync**: the rclone-nix module is imported, and `rclone` is installed.
- **Secrets**: agenix is imported, and its CLI is installed.
- **AutoCraft**: an [AutoCraft Task Runner](https://github.com/Avunu/autocraft-nix#the-task-runner-nixosmodulestask-runner-servicesautocraft-task-runner) for the primary user, on by default on x86_64 (`devWorkstation.autocraftTaskRunner`). It runs AutoCraft's model calls under the user's own Claude Code login, in a sandbox, and stays stopped until the user logs it in once: `autocraft login <server-url> --runner`, approved on the dashboard's Connect page, then `autocraft harness claude --config-dir`, `autocraft doctor` and `systemctl --user start autocraft-task-runner`.
- **Nix**: Determinate Nix, with `determinate-nixd` as the daemon. See [Determinate Nix](#determinate-nix).

## Determinate Nix

The module imports Determinate's NixOS module, so every machine runs [Determinate Nix](https://docs.determinate.systems/determinate-nix/) with `determinate-nixd` as its daemon. The flake's `nixConfig` in `flake.nix`, and the one that `lib.mkHost` writes into each new host repository, add `https://install.determinate.systems` as an extra substituter with its trusted key. The module's own substituter is `https://cache.numtide.com`, for the llm-agents packages. Unless an answer is already saved, Nix asks about each of the flake's two settings, and then whether to remember the answer permanently; `--accept-flake-config` allows them up front. On a machine not yet on Determinate Nix, run the first switch by hand with the same two settings as `--option` flags; the daily `system-upgrade` passes neither. The steps are in [Keep a machine in sync](docs/keep-in-sync.md#the-first-switch-to-determinate-nix).

## Documentation

- The [documentation index](docs/README.md) lists the pages in `docs/`.
- [Getting started](docs/getting-started.md) lists what you need and the three paths a machine can take.

## Repository layout

| Path | Contents |
| --- | --- |
| `flake.nix` | The `devWorkstation` module, `lib.mkHost`, the installer artifacts and the `nix run` apps |
| `flake.lock` | The pinned versions of the flake inputs |
| `global-npm-tools/` | npm manifests for the `globalNpmTools` package in `flake.nix`. The package is defined there but not installed |
| `noctalia-plugins/` | The workstation's Noctalia plugins, one directory each |
| `scripts/` | The `update-flake` and `update-repos` commands, installed by the `devWorkstation` module. See [Development](#development) |
| `logo.svg`, `logo.png` | `logo.svg` is the distributor icon. `logo.png` is set as `boot.plymouth.logo`. The NixOS Plymouth module reads it only when Plymouth is enabled, and nixos-micro-desktop enables Plymouth by default when `microDesktop.bootSplash` is `plymouth`. This flake sets `bootvine`, so Plymouth is off |
| `docs/` | The documentation pages, linked above |
| `.github/` | `dependabot.yml`, which sets weekly Dependabot updates for the flake inputs, GitHub Actions and `global-npm-tools/` |
| `.envrc` | `use flake`: direnv loads the development shell |
| `.gitignore` | Ignores `.direnv`, `result` and `result-*`, `node_modules` and `installer` |
| `.vscode/mcp.json` | Registers the `nixos` MCP server, which runs `mcp-nixos`, for VS Code |
| `LICENSE` | The MIT license |
| `readme.md` | This file |

## Development

`nix develop`, or direnv with `.envrc`, opens a shell with `mcp-nixos`.

Every machine built from this flake also has two commands on its `PATH`, from `scripts/`:

- `update-flake`, run in any flake project, runs `nix flake update` and commits `flake.lock` as `chore: update flake`, then pushes. `-m MESSAGE` changes the commit message and `--no-push` stops after the commit. It refuses to start with uncommitted changes. If the branch has diverged from its upstream, its local commits are rebased onto it. A conflict in `flake.lock` keeps upstream's copy, because the lock is regenerated anyway. Any other conflict aborts the rebase and leaves the branch as it was. A rejected push is retried once.
- `update-repos`, run in any directory, fetches and fast-forwards every clean repository beneath it, skipping dirty ones and any inside `node_modules`, `.venv` or `.devenv`.

## License

MIT. See [LICENSE](LICENSE).
