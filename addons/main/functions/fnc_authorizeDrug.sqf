#include "../script_component.hpp"
/*
 * Author: Bobby
 * Consumes one dose and reserves its effect on the server, independent of client variables.
 *
 * Arguments:
 * 0: Requesting unit <OBJECT>
 * 1: Commodity ID <STRING>
 * 2: Validated owner ID <NUMBER>
 * 3: Rejection callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_player, "cannabis", _sender, {}] call FUNC(authorizeDrug)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};
params ["_player", "_id", "_sender", "_reply"];

private _commodity = [_id, "commodity"] call FUNC(config);
private _profile = (["", "effects"] call FUNC(config)) getOrDefault [_commodity getOrDefault ["effectProfile", ""], createHashMap];
if (count _commodity == 0 || {count _profile == 0}) exitWith {LLSTRING(CommodityUnavailable) call _reply};
private _crash = _commodity getOrDefault ["crashDuration", 0];
private _effect = _commodity getOrDefault ["effectDuration", 0];
private _tick = _profile getOrDefault ["tick", 0];
if ([_effect, _tick, _crash] findIf {!(_x isEqualType 0) || {!finite _x}} != -1) exitWith {LLSTRING(CommodityUnavailable) call _reply};
if (_effect <= 0 || _tick <= 0 || _crash < 0) exitWith {LLSTRING(CommodityUnavailable) call _reply};

private _uid = getPlayerUID _player;
private _authorizations = localNamespace getVariable [QGVAR(drugAuthorizations), createHashMap];
private _previous = _authorizations getOrDefault [_uid, [objNull, 0]];
if (_previous # 0 == _player && {serverTime < _previous # 1}) exitWith {LLSTRING(CantUseAnother) call _reply};

private _itemClass = _commodity get "itemClass";
private _before = {_x == _itemClass} count items _player;
if (_before < 1) exitWith {LLSTRING(DontHaveSubstance) call _reply};
_player removeItem _itemClass;
if ({_x == _itemClass} count items _player != _before - 1) exitWith {
    LLSTRING(ItemConsumeFailed) call _reply;
};

// A client cannot release this reservation by publishing an empty drugState.
// Include tick rounding so the next dose cannot overlap the last crash tick.
private _duration = ceil (_effect / _tick) * _tick;
if (_crash > 0) then {_duration = _duration + ceil (_crash / 5) * 5};
private _token = (localNamespace getVariable [QGVAR(nextDrugToken), 0]) + 1;
localNamespace setVariable [QGVAR(nextDrugToken), _token];
_authorizations set [_uid, [_player, serverTime + _duration]];
localNamespace setVariable [QGVAR(drugAuthorizations), _authorizations];
_player setVariable [QGVAR(drugState), DRUG_STATE_ACTIVE, true];
[_id, "", _player, _token, serverTime] remoteExecCall [QFUNC(useDrug), _sender];
INFO_2("Substance use authorized player=%1 commodity=%2",_uid,_id);
