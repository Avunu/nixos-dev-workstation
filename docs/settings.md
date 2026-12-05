---
description: Reference for the devWorkstation settings in a host repository, with the type, default and meaning of each key.
order: 7
---

# Settings

The settings file holds the answers that the wizard asks for. In a host repository it is `devWorkstation-settings.json`, at the root of the repository. Its keys are flat: they are not nested in a `devWorkstation` object.

In a host repository the wizard never writes `installer/`, tracked or not, because it skips the settings step for every repo-style project. The bootstrap, run from the workstation, collects the answers in `installer/` and moves them into the repository and commits it. `nix run .#configure` writes `installer/<root>-settings.json`, for example `installer/devWorkstation-settings.json`. The `installer/` folder is ignored by Git. A copy left in `installer/` overrides the repository's file only when the wizard or `nix run .#install` builds an unattended ISO, and when `nix run .#deploy` installs over the network, which the wizard's network install also does. When that folder holds any settings file, every root reads it, so a root with no file there takes its defaults. Other builds, such as a plain `nix build`, read the repository's file. Delete the folder if you don't need the copy.

> [!WARNING]
> The settings file is committed to the repository in plain text. Never put a real password in it.

## Keys

| Key | Type | Default | After install | Meaning |
| --- | --- | --- | --- | --- |
| `hostName` | string matching a pattern | `nixos` | safe to change | The machine's host name: 1 to 63 lowercase letters, digits and hyphens, not starting or ending with a hyphen. |
| `username` | string | `user` | choose before install | The primary account. |
| `initialPassword` | string | `password` | no effect | The password for the primary account. NixOS applies it only when it creates the account, so change the password with `passwd` after the install. It is readable on the machine. |
| `sshKeys` | list of strings | `[]` | safe to change | OpenSSH public keys, for the primary user and for `root`. |
| `diskDevice` | string | `/dev/nvme0n1` | set at install | The disk that the installer partitions and erases. Use a stable `/dev/disk/by-id/` path. |
| `bootMode` | `uefi` or `legacy` | `uefi` | set at install | `uefi` uses systemd-boot. `legacy` uses GRUB, for older BIOS machines. |
| `rootFilesystem` | `btrfs` or `f2fs` | `f2fs` | set at install | The filesystem of the root partition. |
| `swapSizeGiB` | whole number | `32` | set at install | The size of the swap partition, in GiB. |
| `timeZone` | string | `America/New_York` | safe to change | The time zone. |
| `locale` | string | `en_US.UTF-8` | safe to change | The system locale. |
| `stateVersion` | string | `25.11` | set once | The NixOS state version. Set it once, at install. |
| `enableVpn` | boolean | `false` | safe to change | Enables VPN support. |

After install: *safe to change* keys take effect at the next upgrade, *choose before install* keys should be set before the install, *no effect* keys do nothing once the account exists, and *set at install* or *set once* keys must not change after the install (see [Keep a machine in sync](keep-in-sync.md#settings-that-are-fixed-at-install)).

When the questionnaire asks for `rootFilesystem`, the choice is a list that starts on `btrfs`, its first value. Pressing Enter writes `btrfs`, not the default `f2fs`. Move to `f2fs` before you press Enter to keep the default.

## Packages

`extraPackages` is also a module option, but its values are Nix packages, and JSON can't hold them. Put packages in `host.nix`:

```nix
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    htop
  ];
}
```

## Types

Write booleans and numbers without quotes: `true`, `false` and `32`. Write `sshKeys` as an array of strings. A quoted number is a string, and the configuration then fails to evaluate.
