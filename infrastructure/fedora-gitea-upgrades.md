# Upgrading Fedora and Gitea

In December 2026 I upgraded my Fedora VM from 43 to 45 and Gitea from 1.22.6 to 28.4.0.

## Backups first

Before changing anything I:

- Shut the VM down cleanly
- Copied the disk image and the exported VM definition
- Hashed the disk image, copied it to a second machine and confirmed the hashes matched
- Saved the `docker inspect` output and the exact `docker run` command for n8n

## Fedora 43 to 45

**Problem: not enough disk space.** The root volume was 91% full with 1.5 GB free. I checked usage with `du`, found 8 GB unallocated in the volume group and grew root by 6 GB online with `lvextend -r`.

**Problem: the upgrade failed on a dependency conflict.** I traced it to two packages, `openhpi` and `gpgme2pp`, using `dnf repoquery` and `rpm -q --whatrequires`. I previewed the removal with `--assumeno` to see what else it would take with it, then removed them and ran the upgrade.

After the upgrade, the VM kept its Tailscale identity and n8n came back up on its own through its restart policy.

## Gitea 1.22.6 to 28.4.0

Gitea runs as a binary under systemd with SQLite. I read the breaking changes for every release in between. Two affected my config: the webhook allow-list setting and public URL detection.

I upgraded in two steps, 1.22.6 to 1.26.4 and then 1.26.4 to 28.4.0. For each step I:

1. Stopped the service
2. Archived the data folder, config folder and old binary
3. Verified the archive by checksum on a second machine
4. Verified the new binary against the published checksum
5. Checked repo and user counts, the clone URL, webhook delivery and the journal for warnings

The new version flags my webhook allow-list setting as deprecated. It still works, and moving it is still on my list.
