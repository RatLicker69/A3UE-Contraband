#include "../script_component.hpp"
/*
 * Author: Bobby
 * Processes one tick or phase transition of a local drug effect using CBA scheduling.
 *
 * Arguments:
 * 0: Drug effect context <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_context] call FUNC(processDrugEffect)
 *
 * Public: No
 */

#define ACE_AF_AE1_MAX_RESERVE 4000000
#define ACE_AF_AE2_MAX_RESERVE 84000
#define ACE_AF_AN_MAX_RESERVE 2300
#define DRUG_CRASH_AIM_MULTIPLIER 1.25
#define DRUG_CRASH_ANIM_MULTIPLIER 0.92
#define DRUG_CRASH_TICK 5
#define DRUG_PHASE_COMPLETE "COMPLETE"

params [["_context", createHashMap, [createHashMap]]];

private _unit = _context getOrDefault ["unit", objNull];
private _token = _context getOrDefault ["token", -1];
if (isNull _unit || {!local _unit} || _token < 0) exitWith {};
if (_unit getVariable [QGVAR(drugToken), -1] != _token) exitWith {};

private _aceSway = _context get "aceSway";
private _aceFatigue = _context get "aceFatigue";
private _aceFatigueDuty = _context get "aceFatigueDuty";
private _baseAim = _context get "baseAim";
private _baseAnim = _context get "baseAnim";

private _applyAceStamina = {
    params ["_delta"];

    // ponytail: relies on ACE private/internal state, replace when ACE exposes a supported per-unit reserve API
    private _fraction = _delta / 100;
    {
        _x params ["_name", "_maximum"];
        private _current = missionNamespace getVariable [_name, _maximum];
        missionNamespace setVariable [_name, 0 max (_current + (_maximum * _fraction)) min _maximum];
    } forEach [
        ["ace_advanced_fatigue_ae1Reserve", ACE_AF_AE1_MAX_RESERVE],
        ["ace_advanced_fatigue_ae2Reserve", ACE_AF_AE2_MAX_RESERVE],
        ["ace_advanced_fatigue_anReserve", ACE_AF_AN_MAX_RESERVE]
    ];
};

private _restore = {
    if (_aceSway) then {
        _unit setVariable [QGVAR(swayMultiplier), 1];
    } else {
        private _appliedAim = _context getOrDefault ["appliedAim", -1];
        if (_appliedAim >= 0 && {getCustomAimCoef _unit == _appliedAim}) then {
            _unit setCustomAimCoef _baseAim;
        };
    };

    if (_aceFatigue) then {
        if (_aceFatigueDuty) then {
            _unit setVariable [QGVAR(afDutyFactor), 1];
        };
    } else {
        private _appliedAnim = _context getOrDefault ["appliedAnim", -1];
        if (_appliedAnim >= 0 && {getAnimSpeedCoef _unit == _appliedAnim}) then {
            _unit setAnimSpeedCoef _baseAnim;
        };
    };

    private _basicPainContribution = _context getOrDefault ["basicPainContribution", 0];
    if (_basicPainContribution > 0) then {
        private _currentSuppress = _unit getVariable ["ace_medical_painSuppress", 0];
        _unit setVariable ["ace_medical_painSuppress", 0 max (_currentSuppress - _basicPainContribution), true];
        _context set ["basicPainContribution", 0];
    };
    _unit setVariable [QGVAR(drugCoefficients), nil];
};

if (!alive _unit) exitWith {
    call _restore;
    _unit setVariable [QGVAR(drugState), "", true];
};

if ((_context get "phase") == DRUG_STATE_ACTIVE) then {
    if (time >= (_context get "endTime")) then {
        call _restore;

        private _commodity = _context get "commodity";
        private _crashDuration = _commodity getOrDefault ["crashDuration", 0];
        if (_crashDuration <= 0) then {
            _context set ["phase", DRUG_PHASE_COMPLETE];
            _unit setVariable [QGVAR(drugState), "", true];
        } else {
            _unit setVariable [QGVAR(drugState), DRUG_STATE_CRASH, true];
            private _appliedAim = -1;
            private _appliedAnim = -1;
            if (_aceSway) then {
                _unit setVariable [QGVAR(swayMultiplier), DRUG_CRASH_AIM_MULTIPLIER];
            } else {
                if (getCustomAimCoef _unit == _baseAim) then {
                    _unit setCustomAimCoef (_baseAim * DRUG_CRASH_AIM_MULTIPLIER);
                    _appliedAim = getCustomAimCoef _unit;
                };
            };
            if (_aceFatigue) then {
                if (_aceFatigueDuty) then {
                    _unit setVariable [QGVAR(afDutyFactor), 1 / DRUG_CRASH_ANIM_MULTIPLIER];
                };
            } else {
                if (getAnimSpeedCoef _unit == _baseAnim) then {
                    _unit setAnimSpeedCoef (_baseAnim * DRUG_CRASH_ANIM_MULTIPLIER);
                    _appliedAnim = getAnimSpeedCoef _unit;
                };
            };
            _unit setVariable [QGVAR(drugCoefficients), [_baseAim, _baseAnim, _appliedAim, _appliedAnim]];
            _context set ["appliedAim", _appliedAim];
            _context set ["appliedAnim", _appliedAnim];
            _context set ["phase", DRUG_STATE_CRASH];
            private _crashMessage = _commodity getOrDefault ["crashMessage", ""];
            if (_crashMessage != "") then {
                systemChat _crashMessage;
            };
            _context set ["endTime", time + _crashDuration];
            _context set ["tick", DRUG_CRASH_TICK];
            _context set ["staminaDelta", _commodity getOrDefault ["crashStaminaTick", 0]];
        };
    } else {
        private _basicPainSuppress = _context getOrDefault ["basicPainSuppress", 0];
        if (_basicPainSuppress > 0) then {
            private _currentSuppress = _unit getVariable ["ace_medical_painSuppress", 0];
            private _previousContribution = _context getOrDefault ["basicPainContribution", 0];
            private _otherSuppress = 0 max (_currentSuppress - _previousContribution);
            private _newContribution = _basicPainSuppress min (1 - (_otherSuppress min 1));
            _unit setVariable ["ace_medical_painSuppress", (_otherSuppress + _newContribution) min 1, true];
            _context set ["basicPainContribution", _newContribution];
        };
    };
};

if ((_context get "phase") == DRUG_PHASE_COMPLETE) exitWith {};

if ((_context get "phase") == DRUG_STATE_CRASH && {time >= (_context get "endTime")}) exitWith {
    call _restore;
    _unit setVariable [QGVAR(drugState), "", true];
};

private _staminaDelta = _context getOrDefault ["staminaDelta", 0];
if (_staminaDelta != 0) then {
    if (_aceFatigue) then {
        [_staminaDelta] call _applyAceStamina;
    } else {
        _unit setStamina ((getStamina _unit + _staminaDelta) max 0 min 100);
    };
};

[FUNC(processDrugEffect), [_context], _context getOrDefault ["tick", DRUG_CRASH_TICK]] call CBA_fnc_waitAndExecute;
