# SPDX-FileCopyrightText: 2027 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# TrueNAS 25.10 has no smartd, so nothing else enables SMART after a power
# cycle or schedules its tests. The drives are SATA: without `-d sat`, smartctl
# detects them as SCSI and reads no attributes.
resource "truenas_init_shutdown_script" "smart_enable" {
  type    = "COMMAND"
  when    = "POSTINIT"
  command = "for d in /dev/sd?; do /usr/sbin/smartctl -s on -d sat \"$d\"; done"
  comment = "Enable SMART on all disks"
}

import {
  to = truenas_init_shutdown_script.smart_enable
  id = "1"
}

# The schedules are in TrueNAS's local time.
resource "truenas_cronjob" "smart_long_test" {
  user        = "root"
  description = "SMART long test"
  command     = "for d in /dev/sda /dev/sdb /dev/sdc /dev/sde; do /usr/sbin/smartctl -s on -d sat \"$d\"; /usr/sbin/smartctl -t long -d sat \"$d\";   done"

  schedule = {
    minute = "00"
    hour   = "0"
    dom    = "1"
    month  = "*"
    dow    = "*"
  }
}

import {
  to = truenas_cronjob.smart_long_test
  id = "1"
}

resource "truenas_cronjob" "smart_short_test" {
  user        = "root"
  description = "SMART short test"
  command     = "for d in /dev/sda /dev/sdb /dev/sdc /dev/sde; do /usr/sbin/smartctl -s on -d sat \"$d\"; /usr/sbin/smartctl -t short -d sat \"$d\";   done"

  schedule = {
    minute = "0"
    hour   = "0"
    dom    = "*"
    month  = "*"
    dow    = "sun"
  }
}

import {
  to = truenas_cronjob.smart_short_test
  id = "2"
}
