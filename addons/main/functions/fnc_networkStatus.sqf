#include "../script_component.hpp"
/*
 * Author: Bobby
 * Builds the concise server-side Contraband network status summary.
 *
 * Arguments:
 * 0: Persistent Contraband state <ARRAY>
 * 1: Reply callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * [[true, 20, 10], {}] call FUNC(networkStatus)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

params [
    ["_state", [], [[]]],
    ["_reply", {}, [{}]]
];

private _order = ["", "order"] call FUNC(config);
private _commodities = ["", "commodities"] call FUNC(config);
private _marketConfig = ["", "market"] call FUNC(config);
private _stockConfig = ["", "networkStock"] call FUNC(config);
private _market = localNamespace getVariable [QGVAR(market), []];
private _stock = localNamespace getVariable [QGVAR(stock), []];
private _heatBands = [LLSTRING(HeatCold), LLSTRING(HeatWarm), LLSTRING(HeatHot), LLSTRING(HeatCritical)];
private _heatBand = _heatBands # ((floor ((_state # STATE_HEAT_INDEX) / 25)) min 3);
private _demandBand = {
    params ["_value"];
    if (_value < (_marketConfig get "neutral") - (_marketConfig get "bandThreshold")) exitWith {LLSTRING(DemandLow)};
    if (_value > (_marketConfig get "neutral") + (_marketConfig get "bandThreshold")) exitWith {LLSTRING(DemandHigh)};
    LLSTRING(DemandNormal)
};
private _stockBand = {
    params ["_value", "_maximum"];
    if (_value == 0) exitWith {LLSTRING(StockOut)};
    if (_value / _maximum <= (_stockConfig get "lowThreshold")) exitWith {LLSTRING(StockLow)};
    if (_value / _maximum >= (_stockConfig get "wellStockedThreshold")) exitWith {LLSTRING(StockWellStocked)};
    LLSTRING(StockAvailable)
};

private _strongest = selectMax _market;
private _weakest = selectMin _market;
private _strongIndex = _market find _strongest;
private _weakIndex = _market find _weakest;
private _lowStock = [];
{
    private _commodity = _commodities get _x;
    if ((_stock # _forEachIndex) / (_commodity get "networkStockMax") <= (_stockConfig get "lowThreshold")) then {
        _lowStock pushBack (_commodity get "displayName");
    };
} forEach _order;
private _stockSummary = if (_lowStock isEqualTo []) then {
    LLSTRING(StockHealthy)
} else {
    format [LLSTRING(StockLowSummary), (_lowStock select [0, 3]) joinString ", "]
};
private _board = localNamespace getVariable [QGVAR(offerBoard), createHashMap];
private _offerCount = [count (_board getOrDefault ["offers", []]), 0] select (
    serverTime >= (_board getOrDefault ["expires", 0])
);
private _network = localNamespace getVariable [QGVAR(network), []];
private _established = 0;
private _exposed = 0;
private _channelCounts = createHashMap;
{
    if ([_x # NETWORK_SUPPLIER_PROGRESS_INDEX] call FUNC(networkLevel) >= 2) then {
        _established = _established + 1;
        { _channelCounts set [_x, (_channelCounts getOrDefault [_x, 0]) + 1] } forEach (_x # NETWORK_CHANNELS_INDEX);
    };
    if ([_x # NETWORK_DISTRIBUTOR_PROGRESS_INDEX] call FUNC(networkLevel) >= 2) then {_established = _established + 1};
    if (([_x # NETWORK_LOCATION_INDEX] call FUNC(locationState)) # 4) then {_exposed = _exposed + 1};
} forEach _network;
private _channels = ["", "channels"] call FUNC(config);
private _developedChannels = (keys _channelCounts) apply {[-(_channelCounts get _x), (_channels get _x) get "name"]};
_developedChannels sort true;
private _channelSummary = if (_developedChannels isEqualTo []) then {LLSTRING(None)} else {((_developedChannels select [0, 2]) apply {_x # 1}) joinString ", "};
private _routes = localNamespace getVariable [QGVAR(routeExposure), []];
private _maximumExposure = 0;
{_maximumExposure = _maximumExposure max (_x # ROUTE_EXPOSURE_INDEX)} forEach _routes;
private _exposureBands = [LLSTRING(ExposureFresh), LLSTRING(ExposureKnown), LLSTRING(ExposureCompromised), LLSTRING(ExposureBurned)];
private _routeBand = _exposureBands # ((floor (_maximumExposure / 25)) min 3);
private _incident = localNamespace getVariable [QGVAR(incident), createHashMap];
private _incidentSummary = if (count _incident == 0) then {""} else {
    format [LLSTRING(StatusIncident), _incident getOrDefault ["locationName", LLSTRING(UnknownArea)]]
};
private _networkSummary = format [
    LLSTRING(StatusNetwork), count _network, _established, _exposed, _routeBand, _channelSummary, _incidentSummary
];
private _summary = [
    _state # STATE_REPUTATION_INDEX, _heatBand, _offerCount,
    (_commodities get (_order # _strongIndex)) get "displayName", _strongest call _demandBand,
    (_commodities get (_order # _weakIndex)) get "displayName", _weakest call _demandBand,
    _stockSummary, _networkSummary
];

private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
if (count _contract == 0) exitWith {
    format ([LLSTRING(StatusNoContract)] + _summary) call _reply;
};
private _riskBands = [LLSTRING(RiskLow), LLSTRING(RiskModerate), LLSTRING(RiskHigh), LLSTRING(RiskExtreme)];
private _riskBand = _riskBands # ((floor ((_contract getOrDefault ["finalRisk", 0]) / 25)) min 3);
private _commodityIndex = _order find (_contract getOrDefault ["commodityId", ""]);
private _commodity = _commodities get (_order # _commodityIndex);
format ([LLSTRING(StatusContract)] + _summary + [
    format ["%1%2 %3", ["", LLSTRING(MajorDealPrefix)] select (_contract getOrDefault ["majorDeal", false]), _contract getOrDefault ["archetypeName", LLSTRING(ArchetypeDirect)], _contract getOrDefault ["commodityName", LLSTRING(Unknown)]],
    _contract getOrDefault ["status", LLSTRING(Unknown)],
    _contract getOrDefault ["modifierName", LLSTRING(ModifierRoutine)],
    _contract getOrDefault ["payout", 0], A3A_faction_civ get "currencySymbol", _riskBand,
    [_stock # _commodityIndex, _commodity get "networkStockMax"] call _stockBand,
    _contract getOrDefault ["originName", LLSTRING(UnknownArea)],
    _contract getOrDefault ["destinationName", LLSTRING(UnknownArea)]
]) call _reply;
