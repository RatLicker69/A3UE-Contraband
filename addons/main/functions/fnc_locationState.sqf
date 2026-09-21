#include "../script_component.hpp"
/*
 * Author: Bobby
 * Resolves one stable Antistasi location marker against the current campaign.
 *
 * Arguments:
 * 0: Location marker ID <STRING>
 *
 * Return Value:
 * Valid, name, side, secured, and exposed <ARRAY>
 *
 * Example:
 * ["city_1"] call FUNC(locationState)
 *
 * Public: No
 */

params [["_marker", "", [""]]];

private _locations = citiesX + controlsX + outposts + seaports + milbases + airportsX
    + factories + resourcesX + milAdministrationsX;
private _valid = _marker != ""
    && {_marker in _locations}
    && {markerPos _marker isNotEqualTo [0, 0, 0]}
    && {!(_marker in destroyedSites)};
if (!_valid) exitWith {[false, LLSTRING(UnknownArea), sideUnknown, false, false]};

private _side = sidesX getVariable [_marker, sideUnknown];
private _name = [_marker] call A3A_fnc_localizar;
if !(_name isEqualType "" && _name != "") then {_name = LLSTRING(UnknownArea)};
[_valid, _name, _side, _side == teamPlayer, _side in [Occupants, Invaders]]
