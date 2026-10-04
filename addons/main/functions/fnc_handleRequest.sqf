#include "../script_component.hpp"
/*
 * Author: Bobby
 * Revalidates the captured sender and executes one local server request atomically.
 *
 * Arguments:
 * 0: Operation <STRING>
 * 1: Requesting player <OBJECT>
 * 2: Commodity or contract identifier <STRING>
 * 3: Captured remote owner ID <NUMBER>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["status", player, "", clientOwner] call FUNC(handleRequest)
 *
 * Public: No
 */

#define TRADER_DISTANCE 5
#define PETROS_DISTANCE 8
#define BUYER_DISTANCE 5
#define CRATE_DELIVERY_DISTANCE 10
#define PERSONAL_PROFIT_SHARE 0.30

if (!isServer || {isRemoteExecuted}) exitWith {};
params ["_operation", "_player", "_id", "_sender"];
if (
    isNull _player || {!isPlayer _player} || {!(_player in allPlayers)}
    || {_sender != owner _player} || _sender <= 0 || {getPlayerUID _player == ""}
) exitWith {};

private _useReply = {
    ["", _this, _player, -1, -1] remoteExecCall [QFUNC(useDrug), _sender];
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

    if (_operation == "use") exitWith {
        [_player, _id, _sender, _useReply] call FUNC(authorizeDrug);
    };

    if (_operation == "deliver") exitWith {
        private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
        if (
            _contract getOrDefault ["status", ""] != CONTRACT_STATUS_ACTIVE
            || {_contract getOrDefault ["failurePending", false]}
            || {_contract getOrDefault ["stage", ""] != "DELIVERY"}
            || {_id != _contract getOrDefault ["id", ""]}
        ) exitWith {
            LLSTRING(ShipmentNoLongerAvailable) call _reply;
        };

        private _failure = [_contract] call FUNC(shipmentFailure);
        if (_failure isNotEqualTo []) exitWith {
            _contract set ["failurePending", true];
            _contract set ["failureType", _failure # 0];
            _contract set ["failureReason", _failure # 1];
            [_contract] call FUNC(cleanup);
            LLSTRING(ShipmentLost) call _reply;
        };

        private _buyer = _contract get "buyer";
        private _crates = _contract getOrDefault ["crates", []];
        private _required = _contract getOrDefault ["crateCount", 1];
        private _present = [_contract, _buyer, CRATE_DELIVERY_DISTANCE] call FUNC(cargoReady);
        if (
            isNull _buyer
            || {!alive _buyer}
            || {count _crates != _required}
            || {serverTime >= _contract get "deadline"}
            || {_player distance _buyer > BUYER_DISTANCE}
            || _present != _required
        ) exitWith {
            format [LLSTRING(DeliveryRequirements), _present, _required] call _reply;
        };
        if (resourcesIsChanging || savingServer) exitWith {
            LLSTRING(TreasuryBusyDelivery) call _reply;
        };
        _contract set ["status", CONTRACT_STATUS_SUCCEEDED];
        localNamespace setVariable [QGVAR(escrow), []];
        [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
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
        [_contract] call FUNC(cleanup);
    };

    if (_operation == "relay") exitWith {
        private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
        if (
            _contract getOrDefault ["status", ""] != CONTRACT_STATUS_ACTIVE
            || {_contract getOrDefault ["failurePending", false]}
            || {_contract getOrDefault ["stage", ""] != "RELAY"}
            || {_contract getOrDefault ["archetype", ""] != "relay"}
            || {_id != _contract getOrDefault ["id", ""]}
        ) exitWith {LLSTRING(ShipmentNoLongerAvailable) call _reply};
        private _failure = [_contract] call FUNC(shipmentFailure);
        if (_failure isNotEqualTo []) exitWith {
            _contract set ["failurePending", true];
            _contract set ["failureType", _failure # 0];
            _contract set ["failureReason", _failure # 1];
            [_contract] call FUNC(cleanup);
            LLSTRING(ShipmentLost) call _reply;
        };

        private _relay = _contract getOrDefault ["relayContact", objNull];
        private _buyer = _contract getOrDefault ["buyer", objNull];
        private _crates = _contract getOrDefault ["crates", []];
        private _required = _contract getOrDefault ["crateCount", 1];
        private _present = [_contract, _relay, CRATE_DELIVERY_DISTANCE] call FUNC(cargoReady);
        if (
            isNull _relay || {!alive _relay}
            || {isNull _buyer || {!alive _buyer}}
            || {serverTime >= _contract get "deadline"}
            || {_player distance _relay > BUYER_DISTANCE}
            || {count _crates != _required || _present != _required}
        ) exitWith {format [LLSTRING(RelayRequirements), _present, _required] call _reply};
        _contract set ["stage", "DELIVERY"];
        [_id, [_buyer, true]] call BIS_fnc_taskSetDestination;
        [_id, [
            format [LLSTRING(TaskDelivery), _contract get "payout", A3A_faction_civ get "currencySymbol", _contract get "reputationReward", ceil ((_contract get "duration") / 60)],
            format [LLSTRING(TaskTitle), ["", LLSTRING(MajorDealPrefix)] select (_contract getOrDefault ["majorDeal", false]), _contract get "archetypeName", _contract get "commodityName"],
            LLSTRING(Buyer)
        ]] call BIS_fnc_taskSetDescription;
        LLSTRING(RelayAccepted) call _reply;
        INFO_2("Relay advanced contract=%1 player=%2",_id,getPlayerUID _player);
    };

    if (_operation == "recover") exitWith {
        private _incident = localNamespace getVariable [QGVAR(incident), createHashMap];
        if (
            _incident getOrDefault ["status", ""] != INCIDENT_STATUS_ACTIVE
            || {_incident getOrDefault ["failurePending", false]}
            || {_id != _incident getOrDefault ["id", ""]}
        ) exitWith {LLSTRING(IncidentNoLongerAvailable) call _reply};
        private _crate = _incident getOrDefault ["crate", objNull];
        private _contact = _incident getOrDefault ["recoveryContact", objNull];
        if (
            isNull petros || {!alive petros} || {leader group petros != petros} || _contact != petros
            || {isNull _crate} || {!alive _crate}
            || {serverTime >= _incident getOrDefault ["deadline", 0]}
            || {!(([_incident getOrDefault ["marker", ""]] call FUNC(locationState)) # 0)}
            || {_player distance petros > BUYER_DISTANCE}
            || {[_incident, petros, CRATE_DELIVERY_DISTANCE] call FUNC(cargoReady) != 1}
        ) exitWith {LLSTRING(IncidentRecoveryRequirements) call _reply};
        _incident set ["status", INCIDENT_STATUS_SUCCEEDED];
        LLSTRING(IncidentRecoveryAccepted) call _reply;
        INFO_2("Incident recovered incident=%1 player=%2",_id,getPlayerUID _player);
        [_incident] call FUNC(finalizeIncident);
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
        [false] call FUNC(syncStock);
        [] remoteExecCall ["HALs_store_fnc_update", _sender];
    };

    if (_operation == "establish") exitWith {
        if (_state # STATE_ENABLED_INDEX) exitWith {
            LLSTRING(ContactsAlreadyEstablished) call _reply;
        };
        if (savingServer || resourcesIsChanging) exitWith {
            LLSTRING(CampaignUpdateBusy) call _reply;
        };

        _state = [true, 0, 0];
        localNamespace setVariable [QGVAR(state), _state];
        [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
        missionNamespace setVariable [QGVAR(enabled), true, true];
        INFO("Network established.");
        LLSTRING(NetworkEstablished) call _reply;
    };
    if !(_state # STATE_ENABLED_INDEX) exitWith {};

    if (_operation == "status") exitWith {
        [_state, _reply] call FUNC(networkStatus);
    };

    if (_operation in ["smuggling", "inspect", "accept", "decline"]) exitWith {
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
