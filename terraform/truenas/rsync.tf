# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Pulls D-15's media library nightly. The schedule is in TrueNAS's local time.
resource "truenas_rsync_task" "nicks_media" {
  path      = "/mnt/volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/media/Nick's Media"
  user      = "alunduil"
  mode      = "SSH"
  direction = "PULL"
  # The keychain credential names the remote host, so remotehost stays unset.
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
    # Downloads in progress, renamed before the run ends: rsync reports them
    # as vanished and the task fails.
    "--exclude=*.part",
    # The source denies read on this file, which fails every run with code 23.
    "--exclude=The.Breadwinner.2017.1080p.BDRip.NewStation.mkv",
  ]
}

import {
  to = truenas_rsync_task.nicks_media
  id = "1"
}
