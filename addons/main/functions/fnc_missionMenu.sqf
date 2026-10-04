#include "../script_component.hpp"
/*
 * Author: Bobby
 * Adds the Contraband entry to Antistasi's native commander mission menu.
 *
 * Arguments:
 * 0: missionMenu display <DISPLAY>
 *
 * Return Value:
 * None
 *
 * Example:
 * [findDisplay 100] call FUNC(missionMenu)
 *
 * Public: No
 */

#define IDC_CONTRABAND 86100

disableSerialization;

if (!hasInterface || {isRemoteExecuted} || {!isClass (missionConfigFile >> "A3A")}) exitWith {};

params [["_display", displayNull, [displayNull]]];
if (isNull _display || {!isNull (_display displayCtrl IDC_CONTRABAND)}) exitWith {};

// ponytail: A3UE v12.0.3 missionMenu has no public extension API. Replace when one exists; recheck if dialog inheritance/control names change
// v12.0.3: missionMenu/Controls is flat; stock controls all have IDC -1.
private _controls = allControls _display;
private _lastRow = (_controls select {ctrlClassName _x == "suppButton"}) param [0, controlNull];
private _previousRow = (_controls select {ctrlClassName _x == "resButton"}) param [0, controlNull];
private _background = (_controls select {ctrlClassName _x == "background"}) param [0, controlNull];
if (isNull _lastRow || {isNull _previousRow} || {isNull _background}) exitWith {
    WARNING("Antistasi missionMenu layout changed; entry couldn't be added.");
};

private _position = ctrlPosition _lastRow;
private _rowHeight = (_position # 1) - ((ctrlPosition _previousRow) # 1);
_position set [1, (_position # 1) + _rowHeight];

// Use the same base as the stock buttons, without inheriting a stock action.
private _button = _display ctrlCreate ["SimpleButton", IDC_CONTRABAND];
_button ctrlSetText LLSTRING(MissionMenuButton);
_button ctrlSetPosition _position;
_button ctrlCommit 0;
_button ctrlAddEventHandler ["ButtonClick", {
    [player, "commander"] call FUNC(actions);
}];

// Preserve the existing bottom padding and leave every stock button in place.
private _backgroundPosition = ctrlPosition _background;
_backgroundPosition set [3, (_backgroundPosition # 3) + _rowHeight];
_background ctrlSetPosition _backgroundPosition;
_background ctrlCommit 0;
