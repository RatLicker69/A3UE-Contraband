#include "../script_component.hpp"
/*
 * Author: Bobby
 * Handles a server-authorized client callback: a reply message or a local drug effect.
 *
 * Arguments:
 * 0: Commodity identifier, empty for rejection <STRING>
 * 1: Server reply message, empty for success <STRING>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["cannabis", ""] remoteExecCall [QFUNC(useDrug), owner _player] // Run on the server.
 *
 * Public: Yes
 */

#define DRUG_SOUND_DISTANCE 15

if (!hasInterface || {!isRemoteExecuted} || {isRemoteExecutedJIP}) exitWith {};
if (remoteExecutedOwner != SERVER_OWNER_ID) exitWith {};
if !(params [["_commodityId", "", [""]], ["_message", "", [""]]]) exitWith {};
if (_message != "") exitWith {
    systemChat _message;
};

private _unit = player;
if (isNull _unit || {!local _unit} || {!alive _unit}) exitWith {};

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

// A new dose replaces the previous Contraband-owned physical/sway effect before capturing a new baseline.
private _previousCoefficients = _unit getVariable [QGVAR(drugCoefficients), []];
private _aceFatigue = missionNamespace getVariable ["ace_advanced_fatigue_enabled", false];
if (count _previousCoefficients == 4) then {
    if (
        _previousCoefficients # COEFFICIENT_APPLIED_AIM_INDEX >= 0
        && {getCustomAimCoef _unit == _previousCoefficients # COEFFICIENT_APPLIED_AIM_INDEX}
    ) then {
        _unit setCustomAimCoef (_previousCoefficients # COEFFICIENT_BASE_AIM_INDEX);
    };
    if (
        !_aceFatigue
        && {_previousCoefficients # COEFFICIENT_APPLIED_ANIM_INDEX >= 0}
        && {getAnimSpeedCoef _unit == _previousCoefficients # COEFFICIENT_APPLIED_ANIM_INDEX}
    ) then {
        _unit setAnimSpeedCoef (_previousCoefficients # COEFFICIENT_BASE_ANIM_INDEX);
    };
};
_unit setVariable [QGVAR(swayMultiplier), 1];
_unit setVariable [QGVAR(afDutyFactor), 1];
_unit setVariable [QGVAR(drugCoefficients), nil];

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

[_unit, _token, _commodityId, _commodity, _profile] call FUNC(applyDrugEffect);
