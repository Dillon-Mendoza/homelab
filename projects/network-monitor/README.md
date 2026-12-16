# Network Monitor

A small Bash script and n8n workflow that checks whether my homelab devices are up and sends a Discord alert when one is unreachable.

## Why I built it

I was trying to get Pi-hole working as the DNS server for my network, and it kept taking my network down. I wanted a simple way to know which devices were up without checking each one by hand.

## How it works

```
Schedule Trigger (every 15 min)
        ↓
Execute Command node  →  sh /scripts/network-monitor/monitor.sh
        ↓
Code node             →  keeps only the UNCONFIRMED lines
        ↓
HTTP Request node     →  posts to a Discord webhook
```

`monitor.sh` reads a list of devices from `client.conf`, pings each one three times, and prints `CONFIRMED` or `UNCONFIRMED` based on ping's exit code.

## Files

| File | Purpose |
|---|---|
| `monitor.sh` | The ping check |
| `client.conf.example` | Template for the device list |
| `client.conf` | The real device list. Gitignored, never committed |

## Setup

1. Copy `monitor.sh` to `<SCRIPTS-DIR>/network-monitor/` on the n8n host. `<SCRIPTS-DIR>` is the folder mounted into the container as `/scripts` (see [the n8n doc](../../infrastructure/n8n.md)).
2. Copy `client.conf.example` to `client.conf` in the same folder. Delete the comment lines and add one `name,IP` per line.
3. Restrict the device list: `chmod 600 client.conf`. The user running the script still needs to be able to read it.
4. Test it: `sh /scripts/network-monitor/monitor.sh` from inside the container.

## n8n Code node

```javascript
let text = $input.first().json.stdout;
let split = text.split('\n');
let result = split.filter(line => line.includes('UNCONFIRMED'));
return result.map(line => ({ json: { message: line } }));
```

This splits the script's output into lines, keeps the failures, and formats each one the way n8n expects for the next node.

## Constraints

- `bash` is not available inside the n8n container, so the script uses `sh` and POSIX syntax.
- n8n's working directory is outside the mount, so call the script by its full path. It finds `client.conf` next to itself.
- On Fedora, the volume mount needs the `:z` flag for SELinux.

## What I learned

The monitor tells me *that* a device is down, but not *why*. Most of my Pi-hole problems came down to what I didn't know yet, so I've shelved that project until I understand DNS troubleshooting better: where to find the logs, how to read them, and how to turn them into something I can act on.
