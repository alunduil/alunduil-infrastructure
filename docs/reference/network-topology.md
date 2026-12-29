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

## Diagram

Solid lines are cables, and unlabelled cables are Ethernet. Dotted lines
are radio links. BMC is A-01's baseboard management controller.

```mermaid
flowchart LR
  gnetwork(("g.network"))
  o2(("O2"))
  nokia["Nokia G-2426G-A"]
  x50["Deco X50-5G"]
  xbox["Xbox Series X"]
  brostrend["BrosTrend switch"]
  truenas["A-01 truenas"]
  bmc["A-01 BMC"]
  ha["A-02 homeassistant"]
  slzb["A-03 slzb-mr4u"]
  office["Office Deco X50"]
  dock["UGREEN Revodok Max"]
  chromebook["Chromebook, host of A-06"]
  bedroom["Bedroom Deco X50"]

  gnetwork -- "Fibre" --- nokia
  nokia --- x50
  o2 -. "5G backup" .- x50
  x50 --- xbox
  x50 --- brostrend
  brostrend --- truenas
  brostrend --- bmc
  brostrend --- ha
  brostrend --- slzb
  x50 -. "Wi-Fi 6 backhaul" .- office
  office --- dock
  dock -- "Thunderbolt" --- chromebook
  x50 -. "Wi-Fi 6 backhaul" .- bedroom
```

## Deco units

| Unit | Role |
| --- | --- |
| Deco X50-5G | Router; g.network primary, O2 5G backup |
| Office Deco X50 | Connects the Chromebook's dock |
| Bedroom Deco X50 | Wi-Fi only |

## Links

| From | To | Medium |
| --- | --- | --- |
| g.network | Nokia G-2426G-A | Fibre |
| Nokia G-2426G-A | Deco X50-5G | Ethernet |
| O2 | Deco X50-5G | 5G backup |
| Deco X50-5G | Xbox Series X | Ethernet |
| Deco X50-5G | BrosTrend switch | Ethernet |
| BrosTrend switch | A-01 `truenas` | Ethernet |
| BrosTrend switch | A-01 BMC | Ethernet |
| BrosTrend switch | A-02 `homeassistant` | Ethernet |
| BrosTrend switch | A-03 `slzb-mr4u` | Ethernet |
| Deco X50-5G | Office Deco X50 | Wi-Fi 6 backhaul |
| Office Deco X50 | UGREEN Revodok Max | Ethernet |
| UGREEN Revodok Max | Chromebook, host of A-06 | Thunderbolt |
| Deco X50-5G | Bedroom Deco X50 | Wi-Fi 6 backhaul |

## Paths across the backhaul

A-06's traffic crosses the Wi-Fi 6 backhaul to reach anything past the
Office Deco X50, including the internet. Traffic among A-01, A-02, A-03,
and the internet uses only cables, unless the O2 5G backup is carrying
the internet link.
