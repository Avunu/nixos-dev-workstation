---
description: Reference for the flake outputs of a host repository, the commands behind them, and the environment variables the installer reads.
order: 8
---

# Outputs and variables

A host repository's flake exports these outputs, which come from `lib.mkHost`. They are for `x86_64-linux` only: `lib.mkHost` builds them for its `system` argument, which defaults to `x86_64-linux`, and the repository's flake doesn't change it.

| Output | What it is for |
| --- | --- |
| `nixosConfigurations.default` | The configuration the machine tracks. CI evaluates it. |
| `nixosConfigurations.<HOST_NAME>` | The same system, under the machine's host name. |
| `nixosConfigurations.install` | The system that the unattended ISO and `nix run .#deploy` install, and the same system as `default`. |
| `nixosModules` | The host's NixOS modules. |
| `packages.x86_64-linux.installerIso` | The unattended ISO. Build it with `--impure` inside `nix develop`, so that it carries the machine identity. |
| `apps` | `default` runs the wizard, `deploy` runs a network install, and `configure` answers the install questions. |
| `apps.install` | A menu separate from the wizard's. Its first choice is the unattended ISO. For a network install, it prints the `deploy` command instead of running it. In a host repository, the wizard (`apps.default`) opens its own menu, whose first choice is the network install. Enter on that choice asks for a target address, then asks you to confirm the wipe, which defaults to Yes. |
| `devShells.default` | The shell for editing secrets. On entry it decrypts the machine identity into `agenix__key`, and it provides `agenix`. |

## Commands

```bash
nix run .                                    # the wizard
nix run .#deploy -- root@<TARGET_ADDRESS>    # network install
nix build --impure .#installerIso            # unattended ISO, written to ./result/iso/
nix develop                                  # the shell for editing secrets
```

The wizard and `nix run .#install` add `--impure` to the ISO build, and they decrypt the machine identity themselves. By hand, build from `nix develop` with `--impure`, as shown above. If the shell prints `could not decrypt secrets/key.age`, the `--impure` build stops with `required installer asset(s) not resolved` and produces no ISO. A build without `--impure` still finishes, but the ISO then has no machine identity, and the installer stops at boot and opens a root shell before it erases the disk.

## Environment variables

The table lists the variables that the commands of a host repository and its bootstrap read. The guided installer and the other scripts also read variables, such as `IH_STORE_PATHS`, `IH_PRE_INSTALL`, `IH_ANSWERS` and `IH_ASSETS_DIR`. They are not listed here.

| Variable | Read by | Meaning |
| --- | --- | --- |
| `IH_FLAKE_REF` | the wizard, `nix run .#install` and `nix run .#deploy` | The flake the apps build, when it is set. When it is not set, they use the current directory if it has a `flake.nix`, and otherwise the flake that shipped the app. |
| `IH_AGE_IDENTITY` | the wizard, `nix run .#install` and `nix run .#deploy`, before they build or deploy | A colon-separated list of identity files to try for the `ageFile` assets, such as `~/.ssh/id_ed25519`. `secrets/key.age` is not an identity: it is the encrypted asset that the identity decrypts. When it is set, it replaces the project's own identities and the search of `~/.ssh` keys. The build itself does not read it. |
| `AGENIX_IDENTITY` | the development shell | An identity file that the shell tries first, before the `~/.ssh` keys. |
| `IH_REPO_OWNER` | the bootstrap | Answers the owner question. |
| `IH_REPO_NAME` | the bootstrap | Answers the repository name question. |
| `IH_REPO_PUBLIC` | the bootstrap | `1` creates a public repository. The default is private. |
| `IH_GITHUB_TOKEN` | the bootstrap | The read-only token for a private repository. The bootstrap uses it instead of asking. Don't commit it, and don't leave it in a shared shell history. |
| `IH_UPSTREAM` | the bootstrap | The flake reference that the new repository takes the project from. Defaults to the `upstream` argument that the project passes to `lib.mkHost`. Set it to point a trial run at a checkout, such as a `path:` URL. |
| `IH_NONINTERACTIVE` | the bootstrap, the unattended ISO script, and the guided installer | In the bootstrap, it takes every default: it asks no owner, repository name or visibility question, and it asks for no token. The defaults are the suggested owner (or your `gh` login), the directory name, and a private repository. Without `IH_GITHUB_TOKEN`, no token is stored. The repository is not published: the commit is kept, and the bootstrap prints the command to publish it. The settings questionnaire still prompts on the terminal when `installer/devWorkstation-settings.json` is missing, so an unattended bootstrap needs that file written first. In the unattended ISO script, it is for automated tests: a missing identity no longer stops the install, and a failure exits instead of opening a root shell. In the guided installer, which a host repository does not build by default, it takes the disk from `IH_DISK_DEVICE` instead of asking, and skips the wipe confirmation. |
| `IH_HOST_ATTR` | `nix run .#deploy` | The flake attribute to install. `deploy.sh` defaults it to `install`, but the app sets it to the project's host attribute before the script runs, so a value set in your shell has no effect. |
| `IH_ASSUME_YES` | network installs | `1` skips the wipe confirmation, which otherwise answers Yes when Enter is pressed. Use it only after you have checked the target. |
