---
description: Turn on the Rakazo desktop app, command-line client, Beeper connector and meeting recording on a workstation from its host repository.
order: 11
---

# Rakazo on a workstation

Every workstation carries the client module of [rakazo-nix](https://github.com/Avunu/rakazo-nix), and everything in it is off. Nothing is installed or started until a host repository turns a part on in its `host.nix`. The module sets no container option, so Podman and its Docker socket stay as the workstation configures them.

Each part has an `enable` option under `services.rakazo.client`:

| Option | What it turns on |
| --- | --- |
| `services.rakazo.client.desktop.enable` | The Rakazo desktop app, `rakazo-desktop`, with auto-update off. |
| `services.rakazo.client.cli.enable` | The command-line client, installed as `rakazo`. |
| `services.rakazo.client.connectors.beeper.enable` | A read-only bridge to your Beeper chats for bots. It needs `keyFile`. |
| `services.rakazo.client.connectors.beeper.tailscale.enable` | An HTTPS address for the bridge on your tailnet, through `tailscale serve`. |
| `services.rakazo.client.meetings.enable` | Local meeting recording and transcription. It needs `user`. |

The full list of options, with types and defaults, is in the [rakazo-nix documentation](https://github.com/Avunu/rakazo-nix/tree/main/docs/desktop).

## Turn on the app and the client

Add this to the host repository's `host.nix`, then [push the change](keep-in-sync.md#push-a-change):

```nix
{
  services.rakazo.client = {
    desktop.enable = true;
    cli.enable = true;
  };
}
```

## Turn on meeting recording

Set `user` to the account that records:

```nix
{
  services.rakazo.client.meetings = {
    enable = true;
    user = "<USERNAME>";
  };
}
```

With the recorder on (`recorder.enable`, the default), the workstation also installs a Noctalia bar button for it. After the machine has applied the change, add the workstation's plugins to Noctalia and enable the button, once:

```bash
noctalia msg plugins source add workstation path /run/current-system/sw/share/noctalia-plugins
noctalia msg plugins enable rakazo/meeting-recorder
```

A machine that already has a source for that folder, under the name `meetings`, can keep it.

Then add the widget in Settings → Bar. Click it to start or stop a recording: it turns red with a timer. Right-click opens the transcripts folder. The recordings, transcripts and other options are described in [rakazo-nix's meetings page](https://github.com/Avunu/rakazo-nix/blob/main/docs/desktop/meetings.md).

## Turn on the Beeper connector

The connector needs a key in a root-only file outside the Nix store. Keep it as an [encrypted secret](secrets.md) and point `keyFile` at the decrypted path:

```nix
{ config, ... }:
{
  age.secrets.beeper-bridge-key.file = ./secrets/beeper-bridge-key.age;
  services.rakazo.client.connectors.beeper = {
    enable = true;
    keyFile = config.age.secrets.beeper-bridge-key.path;
    tailscale.enable = true;
  };
}
```

`tailscale.enable` uses the Tailscale daemon that every workstation already runs (see [Remote access](remote-access.md)). It does not turn Tailscale on if you turned it off.

After the machine has applied the change, sign the bridge in to Beeper once. Beeper Desktop must be running, with Remote Access off:

```bash
sudo beeper-bridge-login /var/lib/rakazo/beeper-token
sudo systemctl start beeper-bridge
```

The tailnet settings, the address to give Rakazo, and how to cut bots off are in the rakazo-nix pages for [connectors](https://github.com/Avunu/rakazo-nix/blob/main/docs/desktop/connectors.md) and [Beeper](https://github.com/Avunu/rakazo-nix/blob/main/docs/desktop/beeper.md).
