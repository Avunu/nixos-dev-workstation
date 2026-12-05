---
description: How an installed machine follows its host repository, how to push a change and apply it now, and how to make the first switch to Determinate Nix.
order: 4
---

# Keep a machine in sync

An installed machine tracks `github:<OWNER>/<REPO>#default`: the default branch of its host repository, and the flake's `default` configuration (`nixosConfigurations.default`). You change the machine by changing the repository, not the machine.

## Push a change

1. Edit the repository. Put NixOS configuration and extra packages in `host.nix`, the settings the installer asked about in `devWorkstation-settings.json`, and secrets in `secrets.nix` and `secrets/`.
2. Stage every new or changed file with `git add`. Flakes see only tracked files.
3. Check that the configuration evaluates. This is the same check CI runs:

   ```bash
   nix eval --raw .#nixosConfigurations.default.config.system.build.toplevel.drvPath
   ```

4. Commit, and push to the default branch.

The machine applies the change on its next upgrade. To apply it now, see [Apply now](#apply-now).

## When the machine upgrades

The `system-upgrade` timer runs the upgrade once a day. It doesn't upgrade blindly. Before it builds anything, it checks the machine:

- It skips the run when less than 25% of memory is available.
- It waits until the machine has been awake for 20 minutes since boot or the last resume.
- It skips the run on a metered connection.

It builds a new system only when the repository's revision has changed, or when the running system isn't the one it last recorded.

If the machine was off or asleep at the scheduled time, the run catches up at the next boot or resume. If the build fails, the machine keeps running the system it had. The unit restarts on failure, 120 seconds after each failed run (`Restart=on-failure`, `RestartSec=120s`), and keeps retrying until a run succeeds or a retry is skipped by one of the checks. It also has a start limit of five starts in five minutes. Manual starts and skipped runs count toward it. When that limit is reached, the unit is not restarted until five minutes have passed or `sudo systemctl reset-failed system-upgrade` is run. A skipped run is not a failure, so it isn't restarted, and the next timer run tries again.

## Apply now

Start the upgrade by hand:

```bash
sudo systemctl start system-upgrade
```

A manual start runs the same checks as the timer. It skips the run when less than 25% of memory is available or the connection is metered, and it waits until the machine has been awake for 20 minutes. The start command doesn't return until the run ends or is skipped, so it holds the terminal for that time. Follow the run from a second terminal, or start it with `--no-block` to get the prompt back at once. The journal also records why a run skipped:

```bash
journalctl -u system-upgrade.service
```

To see when the next run is due, list the timers:

```bash
systemctl list-timers
```

Always pass `--flake` with the repository to `nixos-rebuild`. A repository machine doesn't read `/etc/nixos`. A machine without a token can't upgrade from a private repository until you give it one; see [Read-only token](rotate-token.md#a-machine-without-a-token).

## The first switch to Determinate Nix

The module runs Determinate Nix. The flake's `nixConfig` names the cache that Determinate's upgrade guide gives, `install.determinate.systems`. Check which Nix the machine runs:

```bash
nix --version
```

If the output names Determinate Nix 3.6.0 or later, skip this section. Otherwise, do the first switch by hand with that cache named. The daily upgrade doesn't pass these options:

```bash
sudo nixos-rebuild switch --flake github:<OWNER>/<REPO>#default \
  --option extra-substituters https://install.determinate.systems \
  --option extra-trusted-public-keys cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM=
```

The two values are the ones the repository's `flake.nix` sets in `nixConfig`. If the repository is private and the machine has no token yet, the switch can't fetch it. See [Read-only token](rotate-token.md#a-machine-without-a-token).

After this switch, check whether the daily upgrade needs the options: run `nix config show | grep -E '^(substituters|trusted-public-keys) '`. Nix prints the canonical names, so the `extra-` forms never appear there. If both lines include the two values above, the daily upgrade does not need the options.

## Update the inputs

The machine never updates its own `flake.lock`. The repository does:

```bash
nix flake update
git add flake.lock
git commit -m "chore: update flake inputs"
git push
```

Dependabot checks the flake inputs every week and groups the updates it finds into one pull request. The `eval` job checks each pull request. When it passes on a Dependabot pull request, the `merge-dependabot` job squash-merges that pull request and deletes its branch. It merges every Dependabot pull request that passes `eval`, whatever files the pull request changes. If `eval` fails, `merge-dependabot` doesn't run, and the pull request stays open.

A failed `merge-dependabot` run can still mean the pull request merged. Check the pull request before you re-run the job.

## Settings that are fixed at install

[Settings](settings.md) marks four keys as set at install: `diskDevice`, `bootMode`, `rootFilesystem` and `swapSizeGiB`. It marks `stateVersion` as set once, at install. The flake reads `devWorkstation-settings.json` each time it is evaluated, at install and at every upgrade. The installer uses the disk keys to partition the disk, and an upgrade doesn't partition it. So changing one of these keys in the repository doesn't repartition the disk.

The change still reaches the machine, at its next upgrade rather than when you push. `bootMode` chooses the boot loader in the configuration, which the next upgrade applies: `uefi` configures systemd-boot, `legacy` configures GRUB, and the two modes lay out the boot partitions differently. A changed `rootFilesystem` doesn't reformat the disk, so the disk keeps the filesystem it was formatted with. The next upgrade also switches the root to the new filesystem and drops the other one's driver from the initrd, so a changed `rootFilesystem` or `bootMode` can leave the next reboot unable to boot the existing disk. A `swapSizeGiB` of `0` stops the machine from activating its swap partition, and a `swapSizeGiB` above `0` doesn't repartition the disk. Don't change these keys on an installed machine. If you have changed `bootMode` or `rootFilesystem` in the repository, revert the change, and reinstall the machine to change it.
