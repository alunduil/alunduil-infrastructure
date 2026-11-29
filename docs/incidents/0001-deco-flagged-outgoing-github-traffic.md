<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Deco flagged outgoing GitHub traffic from the Chromebook

- Grafana IRM incident:
  [1](https://alunduil.grafana.net/a/grafana-irm-app/incidents/1/deco-flagged-outgoing-github-traffic-from-the-chromebook)
- Severity: Minor
- Started: 2026-11-29 13:33 UTC
- Recurred: 2026-11-29 19:15 UTC
- Status: active, reopened 2026-11-29 19:26 UTC
- Root cause: unknown
- Resolves when: a change makes a recurrence unlikely, or evidence
  shows the alerts are Deco false positives

## Background

`penguin`, the operator workstation, is a container in the Chromebook's
Linux virtual machine (Crostini). ChromeOS translates its addresses, so
the Deco sees the Chromebook as one of two clients: the dock's network
adapter or the Chromebook's Wi-Fi. The Deco can't tell ChromeOS traffic
from `penguin` traffic. The Deco app listed the dock client as
`Computer_9185`.

About five terminal tabs were open, and each tab starts `lazygit`. It
fetches from `origin` over SSH every 60 seconds [by
default](https://github.com/jesseduffield/lazygit/blob/v0.66.3/docs/Config.md?plain=1#L602).
Several Claude Code sessions were also
fetching and pushing to GitHub. SSH to `github.com` had no connection
sharing, so every fetch and push opened a new connection.

The Deco runs HomeShield Security+. TP-Link's [HomeShield feature
overview](https://community.tp-link.com/us/home/kb/detail/412796)
describes an outgoing attack as suspicious traffic that suggests a
device on the network is the victim of, or taking part in, a
brute-force attack.

## Impact

None observed. At 13:33 the Deco app recorded two "Defended against a
OUTGOING attack" events from the Chromebook to `20.254.76.112`.
At 19:15 it recorded two more to `4.159.197.192`. TP-Link's page says
the Deco creates a blocking rule for this alert but doesn't say what
the rule blocks. No block was seen: `penguin` completed a connection
to `20.254.76.112` at 13:57, and every
reproduction connection to it from 14:12 to 14:16 succeeded.

## Root cause

Established:

- The source was the Chromebook both times.
- A Deco alert's client name and source IP identify the interface. Its
  MAC can belong to the other interface. The 19:15 events name the
  Wi-Fi client at `192.168.68.53` but carry the dock's MAC.
- The target was GitHub both times. `20.254.76.112/28` and
  `4.159.197.192/28` are listed for web, git, and Copilot in GitHub's
  [published address ranges](https://api.github.com/meta).
- `penguin` connects to `20.254.76.112` over SSH. At 13:57
  `github.com` resolved to it, and `penguin` had just closed a
  connection to it on port 22.
- Both alerts came during concurrent GitHub work from `penguin`:
  - 13:32:55 to 13:33:15: about seven SSH connections to `github.com`
    came from a new worktree and its terminal tab, a Claude Code fetch,
    and background `lazygit` fetches. Session transcripts give the
    estimate.
  - 19:13 to 19:16: four Claude Code sessions ran `git` fetches,
    commits, and `gh api` calls.

Ruled out:

- SSH connection volume on its own. Three bursts pinned to
  `20.254.76.112:22` didn't trigger an alert: 10 connections in 20
  seconds, 20 in 10 seconds, and a clone with fetches matching the
  13:33 mix. At 19:57, 20 connections in 10 seconds to a freshly
  resolved `github.com` address didn't trigger one either.
- Routine traffic. The app counts 6 intrusion prevention events over
  443 days of Security+. `lazygit` and Claude Code reach GitHub over
  SSH every day. On 2026-11-28 Claude Code ran up to 290 git
  operations, and the app shows no event that day.
- Two other Deco findings: router logins from alunduil's phone, and a
  web protection block on 2026-11-28 from a different device.
- Browser re-authentication to GitHub as a necessary trigger. None
  preceded the 19:15 alert. Chrome history shows no GitHub "Confirm
  access" or settings page from 19:13 to 19:18. GitHub's security log
  has no event from 19:04 to 19:15. A "Confirm access" page, GitHub's
  [sudo
  mode](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/sudo-mode)
  prompt, did appear at 13:32, a minute before the first alert.

Not tested:

- The rule itself. The Deco app shows no rule name.

Sources for the diagnosis:

- Deco app screenshots and the Deco system log in Loki.
- `penguin`'s node and process metrics, and a connection poller on
  `penguin`.
- Claude Code session transcripts, Chrome history, and GitHub's
  security log.
- GitHub's published address ranges and TP-Link documentation.
- The reproduction runs.

## Detection

alunduil saw the 13:33 events in the Deco app and captured them at
13:39, about 6 minutes after the event. Grafana saw nothing. Loki
collects the Deco system log, and a week of it holds no intrusion
prevention events. alunduil also found the 19:15 events in the app;
Grafana again saw nothing.

## Escalation

alunduil opened an investigation with Claude Code, which declared the
IRM incident at 13:46. alunduil was commander, and Claude Code
investigated. alunduil resolved it at 14:20 with the cause unknown, to
watch for a recurrence. The 19:15 events reopened it at 19:26.

## Remediation

None needed, since nothing was affected.

## Prevention

- Done: the Deco app now names the dock client after the dock.
- [alunduil-chezmoi#1350](https://github.com/alunduil/alunduil-chezmoi/issues/1350):
  `penguin`'s outbound connections are queryable in Loki by
  destination, port, and process.
- [#1446](https://github.com/alunduil/alunduil-infrastructure/issues/1446):
  the asset register maps the Chromebook's dock and Wi-Fi clients to
  `penguin`.
- [#1447](https://github.com/alunduil/alunduil-infrastructure/issues/1447):
  Deco intrusion prevention events reach Grafana.
- [#1448](https://github.com/alunduil/alunduil-infrastructure/issues/1448):
  a how-to covers responding to a Deco security alert.
