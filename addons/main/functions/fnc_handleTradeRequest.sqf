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

if (_operation in ["accept", "decline"]) exitWith {
    private _offer = localNamespace getVariable [QGVAR(offer), createHashMap];
    private _expired = serverTime >= (_offer getOrDefault ["expires", 0]);
    if (_expired && {count _offer > 0}) then {
        localNamespace setVariable [QGVAR(offer), nil];
    };
    if (
        count _offer == 0
        || _expired
        || {_id != _offer getOrDefault ["id", ""]}
        || {_sender != _offer getOrDefault ["requester", 0]}
        || {getPlayerUID _player != _offer getOrDefault ["requesterUID", ""]}
    ) exitWith {
        LLSTRING(OfferUnavailable) call _reply;
    };
    if (_operation == "decline") exitWith {
        localNamespace setVariable [QGVAR(offer), nil];
        LLSTRING(OfferDeclined) call _reply;
    };
    if (QUOTE(PREFIX) in A3A_activeTasks || {!isNil {localNamespace getVariable QGVAR(contract)}}) exitWith {
        localNamespace setVariable [QGVAR(offer), nil];
        LLSTRING(ShipmentAlreadyActive) call _reply;
    };
    if (savingServer || resourcesIsChanging) exitWith {
        LLSTRING(TreasuryBusy) call _reply;
    };

    private _cost = _offer get "cost";
    if ((server getVariable ["resourcesFIA", 0]) < _cost) exitWith {
        localNamespace setVariable [QGVAR(offer), nil];
        format [LLSTRING(ShipmentNeeds), _cost, A3A_faction_civ get "currencySymbol"] call _reply;
    };

    private _taskId = format ["%1_%2", QUOTE(PREFIX), A3A_taskCount];
    private _contract = createHashMapFromArray [
        ["id", _taskId],
        ["status", CONTRACT_STATUS_GENERATING],
        ["tier", _offer get "tier"],
        ["tierName", _offer get "tierName"],
        ["commodityId", _offer get "commodityId"],
        ["commodityName", _offer get "commodityName"],
        ["cost", _cost],
        ["payout", _offer get "payout"],
        ["heatAtCreation", _offer get "heatAtCreation"],
        ["baseRouteRisk", _offer get "baseRouteRisk"],
        ["finalRisk", _offer get "finalRisk"],
        ["supplierPosition", _offer get "supplierPosition"],
        ["buyerPosition", _offer get "buyerPosition"],
        ["occupiedSites", _offer get "occupiedSites"],
        ["reputationReward", _offer get "reputationReward"],
        ["reputationPenalty", _offer get "reputationPenalty"],
        ["requester", _sender]
    ];

    [_taskId, QUOTE(PREFIX), "CREATED"] call A3A_fnc_taskUpdate;
    localNamespace setVariable [QGVAR(contract), _contract];
    localNamespace setVariable [QGVAR(offer), nil];
    private _escrow = [_taskId, _cost];
    localNamespace setVariable [QGVAR(escrow), _escrow];
    [QGVAR(escrow), +_escrow] call A3A_fnc_setStatVariable;
    [0, -_cost] call A3A_fnc_resourcesFIA;
    [] call A3A_fnc_saveLoop;
    format ["offer accepted contract=%1 commodity=%2 cost=%3 payout=%4", _taskId, _contract get "commodityId", _cost, _contract get "payout"] call _log;
    format [
        LLSTRING(FundedShipment),
        _contract get "commodityName",
        _cost,
        A3A_faction_civ get "currencySymbol",
        _contract get "payout"
    ] call _reply;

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
};

if (_operation != "smuggling") exitWith {};
localNamespace setVariable [QGVAR(offer), nil];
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
private _offerId = format ["%1_offer_%2_%3", QUOTE(PREFIX), floor (serverTime * 1000), floor random 1000000];
private _hqPosition = if (isNull mapX) then {markerPos "Synd_HQ"} else {getPosWorld mapX};
if (_hqPosition isEqualTo [0, 0, 0]) exitWith {
    LLSTRING(RouteUnavailable) call _reply;
};
private _route = [createHashMapFromArray [["id", _offerId], ["tier", _tierKey], ["heat", _heat]], _hqPosition] call FUNC(findShipmentRoute);
if (_route isEqualTo []) exitWith {
    LLSTRING(RouteUnavailable) call _reply;
};
_route params ["_supplierPosition", "_buyerPosition", "_occupiedSites", "_baseRouteRisk", "_finalRisk"];

private _heatConfig = ["", "heat"] call FUNC(config);
private _smugglingConfig = ["", "smuggling"] call FUNC(config);
private _maximumHeat = _heatConfig get "maximum";
private _basePayout = round random [_commodity get "smugglingSellMin", ((_commodity get "smugglingSellMin") + (_commodity get "smugglingSellMax")) / 2, _commodity get "smugglingSellMax"];
private _routePremium = (_baseRouteRisk / _maximumHeat) * (_heatConfig get "maximumRoutePremium");
private _heatPremium = (_heat / _maximumHeat) * (_heatConfig get "maximumHeatPremium");
private _reputationPremium = ((_state # STATE_REPUTATION_INDEX) / 100) * (_smugglingConfig get "maximumReputationPremium");
private _payout = round (_basePayout * (1 + _routePremium + _heatPremium + _reputationPremium));
private _offer = createHashMapFromArray [
    ["id", _offerId], ["requester", _sender], ["requesterUID", getPlayerUID _player],
    ["expires", serverTime + (_smugglingConfig get "offerLifetime")], ["tier", _tierKey], ["tierName", _tier get "name"],
    ["commodityId", _id], ["commodityName", _commodity get "displayName"], ["cost", _cost], ["payout", _payout],
    ["heatAtCreation", _heat], ["baseRouteRisk", _baseRouteRisk], ["finalRisk", _finalRisk],
    ["supplierPosition", _supplierPosition], ["buyerPosition", _buyerPosition], ["occupiedSites", _occupiedSites],
    ["reputationReward", _tier get "repReward"], ["reputationPenalty", _tier get "repPenalty"]
];
localNamespace setVariable [QGVAR(offer), _offer];
private _riskBands = [LLSTRING(RiskLow), LLSTRING(RiskModerate), LLSTRING(RiskHigh), LLSTRING(RiskExtreme)];
private _heatBands = [LLSTRING(HeatCold), LLSTRING(HeatWarm), LLSTRING(HeatHot), LLSTRING(HeatCritical)];
[
    _player,
    "offer",
    _offerId,
    [_commodity get "displayName", _cost, _payout, _riskBands # ((floor (_finalRisk / 25)) min 3), _heatBands # ((floor (_heat / 25)) min 3)]
] remoteExecCall [QFUNC(actions), _sender];
format ["offer created id=%1 player=%2 commodity=%3 cost=%4 payout=%5", _offerId, getPlayerUID _player, _id, _cost, _payout] call _log;
