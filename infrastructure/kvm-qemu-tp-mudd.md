# KVM/QEMU Sandbox VMs — Setup & Network Troubleshooting (tp-mudd)

**Host:** ThinkPad T14 Gen 2a (Fedora 45, AMD Ryzen 7 PRO 5850U, 32GB RAM)
**Purpose:** Disposable Debian + Fedora VMs for hands-on break/fix troubleshooting drills (UEFI, boot sequencing, kernel fundamentals). Local-only, so all practice stays on this laptop.

## Current VMs

| VM | OS | vCPUs | RAM | Root filesystem | Firmware |
|---|---|---|---|---|---|
| Debian | Debian 13.7 (trixie) | 2 | 4GB | 18G (ext4) | UEFI (OVMF) |
| Fedora | Fedora 44 | 2 | 4GB | 17G (btrfs) | UEFI (OVMF) |

These are practice VMs. I break them on purpose, diagnose the fault, and rebuild them.

## Stack

- **KVM** — kernel module, accelerates guest CPU execution on real hardware (`kvm_amd`/`kvm_intel` + `kvm`)
- **QEMU** — emulates guest hardware: disk, NIC, and firmware (BIOS or UEFI/OVMF)
- **libvirt** — management daemon sitting above QEMU/KVM; `virsh`/`virt-install` talk to it instead of raw QEMU flags

Installed via:
```bash
sudo dnf install @virtualization
sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt $(whoami)
```

## VM Build Pattern

Both VMs built with `virt-install`, explicitly forcing UEFI (OVMF) instead of legacy BIOS/SeaBIOS, so the boot chain is actually visible for study:

```bash
sudo virt-install \
  -n <name> \
  --memory 4096 \
  --vcpus 2 \
  --boot uefi \
  --disk size=20 \
  --location /var/lib/libvirt/images/<iso> \
  --osinfo detect=on,name=<osinfo-id> \
  --graphics none --console pty,target_type=serial
```

- Debian: `debian-13.6.0-amd64-netinst.iso`, osinfo `debian12`
- Fedora: `Fedora-Everything-netinst-x86_64-44-1.7.iso`, osinfo `fedora43` (44 not yet in local `osinfo-db`; close enough for sane defaults)
- Fedora required disabling secure boot explicitly — OVMF failed signature verification on the installer kernel and fell back to a legacy loader:
  `--boot uefi,firmware.feature0.name=secure-boot,firmware.feature0.enabled=no`

## Manual Partitioning (Debian)

Used when a disk already has a partition table from an interrupted install attempt (guided partitioning fails with "disk too small" in this case — it's actually a layout conflict, not a size problem):

- Root partition → `Ext4 journaling file system`, mount point `/`
- EFI partition → role `EFI System Partition` (no manual mount point needed — installer handles `/boot/efi` internally)
- Swap partition → role `swap area` (no mount point)

## Console Access

`virsh console <name>` only shows output if the guest is actually writing to the serial port — with `--graphics none --console pty,target_type=serial`, GRUB and the kernel need `console=ttyS0` on the kernel command line to render there. A blank, unresponsive cursor after "Escape character is ^]" almost always means the guest's output is going to a virtual graphics framebuffer instead (check `virsh dumpxml <name>` for a `<graphics type='spice'>` device — both sandbox VMs have one via the default `virt-install` template).

For these VMs, use the SPICE display directly instead of chasing serial config:
```bash
virt-viewer <name>    # display only
virt-manager           # full VM management GUI
```

## Network Troubleshooting — Root Cause Chain

**Symptom:** both VMs had valid DHCP leases from libvirt's `default` NAT network (confirmed via `virsh net-dhcp-leases default`), but all outbound traffic — even `ping` to the libvirt bridge gateway itself — silently failed. No errors in any firewall log.

Diagnosed in this order:

1. **Ruled out DNS** — `/etc/resolv.conf` on both guests correctly pointed at the bridge gateway (libvirt's built-in dnsmasq). `ping` to raw IPs failed identically to hostname resolution, which pointed away from a DNS-specific problem and toward something blocking traffic at a lower layer.
2. **Suspected — and ruled out — the firewalld `libvirt` zone.** It has an explicit catch-all `reject` rich rule (priority `32767`) beyond its curated `dhcp dns ssh tftp` + icmp service allow-list. A scoped accept rule for the VM subnet was added as a test fix — it did **not** resolve the outage, confirming this wasn't the actual blocker. Reverted afterward to restore the original curated policy (leaving it in place would have widened what a compromised guest could reach on the host, for no benefit).
3. **Root cause: an active Tailscale exit node was capturing locally-attached subnets into the tunnel.** `ip route get <dst>` showed traffic was actually being routed via `tailscale0`, contradicting what `ip route show default` (main table only) suggested. `ip rule show` confirmed a Tailscale-installed policy rule (`from all lookup 52`, priority `5270`) evaluated *before* the main routing table. `ip route show table 52` showed explicit routes for both the physical home LAN and the libvirt bridge subnet via `tailscale0` — meaning **all** traffic to locally-attached subnets, not just genuinely remote/internet-bound traffic, was being pulled into the tunnel toward the exit node. This happens by default whenever an exit node is active without LAN-access bypass enabled.
4. **Fix:**
   ```bash
   sudo tailscale set --exit-node-allow-lan-access=true
   ```
   Verified via `ip route show table 52` — the VM subnet and home LAN entries changed from `dev tailscale0` to `throw <subnet>`, meaning table 52 now explicitly punts those lookups back to the main table (normal WiFi routing) instead of forcing them through the exit node.

## Diagnostic Toolkit (reusable for future networking issues)

- `ip a` / `ip route` — guest-side interface and routing sanity check
- `ip route show default` — main routing table only; **not sufficient on its own** if policy routing is in play
- `ip route get <dst>` — ask the kernel exactly which route/table it would actually pick for a destination; catches policy-routing overrides that `ip route show default` misses
- `ip rule show` — list policy routing rules and priority order (lower number = evaluated first)
- `ip route show table <N>` — inspect a specific policy routing table (Tailscale exit-node routing uses table `52`)
- `firewall-cmd --zone=<zone> --list-all` — check a zone's services/protocols/rich-rules together (masquerade and forwarding are independent settings within this)
- `virsh dumpxml <vm>` — check console/graphics device config when `virsh console` isn't showing anything
- `virsh net-dhcp-leases default` — confirm guests are actually getting DHCP leases from the libvirt network, independent of internet reachability
- `nft list ruleset` — inspect live nftables rules; libvirt manages its own dedicated table (`ip libvirt_network`) for guest forwarding/NAT, separate from firewalld's `inet firewalld` table — check both when guest traffic isn't behaving as expected

## Key Lesson

Front-load the full network context before troubleshooting — Tailscale, VPNs, exit nodes, split-tunnel configs, anything running at the host's routing layer, sit *above* the firewall stack and can silently swallow traffic with zero log entries anywhere the firewall is checked. `ip route show default` only tells part of the story on a host with active policy routing; `ip route get` and `ip rule show` are what actually reveal the real path a packet will take.
