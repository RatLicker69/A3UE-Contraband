#include "../script_component.hpp"
/*
 * Author: Bobby
 * Removes all activity-owned cargo while repairing Antistasi Logistics bookkeeping.
 *
 * Arguments:
 * 0: Activity state <HASHMAP>
 * 1: Completion callback <CODE>
 * 2: Completion arguments <ARRAY>
 * 3: Internal cargo index <NUMBER> (default: 0)
 *
 * Return Value:
 * None
 *
 * Example:
 * [_activity, {}, []] call FUNC(cleanupCargo)
 *
 * Public: No
 */

#define LOGISTICS_WAIT_TIMEOUT 15

params [
    ["_activity", createHashMap, [createHashMap]],
    ["_callback", {}, [{}]],
    ["_callbackArgs", [], [[]]],
    ["_cargoIndex", 0, [0]]
];

private _crates = _activity getOrDefault ["crates", []];
if (_crates isEqualTo []) then {_crates = [_activity getOrDefault ["crate", objNull]]};
if (_cargoIndex >= count _crates) exitWith {_callbackArgs call _callback};
private _crate = _crates param [_cargoIndex, objNull];
private _transports = _activity getOrDefault ["transports", []];
private _transport = if (isNull _crate) then {_transports param [_cargoIndex, _activity getOrDefault ["transport", objNull]]} else {attachedTo _crate};
private _finish = {
    params ["_activity", "_crate", "_transport", "_callback", "_callbackArgs", "_cargoIndex", "_crates"];

    // ponytail: Antistasi 12.0.3 lacks a public cargo-removal API, replace this isolated repair when Logistics exposes one
    if (!isNull _transport && {!(_transport isKindOf "CAManBase")}) then {
        if (isNil "A3A_Logistics_fnc_unload" || {isNil "A3A_Logistics_fnc_toggleLock"} || {isNil "A3A_Logistics_fnc_removeAction"}) then {
            WARNING("Antistasi Logistics internals changed; transport cleanup was skipped.");
        } else {
            isNil {
                if (isNull _transport) exitWith {};
                _transport setVariable ["LoadingCargo", nil, true];
                private _cargo = +(_transport getVariable ["Cargo", []]);
                private _index = _cargo findIf {(_x # 0) == _crate};
                if (!isNull _crate && {_index != -1}) then {
                    private _entry = _cargo deleteAt _index;
                    _transport setVariable ["Cargo", [_entry] + _cargo, true];
                    [_transport, true] call A3A_Logistics_fnc_unload;
                } else {
                    private _nodes = _transport getVariable ["A3A_Logistics_Nodes", []];
                    private _seats = [];
                    private _turrets = [];
                    {
                        if (!isNull (_x # 0)) then {continue};
                        private _node = _x # 1;
                        private _slots = if (_node # 0 isEqualType []) then {_node} else {[_node]};
                        {
                            private _nodeIndex = _nodes find _x;
                            _x set [0, 1];
                            if (_nodeIndex != -1) then {_nodes set [_nodeIndex, _x]};
                            _seats append (_x # 2);
                            _turrets append (_x # 3);
                        } forEach _slots;
                    } forEach _cargo;
                    _cargo = _cargo select {!isNull (_x # 0)};
                    _transport setVariable ["Cargo", _cargo, true];
                    _transport setVariable ["A3A_Logistics_Nodes", _nodes, true];
                    private _transportKey = (str _transport splitString ":") joinString "";
                    [_transport, false, [_seats, _turrets]] remoteExecCall ["A3A_Logistics_fnc_toggleLock", 0, format ["A3A_Logistics_toggleLock%1", _transportKey]];
                    private _massRemoved = _activity getOrDefault ["massRemoved", []];
                    if !(_massRemoved param [_cargoIndex, _activity getOrDefault ["massRemoved", false]]) then {
                        private _mass = _transport getVariable ["default_mass", getMass _transport];
                        {_mass = _mass + getMass (_x # 0)} forEach _cargo;
                        [_transport, _mass] remoteExecCall ["setMass", _transport];
                    };
                };
                if (_transport getVariable ["Cargo", []] isEqualTo []) then {
                    [_transport, "unload"] remoteExecCall ["A3A_Logistics_fnc_removeAction", 0];
                    remoteExec ["", format ["A3A_Logistics_unload_%1", (str _transport splitString ":") joinString ""]];
                };
            };
        };
    };

    private _crateKeys = _activity getOrDefault ["crateKeys", []];
    private _crateKey = _crateKeys param [_cargoIndex, _activity getOrDefault ["crateKey", ""]];
    if (_crateKey != "") then {
        remoteExec ["", format ["A3A_Logistics_load%1", _crateKey]];
        remoteExec ["", format ["A3A_Logistics_toggleLock%1", _crateKey]];
    };
    if (!isNull _crate) then {deleteVehicle _crate};
    if (_cargoIndex + 1 < count _crates) then {
        [_activity, _callback, _callbackArgs, _cargoIndex + 1] call FUNC(cleanupCargo);
    } else {
        _callbackArgs call _callback;
    };
};

private _finishArgs = [_activity, _crate, _transport, _callback, _callbackArgs, _cargoIndex, _crates];
if (!isNull _transport && {_transport getVariable ["LoadingCargo", false]}) then {
    [{
        params ["_transport"];
        isNull _transport || {!(_transport getVariable ["LoadingCargo", false])}
    }, {
        params ["_transport", "_finishArgs", "_finish"];
        _finishArgs call _finish;
    }, [_transport, _finishArgs, _finish], LOGISTICS_WAIT_TIMEOUT, {
        params ["_transport", "_finishArgs", "_finish"];
        private _warning = format ["Logistics cleanup timed out transport=%1", _transport];
        WARNING(_warning);
        _finishArgs call _finish;
    }] call CBA_fnc_waitUntilAndExecute;
} else {
    _finishArgs call _finish;
};
