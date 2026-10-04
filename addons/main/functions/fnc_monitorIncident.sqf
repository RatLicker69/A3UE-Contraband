#include "../script_component.hpp"
/*
 * Author: Bobby
 * Advances and monitors one active stash-recovery task.
 *
 * Arguments:
 * 0: Incident <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_incident] call FUNC(monitorIncident)
 *
 * Public: No
 */

#define PICKUP_ADVANCE_DISTANCE 15
#define MONITOR_DELAY 1

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_incident", createHashMap, [createHashMap]]];
private _id = _incident getOrDefault ["id", ""];
private _current = localNamespace getVariable [QGVAR(incident), createHashMap];
if (_id == "" || {!(_incident isEqualRef _current)} || {_id != _current getOrDefault ["id", ""]}) exitWith {};
if (_incident getOrDefault ["status", ""] != INCIDENT_STATUS_ACTIVE || {_incident getOrDefault ["failurePending", false]}) exitWith {
    [_incident] call FUNC(finalizeIncident);
};

private _crate = _incident getOrDefault ["crate", objNull];
if (isNull petros || {!alive petros} || {leader group petros != petros} || {petros != _incident getOrDefault ["recoveryContact", objNull]} || {!(([_incident get "marker"] call FUNC(locationState)) # 0)}) exitWith {
    _incident set ["technicalFailure", true];
    _incident set ["failureReason", "safe destination unavailable"];
    [_incident] call FUNC(finalizeIncident);
};
if !(_incident getOrDefault ["taskAdvanced", false]) then {
    if (!isNull attachedTo _crate || {!isNull _crate && {_crate distance2D (_incident get "pickupPosition") > PICKUP_ADVANCE_DISTANCE}}) then {
        [_id, [petros, true]] call BIS_fnc_taskSetDestination;
        [_id, [LLSTRING(IncidentTaskDelivery), LLSTRING(IncidentTaskTitle), LLSTRING(SafeHouse)]] call BIS_fnc_taskSetDescription;
        _incident set ["taskAdvanced", true];
    };
};
if (serverTime >= _incident getOrDefault ["deadline", 0]) exitWith {
    _incident set ["failureReason", "stash recovery timed out"];
    [_incident] call FUNC(finalizeIncident);
};
if (isNull _crate || {!alive _crate}) exitWith {
    _incident set ["failureReason", "stash lost"];
    [_incident] call FUNC(finalizeIncident);
};
[FUNC(monitorIncident), [_incident], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
