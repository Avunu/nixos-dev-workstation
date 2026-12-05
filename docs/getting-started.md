---
description: What you need before you install a machine from a host repository, and which of the three paths fits your machine.
order: 1
---

# Getting started

A machine is installed from its host repository, and it follows that repository afterwards. Three paths cover how a machine and its repository relate:

- **Install to a repository.** The machine has no repository yet. You create one and install the machine from it. Go to [Install a new host](install-new-host.md).
- **Install from a repository.** The repository exists. You install the machine from it, on new hardware or over an existing installation. Go to [Install from a host](install-from-host.md).
- **Stay in sync by tracking.** The installed machine follows its repository. You push a change, and the machine applies it on its next upgrade. Go to [Keep a machine in sync](keep-in-sync.md).

## Before you start

On the workstation you install from:

- An `x86_64-linux` machine. The workstation flake provides its `nix run` apps for that system only.
- Nix, with flakes and the `nix` command. Determinate Nix has both stable. Upstream Nix needs the `nix-command` and `flakes` experimental features enabled.
- `git`, with `user.name` and `user.email` set. The bootstrap makes a commit.
- `gh`, logged in with `gh auth login`, to create or clone a GitHub repository.
- An `id_*` key in `~/.ssh`, such as `id_ed25519`, with its `.pub` file. The key type must be `ssh-ed25519` or `ssh-rsa`. The machine's secrets are encrypted to a list of SSH keys, and your key must be on that list to decrypt them.

Run the wizard as your own user, not with `sudo`. It looks for your SSH keys and your `gh` login in your home directory.

On the machine you install:

- For a network install, Linux that you can reach over SSH as `root`, or as a user with `sudo`. Passwordless `sudo` is the safe choice, because nixos-anywhere can't always answer a sudo password prompt. Unless you boot it into a NixOS installer image first, or give nixos-anywhere your own kexec image, the machine must be x86-64 Linux with kexec support. Where kexec is used, the machine needs at least 1 GB of RAM, not counting swap. It must be reachable over the public internet or a local network, and not over Wi-Fi, because nixos-anywhere does not support Wi-Fi networks.
- For an unattended ISO, a computer that boots from USB.

> [!WARNING]
> Installing erases the disk. A network install and an unattended ISO both wipe the disk named in `diskDevice`. Check the target before you confirm.

## Two rules for every repository

- **Add every new file to Git.** Flakes see only the files that Git tracks, so run `git add` on a new file before you run a `nix` command. Edits to files that Git already tracks are picked up without staging when you run the flake from its folder (`.`). In a flake, Nix 2.28 or later reports reading an untracked file as a `not tracked by Git` error, `builtins.pathExists` returns false for it, and a directory that already holds tracked files is listed or copied without its untracked files, with no error.
- **Use one repository per machine.** The repository holds the machine's identity and its settings. A second machine needs its own repository.

The wizard is interactive, so run it in a terminal. `IH_NONINTERACTIVE`, in [Outputs and variables](outputs.md), makes the bootstrap take every default except publishing, which it skips. It asks no owner, name or visibility question, and does not ask for a token. The settings questionnaire still runs when there is no settings file, and the wizard's menus still ask, because neither the questionnaire nor the wizard checks `IH_NONINTERACTIVE`.
