# GCP Instance: mudd-ansible

**Last updated:** 2026-12-15  
**Status:** Running

---

## Overview

`mudd-ansible` is a small Google Cloud (Compute Engine) VM provisioned in August 2026. It is part of the Tailscale tailnet and is reachable over Tailscale only.

**Purpose:** a learning project. It gave me practice provisioning and securing an instance on a cloud provider other than Oracle and AWS. The longer-term plan is to use it as an Ansible control node, so playbooks live on a device I manage as closely as my ThinkPad. That is not set up yet.

Ansible is a learning area for me. No Ansible playbooks are claimed to run on this node.

---

## Specifications

| Field | Value |
|---|---|
| **Tailscale tag** | `tag:t1` |
| **Provider** | Google Cloud Platform (Compute Engine) |
| **Zone** | us-west1-b |
| **Machine type** | e2-micro (2 vCPUs, 1 GB memory) |
| **CPU platform** | Intel Broadwell |
| **Architecture** | x86-64 |
| **Boot disk image** | Debian 12 (Bookworm) |
| **GPU** | None |
| **Swap** | None |

---

## Operating System

- Debian GNU/Linux 12 (Bookworm)

---

## Firewall

UFW is active. Inbound traffic is allowed on the `tailscale0` interface only (IPv4 and IPv6). Nothing is allowed in from the public internet through the host firewall.

---

## Notes

- About 1 GB of RAM and no swap, so workloads here need to stay light.
- Access is through Tailscale, not a public address.
