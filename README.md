# A3UE Contraband

A3UE Contraband adds a narcotics economy to Antistasi Ultimate. Players unlock the network through the commander, move physical shipments with Antistasi Logistics, build reputation, buy personal-use substances from the HALs Arms Dealer, and use them through ACE Self Interaction.

## Layout

```text
addons/main/
├── config.cpp
├── Cfg*.hpp
├── A3U.hpp
├── XEH_PREP.hpp
├── XEH_preInit.sqf
├── script_mod.hpp
├── script_component.hpp
├── stringtable.xml
├── data/
└── functions/fnc_*.sqf
```

HEMTT builds `ctb_main.pbo` with prefix `x\ctb\addons\main`. First-party SQF functions and state use `ctb_fnc_*` and `ctb_*`.

## Behavior

The commander menu enters Contraband through:

```text
missionMenu -> ctb_fnc_missionMenu -> ctb_fnc_actions -> ctb_fnc_request
```

Contraband is server-authoritative for offers, shipments, money, reputation, heat, deliveries, and item use. Selecting a commodity produces a short-lived native Accept/Decline offer; only acceptance reserves the task and deducts its investment. Saves keep `[enabled, reputation, heat]` plus a separate minimal unresolved-investment escrow. Valid legacy two-value saves load with zero heat, while active shipments stay runtime-only; an unresolved same-campaign escrow is refunded once after restart. Successful and failed shipments raise persistent network heat, which biases future route selection and makes routes riskier. Physical route risk remains the main payout premium, with smaller heat and reputation bonuses. Heat cools while trafficking is inactive.

ACE handles the player-facing substance interactions. The server validates and consumes the item, then the client applies the approved local effect.

## Dependencies

`CfgPatches.requiredAddons[]` declares the load-order requirements. Contraband targets and is tested against Antistasi Ultimate 12.0.3, and uses CBA, ACE, HALs, and Antistasi Logistics integration points.

## Build

Repository checks use HEMTT `v1.21.0` and Python 3.13+.

```text
python tools/validate_source.py
hemtt check --pedantic
hemtt build
```

Runtime checks are in `tests/runtime/`. Run `smoke.sqf` for the basic addon checks and `watch_contract.sqf` while testing shipment state transitions.

## Installation

Install the required dependencies, then load `@A3UE-Contraband` alongside Antistasi Ultimate. The release archive already contains the signed PBOs.

## Usage

The commander unlocks the Contraband network through the mission menu. Once enabled, players can move shipments, build reputation, purchase personal-use substances from the HALs Arms Dealer, and use them through ACE Self Interaction.

## License

A3UE Contraband is licensed under the GNU General Public License v2.0
or later. See [LICENSE](LICENSE) for details.

Arma 3, ACE3, CBA_A3, Antistasi Ultimate, and other referenced projects
remain the property of their respective authors and are subject to their
own licenses.

SPDX-License-Identifier: GPL-2.0-or-later
