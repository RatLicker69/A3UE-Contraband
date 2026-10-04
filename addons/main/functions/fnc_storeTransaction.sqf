#include "../script_component.hpp"
/*
 * Author: Bobby
 * Validates Contraband HALs purchases and sales using server prices and physical containers.
 *
 * Arguments:
 * 0: HALs operation <STRING>
 * 1: Captured HALs arguments <ARRAY>
 * 2: Captured remote owner <NUMBER>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["purchase", _arguments, _sender] call FUNC(storeTransaction)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};
params ["_operation", "_arguments", "_sender"];
if !(_arguments isEqualType [] && {count _arguments in [5, 6]}) exitWith {};
_arguments = +_arguments;
if (count _arguments == 5) then {_arguments pushBack false};
if !(_arguments params [
    ["_unit", objNull, [objNull]], ["_item", "", [""]], ["_ignoredPrice", 0, [0]],
    ["_quantity", 0, [0]], ["_container", objNull, [objNull]], ["_equip", false, [true]]
]) exitWith {};
if (
    !(missionNamespace getVariable ["serverInitDone", false])
    || {isNull _unit} || {!isPlayer _unit} || {!(_unit in allPlayers)}
    || _sender <= 0 || {_sender != owner _unit} || {getPlayerUID _unit == ""}
    || {!alive _unit} || {side group _unit != teamPlayer}
    || {_unit getVariable ["owner", _unit] != _unit}
    || {lifeState _unit == "INCAPACITATED"} || {_unit getVariable ["ACE_isUnconscious", false]}
    || {!finite _quantity} || _quantity < 1 || {_quantity != floor _quantity}
) exitWith {};

isNil {
    private _order = ["", "order"] call FUNC(config);
    private _commodities = ["", "commodities"] call FUNC(config);
private _index = _order findIf {toLowerANSI ((_commodities get _x) get "itemClass") == toLowerANSI _item};
    if (_index == -1) exitWith {};
    private _commodity = _commodities get (_order # _index);
    private _state = localNamespace getVariable [QGVAR(state), []];
    private _trader = missionNamespace getVariable ["traderX", objNull];
    if (
        count _state != STATE_FIELD_COUNT || {!(_state # STATE_ENABLED_INDEX)}
        || {_state # STATE_REPUTATION_INDEX < _commodity get "reputationRequired"}
        || {isNull _trader} || {!alive _trader} || {_unit distance _trader > 5}
        || {_unit getVariable ["HALs_store_trader_current", objNull] != _trader}
        || {missionNamespace getVariable ["disableTrader", false]}
        || {!(missionNamespace getVariable ["isTraderQuestCompleted", false])}
        || {isNull _container} || {_quantity > _commodity get "networkStockMax"}
    ) exitWith {};
    // Match HALs' inventory/nearby-vehicle choices without accepting arbitrary objects.
    private _personal = _container in [uniformContainer _unit, vestContainer _unit, backpackContainer _unit];
    private _nearby = nearestObjects [_trader, HALs_store_containerTypes, HALs_store_containerRadius, true];
    if (!_personal && {!(_container in _nearby && {owner _container == _sender} && {alive _container} && {abs speed _container < 1} && {isNil {_container getVariable "HALs_store_trader_type"}})}) exitWith {};
    if (_container getVariable [QGVAR(activityVariable), ""] != "") exitWith {};
    if (savingServer) exitWith {};

    [false] call FUNC(syncStock);
    private _stock = localNamespace getVariable QGVAR(stock);
    if (_operation == "purchase" && {_quantity > _stock # _index}) exitWith {};
    private _itemClass = _commodity get "itemClass";
    private _before = [_trader, _itemClass] call HALs_store_fnc_getTraderStock;
    private _price = _commodity get "personalPrice";
    // Preserve HALs' configured trader sale and resale factor, but never its client price.
    private _data = [_unit, _itemClass, _price, _quantity, _container];
    if (_operation == "purchase") then {_data pushBack _equip};
    _data call (localNamespace getVariable [format ["%1_store_%2", QUOTE(PREFIX), _operation], {}]);
    private _after = [_trader, _itemClass] call HALs_store_fnc_getTraderStock;
    if (_operation == "sell" && _after > _before) then {
        _stock set [_index, (_commodity get "networkStockMax") min ((_stock # _index) + (_after - _before))];
        localNamespace setVariable [QGVAR(stock), _stock];
        [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
    };
    [false] call FUNC(syncStock);
};
