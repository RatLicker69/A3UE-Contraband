#include "../script_component.hpp"
/*
 * Author: Bobby
 * Resolves one incident exactly once, mutates durable state, and removes its physical cargo.
 *
 * Arguments:
 * 0: Incident <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_incident] call FUNC(finalizeIncident)
 *
 * Public: No
 */

#define FAILED_TASK_DELETE_DELAY 1200

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_incident", createHashMap, [createHashMap]]];
if !(_incident isEqualRef (localNamespace getVariable [QGVAR(incident), createHashMap])) exitWith {};
if (canSuspend) exitWith {[FUNC(finalizeIncident), _this] call CBA_fnc_execNextFrame};
if (savingServer || resourcesIsChanging) exitWith {
    if (_incident getOrDefault ["status", ""] == CONTRACT_STATUS_ACTIVE) then {_incident set ["failurePending", true]};
    if !(_incident getOrDefault ["cleanupQueued", false]) then {
        _incident set ["cleanupQueued", true];
        [{
            params ["_incident"];
            _incident set ["cleanupQueued", false];
            [_incident] call FUNC(finalizeIncident);
        }, [_incident], 1] call CBA_fnc_waitAndExecute;
    };
};

private _id = _incident getOrDefault ["id", ""];
private _status = "";
isNil {
    private _current = localNamespace getVariable [QGVAR(incident), createHashMap];
    if (_id == "" || {!(_incident isEqualRef _current)} || {_id != _current getOrDefault ["id", ""]}) exitWith {};
    if (_current getOrDefault ["status", ""] == INCIDENT_STATUS_CLEANUP) exitWith {};
    _status = _current getOrDefault ["status", ""];
    _current set ["status", INCIDENT_STATUS_CLEANUP];
    _incident = _current;
};
if (_status == "") exitWith {};

private _succeeded = _status == INCIDENT_STATUS_SUCCEEDED;
private _technical = _incident getOrDefault ["technicalFailure", false];
private _activeFailure = _status == INCIDENT_STATUS_ACTIVE && {!_technical};
private _result = ["FAILED", "SUCCEEDED"] select _succeeded;
if (_incident getOrDefault ["taskCreated", false]) then {
    [_id, QUOTE(PREFIX), _result] call A3A_fnc_taskSetState;
};

private _saveRequired = false;
private _config = ["", "incidents"] call FUNC(config);
private _state = localNamespace getVariable [QGVAR(state), []];
[false] call FUNC(syncStock);
private _stock = localNamespace getVariable [QGVAR(stock), []];
private _stockIndex = _incident getOrDefault ["commodityIndex", -1];
if ((_succeeded || _activeFailure) && {count _state == STATE_FIELD_COUNT}) then {
    private _heatDelta = [_config get "heatFailureIncrease", -(_config get "heatSuccessReduction")] select _succeeded;
    _state set [STATE_HEAT_INDEX, 0 max (((["", "heat"] call FUNC(config)) get "maximum") min (
        (_state # STATE_HEAT_INDEX) + _heatDelta
    ))];
    localNamespace setVariable [QGVAR(state), _state];
    [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
    if (_stockIndex >= 0 && {_stockIndex < count _stock}) then {
        private _commodity = [_incident get "commodityId", "commodity"] call FUNC(config);
        private _change = [_config get "stockLoss", _config get "stockRecovery"] select _succeeded;
        private _value = if (_succeeded) then {
            (_commodity get "networkStockMax") min ((_stock # _stockIndex) + _change)
        } else {0 max ((_stock # _stockIndex) - _change)};
        _stock set [_stockIndex, _value];
        localNamespace setVariable [QGVAR(stock), _stock];
        [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
        [false] call FUNC(syncStock);
    };
    _saveRequired = true;
};
if (_activeFailure) then {
    private _network = localNamespace getVariable [QGVAR(network), []];
    private _index = _network findIf {_x # NETWORK_LOCATION_INDEX == (_incident getOrDefault ["marker", ""])};
    if (_index != -1) then {
        private _record = _network # _index;
        private _roleIndex = _incident getOrDefault ["roleIndex", -1];
        if (_roleIndex in [NETWORK_SUPPLIER_PROGRESS_INDEX, NETWORK_DISTRIBUTOR_PROGRESS_INDEX]) then {
            private _level = [_record # _roleIndex] call FUNC(networkLevel);
            private _thresholds = (["", "network"] call FUNC(config)) get "progressThresholds";
            private _newProgress = if (_level <= 1) then {0} else {_thresholds # (_level - 2)};
            _record set [_roleIndex, _newProgress];
            if (_record # NETWORK_SUPPLIER_PROGRESS_INDEX == 0 && {_record # NETWORK_DISTRIBUTOR_PROGRESS_INDEX == 0}) then {
                _network deleteAt _index;
            };
            localNamespace setVariable [QGVAR(network), _network];
            [QGVAR(network), +_network] call A3A_fnc_setStatVariable;
            _saveRequired = true;
        };
    };
};
if (_saveRequired) then {[] call A3A_fnc_saveLoop};
localNamespace setVariable [QGVAR(incidentCooldownUntil), serverTime + (_config get "cooldown")];

private _message = if (_succeeded) then {LLSTRING(IncidentRecovered)} else {
    if (_technical) then {LLSTRING(IncidentWithdrawn)} else {LLSTRING(IncidentLost)}
};
[LLSTRING(ProjectName), _message] remoteExecCall ["A3A_fnc_customHint", 0];
private _finish = {
    params ["_incident", "_id", "_status", "_result"];
    remoteExec ["", QGVAR(incidentAction)];
    private _contact = _incident getOrDefault ["recoveryContact", objNull];
    if (!isNull _contact) then {[_contact, "clear"] remoteExecCall [QFUNC(actions), 0]};
    if (_incident getOrDefault ["taskCreated", false]) then {
        [_id, QUOTE(PREFIX), [FAILED_TASK_DELETE_DELAY, 0] select (_result == "SUCCEEDED")] spawn A3A_fnc_taskDelete;
    } else {[_id, QUOTE(PREFIX), "DELETED"] call A3A_fnc_taskUpdate};
    if (_incident isEqualRef (localNamespace getVariable [QGVAR(incident), createHashMap])) then {localNamespace setVariable [QGVAR(incident), nil]};
    INFO_3("Incident cleanup completed incident=%1 priorStatus=%2 result=%3",_id,_status,_result);
};
[_incident, _finish, [_incident, _id, _status, _result]] call FUNC(cleanupCargo);
