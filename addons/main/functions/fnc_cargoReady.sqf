#include "../script_component.hpp"
/*
 * Author: Bobby
 * Counts original cargo that is physically free at an authorized contact.
 *
 * Arguments:
 * 0: Activity <HASHMAP>
 * 1: Contact <OBJECT>
 * 2: Maximum distance <NUMBER>
 *
 * Return Value:
 * Number of distinct, unloaded original crates <NUMBER>
 *
 * Example:
 * [_contract, _buyer, 10] call FUNC(cargoReady)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {0};
params ["_activity", "_contact", "_distance"];
if (isNull _contact || {!alive _contact}) exitWith {0};
private _crates = _activity getOrDefault ["crates", []];
// ponytail: A3UE v12.0.3 has no public cargo-membership query. Replace Cargo reads when Logistics exposes one.
private _transports = vehicles select {(_x getVariable ["Cargo", []]) isNotEqualTo []};
{
    private _crate = _x;
    !isNull _crate && {alive _crate} && {_crate distance _contact <= _distance}
    && {isNull objectParent _crate} && {isNull attachedTo _crate} && {isNull ropeAttachedTo _crate}
    && {!isObjectHidden _crate} && {simulationEnabled _crate}
    && {_transports findIf {(_x getVariable ["Cargo", []]) findIf {_x # 0 == _crate} != -1} == -1}
} count (_crates arrayIntersect _crates)
