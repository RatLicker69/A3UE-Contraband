#include "../script_component.hpp"
/*
 * Author: Bobby
 * Converts an internal network progress counter to its maturity level.
 *
 * Arguments:
 * 0: Progress <NUMBER>
 *
 * Return Value:
 * Maturity level from zero through three <NUMBER>
 *
 * Example:
 * [4] call FUNC(networkLevel)
 *
 * Public: No
 */

params [["_progress", 0, [0]]];

private _thresholds = (["", "network"] call FUNC(config)) get "progressThresholds";
private _level = 0;
{
    if (_progress >= _x) then {_level = _forEachIndex + 1};
} forEach _thresholds;
_level
