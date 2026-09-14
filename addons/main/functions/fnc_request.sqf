#include "../script_component.hpp"
/*
 * Author: Bobby
 * Validates and executes the only client-to-server Contraband request entry point.
 *
 * Arguments:
 * 0: Operation <STRING>
 * 1: Requesting player <OBJECT>
 * 2: Commodity or contract identifier <STRING>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["status", player, ""] remoteExecCall [QFUNC(request), SERVER_OWNER_ID]
 *
 * Public: Yes
 */

#define TRADER_DISTANCE 5
#define PETROS_DISTANCE 8
#define BUYER_DISTANCE 5
#define CRATE_DELIVERY_DISTANCE 10
#define PERSONAL_PROFIT_SHARE 0.30

if (!isServer || {!isRemoteExecuted} || {isRemoteExecutedJIP}) exitWith {};
if !(_this isEqualType [] && {count _this == 3}) exitWith {};
if !(params [["_operation", "", [""]], ["_player", objNull, [objNull]], ["_id", "", [""]]]) exitWith {};
if !(_operation in ["establish", "faction", "smuggling", "accept", "decline", "deliver", "status", "use", "stock"]) exitWith {};

private _sender = remoteExecutedOwner;
if (
    isNull _player
    || {!isPlayer _player}
    || {!(_player in allPlayers)}
    || {_sender != owner _player}
    || _sender <= 0
    || {getPlayerUID _player == ""}
) exitWith {};

private _useReply = {
    ["", _this] remoteExecCall [QFUNC(useDrug), _sender];
};

if !(missionNamespace getVariable ["serverInitDone", false]) exitWith {
    if (_operation == "use") then {
        LLSTRING(CantUseNow) call _useReply;
    };
};

if (isNil {localNamespace getVariable QGVAR(state)}) exitWith {
    private _message = missionNamespace getVariable [QGVAR(error), LLSTRING(AddonUnavailable)];
    if (_operation == "use") then {
        _message call _useReply;
    } else {
        [LLSTRING(ProjectName), _message] remoteExecCall ["A3A_fnc_customHint", _sender];
    };
};

if (
    !alive _player
    || {lifeState _player == "INCAPACITATED"}
    || {_player getVariable ["incapacitated", false]}
    || {_player getVariable ["ACE_isUnconscious", false]}
    || {side group _player != teamPlayer}
    || {_player getVariable ["owner", _player] != _player}
    || {_operation != "use" && !isNull objectParent _player}
) exitWith {
    if (_operation == "use") then {
        LLSTRING(CantUseNow) call _useReply;
    };
};

private _reply = {
    [LLSTRING(ProjectName), _this] remoteExecCall ["A3A_fnc_customHint", _sender];
};
private _log = {
    INFO_1("%1",_this);
};

// Protect faction money, arsenal stock, and contract reservation from concurrent requests.
isNil {
    private _state = localNamespace getVariable QGVAR(state);
    private _saveState = {
        localNamespace setVariable [QGVAR(state), _state];
        [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
    };

    if (_operation == "use") exitWith {
        private _commodity = [_id, "commodity"] call FUNC(config);
        if (count _commodity == 0) exitWith {
            LLSTRING(CommodityUnavailable) call _useReply;
        };
        if ((_player getVariable [QGVAR(drugState), ""]) != "") exitWith {
            LLSTRING(CantUseAnother) call _useReply;
        };

        private _itemClass = _commodity get "itemClass";
        private _before = {_x == _itemClass} count items _player;
        if (_before < 1) exitWith {
            LLSTRING(DontHaveSubstance) call _useReply;
        };

        // removeItem has global effect. Consume on the server before dispatching the local effect.
        _player setVariable [QGVAR(drugState), DRUG_STATE_ACTIVE, true];
        _player removeItem _itemClass;
        private _after = {_x == _itemClass} count items _player;
        if (_after != _before - 1) exitWith {
            _player setVariable [QGVAR(drugState), "", true];
            LLSTRING(ItemConsumeFailed) call _useReply;
        };

        [_id, ""] remoteExecCall [QFUNC(useDrug), _sender];
        INFO_2("Substance use authorized player=%1 commodity=%2",getPlayerUID _player,_id);
    };

    if (_operation == "deliver") exitWith {
        private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
        if (
            _contract getOrDefault ["status", ""] != CONTRACT_STATUS_ACTIVE
            || {_id != _contract getOrDefault ["id", ""]}
        ) exitWith {
            LLSTRING(ShipmentNoLongerAvailable) call _reply;
        };

        private _buyer = _contract get "buyer";
        private _crate = _contract get "crate";
        if (
            isNull _buyer
            || {!alive _buyer}
            || {isNull _crate}
            || {!alive _crate}
            || {serverTime >= _contract get "deadline"}
            || {_player distance _buyer > BUYER_DISTANCE}
            || {_crate distance _buyer > CRATE_DELIVERY_DISTANCE}
            || {!isNull attachedTo _crate}
            || {!isNull ropeAttachedTo _crate}
            || {isObjectHidden _crate}
            || {!simulationEnabled _crate}
        ) exitWith {
            LLSTRING(DeliveryRequirements) call _reply;
        };
        if (resourcesIsChanging || savingServer) exitWith {
            LLSTRING(TreasuryBusyDelivery) call _reply;
        };

        _contract set ["status", CONTRACT_STATUS_SUCCEEDED];
        private _payout = _contract get "payout";
        private _profit = _payout - (_contract get "cost");
        private _personalPayout = round (_profit * PERSONAL_PROFIT_SHARE);
        private _factionPayout = _payout - _personalPayout;
        [0, _factionPayout] call A3A_fnc_resourcesFIA;
        [_personalPayout, _player, true] call A3A_fnc_addMoneyPlayer;
        private _contractId = _contract get "id";
        private _commodityId = _contract get "commodityId";
        private _reputationReward = _contract get "reputationReward";
        INFO_6("Delivery succeeded contract=%1 commodity=%2 payout=%3 factionPayout=%4 personalPayout=%5 reputationReward=%6",_contractId,_commodityId,_payout,_factionPayout,_personalPayout,_reputationReward);
        format [
            LLSTRING(DeliverySucceeded),
            _contract get "commodityName",
            _payout,
            _factionPayout,
            _personalPayout,
            A3A_faction_civ get "currencySymbol",
            _contract get "reputationReward"
        ] call _reply;
        [{[_this # 0] call FUNC(cleanup)}, [_contract]] call CBA_fnc_execNextFrame;
    };

    if !([_player] call A3A_fnc_isMember || _player == theBoss) exitWith {};

    private _trader = missionNamespace getVariable ["traderX", objNull];
    if (
        _operation == "stock"
        && {
            isNull _trader
            || {!alive _trader}
            || {_player distance _trader > TRADER_DISTANCE}
            || {missionNamespace getVariable ["disableTrader", false]}
            || {!(missionNamespace getVariable ["isTraderQuestCompleted", false])}
        }
    ) exitWith {};
    if (
        _operation != "stock"
        && {
            isNull petros
            || {!alive petros}
            || {leader group petros != petros}
            || {_player distance petros > PETROS_DISTANCE}
        }
    ) exitWith {};

    if (_operation == "stock") exitWith {
        private _commodities = ["", "commodities"] call FUNC(config);
        private _changed = false;
        {
            private _commodity = _commodities get _x;
            private _itemClass = _commodity get "itemClass";
            private _current = [_trader, _itemClass] call HALs_store_fnc_getTraderStock;
            private _wanted = [0, UNLIMITED_STOCK] select (
                _state # STATE_ENABLED_INDEX
                && {_state # STATE_REPUTATION_INDEX >= _commodity get "reputationRequired"}
            );
            if (_current >= 0 && _current != _wanted) then {
                if ([_trader, _itemClass, _wanted - _current] call HALs_store_fnc_setTraderStock) then {
                    _changed = true;
                };
            };
        } forEach (["", "order"] call FUNC(config));
        if (_changed) then {
            [] remoteExecCall ["HALs_store_fnc_update", _sender];
        };
    };

    if (_operation == "establish") exitWith {
        if (_state # STATE_ENABLED_INDEX) exitWith {
            LLSTRING(ContactsAlreadyEstablished) call _reply;
        };
        if (savingServer || resourcesIsChanging) exitWith {
            LLSTRING(CampaignUpdateBusy) call _reply;
        };

        _state = [true, 0, 0];
        call _saveState;
        missionNamespace setVariable [QGVAR(enabled), true, true];
        INFO("Network established.");
        LLSTRING(NetworkEstablished) call _reply;
    };
    if !(_state # STATE_ENABLED_INDEX) exitWith {};

    if (_operation == "status") exitWith {
        private _heatBands = [
            LLSTRING(HeatCold),
            LLSTRING(HeatWarm),
            LLSTRING(HeatHot),
            LLSTRING(HeatCritical)
        ];
        private _heatBand = _heatBands # ((floor ((_state # STATE_HEAT_INDEX) / 25)) min 3);
        private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
        if (count _contract == 0) exitWith {
            format [LLSTRING(StatusNoContract), _state # STATE_REPUTATION_INDEX, _heatBand] call _reply;
        };
        private _riskBands = [LLSTRING(RiskLow), LLSTRING(RiskModerate), LLSTRING(RiskHigh), LLSTRING(RiskExtreme)];
        private _riskBand = _riskBands # ((floor ((_contract getOrDefault ["finalRisk", 0]) / 25)) min 3);
        format [
            LLSTRING(StatusContract),
            _state # STATE_REPUTATION_INDEX,
            _heatBand,
            _contract getOrDefault ["commodityName", LLSTRING(Unknown)],
            _contract getOrDefault ["status", LLSTRING(Unknown)],
            _contract getOrDefault ["cost", 0],
            A3A_faction_civ get "currencySymbol",
            _contract getOrDefault ["payout", 0],
            _riskBand
        ] call _reply;
    };

    if (_operation in ["accept", "decline"]) exitWith {
        [_operation, _player, _id, createHashMap, _state, _sender, _reply, _log] call FUNC(handleTradeRequest);
    };

    private _commodity = [_id, "commodity"] call FUNC(config);
    if (count _commodity == 0) exitWith {
        LLSTRING(CommodityUnavailable) call _reply;
    };
    private _repRequired = _commodity get "reputationRequired";
    if (_state # STATE_REPUTATION_INDEX < _repRequired) exitWith {
        format [LLSTRING(RequiresReputation), _commodity get "displayName", _repRequired] call _reply;
    };

    [_operation, _player, _id, _commodity, _state, _sender, _reply, _log] call FUNC(handleTradeRequest);
};
