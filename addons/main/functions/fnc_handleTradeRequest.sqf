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

if (!isServer || {isRemoteExecuted}) exitWith {};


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
    [false] call FUNC(syncStock);
    private _stock = localNamespace getVariable [QGVAR(stock), []];
    private _stockIndex = (["", "order"] call FUNC(config)) find _id;
    if (_stockIndex == -1 || {_stock # _stockIndex < _quantity}) exitWith {
        format [LLSTRING(NetworkStockNeeds), _commodity get "displayName", _quantity] call _reply;
    };

    // ponytail: A3UE v12.0.3 JNA exposes no stock query; reads private jna_dataList. Replace when upstream exposes a supported arsenal stock query API
    if (
        isNil "jn_fnc_arsenal_itemType"
        || {isNil "jn_fnc_arsenal_itemCount"}
        || {isNil "jn_fnc_arsenal_addItem"}
    ) exitWith {
        LLSTRING(ArsenalUnavailable) call _reply;
    };

    private _itemClass = _commodity get "itemClass";
    private _tab = _itemClass call jn_fnc_arsenal_itemType;
    if (!(_tab isEqualType 0) || {!finite _tab || _tab < 0 || _tab != floor _tab}) exitWith {
        LLSTRING(InvalidArsenalCategory) call _reply;
    };
    if (isNil "jna_dataList" || {!(jna_dataList isEqualType [])} || {_tab >= count jna_dataList} || {!(jna_dataList # _tab isEqualType [])}) exitWith {
        LLSTRING(ArsenalStateUnavailable) call _reply;
    };

    private _currentQuantity = [jna_dataList # _tab, _itemClass] call jn_fnc_arsenal_itemCount;
    if (_currentQuantity == -1) exitWith {
        LLSTRING(UnlimitedConsumable) call _reply;
    };
    if (!(_currentQuantity isEqualType 0) || {!finite _currentQuantity || _currentQuantity < 0 || _currentQuantity != floor _currentQuantity}) exitWith {
        LLSTRING(ArsenalStateUnavailable) call _reply;
    };

    _stock set [_stockIndex, (_stock # _stockIndex) - _quantity];
    localNamespace setVariable [QGVAR(stock), _stock];
    [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
    [0, -_price] call A3A_fnc_resourcesFIA;
    [_tab, _itemClass, _quantity] call jn_fnc_arsenal_addItem;
    [] call A3A_fnc_saveLoop;
    [false] call FUNC(syncStock);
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

switch (_operation) do {
    case "smuggling": {
        [_player, _state, _sender, _reply, _log] call FUNC(generateOffers);
    };
    case "accept": {
        [_id, _sender, _reply, _log] call FUNC(acceptOffer);
    };
    case "inspect": {
        private _board = localNamespace getVariable [QGVAR(offerBoard), createHashMap];
        private _offers = _board getOrDefault ["offers", []];
        private _index = _offers findIf {_x getOrDefault ["id", ""] == _id};
        if (serverTime >= (_board getOrDefault ["expires", 0]) || {_index == -1}) exitWith {
            localNamespace setVariable [QGVAR(offerBoard), nil];
            LLSTRING(OfferUnavailable) call _reply;
        };
        private _offer = _offers # _index;
        private _riskBands = [LLSTRING(RiskLow), LLSTRING(RiskModerate), LLSTRING(RiskHigh), LLSTRING(RiskExtreme)];
        private _heatBands = [LLSTRING(HeatCold), LLSTRING(HeatWarm), LLSTRING(HeatHot), LLSTRING(HeatCritical)];
        private _maturity = [LLSTRING(MaturityNone), LLSTRING(MaturityContact), LLSTRING(MaturityEstablished), LLSTRING(MaturityEntrenched)];
        private _exposureBands = [LLSTRING(ExposureFresh), LLSTRING(ExposureKnown), LLSTRING(ExposureCompromised), LLSTRING(ExposureBurned)];
        private _originName = _offer getOrDefault ["originName", LLSTRING(UnknownArea)];
        private _destinationName = _offer getOrDefault ["destinationName", LLSTRING(UnknownArea)];
        if (_offer getOrDefault ["originExposed", false]) then {_originName = format [LLSTRING(AreaExposed), _originName]};
        if (_offer getOrDefault ["destinationExposed", false]) then {_destinationName = format [LLSTRING(AreaExposed), _destinationName]};
        private _relayName = _offer getOrDefault ["relayName", ""];
        if (_offer getOrDefault ["relayExposed", false]) then {_relayName = format [LLSTRING(AreaExposed), _relayName]};
        private _route = if (_relayName == "") then {
            format ["%1 → %2", _originName, _destinationName]
        } else {
            format ["%1 → %2 → %3", _originName, _relayName, _destinationName]
        };
        [_player, "offer", _id, [
            _offer get "commodityName", _offer get "sourceProfileName", _offer get "archetypeName",
            ["", LLSTRING(MajorDeal)] select (_offer getOrDefault ["majorDeal", false]),
            _offer get "modifierName", _offer get "crateCount", _offer get "cost", _offer get "payout",
            _riskBands # ((floor ((_offer get "finalRisk") / 25)) min 3),
            _heatBands # ((floor ((_offer get "heatAtCreation") / 25)) min 3),
            ceil ((_offer get "duration") / 60), _route,
            _maturity # (_offer getOrDefault ["supplierLevel", 0]),
            _maturity # (_offer getOrDefault ["distributorLevel", 0]),
            _exposureBands # ((floor ((_offer getOrDefault ["routeExposure", 0]) / 25)) min 3)
        ]] remoteExecCall [QFUNC(actions), _sender];
    };
    case "decline": {
        [_player, _state, _sender, _reply, _log] call FUNC(generateOffers);
    };
};
