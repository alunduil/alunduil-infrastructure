<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Configure the TrueNAS config backup

Push dated tars of the TrueNAS configuration database to Google Drive on a
schedule.

## Prerequisites

- The `config-backups` dataset exists on the pool.
- A Google Drive credential is available to Cloud Sync.

## Deploy the pre-script

Run `just truenas`. It uploads `scripts/truenas-config-backup.sh` into the
`config-backups` dataset, and uploads it again whenever the script changes.
[Apply Terraform to TrueNAS](apply-terraform-to-truenas.md) covers the
recipe's prerequisites.

## Create a Cloud Sync task

Under **Data Protection → Cloud Sync Tasks**, add a task with these settings:

- **Credential**: the Google Drive backup credential.
- **Direction**: `PUSH`.
- **Remote folder**: `/truenas-config-backups`. Every tar holds
  `pwenc_secret`, so read access to this folder is equivalent to root on the
  TrueNAS box.
- **Directory/Files**:
  `/mnt/volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/config-backups`.
- **Schedule**: daily at 00:00, ahead of the 02:00 takeout pull so the two
  transfers don't contend for the box's two cores.
- **Pre-Script**:
  `/mnt/volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/config-backups/truenas-config-backup.sh`.
