#include "../script_component.hpp"
/*
 * Author: Bobby
 * Finalizes a Contraband contract and cleans its task, actors, crate, and Antistasi Logistics state.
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

#define LOGISTICS_WAIT_TIMEOUT 15
#define FAILED_TASK_DELETE_DELAY 1200
#define MAX_REPUTATION 100

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_contract", createHashMap, [createHashMap]]];

private _id = _contract getOrDefault ["id", ""];
private _status = "";
isNil {
    private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
    if (_id == "" || {_id != _current getOrDefault ["id", ""]}) exitWith {};
    if (_current getOrDefault ["status", ""] == CONTRACT_STATUS_CLEANUP) exitWith {};

    _status = _current getOrDefault ["status", ""];
    _current set ["status", CONTRACT_STATUS_CLEANUP];
    _contract = _current;
};
if (_status == "") exitWith {};

private _generationFailure = _status == CONTRACT_STATUS_GENERATING;
private _reason = _contract getOrDefault ["failureReason", "unspecified"];
private _result = ["FAILED", "SUCCEEDED"] select (_status == CONTRACT_STATUS_SUCCEEDED);
private _saveRequired = false;

if (_contract getOrDefault ["taskCreated", false]) then {
    [_id, QUOTE(PREFIX), _result] call A3A_fnc_taskSetState;
};

private _state = localNamespace getVariable [QGVAR(state), []];
if (
    _status in [CONTRACT_STATUS_ACTIVE, CONTRACT_STATUS_SUCCEEDED]
    && {_state isEqualType []}
    && {count _state == STATE_FIELD_COUNT}
) then {
    private _heatConfig = ["", "heat"] call FUNC(config);
    private _tierIndex = ["small", "standard", "large"] find (_contract getOrDefault ["tier", ""]);
    private _heatValues = if (_status == CONTRACT_STATUS_SUCCEEDED) then {
        _state set [
            STATE_REPUTATION_INDEX,
            MAX_REPUTATION min ((_state # STATE_REPUTATION_INDEX) + (_contract getOrDefault ["reputationReward", 0]))
        ];
        [_heatConfig get "successSmall", _heatConfig get "successStandard", _heatConfig get "successLarge"]
    } else {
        _state set [
            STATE_REPUTATION_INDEX,
            0 max ((_state # STATE_REPUTATION_INDEX) - (_contract getOrDefault ["reputationPenalty", 0]))
        ];
        [_heatConfig get "failureSmall", _heatConfig get "failureStandard", _heatConfig get "failureLarge"]
    };

    private _heatDelta = 0;
    if (_tierIndex != -1) then {
        _heatDelta = _heatValues # _tierIndex;
    };
    if (_status == CONTRACT_STATUS_ACTIVE) then {
        _heatDelta = _heatDelta + (switch (_contract getOrDefault ["failureType", ""]) do {
            case FAILURE_TYPE_SUPPLIER_LOST: {_heatConfig get "supplierLostBonus"};
            case FAILURE_TYPE_BUYER_LOST: {_heatConfig get "buyerLostBonus"};
            case FAILURE_TYPE_CARGO_LOST: {_heatConfig get "cargoLostBonus"};
            case FAILURE_TYPE_CARGO_DAMAGED: {_heatConfig get "cargoLostBonus"};
            default {0};
        });
    };
    _heatDelta = round (_heatDelta * (_contract getOrDefault ["heatMultiplier", 1]));
    _state set [
        STATE_HEAT_INDEX,
        (_heatConfig get "maximum") min ((_state # STATE_HEAT_INDEX) + _heatDelta)
    ];
    localNamespace setVariable [QGVAR(state), _state];
    [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
    _saveRequired = true;
};

if (_status in [CONTRACT_STATUS_ACTIVE, CONTRACT_STATUS_SUCCEEDED]) then {
    private _order = ["", "order"] call FUNC(config);
    private _commodityIndex = _order find (_contract getOrDefault ["commodityId", ""]);
    private _market = localNamespace getVariable [QGVAR(market), []];
    private _stock = localNamespace getVariable [QGVAR(stock), []];
    if (_commodityIndex != -1 && {count _market == count _order} && {count _stock == count _order}) then {
        private _marketConfig = ["", "market"] call FUNC(config);
        private _demand = _market # _commodityIndex;
        _demand = if (_status == CONTRACT_STATUS_SUCCEEDED) then {
            (_marketConfig get "minimum") max (_demand - (_marketConfig get "successChange"))
        } else {
            (_marketConfig get "maximum") min (_demand + (_marketConfig get "failureChange"))
        };
        _market set [_commodityIndex, _demand];
        localNamespace setVariable [QGVAR(market), _market];
        [QGVAR(market), +_market] call A3A_fnc_setStatVariable;
        if (_status == CONTRACT_STATUS_SUCCEEDED) then {
            private _commodity = [_order # _commodityIndex, "commodity"] call FUNC(config);
            _stock set [_commodityIndex, (_commodity get "networkStockMax") min (
                (_stock # _commodityIndex) + (_commodity get "networkStockReplenish")
            )];
            localNamespace setVariable [QGVAR(stock), _stock];
            [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;
            [false] call FUNC(syncStock);
        };
        _saveRequired = true;
    };
};

private _refunded = false;
private _escrow = localNamespace getVariable [QGVAR(escrow), []];
private _validEscrow = _escrow isEqualType []
    && {count _escrow == 2}
    && {_escrow # 0 isEqualType ""}
    && {_escrow # 0 == _id}
    && {_escrow # 1 isEqualType 0}
    && {finite (_escrow # 1)}
    && {_escrow # 1 > 0}
    && {_escrow # 1 == (_contract getOrDefault ["cost", -1])};
if (_generationFailure && _validEscrow) then {
    private _refund = _escrow # 1;
    if (_refund > 0) then {
        [0, _refund] call A3A_fnc_resourcesFIA;
        _refunded = true;
        INFO_3("Refund issued contract=%1 amount=%2 reason=%3",_id,_refund,_reason);
    };
};
if (_validEscrow) then {
    localNamespace setVariable [QGVAR(escrow), []];
    [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
    _saveRequired = true;
};
if (_saveRequired) then {
    [] call A3A_fnc_saveLoop;
};

if (_result == "FAILED") then {
    private _requester = _contract getOrDefault ["requester", 0];
    if (_requester > 0) then {
        private _message = if (_generationFailure) then {
            if (_refunded) then {
                format [
                    LLSTRING(GenerationRefunded),
                    _contract getOrDefault ["cost", 0],
                    A3A_faction_civ get "currencySymbol"
                ]
            } else {
                LLSTRING(GenerationFailed)
            }
        } else {
            LLSTRING(ShipmentLost)
        };
        [LLSTRING(ProjectName), _message] remoteExecCall ["A3A_fnc_customHint", _requester];
    };
};

private _crate = _contract getOrDefault ["crate", objNull];
private _transport = if (isNull _crate) then {
    _contract getOrDefault ["transport", objNull]
} else {
    attachedTo _crate
};

private _finishCleanup = {
    params ["_contract", "_crate", "_transport", "_id", "_generationFailure", "_status", "_result", "_reason"];

    // ponytail: relies on Antistasi Logistics private Cargo/LoadingCargo/A3A_Logistics_Nodes/default_mass state and JIP keys, replace when upstream exposes a supported cargo-cleanup API
    if (!isNull _transport && {!(_transport isKindOf "CAManBase")}) then {
        if (
            isNil "A3A_Logistics_fnc_unload"
            || {isNil "A3A_Logistics_fnc_toggleLock"}
            || {isNil "A3A_Logistics_fnc_removeAction"}
        ) then {
            WARNING("Antistasi Logistics internals changed; transport cleanup was skipped.");
        } else {
            isNil {
                if (isNull _transport) exitWith {};

                // Native unload can leave this flag set when its object is deleted mid-animation.
                _transport setVariable ["LoadingCargo", nil, true];
                private _cargo = +(_transport getVariable ["Cargo", []]);
                private _index = _cargo findIf {(_x # 0) == _crate};
                if (!isNull _crate && {_index != -1}) then {
                    // Native unload handles one item at a time, from the front of this list.
                    private _entry = _cargo deleteAt _index;
                    _transport setVariable ["Cargo", [_entry] + _cargo, true];
                    [_transport, true] call A3A_Logistics_fnc_unload;
                } else {
                    // Upstream unload exits early on deleted cargo without freeing its seats/list.
                    private _nodes = _transport getVariable ["A3A_Logistics_Nodes", []];
                    private _seats = [];
                    private _turrets = [];
                    {
                        if (!isNull (_x # 0)) then {continue};

                        private _node = _x # 1;
                        private _slots = if (_node # 0 isEqualType []) then {_node} else {[_node]};
                        {
                            private _nodeIndex = _nodes find _x;
                            _x set [0, 1];
                            if (_nodeIndex != -1) then {
                                _nodes set [_nodeIndex, _x];
                            };
                            _seats append (_x # 2);
                            _turrets append (_x # 3);
                        } forEach _slots;
                    } forEach _cargo;

                    _cargo = _cargo select {!isNull (_x # 0)};
                    _transport setVariable ["Cargo", _cargo, true];
                    _transport setVariable ["A3A_Logistics_Nodes", _nodes, true];

                    private _transportKey = (str _transport splitString ":") joinString "";
                    [_transport, false, [_seats, _turrets]] remoteExecCall [
                        "A3A_Logistics_fnc_toggleLock",
                        0,
                        format ["A3A_Logistics_toggleLock%1", _transportKey]
                    ];
                    if !(_contract getOrDefault ["massRemoved", false]) then {
                        private _mass = _transport getVariable ["default_mass", getMass _transport];
                        {_mass = _mass + getMass (_x # 0)} forEach _cargo;
                        [_transport, _mass] remoteExecCall ["setMass", _transport];
                    };
                };

                if (_transport getVariable ["Cargo", []] isEqualTo []) then {
                    [_transport, "unload"] remoteExecCall ["A3A_Logistics_fnc_removeAction", 0];
                    remoteExec ["", format ["A3A_Logistics_unload_%1", (str _transport splitString ":") joinString ""]];
                };
            };
        };
    };

    private _crateKey = _contract getOrDefault ["crateKey", ""];
    if (_crateKey != "") then {
        remoteExec ["", format ["A3A_Logistics_load%1", _crateKey]];
        remoteExec ["", format ["A3A_Logistics_toggleLock%1", _crateKey]];
    };

    // Deleting an attached crate also ends Antistasi's carry/drop monitor on its owner.
    if (!isNull _crate) then {
        deleteVehicle _crate;
    };
    {deleteVehicle (_contract getOrDefault [_x, objNull])} forEach ["supplier", "buyer"];
    deleteGroup (_contract getOrDefault ["group", grpNull]);

    if (_contract getOrDefault ["taskCreated", false]) then {
        // Antistasi taskDelete is scheduled and owns its internal delay semantics.
        [_id, QUOTE(PREFIX), [FAILED_TASK_DELETE_DELAY, 0] select _generationFailure] spawn A3A_fnc_taskDelete;
    } else {
        [_id, QUOTE(PREFIX), "DELETED"] call A3A_fnc_taskUpdate;
    };

    localNamespace setVariable [QGVAR(contract), nil];
    INFO_4("Cleanup completed contract=%1 priorStatus=%2 result=%3 reason=%4",_id,_status,_result,_reason);
};

private _finishArgs = [_contract, _crate, _transport, _id, _generationFailure, _status, _result, _reason];
if (!isNull _transport && {_transport getVariable ["LoadingCargo", false]}) then {
    [
        {
            params ["_transport"];
            isNull _transport || {!(_transport getVariable ["LoadingCargo", false])}
        },
        {
            params ["_transport", "_finishArgs", "_finishCleanup"];
            _finishArgs call _finishCleanup;
        },
        [_transport, _finishArgs, _finishCleanup],
        LOGISTICS_WAIT_TIMEOUT,
        {
            params ["_transport", "_finishArgs", "_finishCleanup"];
            WARNING_2("Logistics cleanup timed out contract=%1 transport=%2",_finishArgs # 3,_transport);
            _finishArgs call _finishCleanup;
        }
    ] call CBA_fnc_waitUntilAndExecute;
} else {
    _finishArgs call _finishCleanup;
};
