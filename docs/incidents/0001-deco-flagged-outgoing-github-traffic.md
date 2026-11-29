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
Chromebook. ChromeOS translates its addresses, so while docked the
Chromebook's traffic reaches the Deco as one client: the Chromebook's
wired dock. The Deco app listed that client as `Computer_9185`.

Each terminal tab runs `lazygit`, which fetches from `origin` over SSH
every 60 seconds [by
default](https://github.com/jesseduffield/lazygit/blob/v0.66.3/docs/Config.md?plain=1#L602),
and about five tabs were open. Several Claude Code sessions were also
fetching and pushing to GitHub. SSH to `github.com` had no connection
sharing, so every fetch and push opened a new connection.

The Deco runs HomeShield Security+. TP-Link's [HomeShield feature
overview](https://community.tp-link.com/us/home/kb/detail/412796)
describes an outgoing attack as suspicious traffic that suggests a
device on the network is the victim of, or taking part in, a
brute-force attack. The page says the Deco creates a blocking rule for
this alert but doesn't say what the rule blocks.

## Impact

None observed. At 13:33 the Deco app recorded two "Defended against a
OUTGOING attack" events from the Chromebook dock to `20.254.76.112`. No
block was seen: `penguin` completed a connection to that address at
13:57, and every reproduction connection to it from 14:12 to 14:16
succeeded.

## Root cause

Established:

- The source was the Chromebook dock.
- The target was GitHub. `20.254.76.112/28` is listed for web, git, and
  Copilot in GitHub's [published address
  ranges](https://api.github.com/meta).
- `penguin` connects to that exact address over SSH. At 13:57
  `github.com` resolved to it, and `penguin` had just closed a
  connection to it on port 22.
- Session transcripts put an estimated seven SSH connections from
  `penguin` to `github.com` between 13:32:55 and 13:33:15. They came
  from a new worktree and its terminal tab, a Claude Code fetch, and
  the background `lazygit` fetches.

Ruled out:

- SSH connection volume on its own. Three bursts pinned to
  `20.254.76.112:22` didn't trigger an alert: 10 connections in 20
  seconds, 20 in 10 seconds, and a clone with fetches matching the
  13:33 mix.
- Routine traffic. The app counts 6 intrusion prevention events in
  total, with Security+ active for 443 days, while `lazygit` and Claude
  Code reach GitHub over SSH daily. On 2026-11-28 Claude Code ran up to
  290 git operations, and the app shows no event that day.
- Two other Deco findings: router logins from alunduil's phone, and a
  web protection block on 2026-11-28 from a different device.

Not tested:

- Browser re-authentication to GitHub. Chrome history shows a GitHub
  "Confirm access" page, GitHub's [sudo
  mode](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/sudo-mode)
  prompt, at 13:32, the minute before the alert. alunduil confirmed
  access on that page, then deleted a repository. The page appears once
  in four days of history. On 2026-11-28 alunduil visited other
  sensitive GitHub settings pages, history shows no "Confirm access"
  page, and the app shows no event. This traffic comes from ChromeOS,
  so `penguin` can't see it, and no reproduction run included it.
- The rule itself. The Deco app shows no rule name, and a week of the
  Deco system log holds no intrusion prevention events.

Sources for the diagnosis:

- Deco app screenshots and the Deco system log in Loki.
- `penguin`'s node and process metrics, and a connection poller on
  `penguin`.
- Claude Code session transcripts and Chrome history.
- GitHub's published address ranges and TP-Link documentation.
- The reproduction runs.

## Detection

alunduil saw the 13:33 events in the Deco app and captured them at
13:39, about 6 minutes after the event. Grafana saw nothing: a week of
the Deco system log that Loki collects holds no intrusion prevention
events.

## Escalation

alunduil opened an investigation with Claude Code, which declared the
IRM incident at 13:46. alunduil was commander, and Claude Code
investigated.

## Remediation

None needed, since nothing was affected.

## Prevention

- Done: the Deco app now names the dock client after the dock.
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
