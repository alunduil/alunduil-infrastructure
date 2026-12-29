# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# The schedule is in TrueNAS's local time.
resource "truenas_rsync_task" "nicks_media" {
  path      = "/mnt/volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/media/Nick's Media"
  user      = "alunduil"
  mode      = "SSH"
  direction = "PULL"
  # The keychain credential holds the remote host.
  ssh_credentials = 6
  remotepath      = "/var/lib/home/media"

  schedule = {
    minute = "0"
    hour   = "0"
    dom    = "*"
    month  = "*"
    dow    = "*"
  }

  extra = [
    "--exclude=.*",
    # Unfinished downloads. rsync fails when one finishes mid-run.
    "--exclude=*.part",
    # D-15 denies read on this file.
    "--exclude=The.Breadwinner.2017.1080p.BDRip.NewStation.mkv",
  ]
}

import {
  to = truenas_rsync_task.nicks_media
  id = "1"
}
