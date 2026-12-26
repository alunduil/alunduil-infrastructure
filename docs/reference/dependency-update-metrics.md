<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Dependency update metrics

Definitions of the metrics the Dependency updates dashboard shows, each
stated as the GitHub fields it reads.

## Scope

Covers the `alunduil` repositories Terraform manages and every active
`dungeon-studio` and `qua-world` repository. The fields come from the
Grafana GitHub data source's Pull Requests query.

[Delivery metrics](delivery-metrics.md) defines the DORA and SPACE metrics.

## Terms

Window
: The 30 days before each hourly evaluation of the recording rules. The
  dashboard's time range picks which evaluations to show.

Renovate PR
: A PR authored by `renovate[bot]`. It counts in the window that contains
  its `closed_at`. Open PRs don't count.

## Outcomes

Each closed Renovate PR has one outcome:

Automerged
: Merged by a GitHub App, normally Renovate. The query returns an empty
  `merged_by_login` for every App.

Manually merged
: Merged by a person.

Unmerged
: Closed without merging.

## Time to merge

Median and 90th percentile, computed separately for automerged and
manually merged PRs, of:

```text
merged_at − created_at
```

Each repository's own values are exact, interpolating linearly between the
two nearest PRs. Values that pool repositories interpolate within histogram
buckets.

## Recorded metrics

The recording rules write these series to the `grafanacloud-prom` data
source, one set per repository. Each series carries `owner`, `repository`
and `outcome` labels. An `outcome` is `automerged`, `manually_merged` or
`unmerged`.

`renovate_pull_requests`
: Renovate PRs closed in the window.

`renovate_time_to_merge_quantile_seconds`
: Time to merge at the quantile in the `quantile` label, `0.5` or `0.9`. The
  value is `-1` when no PR in the window has the outcome.

`renovate_time_to_merge_seconds_bucket`
: Renovate PRs merged within `le` seconds.

## Hand counts

To reproduce a metric for one repository, search GitHub for its closed
Renovate PRs, then read who merged each one on its conversation tab.
Replace the dates and repository name:

```text
is:pr author:app/renovate is:closed closed:2026-10-19..2026-10-25 repo:alunduil/alunduil-infrastructure
```
