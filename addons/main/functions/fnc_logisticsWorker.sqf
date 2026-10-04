#include "../script_component.hpp"
/*
 * Author: Bobby
 * Records scheduled upstream Logistics workers so cleanup cannot race a live loader.
 *
 * Arguments:
 * 0: Upstream operation <STRING>
 * 1: Original arguments <ARRAY>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["load", _arguments] call FUNC(logisticsWorker)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecutedJIP}) exitWith {};
params ["_operation", "_arguments"];
private _transport = _arguments param [parseNumber (_operation == "load"), objNull, [objNull]];
private _original = localNamespace getVariable [format ["%1_logistics_%2", QUOTE(PREFIX), _operation], {}];
if !(_operation in ["load", "unload"]) exitWith {};
if (isRemoteExecuted && {remoteExecutedOwner != SERVER_OWNER_ID}) then {
    private _caller = (allPlayers select {owner _x == remoteExecutedOwner && {alive _x} && {side group _x == teamPlayer}}) param [0, objNull];
    private _target = [_transport, _arguments param [0, objNull]] select (_operation == "load");
    if (isNull _caller || {isNull _target} || {_caller distance _target > 10}) exitWith {_original = {}};
};
if (_operation == "load" && {_transport getVariable ["LoadingCargo", false]}) exitWith {_arguments call _original};
private _loadingActivity = createHashMap;
private _loadingIndex = -1;
if (_operation == "load") then {
    private _cargo = _arguments param [0, objNull, [objNull]];
    if (isNull _cargo || {!alive _cargo}) exitWith {_original = {}};
    {
        private _activity = localNamespace getVariable [_x, createHashMap];
        private _index = (_activity getOrDefault ["crates", []]) find _cargo;
        if (_index != -1) then {
            if (_activity getOrDefault ["status", ""] == CONTRACT_STATUS_CLEANUP) exitWith {_original = {}};
            if (!isNull attachedTo _cargo || {_cargo distance _transport > 10}) exitWith {_original = {}};
            // ponytail: A3UE v12.0.3's private canLoad returns authoritative nodes/weapon flag.
            // Recheck after scheduling; replace when a supported atomic load API exists.
            private _validated = [_transport, _cargo] call A3A_Logistics_fnc_canLoad;
            if !(_validated isEqualType []) exitWith {_original = {}};
            private _instant = _arguments param [4, false, [true]];
            if (isRemoteExecuted && {remoteExecutedOwner != SERVER_OWNER_ID}) then {_instant = false};
            _arguments = _validated + [_instant];
            private _transports = _activity getOrDefault ["transports", []];
            _transports set [_index, _transport];
            _activity set ["transports", _transports];
            private _nodes = _activity getOrDefault ["loadingNodes", []];
            _nodes set [_index, [_transport, _arguments param [2, [], [[]]]]];
            _activity set ["loadingNodes", _nodes];
            _loadingActivity = _activity;
            _loadingIndex = _index;
        };
    } forEach [QGVAR(contract), QGVAR(incident)];
};
private _worker = scriptNull;
#pragma hemtt ignore_variables ["_thisScript"]
if (canSuspend && {!isNil "_thisScript"}) then {
    _worker = _thisScript;
};
if (!isNull _worker && {!isNull _transport}) then {
    private _workers = localNamespace getVariable [QGVAR(logisticsWorkers), createHashMap];
    private _key = str _transport;
    private _handles = (_workers getOrDefault [_key, []]) select {!scriptDone _x};
    _handles pushBackUnique _worker;
    _workers set [_key, _handles];
    localNamespace setVariable [QGVAR(logisticsWorkers), _workers];
};
_arguments call _original;
if (_loadingIndex >= 0 && {!(_transport getVariable ["LoadingCargo", false])}) then {
    (_loadingActivity get "loadingNodes") set [_loadingIndex, []];
};
if (!isNull _worker && {!isNull _transport}) then {
    private _workers = localNamespace getVariable [QGVAR(logisticsWorkers), createHashMap];
    private _handles = (_workers getOrDefault [str _transport, []]) - [_worker];
    if (_handles isEqualTo []) then {_workers deleteAt str _transport} else {_workers set [str _transport, _handles]};
};
