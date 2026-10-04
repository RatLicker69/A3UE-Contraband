#include "../script_component.hpp"
/*
 * Author: Bobby
 * Starts one authorized substance effect on the local player and schedules its effect ticks.
 *
 * Arguments:
 * 0: Unit <OBJECT>
 * 1: Drug effect token <NUMBER>
 * 2: Commodity identifier <STRING>
 * 3: Commodity configuration <HASHMAP>
 * 4: Effect profile <HASHMAP>
 * 5: Server authorization time <NUMBER>
 *
 * Return Value:
 * None
 *
 * Example:
 * [player, 1, "cannabis", _commodity, _profile] call FUNC(applyDrugEffect)
 *
 * Public: No
 */

if (!hasInterface || {isRemoteExecuted}) exitWith {};

#define ADVERSE_SHAKE_POWER 4
#define ADVERSE_SHAKE_DURATION 8
#define ADVERSE_SHAKE_FREQUENCY 18

params [
    ["_unit", objNull, [objNull]],
    ["_token", -1, [0]],
    ["_commodityId", "", [""]],
    ["_commodity", createHashMap, [createHashMap]],
    ["_profile", createHashMap, [createHashMap]],
    ["_authorizedAt", serverTime, [0]]
];
if (isNull _unit || {_unit != player} || {!local _unit} || {!alive _unit} || {_unit getVariable [QGVAR(drugToken), -1] != _token} || _token < 0 || _commodityId == "") exitWith {};

private _baseAim = getCustomAimCoef _unit;
private _baseAnim = getAnimSpeedCoef _unit;
private _aceSway = localNamespace getVariable [QGVAR(aceSwayRegistered), false];
private _aceFatigue = missionNamespace getVariable ["ace_advanced_fatigue_enabled", false];
private _aceFatigueDuty = localNamespace getVariable [QGVAR(aceFatigueDutyRegistered), false];
private _appliedAim = -1;
private _appliedAnim = -1;

private _aimMultiplier = _profile getOrDefault ["aimCoef", 1];
if (_aceSway) then {
    _unit setVariable [QGVAR(swayMultiplier), _aimMultiplier];
} else {
    _unit setCustomAimCoef (_baseAim * _aimMultiplier);
    _appliedAim = getCustomAimCoef _unit;
};

private _animMultiplier = _profile getOrDefault ["animSpeedCoef", 1];
if (_aceFatigue) then {
    if (_aceFatigueDuty) then {
        // ACE AF has no per-unit speed multiplier API. Duty factor is the narrowest ACE-owned extension point.
        _unit setVariable [QGVAR(afDutyFactor), 1 / (_animMultiplier max 0.01)];
    };
} else {
    _unit setAnimSpeedCoef (_baseAnim * _animMultiplier);
    _appliedAnim = getAnimSpeedCoef _unit;
};
_unit setVariable [QGVAR(drugCoefficients), [_baseAim, _baseAnim, _appliedAim, _appliedAnim]];

private _basicPainSuppress = 0;
private _painSuppress = _commodity getOrDefault ["acePainSuppress", 0];
if (_painSuppress > 0 && {!isNil "ace_medical_vitals_fnc_updatePainSuppress"}) then {
    private _effectDuration = 0 max ((_commodity get "effectDuration") - (0 max (serverTime - _authorizedAt)));
    if (
        _effectDuration > 0 && {missionNamespace getVariable ["ace_medical_treatment_advancedMedication", false]}
        && {!isNil "ace_medical_status_fnc_addMedicationAdjustment"}
    ) then {
        // ponytail: ACE 3.19.3 medication adjustments are private. Replace when ACE exposes a supported analgesia API
        [_unit, format ["%1_%2", QUOTE(PREFIX), _commodityId], 1, _effectDuration, 0, _painSuppress, 0, 1]
            call ace_medical_status_fnc_addMedicationAdjustment;
    } else {
        // ponytail: ACE 3.19.3 basic pain suppression is a shared private scalar. Replace when ACE exposes a supported basic-medication analgesia API
        _basicPainSuppress = _painSuppress;
    };
};

if (random 1 < (_commodity getOrDefault ["adverseChance", 0])) then {
    addCamShake [ADVERSE_SHAKE_POWER, ADVERSE_SHAKE_DURATION, ADVERSE_SHAKE_FREQUENCY];
};

private _context = createHashMapFromArray [
    ["unit", _unit],
    ["token", _token],
    ["commodity", _commodity],
    ["baseAim", _baseAim],
    ["baseAnim", _baseAnim],
    ["aceSway", _aceSway],
    ["aceFatigue", _aceFatigue],
    ["aceFatigueDuty", _aceFatigueDuty],
    ["appliedAim", _appliedAim],
    ["appliedAnim", _appliedAnim],
    ["basicPainSuppress", _basicPainSuppress],
    ["basicPainContribution", 0],
    ["basicPainApplied", _unit getVariable ["ace_medical_painSuppress", 0]],
    ["staminaDelta", _profile getOrDefault ["staminaTick", 0]],
    ["tick", _profile getOrDefault ["tick", 5]],
    ["phase", DRUG_STATE_ACTIVE],
    ["endTime", time + (_commodity get "effectDuration") - (0 max (serverTime - _authorizedAt))]
];

_unit setVariable [QGVAR(drugContext), _context];
[_context] call FUNC(processDrugEffect);
