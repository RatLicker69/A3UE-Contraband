#include "../script_component.hpp"
/*
 * Author: Bobby
 * Handles a server-authorized client callback: a reply message or a local drug effect.
 *
 * Arguments:
 * 0: Commodity identifier, empty for rejection <STRING>
 * 1: Server reply message, empty for success <STRING>
 * 2: Authorized unit <OBJECT>
 * 3: Authorization token <NUMBER>
 * 4: Server authorization time <NUMBER>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["cannabis", "", _player, _token, serverTime] remoteExecCall [QFUNC(useDrug), owner _player] // Run on the server.
 *
 * Public: Yes
 */

#define DRUG_SOUND_DISTANCE 15

if (!hasInterface || {!isRemoteExecuted} || {isRemoteExecutedJIP}) exitWith {};
if (remoteExecutedOwner != SERVER_OWNER_ID) exitWith {};
if !(params [
    ["_commodityId", "", [""]], ["_message", "", [""]], ["_unit", objNull, [objNull]],
    ["_authorization", -1, [0]], ["_authorizedAt", -1, [0]]
]) exitWith {};
if (_unit != player || {isNull _unit} || {!local _unit} || {!alive _unit}) exitWith {};
if (_message != "") exitWith {
    systemChat _message;
};

if (_authorization <= (_unit getVariable [QGVAR(lastDrugAuthorization), -1]) || {!finite _authorization} || {!finite _authorizedAt}) exitWith {};

private _commodity = [_commodityId, "commodity"] call FUNC(config);
if (count _commodity == 0) exitWith {
    _unit setVariable [QGVAR(drugState), "", true];
};
private _profile = (["", "effects"] call FUNC(config)) getOrDefault [
    _commodity get "effectProfile",
    createHashMap
];
if (count _profile == 0) exitWith {
    _unit setVariable [QGVAR(drugState), "", true];
};

if (_authorizedAt < 0 || {serverTime >= _authorizedAt + (_commodity get "effectDuration") + (_commodity getOrDefault ["crashDuration", 0])}) exitWith {};
_unit setVariable [QGVAR(lastDrugAuthorization), _authorization];

// Restore the previous owned values before invalidating its scheduled ticks.
private _previousContext = _unit getVariable [QGVAR(drugContext), createHashMap];
if (count _previousContext > 0) then {[_previousContext] call FUNC(restoreDrugEffect)};

private _token = (_unit getVariable [QGVAR(drugToken), 0]) + 1;
_unit setVariable [QGVAR(drugToken), _token];
_unit setVariable [QGVAR(drugState), DRUG_STATE_ACTIVE, true];

private _soundPath = [
    QPATHTOF(data\sound\snort.ogg),
    QPATHTOF(data\sound\inhale.ogg)
] select (_commodityId in ["cannabis", "hashish", "opium"]);
private _soundSource = vehicle _unit;
playSound3D [_soundPath, _soundSource, false, getPosASL _soundSource, 1, 1, DRUG_SOUND_DISTANCE, 0, false, false];

private _useMessage = _commodity getOrDefault ["useMessage", ""];
// Omit the presentation marker without changing the localized string.
if (_useMessage select [0, 2] == "* ") then {
    _useMessage = _useMessage select [2];
};
if (_useMessage != "") then {
    systemChat _useMessage;
};

[_unit, _token, _commodityId, _commodity, _profile, _authorizedAt] call FUNC(applyDrugEffect);
