# Setup Guide: Oracle Cloud Free Tier VM (mudd-cloud)

**Date:** 2026-05-03  
**Purpose:** Provision a permanent free cloud server as primary Tailscale exit node  
**Instance Name:** mudd-cloud  
**Region:** US West (Phoenix, Arizona) — us-phoenix-1  
**Status:** Complete — exit node functional

---

## Why Oracle Cloud

Oracle Cloud Free Tier offers genuinely permanent free compute. The Always Free tier persists indefinitely as long as the account is active — not a 12-month trial like AWS. This makes it the correct choice for permanent homelab infrastructure.

---

## Instance Specs

| Property | Value |
|---|---|
| Shape | VM.Standard.E2.1.Micro |
| Tier | Always Free-eligible |
| vCPUs | 1 core OCPU (burstable — runs at 1/8 core baseline, bursts to full core) |
| RAM | 1 GB |
| Network | 0.48 Gbps |
| OS | Canonical Ubuntu 22.04 |
| Region | US West (Phoenix) — us-phoenix-1 |
| Tag | tag:cloud |

---

## Provisioning Steps

### 1. Create Oracle Cloud Account

Go to `https://cloud.oracle.com/free`. The $300 trial credit is a 30-day bonus — ignore it. Always Free services persist after the trial regardless.

### 2. Create the Instance

**Compute → Instances → Create Instance**

- **Image:** Canonical Ubuntu 22.04
- **Shape:** VM.Standard.E2.1.Micro — confirm "Always Free-eligible" badge
- **SSH Keys:** Paste existing public key or generate new keypair during setup

### 3. Assign a Public IP

Oracle does not assign a public IP by default.

**Networking → Virtual Cloud Networks → your VCN → Subnets → Connect public subnet to internet**

Follow the prompts. This attaches an internet gateway to your VCN.

Then: **Instance details → Attached VNICs → IPv4 Addresses → Edit → Assign ephemeral public IP**

> **Note:** Ephemeral IPs change if the instance is stopped. Reserve a static public IP (free on Oracle) for long-term stability.

### 4. Configure Security List

**Networking → Virtual Cloud Networks → your VCN → Security Lists**

Add ingress rule for Tailscale:

| Field | Value |
|---|---|
| Stateless | No |
| Source | 0.0.0.0/0 |
| IP Protocol | **UDP** — not TCP |
| Destination Port | 41641 |
| Description | Tailscale |

Confirm default egress rule (`0.0.0.0/0, All Protocols`) exists.

---

## SSH Key Management

```bash
# Move private key to .ssh directory
mv ~/Downloads/your-key.key ~/.ssh/<KEY>
chmod 600 ~/.ssh/<KEY>

# If you only have the private key and need to recover the public key
ssh-keygen -y -f ~/.ssh/<KEY>
```

Add to SSH config for convenience:

```
Host mudd-cloud
    HostName <ORACLE-PUBLIC-IP>
    User <USER>
    IdentityFile ~/.ssh/<KEY>
```

Then connect with: `ssh mudd-cloud`

---

## User Setup

### CRITICAL: Do this before expiring the default user

```bash
# 1. Create new user
sudo adduser <USER>
sudo usermod -aG sudo <USER>

# 2. Copy SSH keys to new user
sudo mkdir -p /home/<USER>/.ssh
sudo cp /home/ubuntu/.ssh/authorized_keys /home/<USER>/.ssh/
sudo chown -R <USER>:<USER> /home/<USER>/.ssh
sudo chmod 700 /home/<USER>/.ssh
sudo chmod 600 /home/<USER>/.ssh/authorized_keys

# 3. Test SSH as new user in a NEW terminal window — keep current session open
# ssh -i ~/.ssh/<KEY> <USER>@<ORACLE-PUBLIC-IP>

# 4. Confirm sudo works
sudo whoami
# should return: root

# 5. ONLY NOW expire the default user
sudo usermod --expiredate 1 ubuntu
```

> **Hard rule:** Never expire the default cloud user until the new user is fully verified — SSH key copied, login tested, sudo confirmed. Expiring ubuntu before copying keys locks you out permanently on the free tier.

---

## Tailscale Installation and Exit Node Setup

### Install Tailscale

```bash
curl -fsSL https://tailscale.com/install.sh | sh
```

### Enable IP Forwarding

Run this on mudd-cloud only — not on client devices like the ThinkPad:

```bash
echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
echo 'net.ipv6.conf.all.forwarding = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
```

### Advertise as Exit Node and Enable Tailscale SSH

```bash
sudo tailscale up --advertise-exit-node --ssh
```

> **Note:** `--ssh` enables Tailscale SSH which bypasses traditional key auth. Essential for emergency access if normal SSH breaks.

### Approve in Tailscale Admin Console

**Tailscale Admin → Machines → mudd-cloud → Edit route settings → approve exit node**

> **Note:** Re-tagging a device clears route approvals. Re-approve after any tag change.

---

## Tailscale Access Rules

The node is tagged `tag:cloud`. The existing internet-forwarding rule covers it, so no additional rule is needed for exit node traffic.

---

## Verification

```bash
# Confirm mudd-cloud's actual public IP (run on mudd-cloud with no exit node set)
sudo tailscale set --exit-node=
curl https://ifconfig.me
# Should return <ORACLE-PUBLIC-IP>

# Confirm ThinkPad routing through mudd-cloud
sudo tailscale set --exit-node=mudd-cloud
curl -4 https://ifconfig.me
# Should return <ORACLE-PUBLIC-IP>

# Remove and compare to home IP
sudo tailscale set --exit-node=
curl -4 https://ifconfig.me   # home IPv4
curl -6 https://ifconfig.me   # home IPv6
```

---

## Network Architecture

```
ThinkPad (on untrusted networks)
    └── Exit node: mudd-cloud (Oracle Phoenix)

Home devices
    └── No exit node — route directly through home router
```

---

## Known Issues

### SSH Lockout During Initial Setup

During initial setup the `ubuntu` user was expired before copying SSH keys to the `<USER>` user, locking out all SSH access. All Oracle recovery paths (Bastion, Run Command, Console Connection) were exhausted without success.

**Resolution:** I destroyed the instance and started again. The user setup sequence above is what I'd follow to migrate users without repeating this.

Full incident detail: `troubleshooting/mudd-cloud-exit-node.md`

---

## E2.1.Micro Plugin Limitations

The following Oracle Cloud Agent plugins are NOT supported on VM.Standard.E2.1.Micro:
- Custom Logs Monitoring
- Compute Instance Run Command

This means remote script execution via the Oracle console is unavailable on this shape. Plan accordingly — Tailscale SSH is your emergency access path.

---

*Filed under: homelab/infrastructure/oracle-mudd-cloud.md*