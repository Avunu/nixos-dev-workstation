---
description: What the NixOS development workstation is, how each machine is tied to a private host repository, and where to start.
---

# NixOS development workstation

The workstation is a NixOS module, `devWorkstation`. It sets up a desktop, development tools, container tooling and direnv, the same way on every machine that uses it.

Each machine also has its own host repository, private by default. The repository holds the machine's settings, its extra configuration and its encrypted secrets. The machine tracks the repository, so a change pushed to the repository's default branch reaches the machine on its next upgrade. You normally change nothing on the machine itself.

## Terms

- **Workstation module.** The `devWorkstation` module and `lib.mkHost`, published in [the workstation repository](https://github.com/Avunu/nixos-dev-workstation).
- **Host repository.** A Git repository, private by default, with a flake for one machine. Its flake calls `lib.mkHost` with the repository's own address.
- **Machine identity.** An age key that the machine uses to decrypt its secrets. The machine keeps it at `/etc/agenix/key`, and the host repository keeps it encrypted.

## Start here

- [Getting started](getting-started.md): What you need before you install a machine from a host repository, and which of the three paths fits your machine.
- [Install a new host](install-new-host.md): Create a host repository for a machine that has none, publish it to GitHub, add its token, and install the machine from it.
- [Install from a host](install-from-host.md): Install or reinstall a machine from its existing host repository, over the network or from an unattended ISO.
- [Keep a machine in sync](keep-in-sync.md): How an installed machine follows its host repository, how to push a change and apply it now, and how to make the first switch to Determinate Nix.
- [Remote access](remote-access.md): Reach a workstation from another device with Tailscale and SSH, and turn Tailscale off on a machine that should not have it.

## Reference

- [Secrets](secrets.md): How the machine identity and the encrypted secrets in a host repository work, and how to edit them or change who can decrypt them.
- [Read-only token](rotate-token.md): Add a read-only GitHub token to a host repository, rotate it, and get a machine without one back into sync.
- [Settings](settings.md): Reference for the devWorkstation settings in a host repository, with the type, default and meaning of each key.
- [Outputs and variables](outputs.md): Reference for the flake outputs of a host repository, the commands behind them, and the environment variables the installer reads.
- [Rakazo on a workstation](rakazo.md): Turn on the Rakazo desktop app, command-line client, Beeper connector and meeting recording from a host repository.
- [Troubleshooting](troubleshooting.md): Symptoms you may meet while installing or keeping a host repository, with the cause and the page that fixes each one.

## Scope

These pages cover NixOS machines. They don't cover macOS or WSL. The older scripts this repository used to ship have been removed. These pages describe the layout that the current wizard creates.
