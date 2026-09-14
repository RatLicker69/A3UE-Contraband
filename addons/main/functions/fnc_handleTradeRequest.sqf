#include "../script_component.hpp"
/*
 * Author: Bobby
 * Handles validated faction-supply and smuggling purchase requests on the server.
 *
 * Arguments:
 * 0: Operation <STRING>
 * 1: Requesting player <OBJECT>
 * 2: Commodity identifier <STRING>
 * 3: Commodity configuration <HASHMAP>
 * 4: Persistent Contraband state <ARRAY>
 * 5: Remote owner ID <NUMBER>
 * 6: Reply callback <CODE>
 * 7: Logging callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["faction", player, "cannabis", _commodity, _state, clientOwner, {}, {}] call FUNC(handleTradeRequest)
 *
 * Public: No
 */


params [
    ["_operation", "", [""]],
    ["_player", objNull, [objNull]],
    ["_id", "", [""]],
    ["_commodity", createHashMap, [createHashMap]],
    ["_state", [], [[]]],
    ["_sender", 0, [0]],
    ["_reply", {}, [{}]],
    ["_log", {}, [{}]]
];

if (_operation == "faction") exitWith {
    if (savingServer || resourcesIsChanging) exitWith {
        LLSTRING(TreasuryBusy) call _reply;
    };

    private _price = _commodity get "factionPackPrice";
    private _quantity = _commodity get "factionPackQuantity";
    if ((server getVariable ["resourcesFIA", 0]) < _price) exitWith {
        format [LLSTRING(FactionNeeds), _price, A3A_faction_civ get "currencySymbol"] call _reply;
    };

    // ponytail: relies on Antistasi JNA private jna_dataList tab storage, replace when upstream exposes a supported arsenal stock query API
    if (
        isNil "jn_fnc_arsenal_itemType"
        || {isNil "jn_fnc_arsenal_itemCount"}
        || {isNil "jn_fnc_arsenal_addItem"}
    ) exitWith {
        LLSTRING(ArsenalUnavailable) call _reply;
    };

    private _itemClass = _commodity get "itemClass";
    private _tab = _itemClass call jn_fnc_arsenal_itemType;
    if (_tab < 0) exitWith {
        LLSTRING(InvalidArsenalCategory) call _reply;
    };
    if (isNil "jna_dataList" || {!(jna_dataList isEqualType [])} || {_tab >= count jna_dataList}) exitWith {
        LLSTRING(ArsenalStateUnavailable) call _reply;
    };

    private _currentQuantity = [jna_dataList # _tab, _itemClass] call jn_fnc_arsenal_itemCount;
    if (_currentQuantity == -1) exitWith {
        LLSTRING(UnlimitedConsumable) call _reply;
    };

    [0, -_price] call A3A_fnc_resourcesFIA;
    [_tab, _itemClass, _quantity] call jn_fnc_arsenal_addItem;
    [] call A3A_fnc_saveLoop;
    format [
        "faction purchase player=%1 commodity=%2 quantity=%3 price=%4",
        getPlayerUID _player,
        _id,
        _quantity,
        _price
    ] call _log;
    format [
        LLSTRING(AddedToArsenal),
        _quantity,
        _commodity get "displayName",
        _price,
        A3A_faction_civ get "currencySymbol"
    ] call _reply;
};

if (_operation != "smuggling") exitWith {};
if (QUOTE(PREFIX) in A3A_activeTasks || {!isNil {localNamespace getVariable QGVAR(contract)}}) exitWith {
    LLSTRING(ShipmentAlreadyActive) call _reply;
};
if (savingServer || resourcesIsChanging) exitWith {
    LLSTRING(TreasuryBusy) call _reply;
};

private _tierKey = _commodity get "shipmentTier";
private _tier = [_tierKey] call FUNC(config);
if (count _tier == 0) exitWith {
    LLSTRING(InvalidShipmentTier) call _reply;
};

private _cost = _commodity get "smugglingBuyPrice";
if ((server getVariable ["resourcesFIA", 0]) < _cost) exitWith {
    format [LLSTRING(ShipmentNeeds), _cost, A3A_faction_civ get "currencySymbol"] call _reply;
};

private _heat = _state # STATE_HEAT_INDEX;
private _routeContext = createHashMapFromArray [
    ["tier", _tierKey],
    ["heat", _heat]
];
private _hqPosition = if (isNull mapX) then {markerPos "Synd_HQ"} else {getPosWorld mapX};
if (_hqPosition isEqualTo [0, 0, 0]) exitWith {
    LLSTRING(RouteUnavailable) call _reply;
};

private _route = [_routeContext, _hqPosition] call FUNC(findShipmentRoute);
if (_route isEqualTo []) exitWith {
    LLSTRING(RouteUnavailable) call _reply;
};
_route params ["_supplierPosition", "_buyerPosition", "_occupiedSites", "_baseRouteRisk", "_finalRisk"];

private _payoutMin = _commodity get "smugglingSellMin";
private _payoutMax = _commodity get "smugglingSellMax";
private _basePayout = round random [_payoutMin, (_payoutMin + _payoutMax) / 2, _payoutMax];
private _heatConfig = ["", "heat"] call FUNC(config);
private _maximumHeat = _heatConfig get "maximum";
private _routePremium = (_baseRouteRisk / _maximumHeat) * (_heatConfig get "maximumRoutePremium");
private _heatPremium = (_heat / _maximumHeat) * (_heatConfig get "maximumHeatPremium");
private _payout = round (_basePayout * (1 + _routePremium + _heatPremium));
private _taskId = format ["%1_%2", QUOTE(PREFIX), A3A_taskCount];

[_taskId, QUOTE(PREFIX), "CREATED"] call A3A_fnc_taskUpdate;
private _contract = createHashMapFromArray [
    ["id", _taskId],
    ["status", CONTRACT_STATUS_GENERATING],
    ["tier", _tierKey],
    ["tierName", _tier get "name"],
    ["commodityId", _id],
    ["commodityName", _commodity get "displayName"],
    ["cost", _cost],
    ["payout", _payout],
    ["heatAtCreation", _heat],
    ["baseRouteRisk", _baseRouteRisk],
    ["finalRisk", _finalRisk],
    ["supplierPosition", _supplierPosition],
    ["buyerPosition", _buyerPosition],
    ["occupiedSites", _occupiedSites],
    ["reputationReward", _tier get "repReward"],
    ["reputationPenalty", _tier get "repPenalty"],
    ["requester", _sender]
];
localNamespace setVariable [QGVAR(contract), _contract];

format [
    "request accepted contract=%1 commodity=%2 tier=%3 heat=%4 baseRisk=%5 finalRisk=%6 payout=%7",
    _taskId,
    _id,
    _tierKey,
    _heat,
    _baseRouteRisk,
    _finalRisk,
    _payout
] call _log;
[0, -_cost] call A3A_fnc_resourcesFIA;
format ["cost deducted contract=%1 amount=%2", _taskId, _cost] call _log;
[] call A3A_fnc_saveLoop;
format [
    LLSTRING(FundedShipment),
    _commodity get "displayName",
    _cost,
    A3A_faction_civ get "currencySymbol",
    _payout
] call _reply;

INFO_1("Generation dispatched contract=%1",_taskId);
[{
    params ["_contract"];

    [_contract] call FUNC(shipment);

    private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
    if (
        (_contract get "id") == (_current getOrDefault ["id", ""])
        && {_current getOrDefault ["status", ""] == CONTRACT_STATUS_GENERATING}
    ) then {
        _current set ["failureReason", "generation worker exited before completion"];
        [_current] call FUNC(cleanup);
    };
}, [_contract]] call CBA_fnc_execNextFrame;
