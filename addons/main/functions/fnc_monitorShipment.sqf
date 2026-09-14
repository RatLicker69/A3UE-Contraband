#include "../script_component.hpp"
/*
 * Author: Bobby
 * Advances and monitors one active physical smuggling shipment without blocking the scheduler.
 *
 * Arguments:
 * 0: Contract <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_contract] call FUNC(monitorShipment)
 *
 * Public: No
 */

#define PICKUP_ADVANCE_DISTANCE 15
#define MONITOR_DELAY 1

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_contract", createHashMap, [createHashMap]]];

private _id = _contract getOrDefault ["id", ""];
private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
if (_id == "" || {_id != _current getOrDefault ["id", ""]}) exitWith {};

private _status = _contract getOrDefault ["status", ""];
if (_status != CONTRACT_STATUS_ACTIVE) exitWith {
    [_contract] call FUNC(cleanup);
};

private _crate = _contract getOrDefault ["crate", objNull];
private _supplier = _contract getOrDefault ["supplier", objNull];
private _buyer = _contract getOrDefault ["buyer", objNull];

if !(_contract getOrDefault ["taskAdvanced", false]) then {
    if (
        !isNull attachedTo _crate
        || {!isNull _supplier && {_crate distance2D _supplier > PICKUP_ADVANCE_DISTANCE}}
    ) then {
        [_id, [_buyer, true]] call BIS_fnc_taskSetDestination;
        [_id, [
            format [
                LLSTRING(TaskDelivery),
                _contract get "payout",
                A3A_faction_civ get "currencySymbol",
                _contract get "reputationReward",
                ceil ((_contract get "duration") / 60)
            ],
            format [LLSTRING(TaskTitle), _contract get "tierName"],
            LLSTRING(Buyer)
        ]] call BIS_fnc_taskSetDescription;
        _contract set ["taskAdvanced", true];
    };
};

private _failure = [];
if (serverTime >= _contract getOrDefault ["deadline", 0]) then {
    _failure = [FAILURE_TYPE_TIMEOUT, "shipment timed out"];
} else {
    if (isNull _crate || {!alive _crate}) then {
        _failure = [FAILURE_TYPE_CARGO_LOST, "shipment crate lost"];
    } else {
        if (damage _crate > (_contract getOrDefault ["fragileDamage", 1])) then {
            _failure = [FAILURE_TYPE_CARGO_DAMAGED, "fragile shipment damaged"];
        } else {
            if (isNull _buyer || {!alive _buyer}) then {
                _failure = [FAILURE_TYPE_BUYER_LOST, "buyer lost"];
            } else {
                if (!(_contract getOrDefault ["taskAdvanced", false]) && {isNull _supplier || {!alive _supplier}}) then {
                    _failure = [FAILURE_TYPE_SUPPLIER_LOST, "supplier lost before pickup"];
                };
            };
        };
    };
};

if (_failure isNotEqualTo []) exitWith {
    _failure params ["_failureType", "_failureReason"];
    _contract set ["failureType", _failureType];
    _contract set ["failureReason", _failureReason];
    WARNING_2("ACTIVE shipment failed contract=%1 reason=%2",_id,_failureReason);
    [_contract] call FUNC(cleanup);
};

[FUNC(monitorShipment), [_contract], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
