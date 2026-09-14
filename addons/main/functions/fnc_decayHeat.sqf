#include "../script_component.hpp"
/*
 * Author: Bobby
 * Reduces network heat while no Contraband contract exists, then schedules the next tick.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(decayHeat)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

private _heatConfig = ["", "heat"] call FUNC(config);
private _state = localNamespace getVariable [QGVAR(state), []];
private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
if (
    count _contract == 0
    && {_state isEqualType []}
    && {count _state == STATE_FIELD_COUNT}
    && {_state # STATE_HEAT_INDEX > 0}
) then {
    private _heat = 0 max ((_state # STATE_HEAT_INDEX) - (_heatConfig get "decayAmount"));
    if (_heat != _state # STATE_HEAT_INDEX) then {
        _state set [STATE_HEAT_INDEX, _heat];
        localNamespace setVariable [QGVAR(state), _state];
        [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
    };
};

[FUNC(decayHeat), [], _heatConfig get "decayInterval"] call CBA_fnc_waitAndExecute;
