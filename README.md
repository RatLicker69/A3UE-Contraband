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

Contraband is server-authoritative for contracts, shipments, money, reputation, heat, deliveries, market demand, network stock, and item use. Smuggling presents one shared, expiring board of fixed offers to the faction, so reopening or declining cannot reroll the deals. Each offer snapshots its channel, physical archetype, route, demand, risk, modifier, deadline, investment, and payout before acceptance. Routine, urgent, fragile, hot, and quiet modifiers still describe operating conditions.

Commodities use Local, Diverted, Synthetic, or Imported trafficking channels. Antistasi towns, factories, resources, controls, ports, airports, and current territorial ownership shape the available origins without creating a second map or ownership system. Successful supplier runs establish lightweight channel specialization, so developed matching relationships provide stronger sourcing benefits while legacy generic maturity remains useful.

Physical contracts can be Direct one-crate runs, multi-crate Bulk operations, supplier-free Dead Drops, or two-leg Relays through an Established or Entrenched network location. Relay legs retain separate route exposure, and every Bulk crate must be an original contract object. Mature matching networks can occasionally receive bounded Bulk or Relay Major Deals using the same lifecycle and economy.

Successful shipments lower that commodity's demand, replenish the stock used by HALs personal purchases and faction arsenal packs, and build supplier and distributor relationships at the actual Antistasi locations used by the route. Relationships mature from Contact through Established to Entrenched. Secured relationships give modest route, investment, or replenishment benefits; enemy control exposes them without erasing their history.

Repeated use makes an origin-to-destination corridor more exposed, increasing its risk and modestly increasing compensation until that memory slowly decays. At high heat, an exposed developed relationship can trigger an uncommon compromised-stash task. Players recover the physical crate with Antistasi Logistics and return it to Petros; success preserves the relationship, while timeout or loss degrades only the threatened role by one maturity level.

Failures modestly raise demand; one passive tick returns demand toward normal. Smuggling remains available at zero consumer stock, preventing an economic deadlock. Reputation broadens network access while heat restricts the board and pushes routes toward danger without ever becoming a hard lockout.

Saves keep the main `[enabled, reputation, heat]` state unchanged, with separate compact location-network and route-exposure records, order-aligned market and stock values, and the existing minimal unresolved-investment escrow. Valid legacy two-value saves load with zero heat. New campaigns start with no relationships or route memory, campaign copies preserve valid durable progression, and pending boards, shipments, and incidents remain runtime-only. An unresolved same-campaign escrow is still refunded once after restart.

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
