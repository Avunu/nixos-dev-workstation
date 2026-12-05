---
description: Add a read-only GitHub token to a host repository, rotate it, and get a machine without one back into sync.
order: 6
---

# Read-only token

A machine with a private host repository needs a GitHub token to fetch that repository. The token is a fine-grained personal access token with **Contents: read-only** on the repository. It is stored encrypted as `secrets/github-token.age`, and the secret holds one line:

```text
access-tokens = github.com=<TOKEN>
```

On the machine, the token is decrypted at activation into a root-only file. Nix and git read it from there, and it never enters the Nix store.

## The scope it needs

The machine uses the token to fetch its repository, so the token needs read access to that repository's contents and nothing else. Nix reads it from a root-only file, and root's git is also given it as a credential for `https://github.com` requests, so a token limited to this one repository is what contains that. The bootstrap asks for the same settings: the repository's owner, that one repository, and **Contents** set to read-only. The bootstrap only encrypts the token into `secrets/github-token.age`. It doesn't send the token to GitHub.

## Create the token

Create a fine-grained token on GitHub, after the repository exists:

- **Resource owner:** the owner of the repository.
- **Repository access:** only the host repository.
- **Permissions:** Contents, set to read-only.
- **Expiration:** choose one, and set a reminder to rotate the token before it expires.

> [!NOTE]
> The bootstrap asks for this token before the repository exists, and it tells you to add the token once the repository exists. Leave that question empty (its default is empty), and create the token after the repository exists.

## Add a token to a new repository

From the repository directory, open the development shell and edit the secret:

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

Then install the machine. It fetches its repository with the token from then on. A machine that is already installed without a token needs the steps in [A machine without a token](#a-machine-without-a-token).

## Rotate a token

1. Create a new token, with the same settings.
2. Replace the secret. In the repository's development shell, run `agenix -e secrets/github-token.age -i ~/.ssh/<KEY>`, and paste the new line.
3. Commit and push to the default branch.
4. On the machine, start the upgrade with `sudo systemctl start system-upgrade`. The run fetches the repository with the token the machine has now, which may still be the old one. If the commit has changed, or the running system is not the one the machine recorded, it switches to the configuration that carries the new token. A manual start obeys the same checks as the daily timer: it waits for the machine to settle (by default, up to 20 minutes after boot or resume), and it skips the run when memory is short or a network device reports a metered connection. The start waits until the run ends or is skipped, and the journal says which check skipped it. A run that fails is retried two minutes after the failure, until a retry is skipped by a check or succeeds. Manual starts and skipped runs count toward the unit's start limit of five starts in five minutes, so enough of them in that window reach it. Follow the journal rather than relying on the command's return, and use `--no-block` if you do not want to wait.
5. Start the upgrade again until the journal, read with `journalctl -u system-upgrade.service`, shows a line ending in `unchanged at <PUSHED_COMMIT>, skipping rebuild`, where `<PUSHED_COMMIT>` is the full ID of the commit you pushed in step 3 (on the default branch, `git rev-parse HEAD` prints it). The machine prints that line only after it has switched to that commit. On a host that enables `systemd.sysusers` or `services.userborn`, the token in `nix.conf` changes only at the next boot, so that run may have fetched with the old token until you reboot (step 6). That line shows the machine switched to the commit, but it cannot show which token the commit holds, so make sure step 2 replaced the token before you pushed. If the default branch has moved on since, a line for a later commit counts too, provided that commit contains the pushed one (after `git fetch`, `git merge-base --is-ancestor <PUSHED_COMMIT> <LATER_COMMIT>` must exit 0) and the token file did not change between the two (`git diff --quiet <PUSHED_COMMIT> <LATER_COMMIT> -- secrets/github-token.age` must exit 0). Another `unchanged` line proves nothing, because an ordinary daily run prints one for the revision it already has. A run that the machine's checks skipped proves nothing either, and it is not retried until the next daily run. If `systemctl` refuses the start because of the start limit, wait five minutes or run `sudo systemctl reset-failed system-upgrade`. If the journal shows a failed switch, fix the error it reports first: a line appears only after a switch succeeds.
6. On a host that enables `systemd.sysusers` or `services.userborn`, reboot the machine, so that it reads the new token at boot. Then revoke the old token. On other hosts, the journal check in step 5 is enough.

> [!WARNING]
> Revoke the old token only after the journal shows the run in step 5 and, on a host that enables `systemd.sysusers` or `services.userborn`, after the reboot in step 6. If you revoke first, the machine can't fetch its repository, and its upgrades fail. To recover, commit and push a new encrypted token, then pass the new token through the manual switch in [A machine without a token](#a-machine-without-a-token).

## A machine without a token

If a machine was installed without a token, its upgrades can't fetch the private repository. There are two ways out:

- Install from the repository after you add the token. [Install a new host](install-new-host.md#5-add-the-token-before-installing) describes this for a new machine, and [Install from a host](install-from-host.md) covers a reinstall.
- Switch once by hand, passing the token for that one command. The switch fetches the repository from GitHub, so commit and push the encrypted token first (see [Add a token to a new repository](#add-a-token-to-a-new-repository)). The machine has the token from then on, and on a host that enables `systemd.sysusers` or `services.userborn`, from the next boot:

  ```bash
  read -rs TOKEN
  sudo nixos-rebuild switch --refresh --flake github:<OWNER>/<REPO>#default --option access-tokens "github.com=$TOKEN"
  unset TOKEN
  ```

  The token is on the command line of that one command, so other users of the machine can see it in the process list while the switch runs. Use this only on a machine that you alone use, and rotate the token afterwards if that matters to you.

## Check the token

A fetch error in the journal can mean that the token is missing, has the wrong scope, or has expired:

```bash
journalctl -u system-upgrade.service
```

Don't print the secret to check it.
