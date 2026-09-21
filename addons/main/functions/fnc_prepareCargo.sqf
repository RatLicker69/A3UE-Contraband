#include "../script_component.hpp"
/*
 * Author: Bobby
 * Prepares a Contraband crate and records enough state for defensive Logistics cleanup.
 *
 * Arguments:
 * 0: Crate <OBJECT>
 * 1: Activity state <HASHMAP>
 * 2: localNamespace activity key <STRING>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_crate, _contract, QGVAR(contract)] call FUNC(prepareCargo)
 *
 * Public: No
 */

params [
    ["_crate", objNull, [objNull]],
    ["_activity", createHashMap, [createHashMap]],
    ["_activityVariable", "", [""]]
];
if (isNull _crate || _activityVariable == "") exitWith {};

_activity set ["crate", _crate];
_activity set ["crateKey", (str _crate splitString ":") joinString ""];
_crate setVariable [QGVAR(activityVariable), _activityVariable];
clearWeaponCargoGlobal _crate;
clearMagazineCargoGlobal _crate;
clearItemCargoGlobal _crate;
clearBackpackCargoGlobal _crate;
_crate lockInventory true;

_crate addEventHandler ["Deleted", {
    params ["_crate"];
    private _variable = _crate getVariable [QGVAR(activityVariable), ""];
    if (_variable == "") exitWith {};
    private _activity = localNamespace getVariable [_variable, createHashMap];
    if (_crate != _activity getOrDefault ["crate", objNull]) exitWith {};

    private _transport = attachedTo _crate;
    if (isNull _transport) then {
        _transport = (vehicles select {
            (_x getVariable ["Cargo", []]) findIf {(_x # 0) == _crate} != -1
        }) param [0, objNull];
    };
    _activity set ["transport", _transport];
    if (
        !isNull _transport && {!(_transport isKindOf "CAManBase")}
        && {(_transport getVariable ["Cargo", []]) findIf {(_x # 0) == _crate} != -1}
        && {!(_transport getVariable ["LoadingCargo", false])}
    ) then {
        private _baseMass = _transport getVariable ["default_mass", getMass _transport];
        [_transport, ((getMass _transport) - getMass _crate) max _baseMass] remoteExecCall ["setMass", _transport];
        _activity set ["massRemoved", true];
    };
}];
