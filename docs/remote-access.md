---
description: Reach a workstation from another device with Tailscale and SSH, and turn Tailscale off on a machine that should not have it.
order: 5
---

# Remote access

Every workstation runs the [Tailscale](https://tailscale.com) daemon. Once a workstation and the device you connect from are in the same Tailscale network (a tailnet), you can reach the workstation by SSH from anywhere, without forwarding ports on a router.

The daemon joins no tailnet by itself. Each machine has to be added once.

## Add a machine

1. On the workstation, run:

   ```bash
   sudo tailscale up
   ```

2. Open the URL that the command prints, and sign in to the tailnet.
3. In the Tailscale admin console, consider disabling key expiry for the workstation. With expiry on, the machine drops off the tailnet when its key expires, until someone signs it in again.

Add the device you connect from to the same tailnet.

## Connect

With MagicDNS enabled for the tailnet, use the machine's host name:

```bash
ssh <USERNAME>@<HOSTNAME>
```

`<USERNAME>` and `<HOSTNAME>` are the `username` and `hostName` [settings](settings.md) of the workstation. Without MagicDNS, use the address that `tailscale ip -4` prints on the workstation.

SSH accepts keys only, so the public key of the device you connect from must be in the workstation's `sshKeys` setting. `mosh` is installed too, and holds up better on a connection that drops or changes networks:

```bash
mosh <USERNAME>@<HOSTNAME>
```

This gives you a terminal, not the machine's desktop.

## If a machine does not answer

A suspended or powered-off machine is unreachable. On a machine that you need to reach, check the idle and suspend settings of the desktop.

On the workstation, `tailscale status` shows whether it is signed in.

## Turn it off

To leave Tailscale off a machine, add this to the host repository's `host.nix`:

```nix
services.tailscale.enable = false;
```
