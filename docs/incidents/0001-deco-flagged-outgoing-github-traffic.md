<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Deco flagged outgoing GitHub traffic from the Chromebook dock

- Grafana IRM incident:
  [1](https://alunduil.grafana.net/a/grafana-irm-app/incidents/1/deco-ips-flagged-outgoing-github-traffic-from-the-chromebook-dock)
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

Each terminal tab runs `lazygit`, which fetches from `origin` over SSH
every 60 seconds [by
default](https://github.com/jesseduffield/lazygit/blob/v0.66.3/docs/Config.md?plain=1#L602),
and about five tabs were open. Several
Claude Code sessions were also fetching and pushing to GitHub. SSH to
`github.com` had no connection sharing, so every fetch and push opened
a new connection.

The Deco runs HomeShield Security+. TP-Link's [HomeShield feature
overview](https://community.tp-link.com/us/home/kb/detail/412796)
defines an outgoing attack as suspicious traffic that suggests a device
on the network is the victim of, or taking part in, a brute-force
attack.
The Deco blocks the traffic with a rule that lasts until someone turns
off intrusion prevention or the Deco restarts.

## Impact

None observed. At 13:33 the Deco blocked two events from the Chromebook
dock to `20.254.76.112`. Pushes and fetches to that address succeeded
afterward, at 13:57 and through the reproduction runs at 14:12 to 14:16.

## Root cause

Established:

- The source was the Chromebook dock.
- The target was GitHub. `20.254.76.112/28` is listed for web, git, and
  Copilot in GitHub's [published address
  ranges](https://api.github.com/meta).
- `penguin` connects to that exact address over SSH. At 13:57
  `github.com` resolved to it, and `penguin` had just closed a
  connection to it on port 22.
- About seven SSH connections from `penguin` to `github.com` opened
  between 13:32:55 and 13:33:15. They came from a new worktree and its
  terminal tab, a Claude Code fetch, and the background `lazygit`
  fetches.

Ruled out:

- SSH connection volume on its own. Three bursts pinned to
  `20.254.76.112:22` didn't trigger an alert: 10 connections in 20
  seconds, 20 in 10 seconds, and a clone with fetches matching the
  13:33 mix.
- Routine traffic. Intrusion prevention has fired 6 times in 443 days,
  while `lazygit` and Claude Code reach GitHub over SSH every day.
  2026-11-28 had about 290 Claude Code git operations and no alert.
- Two other Deco findings: router logins from alunduil's phone through
  the Deco app, and a web protection block on 2026-11-28 from a
  different device.

Not tested:

- Browser re-authentication to GitHub. Chrome history shows a GitHub
  "Confirm access" page, GitHub's [sudo
  mode](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/sudo-mode)
  prompt, at 13:32, the minute before the alert.
  alunduil confirmed access on that page, then deleted a repository.
  The page appears once in a week of history. On 2026-11-28 alunduil
  visited other sensitive GitHub settings pages without
  re-authenticating, and no alert fired. This traffic comes from
  ChromeOS, so `penguin` can't see it, and no reproduction run
  included it.
- The rule itself. The Deco app shows no rule name, and its system log
  records no intrusion prevention events.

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
IRM incident at 13:46. alunduil was commander, and Claude Code
investigated.

## Remediation

None needed. The Deco blocked the events itself at 13:33, so the time
to mitigate was zero.

## Prevention

- Done: the Deco app names the dock client after the Chromebook.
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
