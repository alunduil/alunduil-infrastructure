<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Network topology

Physical links of the home network (T-2): which Deco unit carries the
internet links, how the units reach each other, and what each device is
cabled to. IDs come from the [asset register](asset-register.md).

Verified 2026-12-29.

## Scope

Out of scope:

- Per-device addresses.
- Wi-Fi clients. Every Deco unit serves them.
- Zones, trust, and exposure. The asset register holds those.

An `Unverified` link is one no measurement or record confirmed at the
verification date.

## Diagram

Solid lines are cables. Dotted lines are radio links, except the
Bedroom Deco's: both its medium and the unit it reaches are
`Unverified`.

```mermaid
flowchart LR
  gnetwork(("g.network"))
  o2(("O2"))
  nokia["Nokia modem"]
  x50["Deco X50-5G"]
  brostrend["BrosTrend switch"]
  xbox["Xbox Series X"]
  truenas["A-01 truenas"]
  bmc["A-01 BMC"]
  ha["A-02 homeassistant"]
  slzb["A-03 slzb-mr4u"]
  office["Office Deco"]
  dock["Dock"]
  chromebook["Chromebook, host of A-06"]
  bedroom["Bedroom Deco"]

  gnetwork --- nokia
  nokia -- "Ethernet" --- x50
  o2 -. "5G backup" .- x50
  x50 --- brostrend
  x50 --- xbox
  brostrend --- truenas
  brostrend --- bmc
  brostrend --- ha
  brostrend --- slzb
  x50 -. "Wi-Fi 6 backhaul" .- office
  office -- "Ethernet" --- dock
  dock -- "Thunderbolt" --- chromebook
  x50 -. "Unverified" .- bedroom
```

## Deco units

| Unit | Role | Reaches the Deco X50-5G by |
| --- | --- | --- |
| Deco X50-5G | Router; g.network primary, O2 5G backup | Not applicable |
| Office Deco | Cables the workstation | Wi-Fi 6 backhaul |
| Bedroom Deco | Wi-Fi only | `Unverified` |

## Cabled devices

| Device | Cabled to | Cable |
| --- | --- | --- |
| Nokia modem | Deco X50-5G | Ethernet |
| BrosTrend switch | Deco X50-5G | Ethernet |
| Xbox Series X | Deco X50-5G | Ethernet |
| A-01 `truenas` | BrosTrend switch | Ethernet |
| A-01's baseboard management controller (BMC) | BrosTrend switch | Ethernet |
| A-02 `homeassistant` | BrosTrend switch | Ethernet |
| A-03 `slzb-mr4u` | BrosTrend switch | Ethernet |
| Dock | Office Deco | Ethernet |
| Chromebook hosting A-06 `penguin` | Dock | Thunderbolt |

## Paths across the backhaul

Traffic between A-06 and anything beyond the Office Deco, the internet
included, crosses the Wi-Fi 6 backhaul. Traffic among A-01, A-02, A-03,
and the internet stays on cables, apart from the 5G backup when it carries
the internet link.
