<!-- SPDX-FileCopyrightText: 2026 Alex Brandt <alunduil@gmail.com> -->
<!-- SPDX-License-Identifier: MIT -->

# Network topology

Physical links of the home network (T-2): which Deco unit carries the
internet link, how the units reach each other, and what each device is
cabled to. IDs come from the [asset register](asset-register.md).

Verified 2026-12-29.

## Scope

Out of scope:

- Models, rooms, and per-device addresses. Those live in the private
  Notion inventory, as for the asset register.
- Wi-Fi clients. Every Deco unit serves them.
- Zones, trust, and exposure. The asset register holds those.

An `Unverified` link is one no measurement or record confirmed at the
verification date.

## Diagram

Solid lines are cables. Dotted lines are radio links, except the
second unit's: both its medium and the unit it reaches are `Unverified`.

```mermaid
flowchart LR
  internet(("Internet"))
  main["Main Deco unit"]
  switch["Ethernet switch"]
  console["Games console"]
  truenas["A-01 truenas"]
  bmc["A-01 BMC"]
  ha["A-02 homeassistant"]
  slzb["A-03 slzb-mr4u"]
  sat1["Workstation Deco unit"]
  dock["Docking station"]
  chromebook["Chromebook, host of A-06"]
  sat2["Second Deco unit"]

  internet -.-|"5G"| main
  main --- switch
  main --- console
  switch --- truenas
  switch --- bmc
  switch --- ha
  switch --- slzb
  main -.-|"Wi-Fi 6 backhaul"| sat1
  sat1 ---|"Ethernet"| dock
  dock ---|"Thunderbolt"| chromebook
  main -.-|"Unverified"| sat2
```

## Units

| Unit | Role | Reaches the main unit by |
| --- | --- | --- |
| Main Deco unit | Router, and the only internet link (5G) | Not applicable |
| Workstation Deco unit | Cables the workstation | Wi-Fi 6 backhaul |
| Second Deco unit | Wi-Fi only | `Unverified` |

## Cabled devices

| Device | Cabled to | Cable |
| --- | --- | --- |
| Ethernet switch | Main Deco unit | Ethernet |
| Games console | Main Deco unit | Ethernet |
| A-01 `truenas` | Ethernet switch | Ethernet |
| A-01's baseboard management controller (BMC) | Ethernet switch | Ethernet |
| A-02 `homeassistant` | Ethernet switch | Ethernet |
| A-03 `slzb-mr4u` | Ethernet switch | Ethernet |
| Docking station | Workstation Deco unit | Ethernet |
| Chromebook hosting A-06 `penguin` | Docking station | Thunderbolt |

## Paths across the backhaul

Traffic between A-06 and anything beyond the workstation Deco unit,
the internet included, crosses the Wi-Fi 6 backhaul. Traffic among
A-01, A-02, A-03, and the internet stays on cables and the 5G link.
