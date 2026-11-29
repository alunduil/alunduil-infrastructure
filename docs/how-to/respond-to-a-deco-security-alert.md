<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Respond to a Deco security alert

Use this when Deco HomeShield flags outgoing traffic from a client on the
home network. The alert keeps the client name and source IP for seven days;
capture the details first, then work out which asset was involved.

The [asset register](../reference/asset-register.md) maps a Deco network
client to an asset, and the [first Deco incident](../incidents/0001-deco-flagged-outgoing-github-traffic.md)
records what was missing during the earlier occurrences.

## Capture the alert

1. Screenshot every event detail before the seven-day window expires. Note
   the client name and source IP shown by Deco. Do not record the MAC from
   the alert: a client name and source IP identify the interface, while the
   MAC can belong to another one (the dock rather than the Chromebook's
   Wi-Fi client in the first incident).
2. If the source is the Chromebook, check Chrome history around the alert
   time for a sign-in or "Confirm access" page on the target site. Such a
   page preceded the first alert but not the second, so treat it as a cheap
   check rather than a necessary trigger.
3. If the target is GitHub, read the [GitHub security log](https://github.com/settings/security-log)
   for events near the alert time.
4. Query `penguin`'s outbound connections in Loki for the alert's minute;
   the query is described in [alunduil-chezmoi#1350](https://github.com/alunduil/alunduil-chezmoi/issues/1350).
5. Start `chrome://net-export` on the Chromebook if the alert may recur, so
   the next occurrence has a network trace.
6. Export the Deco system log. Its own export holds about an hour, so take
   it promptly.
7. Within seven days, send the app log to TP-Link support (FAQ 3791) and
   ask which rule fired. The app shows no rule name.
8. Open a Grafana IRM incident. If this is a recurrence with an unknown
   cause, reopen the existing incident instead of opening a second one.

## Identify the client

Use the client name and source IP from the alert with the asset register to
find the asset. ChromeOS host traffic is not visible from `penguin`, so a
missing Loki result does not mean the Chromebook made no connection.

`github.com` rotates addresses on a 60-second DNS time-to-live. Resolve a
fresh address immediately before any reproduction, rather than reusing one
captured earlier.