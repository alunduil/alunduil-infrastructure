# Estate review sources

Agent briefs for the estate-review skill.

## Every brief

- Call only what the source section below lists.
- Use the window, history range and due-soon horizon your prompt gives. All
  three are UTC dates.
- Every claim carries its evidence — job or run ID, timestamp, error string,
  the exact query — and whether the source is authoritative (configuration)
  or a proxy (logs, alerts).
- Report each call that failed and each result you couldn't retrieve, without
  estimating the missing data.
- Structure: broken, working, unclassified, blind spots. About 800 words.
- Home addresses: fibre `45.133.123.x`, O2 mobile backup `82.132.x.x`.

## UptimeRobot

Covers E-01 (Plex) and the Home Assistant and NanoPi-NEO3 heartbeats (D-04).
Probe: `list-monitors`.

- Call only: `list-monitors`, `list-incidents` (page by cursor),
  `get-incident-details` for every incident, `get-monitor-details`,
  `get-monitor-stats`, `get-response-times`.
- The MCP server allows 20 requests a minute. On a rate-limit error, wait 60s
  and retry once.
- Report each monitor's status, and its uptime computed from incident
  durations — the stats call returns only an aggregate.
- Read the resolved IP from each Plex incident's request log, then classify:
  - All timeouts, and the IP moves from the fibre range to the mobile
    backup range: failover. DDNS then publishes a CGNAT address.
  - `no route to host` → `connection refused` → `503` → `200`, IP stable:
    TrueNAS restarting.
  - `connection timed out` on a stable fibre IP:
    - Starting Saturday 06:00 local (05:00Z in BST, 06:00Z in GMT) and
      lasting up to 8 minutes: the Deco's weekly restart. The "Weekly Deco
      Restart" maintenance window runs 06:00–06:15 GMT+0, so it covers the
      restart only in GMT. A GMT restart that opens an incident means
      suppression failed.
    - 1–4 minutes at any other time: a WAN blip.
  - Cause `100001`: DNS resolution.
  - Anything else: unclassified.
- An unclassified overnight drop or failover goes in as a question for
  alunduil: did planned work by g.network, the fibre ISP, cover it? Its
  notices typically run 22:00–06:00 local.
- A Plex outage and a Home Assistant heartbeat miss in the same minute mean
  the whole home link dropped.
- Flag assets in the register with no monitor.
- Leave domain expiry to the RDAP check. The monitors'
  `domainExpireDate` lags renewals.

## TrueNAS

Covers A-01, A-12 and D-02's backups. Call only these MCP tools: `system_info`,
`list_alerts`, `query_jobs` (filter by state FAILED and ABORTED, then by
RUNNING and WAITING), `query_pools`, `get_scrub_status`, `query_apps`,
`check_updates`, `update_status`, `query_boot_environments`,
`get_system_metrics`, `get_disk_metrics`. Probe: `system_info`.

- `query_snapshots` stays off the list: it never finishes on this box's
  CPU.
- The middleware keeps only its latest 1,000 jobs, a few days at the
  15-minute cloud-sync cadence. Say where coverage starts. Results of
  rsync and certificate jobs don't survive there; alerts and Loki carry them.
- Report jobs RUNNING for more than a day, and the WAITING jobs queued
  behind them.
- Report each job's start time to the second. Jobs carry no task ID, and
  the start time is what ties a job to its task.
- The MCP server has no cloud-sync or rsync configuration reader. Job error
  strings are the evidence; the per-task log in the UI holds the detail.
- A `Software NMI` IPMI alert created within minutes of a boot marks a
  reboot. An NMI alert created with no reboot nearby is the hang warning.
- Certificates: report the `truenas-acme-cert` expiry from its alerts.

## Grafana Cloud

Covers telemetry from A-01, A-02, A-03, A-06 and A-05 (D-11). Call only
`gcx api` GET requests, setting `GRAFANA_ORG_ID=1` on each:

```bash
ds=/api/datasources/proxy/uid
GRAFANA_ORG_ID=1 gcx api -o json \
  "$ds/grafanacloud-logs/loki/api/v1/query_range?query=..." 2>/dev/null
GRAFANA_ORG_ID=1 gcx api -o json \
  "$ds/grafanacloud-prom/api/v1/query_range?query=..." 2>/dev/null
GRAFANA_ORG_ID=1 gcx api -o json \
  "$ds/grafanacloud-alert-state-history/loki/api/v1/query_range?query=..." \
  2>/dev/null
```

URL-encode queries. Keep `2>/dev/null`, so the `gcx` hint line stays out of
the JSON. Loki caps a query at 30 days.

Probe: an instant query for `up{job="truenas"}` through
`grafanacloud-prom`. It passes when it returns a series.

What ships where:

- TrueNAS: Loki `{host="truenas"}`, syslog at info level plus audit,
  including the cron lines that launch each cloud-sync task
  (`midclt call cloudsync.sync <id>`);
  Prometheus `up{job="truenas"}`, `alloy_build_info`, and Netdata
  scraped by alloy.
- Home Assistant: Loki `{hostname="homeassistant"}`; Prometheus `hass_*`.
- slzb-mr4u: Loki `{host="slzb-mr4u"}`, event lines only, such as client
  connections and over-the-air firmware updates. Days without a line are
  normal; leave them out of the silences you report.
- penguin: Loki `{host="penguin"}`; Prometheus `integrations/unix`.
- NanoPi-NEO3: Loki `{instance="NanoPi-NEO3"}`; Prometheus
  `up{job="integrations/alloy"}` and `alloy_build_info`.

Report:

- Gaps in `up` and silences in log volume, each matched to a cause (app
  upgrade, reboot, power-off) or left unclassified.
- Error volume per host per day, and the top recurring messages per host
  with counts.
- DNS failures: `|~ "(?i)i/o timeout|SERVFAIL|no such host"`, and the
  resolver each one names.
- TrueNAS: reboot and shutdown audit events, OOM kills, `zed`, `cloudsync`
  errors including `rateLimitExceeded`, rsync and `certificate.renew_certs`
  failures, container restarts.
- Home Assistant: automation errors by entity and reason, integrations
  failing, Zigbee2MQTT disconnects, Nabu Casa connection errors, IP bans, and
  each host reboot logged as `Initialize host reboot using logind`, with its
  minute. Leave each reboot unclassified: the session that briefed you
  matches it.
- Alert rules: what fired, and anything in an error or no-data state.
  Read transitions with `{from="state-history"}` through the
  `grafanacloud-alert-state-history` call. Each line names the rule, its
  previous and current state, and the labels of the instance that fired.
  Report each firing with its rule's query and the firing window. If
  `gcx` can reach the query's data, run it for that window.

Under working:

- Gaps from penguin sleeping. It's a laptop.
- Home Assistant Core restarts within 2 minutes after Supervisor's `Updating
  Home Assistant to version` line.
- Zigbee devices that lose power to Home Assistant's holiday mode. Five or more
  sockets publish `"state":"OFF"` through Zigbee2MQTT within 10 seconds, and
  the devices go offline within 15 minutes.

Adaptive Metrics aggregates labels away on `hass_*_info` and change-time
series. A `<aggregated>` label is a known gap, not an empty result.

DNS failures on every host at once mean the home link dropped. If a local
connection, such as Zigbee2MQTT to the coordinator, also resets in the minute
of those failures, the fault that dropped the link is inside the house, not at
the ISP.

## GitHub

Covers A-09 and every repository in `terraform/*/repositories.tf`. Call only
`gh api` GET requests and `gh search`. Both use REST, which keeps the shared
GraphQL budget free. Probe: `gh api rate_limit`.

- Failed, cancelled and timed-out Actions runs per repository in the window
  (`/repos/{r}/actions/runs?created=>=YYYY-MM-DD`). Fetch the failing job's
  log tail for each recurring failure (`gh api --allow-escape-sequences
  .../actions/jobs/{id}/logs`). For a failure on one platform across
  repositories, record the runner image from the log and the last passing
  run on `main`.
- This repository: every Terraform Apply on `main`. A failed apply is drift
  until a later apply succeeds.
- Scheduled workflows that didn't run, and workflows not in the `active`
  state.
- Renovate: open PRs that predate the window or fail checks, and the
  Dependency Dashboard issue's error and rate-limit sections. Group a failure
  repeated across repositories as one finding.
- Open Dependabot, code scanning and secret scanning alerts. A 403 or 404
  means the feature is off.

## Network and cloud

Call only the read tools and commands named below.

Cloudflare (A-08): the Cloudflare MCP servers' read tools. The DNS report
caps at 6 hours on this plan, so query GraphQL `dnsAnalyticsAdaptiveGroups`
once, with `datetime_geq` and `datetime_leq` spanning the window.

Report response codes and zone settings modified in the window. Match any
modification against this repository's commits to `main`. Neither server
exposes DNSSEC, so list it under blind spots.

Before reporting a DNS record as added or removed, query the name with
`dig @brenna.ns.cloudflare.com`. A NOERROR count doesn't show that a name
exists: for a name with no records, Cloudflare returns `NOERROR` and a
compact-denial NSEC record.

Domain: RDAP `https://rdap.verisign.com/com/v1/domain/alunduil.com` for
expiry. Renewal is automatic at Squarespace; report the date only.

Google Cloud (A-07): `gcloud logging read --project=alunduil 'severity>=ERROR
AND timestamp>="<window start>" AND timestamp<"<window end>"'`. Then the Data
Access audit log, the source of Grafana's "Unexpected Data Access" alert:

```bash
gcloud logging read --project=alunduil \
  'logName="projects/alunduil/logs/cloudaudit.googleapis.com%2Fdata_access"
   AND NOT protoPayload.authenticationInfo.principalEmail=~"^github-deployer-"
   AND timestamp>="<window start>" AND timestamp<"<window end>"'
```

Report every Data Access call the query returns, grouped by principal, caller
IP and minute, with a count per group. Leave each group of alunduil's own
calls from outside the home addresses unclassified: the session that briefed
you asks alunduil about it. Every other group not listed under working is
broken.

Under working:

- alunduil's own calls from the home addresses.
- Denied anonymous `storage.objects.list` calls on the `blog.alunduil.com`
  bucket. Scanners make them.

Tailscale (A-10): `tailscale status --json`. Probe: the same call. It passes
when `BackendState` is `Running`. Any other state means the workstation is
signed out: ask alunduil to sign in. Report offline devices, except the
Chromecast, which joins only when alunduil needs a nonstandard exit node.
Report node keys expiring within the due-soon horizon or already expired,
and whether `homeassistant` and both exit nodes, `truenas` and `NanoPi-NEO3`,
are online. List these expired or expiring keys under working:

- Phones, tablets, Chromebooks and `RogXboxAllyX`, which renew at their
  next sign-in.
- `penguin`, the workstation, which alunduil renews from the CLI.
