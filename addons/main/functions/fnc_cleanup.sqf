#include "../script_component.hpp"
/*
 * Author: Bobby
 * Finalizes one shipment and delegates invariant-sensitive crate removal.
 *
 * Arguments:
 * 0: Contract <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_contract] call FUNC(cleanup)
 *
 * Public: No
 */

#define FAILED_TASK_DELETE_DELAY 1200
#define MAX_REPUTATION 100

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_contract", createHashMap, [createHashMap]]];

if !(_contract isEqualRef (localNamespace getVariable [QGVAR(contract), createHashMap])) exitWith {};
if (canSuspend) exitWith {[FUNC(cleanup), _this] call CBA_fnc_execNextFrame};
if (savingServer || resourcesIsChanging) exitWith {
    if (_contract getOrDefault ["status", ""] == CONTRACT_STATUS_ACTIVE) then {_contract set ["failurePending", true]};
    if !(_contract getOrDefault ["cleanupQueued", false]) then {
        _contract set ["cleanupQueued", true];
        [{
            params ["_contract"];
            _contract set ["cleanupQueued", false];
            [_contract] call FUNC(cleanup);
        }, [_contract], 1] call CBA_fnc_waitAndExecute;
    };
};

private _id = _contract getOrDefault ["id", ""];
private _status = "";
isNil {
    private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
    if (_id == "" || {!(_contract isEqualRef _current)} || {_id != _current getOrDefault ["id", ""]}) exitWith {};
    if (_current getOrDefault ["status", ""] == CONTRACT_STATUS_CLEANUP) exitWith {};
    _status = _current getOrDefault ["status", ""];
    _current set ["status", CONTRACT_STATUS_CLEANUP];
    _contract = _current;
};
if (_status == "") exitWith {};

private _generationFailure = _status == CONTRACT_STATUS_GENERATING;
private _succeeded = _status == CONTRACT_STATUS_SUCCEEDED;
private _reason = _contract getOrDefault ["failureReason", "unspecified"];
private _result = ["FAILED", "SUCCEEDED"] select _succeeded;
private _saveRequired = false;
if (_contract getOrDefault ["taskCreated", false]) then {
    [_id, QUOTE(PREFIX), _result] call A3A_fnc_taskSetState;
};

private _refunded = false;
private _escrow = localNamespace getVariable [QGVAR(escrow), []];
private _validEscrow = _escrow isEqualType [] && {count _escrow == 2}
    && {_escrow # 0 == _id} && {_escrow # 1 isEqualType 0}
    && {finite (_escrow # 1)} && {_escrow # 1 > 0}
    && {_escrow # 1 == (_contract getOrDefault ["cost", -1])};
if (_generationFailure && _validEscrow) then {
    [0, _escrow # 1] call A3A_fnc_resourcesFIA;
    _refunded = true;
    INFO_3("Refund issued contract=%1 amount=%2 reason=%3",_id,_escrow # 1,_reason);
};
if (_validEscrow) then {
    localNamespace setVariable [QGVAR(escrow), []];
    [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
    _saveRequired = true;
};
private _state = localNamespace getVariable [QGVAR(state), []];
if (_status in [CONTRACT_STATUS_ACTIVE, CONTRACT_STATUS_SUCCEEDED] && {count _state == STATE_FIELD_COUNT}) then {
    private _heatConfig = ["", "heat"] call FUNC(config);
    private _tierIndex = ["small", "standard", "large"] find (_contract getOrDefault ["tier", ""]);
    private _heatValues = if (_succeeded) then {
        _state set [STATE_REPUTATION_INDEX, MAX_REPUTATION min (
            (_state # STATE_REPUTATION_INDEX) + (_contract getOrDefault ["reputationReward", 0])
        )];
        [_heatConfig get "successSmall", _heatConfig get "successStandard", _heatConfig get "successLarge"]
    } else {
        _state set [STATE_REPUTATION_INDEX, 0 max (
            (_state # STATE_REPUTATION_INDEX) - (_contract getOrDefault ["reputationPenalty", 0])
        )];
        [_heatConfig get "failureSmall", _heatConfig get "failureStandard", _heatConfig get "failureLarge"]
    };
    private _heatDelta = if (_tierIndex == -1) then {0} else {_heatValues # _tierIndex};
    if (!_succeeded) then {
        _heatDelta = _heatDelta + (switch (_contract getOrDefault ["failureType", ""]) do {
            case FAILURE_TYPE_SUPPLIER_LOST: {_heatConfig get "supplierLostBonus"};
            case FAILURE_TYPE_BUYER_LOST: {_heatConfig get "buyerLostBonus"};
            case FAILURE_TYPE_RELAY_LOST: {_heatConfig get "buyerLostBonus"};
            case FAILURE_TYPE_CARGO_LOST;
            case FAILURE_TYPE_CARGO_DAMAGED: {_heatConfig get "cargoLostBonus"};
            default {0};
        });
    };
    _heatDelta = round (_heatDelta * (_contract getOrDefault ["heatMultiplier", 1]));
    _state set [STATE_HEAT_INDEX, (_heatConfig get "maximum") min ((_state # STATE_HEAT_INDEX) + _heatDelta)];
    localNamespace setVariable [QGVAR(state), _state];
    [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
    _saveRequired = true;
};

if (_status in [CONTRACT_STATUS_ACTIVE, CONTRACT_STATUS_SUCCEEDED]) then {
    private _order = ["", "order"] call FUNC(config);
    private _commodityIndex = _order find (_contract getOrDefault ["commodityId", ""]);
    private _market = localNamespace getVariable [QGVAR(market), []];
    [false] call FUNC(syncStock);
    private _stock = localNamespace getVariable [QGVAR(stock), []];
    if (_commodityIndex != -1 && {count _market == count _order} && {count _stock == count _order}) then {
        private _marketConfig = ["", "market"] call FUNC(config);
        private _demand = _market # _commodityIndex;
        _demand = if (_succeeded) then {
            (_marketConfig get "minimum") max (_demand - (_marketConfig get "successChange"))
        } else {
            (_marketConfig get "maximum") min (_demand + (_marketConfig get "failureChange"))
        };
        _market set [_commodityIndex, _demand];
        localNamespace setVariable [QGVAR(market), _market];
        [QGVAR(market), +_market] call A3A_fnc_setStatVariable;
        if (_succeeded) then {
            private _commodity = [_order # _commodityIndex, "commodity"] call FUNC(config);
            _stock set [_commodityIndex, (_commodity get "networkStockMax") min (
                (_stock # _commodityIndex) + (_contract getOrDefault ["stockReplenish", _commodity get "networkStockReplenish"])
            )];
            localNamespace setVariable [QGVAR(stock), _stock];
            [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
            [false] call FUNC(syncStock);
        };
        _saveRequired = true;
    };

    private _network = localNamespace getVariable [QGVAR(network), []];
    private _maximumProgress = selectMax ((["", "network"] call FUNC(config)) get "progressThresholds");
    if (_succeeded) then {
        {
            _x params ["_marker", "_progressIndex", ["_learnChannel", false]];
            if !(([_marker] call FUNC(locationState)) # 0) then {continue};
            private _networkIndex = _network findIf {_x # NETWORK_LOCATION_INDEX == _marker};
            if (_networkIndex == -1) then {
                private _record = [_marker, 0, 0, []];
                _record set [_progressIndex, 1];
                if (_learnChannel) then {_record set [NETWORK_CHANNELS_INDEX, [_contract get "sourceProfile"]]};
                _network pushBack _record;
            } else {
                private _record = _network # _networkIndex;
                _record set [_progressIndex, _maximumProgress min ((_record # _progressIndex) + 1)];
                if (_learnChannel) then {(_record # NETWORK_CHANNELS_INDEX) pushBackUnique (_contract get "sourceProfile")};
            };
        } forEach [
            [_contract getOrDefault ["originId", ""], NETWORK_SUPPLIER_PROGRESS_INDEX, true],
            [_contract getOrDefault ["destinationId", ""], NETWORK_DISTRIBUTOR_PROGRESS_INDEX, false],
            [_contract getOrDefault ["relayId", ""], NETWORK_DISTRIBUTOR_PROGRESS_INDEX, false]
        ];
        localNamespace setVariable [QGVAR(network), _network];
        [QGVAR(network), +_network] call A3A_fnc_setStatVariable;
    };

    private _routeConfig = ["", "routeExposure"] call FUNC(config);
    private _routes = localNamespace getVariable [QGVAR(routeExposure), []];
    private _increase = if (_succeeded) then {_routeConfig get "successIncrease"} else {
        private _severe = (_contract getOrDefault ["failureType", ""]) in [
            FAILURE_TYPE_SUPPLIER_LOST, FAILURE_TYPE_BUYER_LOST,
            FAILURE_TYPE_RELAY_LOST, FAILURE_TYPE_CARGO_LOST, FAILURE_TYPE_CARGO_DAMAGED
        ];
        (_routeConfig get "failureIncrease") + ([_routeConfig get "severeFailureBonus", 0] select !_severe)
    };
    _increase = round (_increase * (_contract getOrDefault ["exposureMultiplier", 1]));
    {
        _x params ["_origin", "_destination"];
        if (_origin == "" || _destination == "" || {!(([_origin] call FUNC(locationState)) # 0)} || {!(([_destination] call FUNC(locationState)) # 0)}) then {continue};
        private _routeIndex = _routes findIf {
            _x # ROUTE_ORIGIN_INDEX == _origin && {_x # ROUTE_DESTINATION_INDEX == _destination}
        };
        if (_routeIndex == -1) then {
            _routes pushBack [_origin, _destination, _increase min (_routeConfig get "maximum")];
        } else {
            private _route = _routes # _routeIndex;
            _route set [ROUTE_EXPOSURE_INDEX, (_routeConfig get "maximum") min (
                (_route # ROUTE_EXPOSURE_INDEX) + _increase
            )];
        };
    } forEach (_contract getOrDefault ["routeLegs", [[_contract getOrDefault ["originId", ""], _contract getOrDefault ["destinationId", ""], 0]]]);
    localNamespace setVariable [QGVAR(routeExposure), _routes];
    [QGVAR(routeExposure), +_routes] call A3A_fnc_setStatVariable;
    _saveRequired = true;
};

if (_saveRequired) then {[] call A3A_fnc_saveLoop};

if (_result == "FAILED") then {
    private _requester = _contract getOrDefault ["requester", 0];
    if (_requester > 0) then {
        private _message = if (_generationFailure) then {
            if (_refunded) then {
                format [LLSTRING(GenerationRefunded), _contract getOrDefault ["cost", 0], A3A_faction_civ get "currencySymbol"]
            } else {LLSTRING(GenerationFailed)}
        } else {LLSTRING(ShipmentLost)};
        [LLSTRING(ProjectName), _message] remoteExecCall ["A3A_fnc_customHint", _requester];
    };
};

private _finish = {
    params ["_contract", "_id", "_generationFailure", "_status", "_result", "_reason"];
    {deleteVehicle (_contract getOrDefault [_x, objNull])} forEach ["supplier", "relayContact", "buyer"];
    deleteGroup (_contract getOrDefault ["group", grpNull]);
    if (_contract getOrDefault ["taskCreated", false]) then {
        [_id, QUOTE(PREFIX), [FAILED_TASK_DELETE_DELAY, 0] select _generationFailure] spawn A3A_fnc_taskDelete;
    } else {
        [_id, QUOTE(PREFIX), "DELETED"] call A3A_fnc_taskUpdate;
    };
    if (_contract isEqualRef (localNamespace getVariable [QGVAR(contract), createHashMap])) then {localNamespace setVariable [QGVAR(contract), nil]};
    INFO_4("Cleanup completed contract=%1 priorStatus=%2 result=%3 reason=%4",_id,_status,_result,_reason);
};
[
    _contract, _finish,
    [_contract, _id, _generationFailure, _status, _result, _reason]
] call FUNC(cleanupCargo);
