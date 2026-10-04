#include "../script_component.hpp"
/*
 * Author: Bobby
 * Loads and migrates persistent state once after Antistasi server initialization.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(initServer)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted} || {localNamespace getVariable [QGVAR(serverInitialized), false]}) exitWith {};
if (savingServer || resourcesIsChanging) exitWith {[FUNC(initServer), [], 1] call CBA_fnc_waitAndExecute};
localNamespace setVariable [QGVAR(serverInitialized), true];

isNil {
    private _target = A3A_saveTarget;
    private _startType = A3A_saveData get "startType";
    if (_startType == "copy") then {
        A3A_saveTarget = [A3A_saveData get "serverID", A3A_saveData get "gameID", worldName];
    };

    private _order = ["", "order"] call FUNC(config);
    private _commodities = ["", "commodities"] call FUNC(config);
    private _marketConfig = ["", "market"] call FUNC(config);
    private _defaultState = [false, 0, 0]; private _defaultMarket = _order apply {_marketConfig get "neutral"}; private _defaultStock = _order apply {(_commodities get _x) get "networkStockStart"};
    private _state = if (_startType == "new") then {
        +_defaultState
    } else {
        [QGVAR(state)] call A3A_fnc_returnSavedStat
    };
    private _market = if (_startType == "new") then {+_defaultMarket} else {
        [QGVAR(market)] call A3A_fnc_returnSavedStat
    };
    private _stock = if (_startType == "new") then {+_defaultStock} else {
        [QGVAR(stock)] call A3A_fnc_returnSavedStat
    };
    private _network = if (_startType == "new") then {[]} else {[QGVAR(network)] call A3A_fnc_returnSavedStat}; private _routes = if (_startType == "new") then {[]} else {[QGVAR(routeExposure)] call A3A_fnc_returnSavedStat};
    private _escrow = if (_startType == "new") then {[]} else {
        [QGVAR(escrow)] call A3A_fnc_returnSavedStat
    };
    A3A_saveTarget = _target;

    if (isNil "_state") then {
        _state = +_defaultState;
    };
    if !(
        _state isEqualType []
        && {count _state in [LEGACY_STATE_FIELD_COUNT, STATE_FIELD_COUNT]}
        && {_state # STATE_ENABLED_INDEX isEqualType true}
        && {
            _state # STATE_REPUTATION_INDEX isEqualType 0
            && {finite (_state # STATE_REPUTATION_INDEX)}
            && {_state # STATE_REPUTATION_INDEX >= 0}
            && {_state # STATE_REPUTATION_INDEX <= 100}
            && {_state # STATE_REPUTATION_INDEX == floor (_state # STATE_REPUTATION_INDEX)}
        }
        && {_state # STATE_ENABLED_INDEX || {_state # STATE_REPUTATION_INDEX == 0}}
        && {
            count _state == LEGACY_STATE_FIELD_COUNT
            || {
                _state # STATE_HEAT_INDEX isEqualType 0
                && {finite (_state # STATE_HEAT_INDEX)}
                && {_state # STATE_HEAT_INDEX >= 0}
                && {_state # STATE_HEAT_INDEX <= 100}
                && {_state # STATE_HEAT_INDEX == floor (_state # STATE_HEAT_INDEX)}
            }
        }
    ) exitWith {
        ERROR("Invalid saved Contraband state; addon disabled and saved value preserved.");
        missionNamespace setVariable [QGVAR(error), LLSTRING(InvalidSavedState), true];
        missionNamespace setVariable [QGVAR(enabled), false, true];
    };

    if (count _state == LEGACY_STATE_FIELD_COUNT) then {
        _state pushBack 0;
    };

    localNamespace setVariable [QGVAR(state), +_state];
    [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
    missionNamespace setVariable [QGVAR(enabled), _state # STATE_ENABLED_INDEX, true];

    if (isNil "_market") then {_market = +_defaultMarket};
    private _validMarket = _market isEqualType [] && {count _market == count _order} && {
        _market findIf {!(_x isEqualType 0) || {!finite _x}} == -1
    };
    if (_validMarket) then {
        _market = _market apply {
            round ((_marketConfig get "minimum") max (_x min (_marketConfig get "maximum")))
        };
    } else {
        WARNING("Invalid saved Contraband market; neutral demand restored.");
        _market = +_defaultMarket;
    };
    localNamespace setVariable [QGVAR(market), +_market];
    [QGVAR(market), +_market] call A3A_fnc_setStatVariable;

    if (isNil "_stock") then {_stock = +_defaultStock};
    private _validStock = _stock isEqualType [] && {count _stock == count _order} && {
        _stock findIf {!(_x isEqualType 0) || {!finite _x}} == -1
    };
    if (_validStock) then {
        {
            _stock set [
                _forEachIndex,
                round (0 max (_x min ((_commodities get (_order # _forEachIndex)) get "networkStockMax")))
            ];
        } forEach _stock;
    } else {
        WARNING("Invalid saved Contraband stock; stock cleared conservatively.");
        _stock = _order apply {0};
    };
    localNamespace setVariable [QGVAR(stock), +_stock];
    [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;

    if (isNil "_network" || {!(_network isEqualType [])}) then {_network = []}; if (isNil "_routes" || {!(_routes isEqualType [])}) then {_routes = []};
    private _networkState = [_network, _routes] call FUNC(validateNetworkState); _network = _networkState # 0; _routes = _networkState # 1;
    localNamespace setVariable [QGVAR(network), +_network]; [QGVAR(network), +_network] call A3A_fnc_setStatVariable; localNamespace setVariable [QGVAR(routeExposure), +_routes]; [QGVAR(routeExposure), +_routes] call A3A_fnc_setStatVariable;

    if (isNil "_escrow") then {
        _escrow = [];
    };
    private _validEscrow = [_escrow] call FUNC(validateEscrow);
    if (_validEscrow) then {
        localNamespace setVariable [QGVAR(escrow), +_escrow];
        if (_startType == "new") then {
            [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
        };
        if (_startType != "new" && {count _escrow == 2}) then {
            [0, _escrow # 1] call A3A_fnc_resourcesFIA;
            localNamespace setVariable [QGVAR(escrow), []];
            [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
            INFO_2("Recovered unresolved escrow contract=%1 amount=%2",_escrow # 0,_escrow # 1);
        };
    } else {
        ERROR("Invalid saved Contraband escrow; value preserved and no refund issued.");
        localNamespace setVariable [QGVAR(escrow), []];
    };

    // ponytail: HALs bundled with Antistasi 12.0.3 trusts client prices and has no transaction hook.
    // Keep guards on Contraband items only; replace when HALs offers server-priced validated transactions.
    localNamespace setVariable [QGVAR(storeItems), _order apply {toLowerANSI ((_commodities get _x) get "itemClass")}];
    localNamespace setVariable [QGVAR(store_purchase), HALs_store_fnc_purchase];
    localNamespace setVariable [QGVAR(store_sell), HALs_store_fnc_sell];
    localNamespace setVariable [QGVAR(store_setStock), HALs_store_fnc_setTraderStock];
    HALs_store_fnc_purchase = {
        if !(toLowerANSI (_this param [1, "", [""]]) in (localNamespace getVariable [QGVAR(storeItems), []])) exitWith {_this call (localNamespace getVariable QGVAR(store_purchase))};
        if (isRemoteExecutedJIP) exitWith {};
        [FUNC(storeTransaction), ["purchase", _this, [owner (_this param [0, objNull, [objNull]]), remoteExecutedOwner] select isRemoteExecuted]] call CBA_fnc_execNextFrame;
    };
    HALs_store_fnc_sell = {
        if !(toLowerANSI (_this param [1, "", [""]]) in (localNamespace getVariable [QGVAR(storeItems), []])) exitWith {_this call (localNamespace getVariable QGVAR(store_sell))};
        if (isRemoteExecutedJIP) exitWith {};
        [FUNC(storeTransaction), ["sell", _this, [owner (_this param [0, objNull, [objNull]]), remoteExecutedOwner] select isRemoteExecuted]] call CBA_fnc_execNextFrame;
    };
    HALs_store_fnc_setTraderStock = {
        if (isRemoteExecuted && {toLowerANSI (_this param [1, "", [""]]) in (localNamespace getVariable [QGVAR(storeItems), []])}) exitWith {false};
        _this call (localNamespace getVariable QGVAR(store_setStock))
    };

    // ponytail: Logistics 12.0.3 has no worker/cancellation API. Observe its load/unload entry points;
    // replace these two observers when upstream exposes completion or safe cargo removal.
    localNamespace setVariable [QGVAR(logistics_load), A3A_Logistics_fnc_load];
    localNamespace setVariable [QGVAR(logistics_unload), A3A_Logistics_fnc_unload];
    A3A_Logistics_fnc_load = {["load", _this] call FUNC(logisticsWorker)};
    A3A_Logistics_fnc_unload = {["unload", _this] call FUNC(logisticsWorker)};

    private _heat = ["", "heat"] call FUNC(config);
    [FUNC(decayHeat), [], _heat get "decayInterval"] call CBA_fnc_waitAndExecute;
    [FUNC(recoverMarket), [], _marketConfig get "recoveryInterval"] call CBA_fnc_waitAndExecute;
    [FUNC(syncStock), [true], (["", "networkStock"] call FUNC(config)) get "syncInterval"] call CBA_fnc_waitAndExecute;
    private _incidents = ["", "incidents"] call FUNC(config); localNamespace setVariable [QGVAR(incidentCooldownUntil), serverTime + (_incidents get "cooldown")];
    localNamespace setVariable [QGVAR(nextExposureDecay), serverTime + ((["", "routeExposure"] call FUNC(config)) get "decayInterval")]; [FUNC(networkMaintenance), [], _incidents get "checkInterval"] call CBA_fnc_waitAndExecute;
    [] call A3A_fnc_saveLoop;
};
