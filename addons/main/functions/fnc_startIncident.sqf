#include "../script_component.hpp"
/*
 * Author: Bobby
 * Creates one physical stash-recovery task at an exposed Antistasi location.
 *
 * Arguments:
 * 0: Marker, relationship index, and display name <ARRAY>
 *
 * Return Value:
 * None
 *
 * Example:
 * [["city_1", 1, "Town"]] call FUNC(startIncident)
 *
 * Public: No
 */

#define STASH_MIN_OFFSET 30
#define STASH_MAX_OFFSET 180
#define STASH_OBJECT_DISTANCE 6
#define STASH_MAX_GRADIENT 0.25
#define MONITOR_DELAY 1

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_candidate", [], [[]]]];
if (count _candidate != 3 || {!isNil {localNamespace getVariable QGVAR(incident)}} || {!isNil {localNamespace getVariable QGVAR(contract)}} || {QUOTE(PREFIX) in A3A_activeTasks}) exitWith {};
_candidate params ["_marker", "_roleIndex", "_locationName"];
if (!(([_marker] call FUNC(locationState)) # 0) || {!(_roleIndex in [NETWORK_SUPPLIER_PROGRESS_INDEX, NETWORK_DISTRIBUTOR_PROGRESS_INDEX])} || {isNull petros || {!alive petros} || {leader group petros != petros}}) exitWith {};
localNamespace setVariable [QGVAR(offerBoard), nil];

private _config = ["", "incidents"] call FUNC(config);
private _order = ["", "order"] call FUNC(config);
private _stock = localNamespace getVariable [QGVAR(stock), []];
private _available = [];
{if (_stock param [_forEachIndex, 0] > 0) then {_available pushBack _forEachIndex}} forEach _order;
private _commodityIndex = if (_available isEqualTo []) then {floor random count _order} else {selectRandom _available};
private _commodityId = _order # _commodityIndex;
private _commodity = [_commodityId, "commodity"] call FUNC(config);
private _id = format ["%1_incident_%2", QUOTE(PREFIX), floor (serverTime * 1000)];
private _incident = createHashMapFromArray [
    ["id", _id], ["status", INCIDENT_STATUS_GENERATING], ["marker", _marker],
    ["locationName", _locationName], ["roleIndex", _roleIndex],
    ["commodityId", _commodityId], ["commodityName", _commodity get "displayName"],
    ["recoveryContact", petros], ["commodityIndex", _commodityIndex], ["deadline", serverTime + (_config get "deadline")]
];
localNamespace setVariable [QGVAR(incident), _incident];
[_id, QUOTE(PREFIX), "CREATED"] call A3A_fnc_taskUpdate;

private _fail = {
    params ["_reason"];
    _incident set ["technicalFailure", true];
    _incident set ["failureReason", _reason];
    WARNING_2("Incident generation failed incident=%1 reason=%2",_id,_reason);
    [_incident] call FUNC(finalizeIncident);
};
private _position = [
    markerPos _marker, STASH_MIN_OFFSET, ([_marker] call A3A_fnc_sizeMarker) + STASH_MAX_OFFSET,
    STASH_OBJECT_DISTANCE, 0, STASH_MAX_GRADIENT, 0, [], [[0, 0, 0], [0, 0, 0]]
] call BIS_fnc_findSafePos;
if (_position isEqualTo [0, 0, 0] || {surfaceIsWater _position}) exitWith {"stash position unavailable" call _fail};

private _crate = createVehicle ["CargoNet_01_box_F", _position, [], 0, "NONE"];
if (isNull _crate) exitWith {"stash creation failed" call _fail};
[_crate, _incident, QGVAR(incident)] call FUNC(prepareCargo);
_incident set ["pickupPosition", getPosWorld _crate];

private _taskCreated = [
    [teamPlayer, civilian], _id,
    [
        format [LLSTRING(IncidentTaskInitial), _locationName, ceil ((_config get "deadline") / 60)],
        LLSTRING(IncidentTaskTitle), LLSTRING(CompromisedStash)
    ], [_crate, true], false, 0, true, "container", true
] call BIS_fnc_taskCreate;
_incident set ["taskCreated", _taskCreated isEqualType "" && _taskCreated != ""];
if !(_incident get "taskCreated") exitWith {"incident task creation failed" call _fail};

[_crate] call A3A_Logistics_fnc_addLoadAction;
[_crate, "crate"] remoteExecCall [QFUNC(actions), 0, _crate];
[petros, "recovery", _id] remoteExecCall [QFUNC(actions), 0, QGVAR(incidentAction)];
_incident set ["status", INCIDENT_STATUS_ACTIVE];
_incident set ["taskAdvanced", false];
INFO_2("Network incident ACTIVE incident=%1 location=%2",_id,_marker);
[FUNC(monitorIncident), [_incident], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
