# Homelab

Documentation for the Linux servers and network I run at home. I use it to learn networking and systems administration by building things, breaking them and writing down how I fixed them.

If you only read two things, start with [the exit node troubleshooting write-up](troubleshooting/mudd-cloud-exit-node.md) and [how I upgraded Fedora and Gitea](infrastructure/fedora-gitea-upgrades.md).

## Setup

- ThinkPad T14 running Fedora, my main machine
- Dell running Ubuntu, hosting a Fedora VM with Gitea and n8n
- Raspberry Pi 4 running Netdata
- Oracle Cloud VM as my Tailscale exit node
- Google Cloud VM for learning

Devices are connected with Tailscale and grouped into tiers that limit what each one can reach. I do administration over Tailscale.

## What's here

- [troubleshooting/](troubleshooting/) and [incidents/](incidents/): problems I ran into, how I diagnosed them and what fixed them
- [infrastructure/](infrastructure/): how each system and service is set up
- [firewall/](firewall/): firewall configuration by device
- [projects/network-monitor/](projects/network-monitor/): a shell script and n8n workflow that alerts me when a device goes down

## Currently

Studying for the CCNA.
