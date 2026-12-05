---
description: How the machine identity and the encrypted secrets in a host repository work, and how to edit them or change who can decrypt them.
order: 5
---

# Secrets

A host repository keeps its secrets in `secrets/`, each encrypted with [agenix](https://github.com/ryantm/agenix). The development shell provides [ragenix](https://github.com/yaxitech/ragenix), a drop-in replacement for agenix. Its binary is also installed as `agenix`, and the commands below use that name. The repository holds two kinds: the machine's identity, and the secrets that the machine itself reads, such as the read-only token.

## The machine identity

`secrets/key.age` holds the machine's age key. The bootstrap generates the key and encrypts it to the operators. Every install writes the key to `/etc/agenix/key` on the machine, owned by root with mode `0400`.

The machine decrypts its secrets with this identity first, and then with its SSH host keys. A reinstall reuses the same identity, so the secrets decrypt without re-keying.

## Who can decrypt

The recipients are the keys in the `admins` list of `secrets.nix`. They are:

- the keys in `sshKeys` in the settings, as they were when the repository was created,
- the workstation's standing admin keys, which every new repository includes, and
- one of your keys, when none of the others is on the machine.

> [!WARNING]
> The standing admin keys can decrypt the identity of every host created from this project, because each identity is encrypted to them. Anyone who holds one of those keys can read the secrets of every host created from this project. Treat that list as a trust boundary.

## Edit a secret

In the host repository, enter the development shell (the workstation's own shell has no `agenix`). It decrypts the machine identity into `agenix__key`, which the installs use:

```bash
nix develop
```

Then edit the secret with your SSH key:

```bash
agenix -e secrets/<NAME>.age -i ~/.ssh/<KEY>
```

`agenix -e` edits the file in your `$EDITOR`. Stage the file with `git add` before you evaluate or install.

After you change `secrets.nix`, re-encrypt every secret:

```bash
agenix -r -i ~/.ssh/<KEY>
```

## Add a secret

1. Declare the secret in `secrets.nix`, encrypted to the admins and to the machine:

   ```nix
   "secrets/<NAME>.age".publicKeys = admins ++ [ host ];
   ```

2. Create it with `agenix -e`, as described above.
3. Give the machine the file, in `host.nix`:

   ```nix
   age.secrets.<NAME>.file = ./secrets/<NAME>.age;
   ```

4. Stage, commit and push. Then apply the change, as described in [Apply now](keep-in-sync.md#apply-now).

## Add an operator

An existing operator does the following:

1. Adds the new operator's public key to the `admins` list in `secrets.nix`. The operator's key goes in `sshKeys` in `devWorkstation-settings.json` (see [Settings](settings.md)) too, if the operator should log in to the machine. That entry also lets the key log in as `root`, with a key only. The machine applies that change when it activates a configuration that includes it, at the next upgrade that runs, normally the next daily one. To include the operator in host repositories created later, also add the key to `adminKeys` in the workstation's `flake.nix`; that affects new repositories only.
2. In `nix develop`, runs `agenix -r -i ~/.ssh/<KEY>`, so that every secret is re-encrypted to the new list.
3. Stages `secrets.nix` and `secrets/` with `git add`, and `devWorkstation-settings.json` too if step 1 changed it, then commits and pushes.

The new operator can't decrypt anything until the re-encrypted files are pushed.

## Remove an operator or retire a machine

To remove an operator:

1. Take the key out of the `admins` list in `secrets.nix`, run `agenix -r -i ~/.ssh/<KEY>` in `nix develop`, stage the changed files with `git add`, and then commit and push.
2. If the key is also in `sshKeys` in `devWorkstation-settings.json`, remove that entry too, and commit and push. Keep at least one other key there: password login is off, so a machine with no key left in `sshKeys` has no SSH login, apart from keys added by hand, which are covered below, and a root key supplied through the `ssh.authorized_keys.root` system credential. The machine drops the `sshKeys` entry when it activates a configuration without it, which can happen even in a run that then reports a failed unit, so step 3 is how to confirm it. Until then the entry still lets the key log in, including as root. This step covers SSH only; the local console is not affected. Keys that someone added by hand to `~/.ssh/authorized_keys` for the user or for `root` are not in `sshKeys`, and sshd still reads those files, so check them on the machine and remove that key from them too.
3. To confirm the removal took effect, find a line ending in `unchanged at <REMOVAL_COMMIT>, skipping rebuild` in `journalctl -u system-upgrade.service`, where `<REMOVAL_COMMIT>` is the full 40-character ID of the commit that removed the entry (`git rev-parse <commit>` prints it). That line is printed only after the switch, in a later run that is not skipped. The run that switches prints no such line, so start the upgrade again if the first run only switched (see [Apply now](keep-in-sync.md#apply-now)). If the default branch has moved on, a line for a later commit counts too, provided that commit contains the removal commit (after `git fetch`, `git merge-base --is-ancestor <REMOVAL_COMMIT> <LATER_COMMIT>` must exit 0) and its `devWorkstation-settings.json` no longer lists the key. A skipped run proves nothing, and a timer run that a check skipped is not retried until the next daily run; start it by hand to retry sooner. The line also confirms only the `sshKeys` entry, not the keys added by hand in step 2, and if the switch fails, no line appears until a later run succeeds.
4. If the key is also a standing admin key, remove it from `adminKeys` in the workstation's `flake.nix` too. That affects new host repositories only. Each existing host repository still lists the key in its `secrets.nix`, so remove it from the `admins` list there, run `agenix -r -i ~/.ssh/<KEY>` in `nix develop`, stage and commit the files, and push (see [Who can decrypt](#who-can-decrypt)).

Removing a key doesn't revoke what that operator could already decrypt, and earlier commits still hold ciphertext that the operator could decrypt.

A removed operator who could decrypt `secrets/key.age` still holds the machine identity. The identity also decrypts the read-only token in `secrets/github-token.age`, if the repository has one, so rotating the token does not cut that operator off. Removing the key does not replace the identity. A removed operator who can still read the repository can also fetch new ciphertext, so remove their repository access too. See [Read-only token](rotate-token.md).

To retire a machine, destroy any ISO or USB stick made from its identity. Retiring the machine does not replace the identity, though: it stays in those images, in the Nix store of the machine that built each ISO until a garbage collection removes it, and on the machine's own disk at `/etc/agenix/key`.

This page does not document how to replace the machine identity or re-encrypt the host's secrets to a new identity. Neither the installer helper nor this workstation has a command for that.

## Keep sensitive values out of the repository

- The settings file is committed in plain text. Don't put a real password in it.
- NixOS writes `initialPassword` into the system configuration, which lives in the Nix store, and every user on the machine can read the store. Change the password after the first login. Changing `initialPassword` does not remove the old value from the store. It stays in every generation built from the file, including the current one, until you rebuild without it. Then `sudo nix-collect-garbage -d` deletes the older generations, including rollback generations, and keeps the current one. A `./result` link in a checkout is a garbage-collection root too, so remove that link first.
- An unattended ISO contains the identity, so treat it as a secret.
- An impure ISO build writes the decrypted machine identity into `/nix/store`, where every user can read it. After you flash the ISO, delete `./result` and run `sudo nix-collect-garbage`. The identity stays readable in `/nix/store` until a collection removes it, unless another profile or result still refers to it. Never copy or push the store.
