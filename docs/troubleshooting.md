---
description: Symptoms you may meet while installing or keeping a host repository, with the cause and the page that fixes each one.
order: 10
---

# Troubleshooting

Each entry names the symptom, its cause, and the page that has the fix.

## The bootstrap says the directory is not empty

The directory holds files besides `installer/`, `result`, `.git` and `.direnv`. Start again in a new, empty directory. See [Install a new host](install-new-host.md#1-start-in-an-empty-directory).

## The bootstrap says there is no SSH key to encrypt to

No `id_*` key in `~/.ssh`, such as `id_ed25519`, has both its private key and its `.pub` file of type `ssh-ed25519` or `ssh-rsa`. Create one with `ssh-keygen -t ed25519`, and then run the wizard again in the same directory. The bootstrap writes nothing tracked into the repository before this check.

## Publishing failed, or the bootstrap says `gh` is not logged in

The repository is committed locally. If `gh` is not logged in, run `gh auth login` first. Then publish it from the repository directory, with `--public` for a public repository:

```bash
gh repo create <OWNER>/<REPO> --private --source . --push
```

If the repository already exists, because an earlier attempt created it and its push failed, run `git push -u origin main` from the repository directory instead.

See [Install a new host](install-new-host.md#4-let-the-bootstrap-write-and-publish-the-repository).

## The bootstrap stops with a Git error after it writes files

Git needs `user.name` and `user.email` set for its commit. Set both, and then start again in a new, empty directory, because the files were already written. See [Getting started](getting-started.md#before-you-start).

## The install menu exited right after the bootstrap

You left the install menu, which is expected when you add the token first. Continue with [Install a new host](install-new-host.md#5-add-the-token-before-installing), and run `nix run .` again when you are ready.

## The development shell can't decrypt the identity

Your key is not a recipient of `secrets/key.age`, or `AGENIX_IDENTITY` points at a file that is not the right key. Ask an operator to add your key. See [Secrets](secrets.md#add-an-operator).

## The wizard asks you for the machine identity

None of your SSH keys is a recipient, or you ran the wizard outside the clone. Run it from inside the clone. If that doesn't help, ask an operator to add your key. See [Install from a host](install-from-host.md#run-the-wizard-from-inside-the-clone).

## A build can't find a secret or the token

The file is not tracked by Git, and flakes see only tracked files. Run `git add` on the file, and then build again. See [Getting started](getting-started.md#two-rules-for-every-repository).

## Evaluation fails on the host name

A `hostName` that does not match the rule stops evaluation. It must be 1 to 63 lowercase letters, digits and hyphens, not starting or ending with a hyphen. The error looks like this:

```text
error: A definition for option `devWorkstation.hostName' is not of type `string matching the pattern [a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'. Definition values:
- In `/nix/store/<HASH>-source/host.nix': "Bad_Host"
```

The `In` line does not always name the file to edit: for a value in `devWorkstation-settings.json`, it can name another file. Look for `hostName` in `devWorkstation-settings.json` and in `host.nix`. Change it to a valid name, stage the file with `git add`, and run the check again. See [Settings](settings.md#keys) and [Push a change](keep-in-sync.md#push-a-change).

A `hostname` key in lowercase is a different error. The bootstrap in Avunu/nixos-install-helper, at the revision that the workstation's `flake.lock` pins (45c4593), reads it as a fallback for the host name and moves the settings file into the repository unchanged, so the key can reach `devWorkstation-settings.json`. Evaluation then fails with ``The option `devWorkstation.hostname' does not exist.`` Nix may add a line that suggests `devWorkstation.hostName`. Rename the key to `hostName`.

## Upgrades don't run

The run was skipped, or it is still waiting. A run is skipped when, before its wait, less than 25% of the machine's memory is available, or, after the wait, when a network device reports a metered connection; the journal names the check that stopped it. The defaults are 25% and 20 minutes. After a boot or a resume, a run waits until the machine has been awake for 20 minutes. A skipped run is not retried until the next day. A run that fails, rather than being skipped, is retried two minutes after the failure, until a retry is skipped by a check or succeeds. Manual starts and skipped runs count toward the unit's start limit of five starts in five minutes, so enough of them in that window reach it. Then `systemctl start` is refused until five minutes have passed, or until you run `sudo systemctl reset-failed system-upgrade`. Start the upgrade by hand with `sudo systemctl start system-upgrade`. The command waits until the run ends or is skipped, including the wait, so check the journal from a second terminal, or add `--no-block` to the command. A manual start obeys the same checks, so it is skipped too while they fail (see [Keep a machine in sync](keep-in-sync.md#when-the-machine-upgrades)). See [Keep a machine in sync](keep-in-sync.md#apply-now).

## Upgrades fail to fetch the repository

The token is missing, has expired, or is limited to the wrong repository. See [Read-only token](rotate-token.md#check-the-token).

## An ISO build uses settings you didn't expect

A copy of the settings in `installer/` overrides the repository's file for the unattended ISO that the wizard or `nix run .#install` builds, and for `nix run .#deploy`. `nix run .#configure` only writes that copy and builds nothing. A hand-run `nix build --impure` does not use it. A machine installed this way takes the repository's values at its first upgrade. Delete the `installer/` folder, and then run the wizard or `nix run .#deploy` again. See [Settings](settings.md).

## SSH password login is refused

Remote login accepts keys only. Use a key that is listed in `sshKeys`. The initial password works at the console. See [Install from a host](install-from-host.md#after-the-install).

## An unattended ISO erased a disk

The ISO erases the disk named in `diskDevice` when it installs, and that is by design. It keeps the disk it was built with, so check `diskDevice` in the settings, and any copy in `installer/`, before you build or boot the stick. After the stick boots, the installer shows the disk and says that all data on it will be wiped. It looks for a bootloader only on the partitions labelled `ESP` and `boot`, on any disk, one partition per label. If another attached disk has a partition with the same label, the probe may check that one instead, so detach other disks before you boot the stick. It counts a partition as holding one only when it finds `EFI/systemd/systemd-bootx64.efi` or `EFI/BOOT/BOOTX64.EFI`, or a `loader/` or `grub/` directory, at the top of that partition. A GRUB install that keeps its loader only under `EFI/<vendor>/` counts as holding none, so if `diskDevice` names that disk, it is erased after the countdown. A legacy GRUB install whose `grub/` directory is at the top of a partition labelled `boot` is found. A partition it cannot mount counts as holding none, and a bootloader anywhere else is never seen. Its prompt names `diskDevice` even when the bootloader it found is on another disk. If it finds no bootloader, it counts down 10 seconds and installs, unless you press Ctrl+C during the countdown or the ISO lacks something the install needs. Pressing Enter, or submitting any line, installs at once. If it finds one, it waits 10 seconds for Enter, and it erases the disk only if you press Enter, or submit any line, and the ISO has everything the install needs. See [Install from a host](install-from-host.md#unattended-iso).

## A dependency update stays open

The `eval` job failed, so the `merge-dependabot` job didn't run. Open the failed run to see why, fix the configuration or the input, and push the fix to the pull request's branch. `eval` runs again on the push, but `merge-dependabot` runs only when Dependabot triggers the run, so merge the pull request yourself once `eval` passes. See [Keep a machine in sync](keep-in-sync.md#update-the-inputs).
