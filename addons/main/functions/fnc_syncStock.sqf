#include "../script_component.hpp"
/*
 * Author: Bobby
 * Reconciles HALs trader inventory with authoritative Contraband network stock.
 *
 * Arguments:
 * 0: Schedule another synchronization tick <BOOLEAN> (default: false)
 *
 * Return Value:
 * None
 *
 * Example:
 * [true] call FUNC(syncStock)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_reschedule", false, [true]]];

private _run = {
    private _trader = missionNamespace getVariable ["traderX", objNull];
    private _stock = localNamespace getVariable [QGVAR(stock), []];
    if (isNull _trader || {_stock isEqualTo []}) exitWith {};

    private _state = localNamespace getVariable [QGVAR(state), [false, 0, 0]];
    private _order = ["", "order"] call FUNC(config);
    private _commodities = ["", "commodities"] call FUNC(config);
    private _observed = localNamespace getVariable [QGVAR(observedStock), []];
    private _initialized = count _observed == count _order
        && {localNamespace getVariable [QGVAR(observedTrader), objNull] == _trader};
    if (!_initialized) then {_observed = _order apply {-1}};
    private _stockChanged = false;
    private _traderChanged = false;

    {
        private _commodity = _commodities get _x;
        private _itemClass = _commodity get "itemClass";
        private _current = [_trader, _itemClass] call HALs_store_fnc_getTraderStock;
        if (_current < 0) then {continue};
        private _previous = _observed # _forEachIndex;
        if (_initialized && _previous >= 0 && _current < _previous) then {
            private _next = 0 max ((_stock # _forEachIndex) - (_previous - _current));
            if (_next != _stock # _forEachIndex) then {
                _stock set [_forEachIndex, _next];
                _stockChanged = true;
            };
        };
        private _wanted = [0, _stock # _forEachIndex] select (
            _state # STATE_ENABLED_INDEX
            && {_state # STATE_REPUTATION_INDEX >= _commodity get "reputationRequired"}
        );
        if (_current != _wanted && {[_trader, _itemClass, _wanted - _current] call HALs_store_fnc_setTraderStock}) then {
            _traderChanged = true;
            _current = _wanted;
        };
        _observed set [_forEachIndex, _current];
    } forEach _order;

    localNamespace setVariable [QGVAR(observedStock), _observed];
    localNamespace setVariable [QGVAR(observedTrader), _trader];
    if (_stockChanged) then {
        localNamespace setVariable [QGVAR(stock), _stock];
        [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
    };
    if (_traderChanged) then {
        private _players = allPlayers select {(_x getVariable ["HALs_store_trader_current", objNull]) == _trader} apply {owner _x};
        [] remoteExecCall ["HALs_store_fnc_update", _players];
    };
};

if (_reschedule) then {isNil _run} else {call _run};
if (_reschedule) then {
    [FUNC(syncStock), [true], (["", "networkStock"] call FUNC(config)) get "syncInterval"] call CBA_fnc_waitAndExecute;
};
