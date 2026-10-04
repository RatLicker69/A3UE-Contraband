#include "../script_component.hpp"
/*
 * Author: Bobby
 * Checks shipment failures shared by the monitor and authoritative transfer requests.
 *
 * Arguments:
 * 0: Contract <HASHMAP>
 *
 * Return Value:
 * Failure type and reason, empty if intact <ARRAY>
 *
 * Example:
 * [_contract] call FUNC(shipmentFailure)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {[]};
params ["_contract"];
private _crates = _contract getOrDefault ["crates", []];
private _required = _contract getOrDefault ["crateCount", 0];
if (serverTime >= _contract getOrDefault ["deadline", 0]) exitWith {[FAILURE_TYPE_TIMEOUT, "shipment timed out"]};
if (count _crates != _required || _required < 1 || {count (_crates arrayIntersect _crates) != _required} || {_crates findIf {isNull _x || {!alive _x}} != -1}) exitWith {
    [FAILURE_TYPE_CARGO_LOST, "original shipment cargo lost"]
};
if (_crates findIf {damage _x > (_contract getOrDefault ["fragileDamage", 1])} != -1) exitWith {
    [FAILURE_TYPE_CARGO_DAMAGED, "fragile shipment damaged"]
};
private _buyer = _contract getOrDefault ["buyer", objNull];
if (isNull _buyer || {!alive _buyer}) exitWith {[FAILURE_TYPE_BUYER_LOST, "buyer lost"]};
private _stage = _contract getOrDefault ["stage", "PICKUP"];
private _archetype = _contract getOrDefault ["archetype", "direct"];
private _supplier = _contract getOrDefault ["supplier", objNull];
if (_stage == "PICKUP" && _archetype != "dead_drop" && {isNull _supplier || {!alive _supplier}}) exitWith {
    [FAILURE_TYPE_SUPPLIER_LOST, "supplier lost before pickup"]
};
private _relay = _contract getOrDefault ["relayContact", objNull];
if (_archetype == "relay" && {_stage in ["PICKUP", "RELAY"]} && {isNull _relay || {!alive _relay}}) exitWith {
    [FAILURE_TYPE_RELAY_LOST, "relay contact lost before transfer"]
};
[]
