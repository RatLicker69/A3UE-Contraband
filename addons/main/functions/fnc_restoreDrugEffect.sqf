#include "../script_component.hpp"
/*
 * Author: Bobby
 * Restores only values still owned by one local Contraband effect.
 *
 * Arguments:
 * 0: Effect context <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_context] call FUNC(restoreDrugEffect)
 *
 * Public: No
 */

if (!hasInterface || {isRemoteExecuted}) exitWith {};
params ["_context"];
private _unit = _context getOrDefault ["unit", objNull];
if (isNull _unit || {!local _unit} || {_unit getVariable [QGVAR(drugToken), -1] != _context getOrDefault ["token", -2]}) exitWith {};
private _aceSway = _context get "aceSway";
private _aceFatigue = _context get "aceFatigue";
private _aceFatigueDuty = _context get "aceFatigueDuty";
private _baseAim = _context get "baseAim";
private _baseAnim = _context get "baseAnim";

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
if (_basicPainContribution > 0 && {_unit getVariable ["ace_medical_painSuppress", 0] == _context getOrDefault ["basicPainApplied", -1]}) then {
    private _currentSuppress = _unit getVariable ["ace_medical_painSuppress", 0];
    _unit setVariable ["ace_medical_painSuppress", 0 max (_currentSuppress - _basicPainContribution), true];
};
_context set ["basicPainContribution", 0];
_unit setVariable [QGVAR(drugCoefficients), nil];
_unit setVariable [QGVAR(drugContext), nil];
