---
description: Create a host repository for a machine that has none, publish it to GitHub, add its token, and install the machine from it.
order: 2
---

# Install a new host

Use this when a machine has no host repository yet. The wizard asks the install questions and creates the repository in the directory you start it in. It can publish the repository to GitHub. You then add the read-only token and install the machine from the repository.

## 1. Start in an empty directory

The directory name becomes the default repository name, so name it for the machine:

```bash
mkdir host-<HOST>
cd host-<HOST>
```

The bootstrap refuses a directory that holds anything besides `installer/`, `result`, `.git` or `.direnv`.

## 2. Answer the install questions

Run the wizard in the empty directory, not in a checkout of the workstation repository. The wizard offers to create a repository only in a directory that does not have a `flake.nix` yet:

```bash
nix run github:Avunu/nixos-dev-workstation
```

Nix asks whether to allow each of the workstation flake's two `nixConfig` settings, `extra-substituters` and `extra-trusted-public-keys`. The default is No, so type a single `y` (or `Y`) to allow each one (`yes` counts as No). After each answer, Nix asks whether to mark that answer permanently, and that default is also No. The save answer, what it covers and how to undo it are in [Install from a host](install-from-host.md#run-the-wizard-from-inside-the-clone). If you decline, Nix does not use the Determinate cache, so on a machine that is not yet running Determinate Nix, the first installer or host build may compile Nix itself. Nix asks only when stderr is a terminal. Upstream Nix also asks when `FORCE_COLOR` or `CLICOLOR_FORCE` is set, and it counts a terminal only when `TERM` is not `dumb`. `NO_COLOR` or `NOCOLOR` turns its question off, even on a terminal or with `FORCE_COLOR` set. Where it cannot ask, it refuses each setting that has no saved answer, with an `ignoring untrusted flake configuration setting` warning, and saves nothing. Unless you marked the answers permanently, the same questions come back at later `nix` commands that use the repository's flake, such as `nix develop`, `nix build` and `nix run .`, and during the bootstrap. To skip them for one command that you run yourself, pass `--accept-flake-config` to that command. The flag covers only that command, and the wizard's own commands do not get it, so the bootstrap's prompts must be answered or saved.

The wizard asks for every setting in [Settings](settings.md) and writes the answers to `installer/devWorkstation-settings.json`. In the installer helper version that this workstation pins, the `diskDevice` question is a text field, not a list of disks. It starts with `/dev/nvme0n1`, the workstation's default, and Enter keeps that value. Type the target's disk instead, preferably by its `/dev/disk/by-id/` path, and check it before any install, because the install erases that disk on the target. Enter `sshKeys` as public keys only, never a private key. The prompt starts empty and takes one key per line: press Ctrl+J to start a new line, and press Enter to finish. Press Enter only after the last key, and don't type ahead: a key typed right after Enter can end up on the last key line and corrupt it. Check the list on screen before you press Enter. Every key you list can log in to the machine over SSH, as the user and as `root`, with a key only. Password SSH login is off, so a key you leave out cannot log in over SSH, unless someone added it by hand to `~/.ssh/authorized_keys`. The bootstrap does not add your key, so list your own public key there if you want to log in with it. To add a key later, add it to the `sshKeys` list in `devWorkstation-settings.json` in the repository, then stage, commit and push it. The machine applies the change on its next upgrade. That lets the key log in. To let its owner decrypt the secrets too, add the key to the admins in `secrets.nix`, then run `agenix -r -i ~/.ssh/<KEY>` in `nix develop`.

> [!WARNING]
> Don't enter a real password for `initialPassword`. The prompt starts with the value `password`. The bootstrap commits the settings file in plain text, and NixOS writes the password into the system configuration. Enter a throwaway value, and change it at the first login.

## 3. Answer the bootstrap questions

When the install questions are done, the wizard asks whether to create a GitHub-managed repository here. Choose **Create a GitHub-managed repository here**. Enter selects it, because it is listed first. The other choice, **Continue without one**, builds from the generic template and creates no repository.

Then the bootstrap asks:

- **Owner.** The user or organization that owns the repository. The prompt starts with the owner this workstation suggests. Replace it with your own GitHub user or organization.
- **Repository name.** It starts with the directory name.
- **Private repository.** Yes by default. Keep it private. A public repository publishes the settings file, including any `initialPassword` you entered.
- **Recipients.** The bootstrap encrypts the machine's secrets to the keys in `sshKeys` and to the workstation's standing admin keys. If none of those keys has its private key on this machine, it also encrypts to one of your keys: your only SSH key, or, when you have several, one you choose from a list. Enter selects the first key listed. If it uses one of your keys this way, that key is also listed as an admin in `secrets.nix`, so it can decrypt the repository's secrets from then on. If `~/.ssh` has no key with its private half, the bootstrap stops (see [Troubleshooting](troubleshooting.md#the-bootstrap-says-there-is-no-ssh-key-to-encrypt-to)). [Secrets](secrets.md) explains who can decrypt what.
- **Read-only token.** Asked only for a private repository. The prompt is masked and starts empty, and an empty answer skips it. Leave it empty now. The text above the prompt says to give the token access to the repository once it exists, and this one does not exist yet. You add the token in step 5.

## 4. Let the bootstrap write and publish the repository

The bootstrap writes the repository and makes its first commit. Then it asks whether to create the GitHub repository and push it.

> [!WARNING]
> That question starts with Yes, so Enter creates the repository on GitHub and pushes the commit, if `gh` is logged in. Read the prompt: it says whether the repository is public or private, as you chose in step 3. The commit holds `devWorkstation-settings.json` in plain text, and the file can hold an `initialPassword` and `sshKeys`. Answering no keeps the repository off GitHub. A yes doesn't guarantee a push either: nothing is pushed when `gh` is not logged in or the create fails, and a push can also fail after the create succeeds, so check the result rather than your answer. The commit already exists locally, and the wizard runs `nix run .` whatever you answer. That copies the repository's tracked files, this settings file included, into the world-readable `/nix/store`, and then shows the install menu. So keep a real password out of this file (see the warning in step 2). Check the file before you answer. If it holds a real password anyway, press Esc to leave the menu (see step 5), and treat that password as exposed: change it after the install with `passwd`. If anything was installed from the uncorrected commit, the value also stays in that system's store, in every generation built from it, including the current one, until you rebuild without it and delete the older generations; see [Keep sensitive values out of the repository](secrets.md#keep-sensitive-values-out-of-the-repository). Before you amend, note the commit's ID with `git rev-parse HEAD`. Then correct the file, run `git add devWorkstation-settings.json`, and run `git commit --amend --no-edit`. A second commit would keep the old value in the history. Next, check whether that old commit reached GitHub with `git ls-remote --branches origin main`. If it prints a line with that ID, it did. If it prints a line with another ID, another commit is on `main`, so open the repository on GitHub before you go on. If it prints nothing, or fails because there is no `origin` remote, it did not. Any other error proves nothing, so open the repository on GitHub and look at its `main` branch before you go on. If the commit did not reach GitHub, remove the old commit from this clone now with `git reflog expire --expire=now --all && git gc --prune=now`. If it did, amending it locally doesn't change that copy, and the next `git push` will be rejected, so push the amended commit with `git push --force-with-lease`. Forks and caches may still hold the old commit. Then run `git reflog expire --expire=now --all && git gc --prune=now`: the push leaves a reflog entry for `origin/main` that still reaches the old commit, so the cleanup has to come after it. Once you have left the wizard, run `sudo nix-collect-garbage` to remove the store copy, unless another profile or result still refers to it.

The repository contains:

| Path | What it holds |
| --- | --- |
| `flake.nix` | one `lib.mkHost` call, with the repository's address |
| `devWorkstation-settings.json` | your answers |
| `host.nix` | anything else for this machine, such as extra packages |
| `secrets.nix` | who can decrypt each secret |
| `secrets/key.age` | the machine's identity, encrypted to the recipients |
| `secrets/github-token.age` | the token, only if you gave one |
| `.github/workflows/eval.yml` | CI that evaluates the configuration and merges dependency updates |
| `.github/dependabot.yml` | weekly dependency updates |
| `flake.lock`, `README.md`, `.envrc`, `.gitignore` | the lock file, notes, direnv setup and ignore rules |

If you declined to publish, or publishing failed, the commit still exists locally. To publish it later, run this from the repository directory (use `--public` for a public repository):

```bash
gh repo create <OWNER>/<REPO> --private --source . --push
```

If an earlier attempt created the GitHub repository and only the push failed, the command fails because the name is taken. Then run `git push -u origin main` from the repository directory instead.

Until the repository exists on GitHub, the installed machine can't upgrade itself.

## 5. Add the token before installing

For a private repository, add the token now. A machine can't fetch its own private repository without it, so an installed machine without a token can't upgrade.

Right after the bootstrap, the wizard offers its install menu, whose first choice is Network install. Leave the menu without choosing, with Esc or Ctrl+C. The wizard exits without installing.

> [!WARNING]
> Don't press Enter at this menu. Enter selects its first choice, Network install, which asks for a target address and later asks you to confirm the wipe. That confirmation defaults to Yes.

If you did not publish in step 4, publish the repository first, with the `gh repo create` command from step 4 (if the repository already exists, run `git push -u origin main` instead). That command creates the GitHub repository, adds it as the `origin` remote and pushes the commit, and the `git push` below needs that remote. The token's access to the repository can only be given once it exists, as step 3 describes.

Then, in the repository directory, add the token:

```bash
nix develop
agenix -e secrets/github-token.age -i ~/.ssh/<KEY>
```

Paste the line `access-tokens = github.com=<TOKEN>`, save it, and then commit and push:

```bash
git add secrets/github-token.age
git commit -m "chore: add read-only token"
git push
```

[Read-only token](rotate-token.md) has the token's settings and the other ways to add or rotate it.

## 6. Install the machine

Run the wizard again, from inside the repository:

```bash
nix run .
```

The wizard offers two ways to install. A host repository doesn't offer a guided ISO.

- **Network install** installs over SSH to a machine that is already running Linux. The SSH login must be `root`, or a user with `sudo`. Passwordless `sudo` is the safe choice, because nixos-anywhere can't always answer a sudo password prompt. See [Install from a host](install-from-host.md#network-install).
- **Unattended ISO** builds an ISO with the machine identity inside, and can write it to a USB stick. The USB write asks first, and its default is No. The ISO erases the disk named in `diskDevice` when it installs, and it keeps the disk it was built with, so set `diskDevice` before you build it. It looks for a bootloader only on the partitions labelled `ESP` and `boot`, on any disk, one partition per label: if another attached disk has a partition with the same label, it may check that one instead, so detach the other disks before you boot the stick. It counts a partition as holding one only when it finds `EFI/systemd/systemd-bootx64.efi` or `EFI/BOOT/BOOTX64.EFI`, or a `loader/` or `grub/` directory, at the top of that partition. A partition it cannot mount counts as holding none, and a bootloader anywhere else is not seen. If it finds a bootloader, it waits 10 seconds for Enter, and Enter, or any line you submit, erases `diskDevice` and installs, unless the ISO lacks something the install needs. With no input it leaves the disk alone. If it finds none, it counts down 10 seconds and then installs, unless you press Ctrl+C during the countdown or the ISO lacks something the install needs. Pressing Enter, or submitting any line, installs at once. If an asset the install needs is missing, or the offline check fails, the installer stops before it wipes anything and opens a root shell on the console. If the ISO has no `diskDevice`, or the disk it names is not on the machine, it exits before the prompts, with no shell. The warning at the top of [Install from a host](install-from-host.md) lists the same loader files.

> [!WARNING]
> A network install asks you to confirm before it wipes anything. The question ends with "This WIPES its disks." Its default is Yes, so Enter erases the disk named in `diskDevice` on the target. Check the target address and the `diskDevice` value in `devWorkstation-settings.json` before you press Enter.

## 7. After the install

Remove the install media and reboot. Log in at the console with the username and the initial password, then change the password:

```bash
passwd
```

Over SSH, log in with a key that you listed in `sshKeys`. Password login is off. Next, read [Keep a machine in sync](keep-in-sync.md).

> [!TIP]
> To let another person log in after the install, add their public key to `sshKeys` in `devWorkstation-settings.json`, then commit and push. The machine applies it on its next upgrade. To let them decrypt the secrets too, also add their key to the admins in `secrets.nix` and run `agenix -r -i ~/.ssh/<KEY>`, as described in [Secrets](secrets.md#add-an-operator). The bootstrap encrypts the secrets, when it runs and before the install, to the `sshKeys` keys and the standing admin keys, as far as they are `ssh-ed25519` or `ssh-rsa` keys, and to one of your own keys if none of those is on this machine (see Recipients in step 3). A key of another type can log in but cannot decrypt the secrets. A key that is only to log in needs no `agenix -r` step. A key that is also to decrypt secrets does, as above, run in `nix develop`. The bootstrap does not add your key to `sshKeys`.
