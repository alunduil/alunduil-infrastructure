# SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com>
# SPDX-License-Identifier: MIT

# Records the Renovate metrics in docs/reference/delivery-metrics.md. Each
# repository gets its own rules, as in dora_metrics.tf, because one query
# across an owner's repositories outlasts the evaluation timeout.

locals {
  renovate_repositories = merge(
    { for name in keys(local.repositories) : "alunduil/${name}" => { owner = "alunduil", name = name } },
    {
      for path in [
        "dungeon-studio/dungeon-studio-infrastructure",
        "dungeon-studio/genshin.dungeon.studio",
        "dungeon-studio/renovate-config",
        "qua-world/qua-world",
      ] : path => { owner = split("/", path)[0], name = split("/", path)[1] }
    },
  )

  renovate_metrics = {
    pull_requests                  = "count"
    time_to_merge_seconds_bucket   = "bucket"
    time_to_merge_quantile_seconds = "quantile"
  }
}

resource "grafana_folder" "renovate" {
  title = "Renovate metrics"
  uid   = "renovate-metrics"
}

resource "grafana_rule_group" "renovate" {
  for_each = local.renovate_repositories

  name             = "${each.value.owner} ${each.value.name}"
  folder_uid       = grafana_folder.renovate.uid
  interval_seconds = local.dora_interval_seconds

  dynamic "rule" {
    for_each = local.renovate_metrics

    content {
      name = "${each.value.owner} ${each.value.name} ${rule.key}"
      # Two owners have a renovate-config, so the repository alone is
      # ambiguous.
      labels = { owner = each.value.owner, repository = each.value.name }

      record {
        metric = "renovate_${rule.key}"
        from   = "OUT"
      }

      data {
        ref_id         = "P"
        query_type     = "Pull_Requests"
        datasource_uid = grafana_data_source.github.uid
        relative_time_range {
          from = local.dora_window_seconds
          to   = 0
        }
        model = jsonencode({
          refId      = "P"
          queryType  = "Pull_Requests"
          datasource = { type = grafana_data_source.github.type, uid = grafana_data_source.github.uid }
          owner      = each.value.owner
          repository = each.value.name
          # timeField 0 searches by closed_at, which a merge also sets.
          options = { timeField = 0, query = "is:closed author:app/renovate" }
        })
      }

      data {
        ref_id         = "OUT"
        datasource_uid = "__expr__"
        relative_time_range {
          from = local.dora_window_seconds
          to   = 0
        }
        model = jsonencode({
          refId      = "OUT"
          type       = "sql"
          datasource = { type = "__expr__", uid = "__expr__" }
          # Each row becomes a series: the numeric column its value, the
          # string columns its labels.
          format = "alerting"
          expression = templatefile("${path.module}/renovate-metrics.sql.tftpl", {
            statistic = rule.value
            buckets   = local.dora_time_buckets_seconds
            quantiles = [0.5, 0.9]
          })
        })
      }
    }
  }
}
