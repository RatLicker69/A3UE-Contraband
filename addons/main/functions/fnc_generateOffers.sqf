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

if (!isServer || {isRemoteExecuted}) exitWith {};

params [
    ["_player", objNull, [objNull]],
    ["_state", [], [[]]],
    ["_sender", 0, [0]],
    ["_reply", {}, [{}]],
    ["_log", {}, [{}]]
];

if (QUOTE(PREFIX) in A3A_activeTasks || {!isNil {localNamespace getVariable QGVAR(contract)}} || {!isNil {localNamespace getVariable QGVAR(incident)}}) exitWith {
    LLSTRING(ShipmentAlreadyActive) call _reply;
};

private _offersConfig = ["", "offers"] call FUNC(config);
private _board = localNamespace getVariable [QGVAR(offerBoard), createHashMap];
if (serverTime >= (_board getOrDefault ["expires", 0])) then {_board = createHashMap};

if (count _board == 0) then {
    private _order = ["", "order"] call FUNC(config);
    private _commodities = ["", "commodities"] call FUNC(config);
    private _channels = ["", "channels"] call FUNC(config);
    private _archetypes = ["", "archetypes"] call FUNC(config);
    private _majorConfig = ["", "majorDeals"] call FUNC(config);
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
    if ((_heatConfig get "maximum") <= 0 || {(_routeConfig get "maximum") <= 0} || {count _market != count _order} || {count _stock != count _order}) exitWith {};
    private _heatRatio = _heat / (_heatConfig get "maximum");
    private _wanted = round ((_offersConfig get "baseBoardSize") + (_offersConfig get "maximumReputationBoardBonus") * _reputationRatio - (_offersConfig get "maximumHeatBoardPenalty") * _heatRatio);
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
        private _profileId = _commodity get "sourceProfile";
        private _profile = _channels get _profileId;
        private _tierId = _commodity get "shipmentTier";
        private _tier = [_tierId] call FUNC(config);
        private _weightedModifiers = [];
        {
            private _modifier = _modifiers get _x;
            private _weight = (_modifier get format ["%1Weight", _tierId]) + _reputationRatio * (_modifier get "reputationWeight") + _heatRatio * (_modifier get "heatWeight");
            if (finite _weight && _weight > 0) then {_weightedModifiers append [_x, _weight]};
        } forEach (_offersConfig get "modifierOrder");
        if (_weightedModifiers isEqualTo []) then {continue};
        private _modifierId = selectRandomWeighted _weightedModifiers;
        private _modifier = _modifiers get _modifierId;
        private _offerId = format ["%1_offer_%2_%3_%4", QUOTE(PREFIX), floor (serverTime * 1000), _forEachIndex, floor random 1000000];
        private _routeContext = createHashMapFromArray [
            ["id", _offerId], ["tier", _tierId], ["heat", _heat], ["routeBias", _modifier get "routeBias"], ["sourceProfile", _profileId]
        ];
        private _route = [_routeContext, _hqPosition] call FUNC(findShipmentRoute);
        if (_route isEqualTo []) then {continue};
        _route params [
            "_supplierPosition", "_buyerPosition", "_originId", "_destinationId",
            "_baseRouteRisk", "_routeExposure", "_exposurePressure", "_finalRisk", "_supplierLevel",
            "_distributorLevel", "_originExposed", "_destinationExposed", "_originName", "_destinationName",
            "_originCategory", "_cargoPositions", "_relay", "_matchingChannel"
        ];

        private _weightedArchetypes = [];
        {
            private _archetype = _archetypes get _x;
            private _weight = _archetype get format ["%1Weight", _tierId];
            private _available = _reputation >= (_archetype get "minimumReputation")
                && {count _cargoPositions >= (_archetype get "crateMinimum")};
            if (_x == "dead_drop") then {_available = _available && {_profileId == "local" || {_matchingChannel && _supplierLevel >= 2}}};
            if (_x == "relay") then {_available = _available && {count _relay > 0}};
            if (_available && {_profileId in (_archetype getOrDefault ["preferredProfiles", []])}) then {_weight = _weight * 1.25};
            if (_x in ["bulk", "relay"] && _heat > 75) then {_weight = _weight * 0.75};
            if (_x == "dead_drop" && {_modifierId in ["quiet", "routine"]}) then {_weight = _weight * 1.5};
            if (_available && {finite _weight && _weight > 0}) then {_weightedArchetypes append [_x, _weight]};
        } forEach ["direct", "bulk", "dead_drop", "relay"];
        if (_weightedArchetypes isEqualTo []) then {continue};
        private _archetypeId = selectRandomWeighted _weightedArchetypes;
        private _archetype = _archetypes get _archetypeId;
        private _crateMinimum = _archetype get "crateMinimum";
        private _crateMaximum = (_archetype get "crateMaximum") min (count _cargoPositions);
        if (_crateMinimum < 1 || {_crateMinimum != floor _crateMinimum} || _crateMaximum < _crateMinimum || {_crateMaximum != floor _crateMaximum}) then {continue};
        private _crateCount = _crateMinimum + floor random (_crateMaximum - _crateMinimum + 1);
        private _crateScale = 1 + ((_crateCount - _crateMinimum) * (_archetype getOrDefault ["additionalCrateScale", 0]));
        _cargoPositions = _cargoPositions select [0, _crateCount];
        private _routeLegs = [[_originId, _destinationId, _routeExposure]];
        private _relayId = "";
        private _relayName = "";
        private _relayPosition = [];
        private _relayLevel = 0;
        private _relayExposed = false;
        if (_archetypeId == "relay") then {
            _relayId = _relay get "id";
            _relayName = _relay get "name";
            _relayPosition = _relay get "position";
            _relayLevel = _relay get "level";
            _relayExposed = _relay get "exposed";
            _routeLegs = _relay get "routeLegs";
            _routeExposure = _relay get "routeExposure";
            _exposurePressure = _relay get "exposurePressure";
            _finalRisk = _relay get "finalRisk";
        };

        private _index = _order find _commodityId;
        private _demand = _market # _index;
        private _neutral = _marketConfig get "neutral";
        private _span = [_neutral - (_marketConfig get "minimum"), (_marketConfig get "maximum") - _neutral] select (_demand >= _neutral);
        if (_span <= 0) then {continue};
        private _demandMultiplier = 1 + ((_demand - _neutral) / _span) * (_marketConfig get "maximumPayoutAdjustment");
        private _basePayout = round random [_commodity get "smugglingSellMin", ((_commodity get "smugglingSellMin") + (_commodity get "smugglingSellMax")) / 2, _commodity get "smugglingSellMax"];
        private _routePremium = (_baseRouteRisk / (_heatConfig get "maximum")) * (_heatConfig get "maximumRoutePremium");
        private _exposurePremium = (_routeExposure / (_routeConfig get "maximum")) * (_routeConfig get "maximumPayoutContribution");
        private _heatPremium = _heatRatio * (_heatConfig get "maximumHeatPremium");
        private _reputationPremium = _reputationRatio * (_offersConfig get "maximumReputationPremium");
        private _discount = switch (_supplierLevel) do {
            case 2: {_networkConfig get "establishedInvestmentDiscount"};
            case 3: {_networkConfig get "entrenchedInvestmentDiscount"};
            default {0};
        };
        if (!_matchingChannel) then {_discount = _discount * (_networkConfig get "genericChannelBenefitMultiplier")};
        if (_originExposed) then {_discount = _discount * (_networkConfig get "exposedBenefitMultiplier")};
        private _baseCost = (_commodity get "smugglingBuyPrice") * (1 - _discount) * (_archetype get "investmentMultiplier") * _crateScale;
        private _major = _archetypeId in ["bulk", "relay"]
            && {_reputation >= _majorConfig get "minimumReputation"}
            && {_supplierLevel >= _majorConfig get "minimumSupplierLevel"}
            && _matchingChannel
            && {server getVariable ["resourcesFIA", 0] >= round (_baseCost * (_majorConfig get "investmentMultiplier"))}
            && {random 1 < _majorConfig get "chance"};
        private _majorMultiplier = {params ["_key"]; [1, _majorConfig get _key] select _major};
        private _cost = round (_baseCost * (["investmentMultiplier"] call _majorMultiplier));
        private _operationPayout = 2.2 min ((_archetype get "payoutMultiplier") * _crateScale * (["payoutMultiplier"] call _majorMultiplier));
        private _payout = round (_basePayout * (1 + _routePremium) * _demandMultiplier * (1 + _exposurePremium) * (1 + _heatPremium) * (1 + _reputationPremium) * (_modifier get "payoutMultiplier") * _operationPayout);
        private _stockBonus = switch (_distributorLevel) do {case 2: {_networkConfig get "establishedStockBonus"}; case 3: {_networkConfig get "entrenchedStockBonus"}; default {0}};
        if (_destinationExposed) then {_stockBonus = round (_stockBonus * (_networkConfig get "exposedBenefitMultiplier"))};
        private _stockScale = 2.5 min ((_archetype get "stockMultiplier") * _crateScale * (["stockMultiplier"] call _majorMultiplier));
        private _stockReplenish = round ((_commodity get "networkStockReplenish") * _stockScale) + _stockBonus;
        private _duration = round ((_tier get "deadline") * (_modifier get "deadlineMultiplier") * (_archetype get "deadlineMultiplier"));
        _finalRisk = round (100 min (_finalRisk + (_archetype get "riskBonus")));
        private _heatMultiplier = 2 min ((_modifier get "heatMultiplier") * (_archetype get "heatMultiplier") * _crateScale * (["heatMultiplier"] call _majorMultiplier));
        private _exposureMultiplier = 2 min ((_archetype get "exposureMultiplier") * _crateScale * (["exposureMultiplier"] call _majorMultiplier));
        private _reputationReward = round ((_tier get "repReward") * (["reputationMultiplier"] call _majorMultiplier));
        if ([_cost, _payout, _duration, _stockReplenish, _finalRisk, _heatMultiplier, _exposureMultiplier, _reputationReward] findIf {!finite _x || _x < 0 || _x > 1e7} != -1 || _cost <= 0 || _payout < _cost || _duration <= 0) then {continue};
        _offers pushBack createHashMapFromArray [
            ["id", _offerId], ["commodityId", _commodityId], ["commodityName", _commodity get "displayName"],
            ["sourceProfile", _profileId], ["sourceProfileName", _profile get "name"], ["originCategory", _originCategory],
            ["archetype", _archetypeId], ["archetypeName", _archetype get "name"], ["majorDeal", _major],
            ["crateCount", _crateCount], ["cargoPositions", _cargoPositions],
            ["tier", _tierId], ["cost", _cost], ["payout", _payout],
            ["heatAtCreation", _heat], ["demandAtCreation", _demand], ["stockAtCreation", _stock # _index],
            ["baseRouteRisk", _baseRouteRisk], ["finalRisk", _finalRisk], ["supplierPosition", _supplierPosition], ["buyerPosition", _buyerPosition],
            ["originId", _originId], ["destinationId", _destinationId], ["originName", _originName], ["destinationName", _destinationName],
            ["relayId", _relayId], ["relayName", _relayName], ["relayPosition", _relayPosition], ["relayLevel", _relayLevel], ["relayExposed", _relayExposed],
            ["supplierLevel", _supplierLevel], ["distributorLevel", _distributorLevel],
            ["originExposed", _originExposed], ["destinationExposed", _destinationExposed], ["routeExposure", _routeExposure], ["routeLegs", _routeLegs],
            ["exposurePressure", _exposurePressure], ["exposureMultiplier", _exposureMultiplier], ["stockReplenish", _stockReplenish],
            ["modifier", _modifierId], ["modifierName", _modifier get "name"],
            ["heatMultiplier", _heatMultiplier], ["fragileDamage", _modifier get "fragileDamage"], ["duration", _duration],
            ["reputationReward", _reputationReward], ["reputationPenalty", _tier get "repPenalty"]
        ];
    } forEach (_eligible call BIS_fnc_arrayShuffle);

    if (_offers isNotEqualTo []) then {
        _board = createHashMapFromArray [["created", _created], ["expires", _expires], ["offers", _offers]];
        localNamespace setVariable [QGVAR(offerBoard), _board];
        format ["offer board created offers=%1 reputation=%2 heat=%3", count _offers, _reputation, _heat] call _log;
    };
};

if (count _board == 0) exitWith {LLSTRING(RouteUnavailable) call _reply};
private _offers = _board get "offers";
private _labels = _offers apply {
    format [LLSTRING(OfferListEntry), _x get "commodityName", _x get "archetypeName", _x get "modifierName", _x get "cost", _x get "payout", A3A_faction_civ get "currencySymbol", ["", LLSTRING(MajorDealPrefix)] select (_x getOrDefault ["majorDeal", false])]
};
[_player, "board", "", [_offers apply {_x get "id"}, _labels]] remoteExecCall [QFUNC(actions), _sender];
