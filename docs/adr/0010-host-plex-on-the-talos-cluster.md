<!-- SPDX-FileCopyrightText: 2027 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Host Plex on the Talos cluster

- Status: Accepted
- Date: 2027-01-01

## Context and Problem Statement

Plex runs as a TrueNAS app. Two records disagree about where it belongs.
[ADR 0001](0001-use-talos-for-home-ad-hoc-services.md) keeps TrueNAS as
the storage and Plex appliance. #246 moves Plex to the Talos cluster.
Plex's logs (#153) and usage signals (#1379) can't be built until the
host is settled, because the host decides where Plex's
config and logs live, what snapshots and copies them, and how alloy
reads them.

Where should Plex run?

## Decision Drivers

- **Transcoding.** The TrueNAS Atom C3338 has no integrated GPU, so it
  has no QuickSync. Its 2 cores at 1.5 GHz already peak at 87–99%.
- **Memory.** TrueNAS averages about 1.5 GB available out of 16 GB. The
  upgrade from 8 GB is what stopped Plex's out-of-memory hangs.
- **Media access.** The library lives on the TrueNAS pool. Any other host
  reads it over NFS on the storage VLAN, limited by TrueNAS's 1G ports.
- **Config and log placement.** Everything under the `plex` dataset is
  snapshotted by the pool's recursive snapshot tasks and copied to
  Google Drive by Cloud Sync task 11. Log files there would be
  re-uploaded on every run and put client addresses and watch history
  offsite.
- **Blast radius.** A fault in Plex shouldn't take down storage or home
  automation.
- **Keep the NAS to storage.** The operator's direction is to run as
  little as possible directly on TrueNAS, and to move services to Talos
  as it comes online.

## Considered Options

- **TrueNAS apps**, as today. Reads media from the local pool. Can't
  transcode in hardware, has no memory to spare, puts config and logs
  under the synced and snapshotted `plex` dataset, and keeps Plex on the
  NAS.
- **The Talos cluster** (#241, #246). The nodes are mini PCs, and #242
  requires one with an Intel GPU with QuickSync. Plex runs as a
  singleton pinned to that node, with its config on iSCSI and media on
  NFS, both from TrueNAS. Waits on the hardware purchase in #242.
- **The Home Assistant box.** A separate mini PC, but every automation
  in the house runs there, and it's reachable from the internet through
  Nabu Casa. Its services run as Home Assistant add-ons, so Plex would
  be managed outside the repository's declarative tooling.
- **A VM on TrueNAS.** Has the CPU and memory limits of the TrueNAS app,
  plus the VM's own overhead. #242's comment rules out a Talos VM on
  TrueNAS for the same reasons.
- **A VM on other hardware.** Needs a new host, like the cluster, but
  makes Plex a hand-managed one-off, which ADR 0001 exists to avoid.

## Decision Outcome

Chosen option: **the Talos cluster**. It's the only option that
transcodes in hardware and moves Plex off TrueNAS without adding a
hand-managed host. It also moves Plex's config and logs out of the
`plex` dataset's snapshot and sync paths.

Plex stays a TrueNAS app until #246 migrates it. This supersedes ADR
0001's statement that TrueNAS stays the Plex appliance. TrueNAS stays
the storage appliance.

### Consequences

- Plex transcodes with QuickSync once #246 validates it.
- Plex's memory and CPU leave TrueNAS, which frees room on the NAS.
- Plex depends on the cluster and on TrueNAS, which serves its config
  volume and its media. A TrueNAS reboot stops Plex on either host.
- Media crosses the network. TrueNAS's 1G ports limit it.
- The config database moves to an iSCSI volume. Cloud Sync copies files,
  not volumes, so the config's offsite copy needs another path when
  #246 lands.
- Work on Plex's logs and usage signals on TrueNAS (#153, #1379) is
  temporary and lasts until #246. It should cost as little as possible.
