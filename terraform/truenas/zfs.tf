# SPDX-FileCopyrightText: 2027 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Schedules are in TrueNAS's local time.
resource "truenas_scrub_task" "pool" {
  pool      = 1
  threshold = 28

  schedule = {
    minute = "0"
    hour   = "0"
    dom    = "*"
    month  = "*"
    dow    = "sun"
  }
}

import {
  to = truenas_scrub_task.pool
  id = "1"
}

locals {
  snapshot_tasks = {
    monthly = { id = 1, lifetime_unit = "YEAR", lifetime_value = 2, suffix = "2y", hour = "0", dom = "1", dow = "*" }
    weekly  = { id = 2, lifetime_unit = "MONTH", lifetime_value = 2, suffix = "2m", hour = "0", dom = "*", dow = "sun" }
    daily   = { id = 3, lifetime_unit = "WEEK", lifetime_value = 2, suffix = "2w", hour = "0", dom = "*", dow = "*" }
    hourly  = { id = 4, lifetime_unit = "DAY", lifetime_value = 2, suffix = "2d", hour = "*", dom = "*", dow = "*" }
  }
}

resource "truenas_periodic_snapshot_task" "pool" {
  for_each = local.snapshot_tasks

  dataset   = "volume-7e99f60b-f655-4fd1-b03a-099d965d2e30"
  recursive = true
  exclude = [
    "volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/takeout",
    "volume-7e99f60b-f655-4fd1-b03a-099d965d2e30/tlazolteotl",
  ]
  naming_schema  = "auto-%Y%m%d.%H%M-${each.value.suffix}"
  lifetime_unit  = each.value.lifetime_unit
  lifetime_value = each.value.lifetime_value

  schedule = {
    minute = "0"
    hour   = each.value.hour
    dom    = each.value.dom
    month  = "*"
    dow    = each.value.dow
    begin  = "00:00"
    end    = "23:59"
  }
}

import {
  for_each = local.snapshot_tasks
  to       = truenas_periodic_snapshot_task.pool[each.key]
  id       = tostring(each.value.id)
}
