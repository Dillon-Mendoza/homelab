# Incident: Tailnet-Wide DNS Stall Caused by Pi-hole Outage

**Date:** 2026-10-14
**Status:** Resolved (workaround applied; Pi-hole removed from the DNS path by decision)
**Systems affected:** `tp-mudd` (ThinkPad, remote on phone hotspot); every tailnet device using the global nameserver
**Root cause:** Single Pi-hole node (`mini-mudd`) set as the tailnet's only global nameserver went offline

---

## Symptom

While away from home on a phone hotspot, name resolution hung on the ThinkPad.
Connectivity itself was fine:

```bash
ping 1.1.1.1        # replies
ping google.com     # hangs
```

SSH to tailnet devices also failed.

---

## Investigation

### Step 1 — Separate connectivity from name resolution

IP ping worked, hostname ping hung. The network path was healthy and only
DNS was broken.

### Step 2 — Inspect resolver routing

```bash
resolvectl status
```

Findings:

- `tailscale0` held `+DefaultRoute` with routing domain `~.`
- DNS server on that link was Tailscale's resolver (`100.100.100.100`)
- The physical interface (`wlp3s0`) had a working hotspot resolver but was
  not being used for general queries

Every query was routed to MagicDNS, which forwards non-`.ts.net` queries to
the custom global nameserver (the Pi-hole). The Pi-hole was unreachable, so
every lookup stalled.

### Step 3 — Check the Pi-hole node's state

```bash
tailscale status
```

- `mini-mudd`: offline, last seen ~1 day earlier, transmit counters
  incrementing with zero receive (traffic sent, nothing returned)
- Exit node (`mudd-cloud`): active, direct connection, large receive count
- Other cloud nodes: online or offline independent of the Pi

This established that the ThinkPad's own tailnet path, the hotspot, and the
coordination server were healthy. The Pi-hole node was the failure.

---

## Root Cause

Pi-hole on `mini-mudd` (Pi Zero 2W, 512MB RAM, microSD) was configured as the
only global nameserver, with "Override DNS servers" and "Use with exit node"
both enabled. When the node dropped off the tailnet, every device honoring
the tailnet DNS config lost general name resolution. This is the single-point-of-failure
tradeoff of using one global nameserver.

The exact reason the Pi went offline was not determined remotely (candidate
causes: power loss, Wi-Fi drop, memory pressure/hang, `tailscaled` crash).

---

## Resolution

### Immediate workaround (applied)

Stop the ThinkPad from accepting tailnet DNS configuration so it falls back
to its local resolver:

```bash
sudo tailscale set --accept-dns=false
```

Verified via `resolvectl status` (`CorpDNS: false` in `tailscale debug prefs`)
and restored internet name resolution.

**Side effect:** MagicDNS hostnames do not resolve while this is set. Tailnet
IPs must be used for SSH.

### Decision

Pi-hole is being removed from the DNS path:

- Remove the Pi-hole's tailnet IP from Global Nameservers in the admin
  console (DNS tab)
- Leave MagicDNS enabled (it is independent of the Pi-hole)
- Re-enable DNS acceptance on the ThinkPad afterward:
  `sudo tailscale set --accept-dns=true`
- Ad blocking moves to uBlock Origin in Firefox on the ThinkPad

---

## Why Pi-hole Was Removed

- Browsing profile (documentation, video, ISO downloads) gets little value
  from DNS-level blocking; a browser extension covers it
- A single always-needed resolver on a 512MB device with microSD storage
  produced repeated manual restarts and latency
- Failure of that one node degraded DNS for the whole tailnet

---

## Commands Reference

| Command | Purpose |
|---|---|
| `resolvectl status` | Show per-interface DNS servers, routing domains, `+DefaultRoute` |
| `tailscale status` | Show peer online/offline state and traffic counters |
| `tailscale debug prefs \| grep CorpDNS` | Confirm whether tailnet DNS is being accepted |
| `sudo tailscale set --accept-dns=false` | Ignore tailnet DNS config, use local resolver |
| `sudo tailscale set --accept-dns=true` | Re-accept tailnet DNS config |
| `ping 1.1.1.1` vs `ping google.com` | Separate network failure from DNS failure |

---

## Lessons Learned

1. IP works but hostname hangs means DNS, not the network. Test both first.
2. A global nameserver is a tailnet-wide dependency; its outage looks like a
   network outage on every device.
3. `resolvectl status` showing `tailscale0` with `+DefaultRoute` and `~.`
   means all queries go through the tailnet resolver.
4. `--accept-dns=false` is a fast, reversible per-device escape hatch.
5. `tailscale status` transmit-without-receive on a peer indicates the peer
   itself is down, not the local path.

---

*Filed under: homelab/incidents/pihole-dns-stall.md*
