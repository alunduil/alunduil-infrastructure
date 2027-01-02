<!-- SPDX-FileCopyrightText: 2027 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Host Plex on the Talos cluster

- Status: Accepted
- Date: 2027-01-01

## Context and Problem Statement

Plex runs as a TrueNAS app.
[ADR 0001](0001-use-talos-for-home-ad-hoc-services.md) is inconsistent
about where it belongs. Its workload framing keeps TrueNAS as the
storage and Plex appliance, but its phase 1 risks expect Plex's
transcode path on the cluster. #246 plans to move Plex there.

Work on Plex's logs (#153) and usage signals (#1379) waits on this
choice. The host decides where Plex's config and logs live, which tasks
snapshot and copy them, and how Grafana Alloy reads them.

Where should Plex run?

## Decision Drivers

- **Transcoding.** The TrueNAS Atom C3338 has no integrated GPU, so it
  has no QuickSync. Its 2 cores at 1.5 GHz already peak at 87–99% CPU
  utilization.
- **Memory.** TrueNAS averages about 1.5 GB available out of 16 GB.
  Upgrading from 8 GB stopped Plex's out-of-memory hangs, so Plex
  already uses the added memory.
- **Media access.** The library lives on the TrueNAS pool. Any other host
  reads it over Network File System (NFS) on the storage virtual LAN
  (VLAN), limited by TrueNAS's 1G ports.
- **Config and log placement.** The pool's recursive snapshot tasks
  snapshot everything under the `plex` dataset, and Cloud Sync task 11
  copies it to Google Drive. Log files there would be
  re-uploaded on every run and put client addresses and watch history
  offsite.
- **Blast radius.** A fault in Plex shouldn't take down storage or home
  automation.
- **Keep TrueNAS to storage.** The operator's direction is to run as
  little as possible directly on TrueNAS, and to move services to Talos
  as it comes online.

## Considered Options

- **TrueNAS apps**, as today. Reads media from the local pool. Can't
  transcode in hardware, has no memory to spare, and keeps Plex on
  TrueNAS. Its config sits under the synced and snapshotted `plex`
  dataset, where persistent logs would land too.
- **The Talos cluster** (#241, #246). The cluster's hardware nodes are mini
  PCs, and #242 requires one with an Intel GPU with QuickSync. Plex runs as a
  singleton pinned to that node, with its config on iSCSI and media on
  NFS, both from TrueNAS. Waits on the hardware purchase in #242.
- **The Home Assistant box.** A separate mini PC, but every automation
  in the house runs there, and it's reachable from the internet through
  Nabu Casa, Home Assistant's cloud remote-access service. Its services
  run as Home Assistant add-ons, so Plex would be managed outside the
  repository's declarative tooling.
- **A VM on TrueNAS.** Has the CPU and memory limits of the TrueNAS apps
  option, plus the VM's own overhead, and has no GPU to pass through.
- **A VM on other hardware.** Needs a new host, like the cluster, but
  makes Plex a hand-managed one-off, which ADR 0001 exists to avoid.

## Decision Outcome

Chosen option: **the Talos cluster**. It's the only option that moves
Plex's compute off TrueNAS without sharing a host with home automation
or adding a hand-managed host, and #242 requires its node to transcode
in hardware. It also takes Plex's config and logs out of the
files Cloud Sync task 11 copies offsite.

Plex stays a TrueNAS app until #246 migrates it. This supersedes ADR
0001's statement that TrueNAS stays the Plex appliance. TrueNAS stays
the storage appliance.

### Consequences

- Plex would transcode with QuickSync once #246 migrates it and
  validates hardware transcoding.
- Plex's memory and CPU use would leave TrueNAS.
- Plex still depends on TrueNAS, which serves Plex's config volume and
  media over the network. A TrueNAS reboot stops Plex on the cluster
  too.
- The config database would move to an iSCSI volume. Cloud Sync copies
  files, not volumes, so the config's offsite copy needs another
  mechanism when #246 lands.
- Work on Plex's logs and usage signals on TrueNAS (#153, #1379) lasts
  only until #246 lands, so it should cost as little as possible.
