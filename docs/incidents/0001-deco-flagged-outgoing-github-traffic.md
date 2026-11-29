<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Deco intrusion prevention flagged outgoing GitHub traffic

- Grafana IRM incident: 1
- Severity: Minor
- Started: 2026-11-29 13:33 UTC
- Resolved: 2026-11-29 14:20 UTC
- Root cause: unknown

## Background

`penguin`, the operator workstation, is a Crostini container on a
Chromebook. ChromeOS translates its addresses, so the Deco sees all of
the Chromebook's traffic as one client: the Chromebook's wired dock.
Before this incident the Deco app listed that client under the
generated name `Computer_9185`.

Five terminal tabs each ran `lazygit`, which fetches from `origin` over
SSH every 60 seconds by default. Several Claude Code sessions were also
fetching and pushing to GitHub. SSH to `github.com` had no connection
sharing, so every fetch and push opened a new connection.

The Deco runs HomeShield Security+. TP-Link's [HomeShield feature
overview](https://community.tp-link.com/us/home/kb/detail/412796)
defines an outgoing attack as suspicious traffic suggesting a device on
the network is the victim of, or taking part in, a brute-force attack.
The Deco blocks the traffic with a rule that lasts until someone turns
off intrusion prevention or the Deco restarts.

## Impact

No impact observed. At 13:33 the Deco blocked two events from the
Chromebook dock to `20.254.76.112`. That address is in a GitHub range
(`20.254.76.112/28`, listed for web, git, and Copilot in
`api.github.com/meta`). Pushes and fetches to the address succeeded
afterward, at 13:57 and through the reproduction runs at 14:12 to 14:16.

## Root cause

Unknown.

Established:

- The source was the Chromebook dock, and the target was GitHub.
- `penguin` connects to that exact address over SSH. At 13:57
  `github.com` resolved to it, and `penguin` held a closed connection
  to it on port 22.
- About seven SSH connections from `penguin` to `github.com` opened
  between 13:32:55 and 13:33:15. A new worktree and its terminal tab,
  a Claude Code fetch, and the background `lazygit` fetches made them.

Ruled out as enough on its own:

- SSH connection volume. Three bursts pinned to `20.254.76.112:22`
  didn't trigger an alert: 10 connections in 20 seconds, 20 in 10
  seconds, and a clone with fetches matching the 13:33 mix.
- Routine traffic. Intrusion prevention has fired 6 times in 443 days,
  while `lazygit` and Claude Code reach GitHub over SSH every day.
  2026-11-28 had about 290 Claude Code git operations and no alert.

Candidate, not tested: browser re-authentication to GitHub. Chrome
history shows a GitHub "Confirm access" page at 13:32, the minute
before the alert. alunduil confirmed access there and then deleted a
repository. That page appears once in a week of history, and 2026-11-28
had other sensitive GitHub settings pages with no re-authentication and
no alert. This traffic comes from ChromeOS, so `penguin` can't see it,
and none of the reproduction runs included it.

Also not tested: the rule itself. The Deco app shows no rule name, and
its system log records no intrusion prevention events.

Sources for the diagnosis:

- Deco app screenshots and the Deco system log in Loki.
- `penguin`'s node and process metrics, and a connection poller on
  `penguin`.
- Claude Code session transcripts and Chrome history.
- GitHub's published address ranges and TP-Link documentation.
- The reproduction runs.

## Detection

The Deco app notified alunduil of the 13:33 events, and alunduil
captured them at 13:39: about 6 minutes to detect. Grafana saw
nothing, because intrusion prevention events never reach the Deco
system log that Loki collects.

## Escalation

alunduil opened an investigation with Claude Code, which declared the
IRM incident at 13:46. alunduil was commander. Claude Code
investigated, with parallel agents for session transcripts, TP-Link
documentation, and the week's telemetry.

## Remediation

None needed. The Deco blocked the events itself at 13:33, so the time
to mitigate was zero.

During the investigation alunduil renamed the dock client in the Deco
app. Claude Code checked two other Deco findings and found them
unrelated: router logins from alunduil's phone, and a web protection
block on 2026-11-28. alunduil resolved the incident at 14:20 with the
cause unknown.

## Prevention

- [alunduil-chezmoi#1350](https://github.com/alunduil/alunduil-chezmoi/issues/1350):
  `penguin`'s outbound connections are queryable in Loki by
  destination, port, and process.
- [alunduil-chezmoi#1351](https://github.com/alunduil/alunduil-chezmoi/issues/1351):
  SSH to `github.com` reuses one connection per burst. This reduces
  connection churn but isn't a confirmed fix.
- [#1446](https://github.com/alunduil/alunduil-infrastructure/issues/1446):
  the asset register maps the Chromebook's network client to `penguin`.
- [#1447](https://github.com/alunduil/alunduil-infrastructure/issues/1447):
  Deco intrusion prevention events reach Grafana.
- [#1448](https://github.com/alunduil/alunduil-infrastructure/issues/1448):
  a how-to covers responding to a Deco security alert, including
  checking Chrome history and GitHub's security log for
  re-authentication near the alert.
