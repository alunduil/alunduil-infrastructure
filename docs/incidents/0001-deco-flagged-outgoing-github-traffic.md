<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Deco flagged outgoing GitHub traffic from the Chromebook

- Grafana IRM incident:
  [1](https://alunduil.grafana.net/a/grafana-irm-app/incidents/1/deco-flagged-outgoing-github-traffic-from-the-chromebook)
- Severity: Minor
- Started: 2026-11-29 13:33 UTC
- Recurred: 2026-11-29 19:15 and 22:16, 2026-11-30 18:08 UTC
- Resolved: 2026-11-30 18:46 UTC
- Root cause: unknown

## Background

`penguin`, the operator workstation, is a container in the Chromebook's
Linux virtual machine (Crostini). ChromeOS translates its addresses, so
the Deco sees the Chromebook as one of two clients: the dock's network
adapter or the Chromebook's Wi-Fi. The Deco can't tell ChromeOS traffic
from `penguin` traffic, and `penguin` can't see ChromeOS traffic.

About five terminal tabs run `lazygit`, which fetches from `origin` over
SSH every 60 seconds [by
default](https://github.com/jesseduffield/lazygit/blob/v0.66.3/docs/Config.md?plain=1#L602).
Claude Code sessions also fetch and push to GitHub. SSH to `github.com`
has no connection sharing, so every fetch and push opens a new
connection.

The Deco runs HomeShield Security+. TP-Link's [HomeShield feature
overview](https://community.tp-link.com/us/home/kb/detail/412796)
describes an outgoing attack as suspicious traffic that suggests a
device on the network is the victim of, or taking part in, a
brute-force attack. The Deco app names no rule and doesn't export its
events.

## Impact

None observed. The Deco app recorded two "Defended against a OUTGOING
attack" events from the Chromebook at each of these times:

- 2026-11-29 13:33, to `20.254.76.112`.
- 2026-11-29 19:15, to `4.159.197.192`.
- 2026-11-29 22:16, to `20.26.68.64`.
- 2026-11-30 18:08, to `4.234.31.128`.

TP-Link's page says the Deco creates a blocking rule for this alert but
doesn't say what the rule blocks. No block was seen: `penguin`
completed a connection to `20.254.76.112` at 13:57, and every
reproduction connection to it from 14:12 to 14:16 succeeded.

## Root cause

Established:

- The source was the Chromebook every time: the dock three times, and
  the Wi-Fi at 19:15.
- A Deco alert's client name and source IP identify the interface. Its
  MAC can belong to the other interface. The 19:15 events name the
  Wi-Fi client at `192.168.68.53` but carry the dock's MAC.
- The target was GitHub every time. Each address falls in a `/28` that
  GitHub's [published address ranges](https://api.github.com/meta) list
  for web, git, and Copilot.

Ruled out:

- `penguin`'s connection volume. Its outbound connection opens per
  minute don't track the alerts. At 22:16 they sat at the idle baseline
  of about 25. At 18:08 they were 42, below peaks of 141 and 142 five
  minutes earlier. At 19:15 they had been above 230 since 19:11.
- SSH bursts. Bursts pinned to `20.254.76.112:22` didn't trigger an
  alert: 10 connections in 20 seconds, 20 in 10 seconds, and a clone
  with fetches matching the 13:33 mix. Nor did 20 connections in 10
  seconds to a freshly resolved `github.com` address.
- Browser re-authentication. A GitHub "Confirm access" page, the [sudo
  mode](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/sudo-mode)
  prompt, appeared a minute before the 13:33 alert. None preceded the
  others, going by Chrome history and GitHub's security log.
- Page loads. Chrome history shows none from 22:05 to 22:20.
- Unlocking the Chromebook. Unlocks preceded three alerts by 19 to 32
  minutes, and the 19:15 alert followed none.
- Two other Deco findings: router logins from alunduil's phone, and a
  web protection block on 2026-11-28 from a different device.

Not tested:

- Background traffic from ChromeOS or open Chrome tabs. Nothing on the
  estate can observe it.
- The rule itself. The Deco app shows no rule name.

Sources for the diagnosis:

- Deco app screenshots and the Deco system log in Loki.
- `penguin`'s node and process metrics, its journal, and a connection
  poller on `penguin`.
- Claude Code session transcripts, Chrome history, and GitHub's
  security log.
- GitHub's published address ranges and TP-Link documentation.
- The reproduction runs.

## Detection

alunduil saw every pair of events in the Deco app, at most 25 minutes
after they happened. Grafana saw nothing: Loki collects the Deco
system log, and it holds no intrusion prevention events.

## Escalation

alunduil opened an investigation with Claude Code, which declared the
IRM incident at 13:46. alunduil was commander, and Claude Code
investigated. alunduil resolved it at 14:20 with the cause unknown, to
watch for a recurrence. The 19:15 events reopened it at 19:26. After
the 2026-11-30 recurrence, alunduil resolved it at 18:46 with the cause
still unknown. With no impact in four recurrences, the investigation
stopped until a network that can observe ChromeOS traffic replaces
the Deco.

## Remediation

None needed, since nothing was affected.

## Prevention

- Done: the Deco app now names the dock client after the dock.
- [#1471](https://github.com/alunduil/alunduil-infrastructure/issues/1471):
  after the move, the replacement gateway's intrusion detection names
  the rule behind each alert, and its events reach Grafana.
- [alunduil-chezmoi#1350](https://github.com/alunduil/alunduil-chezmoi/issues/1350):
  `penguin`'s outbound connections are queryable in Loki by
  destination, port, and process.
- [#1446](https://github.com/alunduil/alunduil-infrastructure/issues/1446):
  the asset register maps the Chromebook's dock and Wi-Fi clients to
  `penguin`.
- [#1448](https://github.com/alunduil/alunduil-infrastructure/issues/1448):
  a how-to covers responding to a Deco security alert.
