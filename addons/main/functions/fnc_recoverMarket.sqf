#include "../script_component.hpp"
/*
 * Author: Bobby
 * Moves every commodity demand value one step toward neutral and schedules the next recovery tick.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(recoverMarket)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

private _config = ["", "market"] call FUNC(config);
private _market = localNamespace getVariable [QGVAR(market), []];
private _neutral = _config get "neutral";
private _amount = _config get "recoveryAmount";
private _changed = false;
{
    private _next = if (_x < _neutral) then {
        _neutral min (_x + _amount)
    } else {
        _neutral max (_x - _amount)
    };
    if (_next != _x) then {
        _market set [_forEachIndex, _next];
        _changed = true;
    };
} forEach _market;
if (_changed) then {
    localNamespace setVariable [QGVAR(market), _market];
    [QGVAR(market), +_market] call A3A_fnc_setStatVariable;
    [] call A3A_fnc_saveLoop;
};

[FUNC(recoverMarket), [], _config get "recoveryInterval"] call CBA_fnc_waitAndExecute;
