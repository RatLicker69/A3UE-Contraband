#include "../script_component.hpp"
/*
 * Author: Bobby
 * Returns or creates the shared server-owned Contraband offer board and shows it to one client.
 *
 * Arguments:
 * 0: Requesting player <OBJECT>
 * 1: Persistent Contraband state <ARRAY>
 * 2: Remote owner ID <NUMBER>
 * 3: Reply callback <CODE>
 * 4: Logging callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * [player, [true, 20, 10], clientOwner, {}, {}] call FUNC(generateOffers)
 *
 * Public: No
 */

params [
    ["_player", objNull, [objNull]],
    ["_state", [], [[]]],
    ["_sender", 0, [0]],
    ["_reply", {}, [{}]],
    ["_log", {}, [{}]]
];

if (
    QUOTE(PREFIX) in A3A_activeTasks
    || {!isNil {localNamespace getVariable QGVAR(contract)}}
    || {!isNil {localNamespace getVariable QGVAR(incident)}}
) exitWith {
    LLSTRING(ShipmentAlreadyActive) call _reply;
};

private _offersConfig = ["", "offers"] call FUNC(config);
private _board = localNamespace getVariable [QGVAR(offerBoard), createHashMap];
if (serverTime >= (_board getOrDefault ["expires", 0])) then {
    _board = createHashMap;
};

if (count _board == 0) then {
    private _order = ["", "order"] call FUNC(config);
    private _commodities = ["", "commodities"] call FUNC(config);
    private _modifiers = ["", "modifiers"] call FUNC(config);
    private _marketConfig = ["", "market"] call FUNC(config);
    private _heatConfig = ["", "heat"] call FUNC(config);
    private _networkConfig = ["", "network"] call FUNC(config);
    private _routeConfig = ["", "routeExposure"] call FUNC(config);
    private _market = localNamespace getVariable [QGVAR(market), []];
    private _stock = localNamespace getVariable [QGVAR(stock), []];
    private _reputation = _state # STATE_REPUTATION_INDEX;
    private _heat = _state # STATE_HEAT_INDEX;
    private _reputationRatio = _reputation / 100;
    private _heatRatio = _heat / (_heatConfig get "maximum");
    private _wanted = round (
        (_offersConfig get "baseBoardSize")
        + (_offersConfig get "maximumReputationBoardBonus") * _reputationRatio
        - (_offersConfig get "maximumHeatBoardPenalty") * _heatRatio
    );
    _wanted = (_offersConfig get "minimumBoardSize") max (_wanted min (_offersConfig get "maximumBoardSize"));
    private _eligible = _order select {_reputation >= (_commodities get _x) get "reputationRequired"};
    private _offers = [];
    private _hqPosition = if (isNull mapX) then {markerPos "Synd_HQ"} else {getPosWorld mapX};
    private _created = serverTime;
    private _expires = _created + (_offersConfig get "lifetime");
    if (_hqPosition isEqualTo [0, 0, 0]) then {_eligible = []};

    {
        if (count _offers >= _wanted) exitWith {};
        private _commodityId = _x;
        private _commodity = _commodities get _commodityId;
        private _tierId = _commodity get "shipmentTier";
        private _tier = [_tierId] call FUNC(config);
        private _weighted = [];
        {
            private _modifier = _modifiers get _x;
            private _weight = (_modifier get format ["%1Weight", _tierId])
                + _reputationRatio * (_modifier get "reputationWeight")
                + _heatRatio * (_modifier get "heatWeight");
            _weighted append [_x, 0 max _weight];
        } forEach (_offersConfig get "modifierOrder");
        private _modifierId = selectRandomWeighted _weighted;
        private _modifier = _modifiers get _modifierId;
        private _offerId = format ["%1_offer_%2_%3_%4", QUOTE(PREFIX), floor (serverTime * 1000), _forEachIndex, floor random 1000000];
        private _routeContext = createHashMapFromArray [
            ["id", _offerId], ["tier", _tierId], ["heat", _heat], ["routeBias", _modifier get "routeBias"]
        ];
        private _route = [_routeContext, _hqPosition] call FUNC(findShipmentRoute);
        if (_route isEqualTo []) then {continue};
        _route params [
            "_supplierPosition", "_buyerPosition", "_occupiedSites", "_originId", "_destinationId",
            "_baseRouteRisk", "_routeExposure", "_exposurePressure", "_finalRisk",
            "_supplierLevel", "_distributorLevel", "_originExposed", "_destinationExposed",
            "_originName", "_destinationName"
        ];

        private _index = _order find _commodityId;
        private _demand = _market # _index;
        private _neutral = _marketConfig get "neutral";
        private _span = [_neutral - (_marketConfig get "minimum"), (_marketConfig get "maximum") - _neutral] select (_demand >= _neutral);
        private _demandMultiplier = 1 + ((_demand - _neutral) / _span) * (_marketConfig get "maximumPayoutAdjustment");
        private _basePayout = round random [
            _commodity get "smugglingSellMin",
            ((_commodity get "smugglingSellMin") + (_commodity get "smugglingSellMax")) / 2,
            _commodity get "smugglingSellMax"
        ];
        private _routePremium = (_baseRouteRisk / (_heatConfig get "maximum")) * (_heatConfig get "maximumRoutePremium");
        private _exposurePremium = (_routeExposure / (_routeConfig get "maximum"))
            * (_routeConfig get "maximumPayoutContribution");
        private _heatPremium = _heatRatio * (_heatConfig get "maximumHeatPremium");
        private _reputationPremium = _reputationRatio * (_offersConfig get "maximumReputationPremium");
        private _payout = round (_basePayout * (1 + _routePremium) * _demandMultiplier
            * (1 + _exposurePremium) * (1 + _heatPremium) * (1 + _reputationPremium)
            * (_modifier get "payoutMultiplier"));
        private _discount = switch (_supplierLevel) do {
            case 2: {_networkConfig get "establishedInvestmentDiscount"};
            case 3: {_networkConfig get "entrenchedInvestmentDiscount"};
            default {0};
        };
        if (_originExposed) then {_discount = _discount * (_networkConfig get "exposedBenefitMultiplier")};
        private _cost = round ((_commodity get "smugglingBuyPrice") * (1 - _discount));
        private _stockBonus = switch (_distributorLevel) do {
            case 2: {_networkConfig get "establishedStockBonus"};
            case 3: {_networkConfig get "entrenchedStockBonus"};
            default {0};
        };
        if (_destinationExposed) then {_stockBonus = round (_stockBonus * (_networkConfig get "exposedBenefitMultiplier"))};
        private _duration = round ((_tier get "deadline") * (_modifier get "deadlineMultiplier"));
        _offers pushBack createHashMapFromArray [
            ["id", _offerId], ["commodityId", _commodityId], ["commodityName", _commodity get "displayName"],
            ["created", _created], ["expires", _expires],
            ["tier", _tierId], ["tierName", _tier get "name"], ["cost", _cost],
            ["payout", _payout], ["heatAtCreation", _heat], ["reputationAtCreation", _reputation],
            ["demandAtCreation", _demand], ["stockAtCreation", _stock # _index], ["baseRouteRisk", _baseRouteRisk],
            ["finalRisk", _finalRisk], ["supplierPosition", _supplierPosition], ["buyerPosition", _buyerPosition],
            ["originId", _originId], ["destinationId", _destinationId],
            ["originName", _originName], ["destinationName", _destinationName],
            ["supplierLevel", _supplierLevel], ["distributorLevel", _distributorLevel],
            ["originExposed", _originExposed], ["destinationExposed", _destinationExposed],
            ["routeExposure", _routeExposure], ["exposurePressure", _exposurePressure],
            ["stockBonus", _stockBonus],
            ["occupiedSites", _occupiedSites], ["modifier", _modifierId], ["modifierName", _modifier get "name"],
            ["heatMultiplier", _modifier get "heatMultiplier"], ["fragileDamage", _modifier get "fragileDamage"],
            ["duration", _duration], ["reputationReward", _tier get "repReward"], ["reputationPenalty", _tier get "repPenalty"]
        ];
    } forEach (_eligible call BIS_fnc_arrayShuffle);

    if (_offers isNotEqualTo []) then {
        _board = createHashMapFromArray [
            ["created", _created], ["expires", _expires], ["offers", _offers]
        ];
        localNamespace setVariable [QGVAR(offerBoard), _board];
        format ["offer board created offers=%1 reputation=%2 heat=%3", count _offers, _reputation, _heat] call _log;
    };
};

if (count _board == 0) exitWith {LLSTRING(RouteUnavailable) call _reply};
private _offers = _board get "offers";
private _labels = _offers apply {
    format [
        LLSTRING(OfferListEntry),
        _x get "commodityName", _x get "modifierName", _x get "cost", _x get "payout", A3A_faction_civ get "currencySymbol"
    ]
};
[_player, "board", "", [_offers apply {_x get "id"}, _labels]] remoteExecCall [QFUNC(actions), _sender];
