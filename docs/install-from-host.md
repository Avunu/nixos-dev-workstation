---
description: Install or reinstall a machine from its existing host repository, over the network or from an unattended ISO.
order: 3
---

# Install from a host

Use this to install a machine whose repository already exists: on new hardware, or over an installation that you want to replace. A reinstall reuses the machine's identity, so its secrets still decrypt, and no re-keying is needed.

> [!WARNING]
> Installing erases the disk named in `diskDevice` on the target. Check the target first. A network install asks you to confirm before it wipes the disk. An unattended ISO checks the partition labelled `ESP` and the one labelled `boot`, on whichever disks they are, not only the disk named in `diskDevice`. If several partitions share a label, it checks only one of them, so detach the other disks that carry the same label. It counts a partition as holding a bootloader only when it finds one of these at the top of that partition: `EFI/systemd/systemd-bootx64.efi`, `EFI/BOOT/BOOTX64.EFI`, or a `loader/` or `grub/` directory. A partition it cannot mount read-only counts as holding none. If it finds a bootloader, it waits 10 seconds for Enter, and Enter, or any line you submit, erases the disk and installs, unless the ISO lacks something the install needs; with no input, it leaves the disk alone. If it finds none, for example because no partition labelled `ESP` or `boot` holds one of those files, it counts down 10 seconds and then erases the disk named in `diskDevice` and installs, unless you press Ctrl+C during the countdown or the ISO lacks something the install needs. Pressing Enter, or submitting any line, installs at once (see [Unattended ISO](#unattended-iso)). The check is not a guarantee, so press Ctrl+C at the countdown if the target holds a system you need.

## Before you start

- A clone of the repository, made with your GitHub access:

  ```bash
  gh repo clone <OWNER>/<REPO>
  ```

- An `id_*` key in `~/.ssh`, with its `.pub` file of type `ssh-ed25519` or `ssh-rsa`, that is a recipient of the repository's secrets. Unless `IH_AGE_IDENTITY` is set, the wizard tries the identities that the project lists in `ageIdentities` first, if the repository's flake sets any (none does by default), and then these keys. If `IH_AGE_IDENTITY` is set, it replaces all of them. If none of your keys is a recipient, an operator can add yours. See [Secrets](secrets.md#add-an-operator). An identity file that is a recipient can also be named in `IH_AGE_IDENTITY`. See [Outputs and variables](outputs.md#environment-variables).
- For a network install, SSH access to the target as `root`, or as a user with `sudo`. Passwordless `sudo` is the safe choice, because nixos-anywhere can't always answer a sudo password prompt. After the install, root logs in with a key only, so for that login your key must be in the machine's `sshKeys`.

## Run the wizard from inside the clone

```bash
cd <REPO>
nix run .
```

Run it from inside the clone. Running it from a `github:` address, outside the clone, doesn't find the machine identity, because the wizard looks for `secrets/key.age` in the current directory.

Nix may ask whether to allow the flake's `nixConfig`, which sets an extra binary cache and its key. Nix reads that `nixConfig` from the repository's own `flake.nix`. In a repository made by the bootstrap, it has the same two values as the workstation's `nixConfig`: the substituter `https://install.determinate.systems` and the key `cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM=`. For each of the two values, Nix asks whether to allow it. Type `y` or `Y` to allow it. Any other answer is No, including a longer one such as `yes`, and Enter alone is No. After each answer, Nix asks whether to save it permanently, and that default is also No. Type `y` to save it in `trusted-settings.json` in Nix's data directory (`~/.local/share/nix` by default). Nix asks only when stderr is a terminal. Upstream Nix also asks when `FORCE_COLOR` or `CLICOLOR_FORCE` is set, and it counts a terminal only when `TERM` is not `dumb`. `NO_COLOR` or `NOCOLOR` turns its question off, even on a terminal or with `FORCE_COLOR` set. A saved answer is applied without a question, for that same setting and value, for that user on that machine. A saved No blocks that value until you remove its entry from that file. Where Nix cannot ask, it ignores each setting that has no saved answer, with an `ignoring untrusted flake configuration setting` warning, and saves nothing. Passing `--accept-flake-config` trusts both settings for that command, even over a saved No, so use it only when you mean to. The question can come back on another machine.

The wizard then does the following:

- It skips the install questions, because the settings are already in the repository.
- It decrypts `secrets/key.age` with an `id_*` key from `~/.ssh` that is a recipient. If it can't, a network install asks whether to provide the identity now (default: Yes), then asks you to read it from a file or paste it. For an unattended ISO it refuses to continue without one.
- It offers **Network install** and **Unattended ISO**, in that order. Enter on the menu chooses the first one, **Network install**. A host repository has no guided ISO.

## Network install

Before you run the wizard, check `diskDevice` in `devWorkstation-settings.json`, at the root of the repository. See [Settings](settings.md#keys). It must name the target's disk, and a `/dev/disk/by-id/` path is the safe form. The question that created the repository was a text field, not a list of disks, and it started with `/dev/nvme0n1`, which Enter kept. If the target's disk is different, edit the value and commit the change. Keep the file tracked by Git: the flake reads only tracked files, and if it cannot see the file, the install uses the default, `/dev/nvme0n1`, and erases that disk. A settings file in an `installer/` folder replaces the repository's file for its root. If the folder holds any settings file, the network install reads that folder for every root, so a root with no file there takes its defaults instead of its repository file. Check that folder too.

Choose **Network install**, then enter the target's address, `root@<TARGET_ADDRESS>`. An empty address stops the wizard with `No target host given.` The wizard runs nixos-anywhere against the target, and it does the following:

1. Connects to the target over SSH as the user in the address (`root` in the example above).
2. Puts the machine identity at `/etc/agenix/key` on the target, with mode `0400`.
3. Partitions and erases the disk named in `diskDevice`, then installs NixOS.
4. Reboots the target.

> [!WARNING]
> Before it wipes anything, the wizard asks you to confirm. The prompt defaults to Yes, so pressing Enter erases the target's disk. To stop, answer no. The wizard then prints `Aborted.` and exits without contacting the target.

You can run the same step directly. It asks the same question:

```bash
nix run .#deploy -- root@<TARGET_ADDRESS>
```

## Unattended ISO

Choose **Unattended ISO**. The wizard builds the `installerIso` output with `nix build`. A settings file in `installer/` is baked into the ISO in place of the repository's settings, so check that folder, or remove it, before you build. The wizard then asks whether to flash the ISO to a USB drive now. The default is No. If you answer yes, it lists the removable or USB disks and asks again, with No as the default, before it writes. If it finds none, it asks whether to list all disks, a question marked dangerous that also defaults to No. Answer yes only if you have checked the disk you want. The ISO is in `result/iso/`.

> [!WARNING]
> The ISO contains the machine identity, and anyone who has the identity can decrypt the machine's secrets. Store the ISO as carefully as the identity, and delete it once the install is done. The build also leaves the ISO in `/nix/store`, where every user on the build machine can read it until a garbage collection removes it. Removing `result` and running `sudo nix-collect-garbage` removes those copies, unless another profile or result still refers to them.

Boot the new machine from the ISO. The installer prints the disk it will erase, `diskDevice`, and that all data on it will be wiped. Before it erases anything, it mounts, read-only, the partition labelled `ESP` and the one labelled `boot`, and looks for a bootloader on them. If several partitions share a label, it checks only one of them. It does not check which disk they are on, so a bootloader on another disk triggers the prompt too, and the prompt still names `diskDevice`. Then it does one of two things:

- If it finds no bootloader, it counts down 10 seconds and then installs. Press Enter to install at once, or press Ctrl+C during the countdown to stop it. After Ctrl+C the installer exits and does not restart. The installer's messages name Alt+F2 to Alt+F6 as the other consoles.
- If it finds a bootloader, it waits 10 seconds for input. Press Enter, or submit any line, to erase the disk and install. If you press nothing, it prints `No input — resuming normal boot.`, exits with status 0 and leaves the disk alone. Remove the stick and reboot to start the installed system.

If an asset the install needs is missing, or the offline check fails, the installer stops after either prompt, before it writes anything to the disk, and opens a root shell on the console. If the ISO has no `diskDevice`, or the disk it names is not on the machine, it exits before the prompts, with no shell.

If the ISO has no machine identity, the installer stops before it runs disko and opens a root shell on the console. An ISO built by hand without `--impure` has no identity. `IH_NONINTERACTIVE`, which the offline install test sets, skips that stop, and the install then goes on without the identity.

The installer's warning about the disk appears only after the stick boots, so check `diskDevice` in the settings before you build the stick or boot it.

## After the install

After an unattended ISO install, the installer reboots the machine itself 5 seconds after it succeeds, so remove the install media before then. If the firmware boots the stick first, the ISO starts again and shows the wipe prompt. Log in at the console with the username and the initial password, and change the password with `passwd`. Over SSH, log in with a key from `sshKeys`. Password login over SSH is off.

## Reinstall a machine

To reinstall, repeat this page on the same machine. The repository holds the identity, so the reinstalled machine decrypts the same secrets with no re-keying. There is no in-place install: a reinstall erases everything on the disk named in `diskDevice`.

## Machines installed without a repository

A machine installed without a host repository has no repository of its own to follow. Its `/etc/nixos` flake names the project's upstream flake, and the machine follows that. Nothing on this page attaches it to a host repository without a reinstall: a network install or an unattended ISO that installs from a repository erases the disk, and the machine then follows that repository. Changing `/etc/nixos/flake.nix` changes what the machine follows, so edit it only on purpose. The system-upgrade timer rebuilds such a machine only when `/etc/nixos/flake.lock` changes. A manual `nixos-rebuild switch --flake /etc/nixos` applies an edit at once. Don't put `/etc/nixos` under Git: a flake in a Git repository sees only its tracked files.
