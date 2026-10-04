#include "../script_component.hpp"
/*
 * Author: Bobby
 * Prepares owned cargo and records enough state for defensive Logistics cleanup.
 *
 * Arguments:
 * 0: Crate <OBJECT>
 * 1: Activity state <HASHMAP>
 * 2: localNamespace activity key <STRING>
 * 3: Cargo index <NUMBER> (default: 0)
 *
 * Return Value:
 * None
 *
 * Example:
 * [_crate, _contract, QGVAR(contract), 0] call FUNC(prepareCargo)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

params [
    ["_crate", objNull, [objNull]],
    ["_activity", createHashMap, [createHashMap]],
    ["_activityVariable", "", [""]],
    ["_cargoIndex", 0, [0]]
];
if (isNull _crate || _activityVariable == "" || _cargoIndex < 0) exitWith {};

private _crates = _activity getOrDefault ["crates", []];
private _crateKeys = _activity getOrDefault ["crateKeys", []];
private _transports = _activity getOrDefault ["transports", []];
_crates set [_cargoIndex, _crate];
_crateKeys set [_cargoIndex, (str _crate splitString ":") joinString ""];
_transports set [_cargoIndex, objNull];
_activity set ["crates", _crates];
_activity set ["crateKeys", _crateKeys];
_activity set ["transports", _transports];
if (_cargoIndex == 0) then {
    _activity set ["crate", _crate];
    _activity set ["crateKey", _crateKeys # 0];
};
_crate setVariable [QGVAR(activityVariable), _activityVariable];
_crate setVariable [QGVAR(cargoIndex), _cargoIndex];
clearWeaponCargoGlobal _crate;
clearMagazineCargoGlobal _crate;
clearItemCargoGlobal _crate;
clearBackpackCargoGlobal _crate;
_crate lockInventory true;

_crate addEventHandler ["Deleted", {
    params ["_crate"];
    private _variable = _crate getVariable [QGVAR(activityVariable), ""];
    private _cargoIndex = _crate getVariable [QGVAR(cargoIndex), -1];
    if (_variable == "" || _cargoIndex < 0) exitWith {};
    private _activity = localNamespace getVariable [_variable, createHashMap];
    private _crates = _activity getOrDefault ["crates", []];
    if (_crate != (_crates param [_cargoIndex, objNull])) exitWith {};

    private _transport = attachedTo _crate;
    if (isNull _transport) then {
        _transport = (vehicles select {(_x getVariable ["Cargo", []]) findIf {(_x # 0) == _crate} != -1}) param [0, objNull];
    };
    private _transports = _activity getOrDefault ["transports", []];
    if (isNull _transport) then {_transport = _transports param [_cargoIndex, objNull]};
    _transports set [_cargoIndex, _transport];
    _activity set ["transports", _transports];
}];
