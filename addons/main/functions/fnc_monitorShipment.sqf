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
if (_status != CONTRACT_STATUS_ACTIVE) exitWith {[_contract] call FUNC(cleanup)};

private _crates = _contract getOrDefault ["crates", []];
private _supplier = _contract getOrDefault ["supplier", objNull];
private _buyer = _contract getOrDefault ["buyer", objNull];
private _relay = _contract getOrDefault ["relayContact", objNull];
private _stage = _contract getOrDefault ["stage", "PICKUP"];
private _archetype = _contract getOrDefault ["archetype", "direct"];
if (_stage == "PICKUP" && {_crates isNotEqualTo []}) then {
    private _positions = _contract getOrDefault ["cargoPositions", []];
    private _pickedUp = _crates findIf {
        private _crate = _x;
        private _start = _positions param [_crates find _crate, getPosWorld _crate];
        isNull _crate || {!alive _crate} || {isNull attachedTo _crate && {_crate distance2D _start <= PICKUP_ADVANCE_DISTANCE}}
    } == -1;
    if (_pickedUp) then {
        private _destination = _buyer;
        private _description = format [LLSTRING(TaskDelivery), _contract get "payout", A3A_faction_civ get "currencySymbol", _contract get "reputationReward", ceil ((_contract get "duration") / 60)];
        private _label = LLSTRING(Buyer);
        if (_archetype == "bulk") then {
            _description = format [LLSTRING(TaskDeliveryBulk), count _crates, _contract get "payout", A3A_faction_civ get "currencySymbol", _contract get "reputationReward", ceil ((_contract get "duration") / 60)];
        };
        if (_archetype == "relay") then {
            _destination = _relay;
            _description = format [LLSTRING(TaskRelay), _contract get "relayName", ceil ((_contract get "duration") / 60)];
            _label = LLSTRING(Relay);
            _contract set ["stage", "RELAY"];
        } else {
            _contract set ["stage", "DELIVERY"];
        };
        [_id, [_destination, true]] call BIS_fnc_taskSetDestination;
        [_id, [_description, format [LLSTRING(TaskTitle), ["", LLSTRING(MajorDealPrefix)] select (_contract getOrDefault ["majorDeal", false]), _contract get "archetypeName", _contract get "commodityName"], _label]] call BIS_fnc_taskSetDescription;
    };
};

private _failure = [];
if (serverTime >= _contract getOrDefault ["deadline", 0]) then {
    _failure = [FAILURE_TYPE_TIMEOUT, "shipment timed out"];
} else {
    private _lostIndex = _crates findIf {isNull _x || {!alive _x}};
    private _damagedIndex = _crates findIf {!isNull _x && {damage _x > (_contract getOrDefault ["fragileDamage", 1])}};
    if (_lostIndex != -1) then {
        _failure = [FAILURE_TYPE_CARGO_LOST, format ["shipment crate %1 lost", _lostIndex]];
    } else {
        if (_damagedIndex != -1) then {
            _failure = [FAILURE_TYPE_CARGO_DAMAGED, format ["shipment crate %1 damaged", _damagedIndex]];
        } else {
            if (isNull _buyer || {!alive _buyer}) then {
                _failure = [FAILURE_TYPE_BUYER_LOST, "buyer lost"];
            } else {
                if (_stage == "PICKUP" && _archetype != "dead_drop" && {isNull _supplier || {!alive _supplier}}) then {
                    _failure = [FAILURE_TYPE_SUPPLIER_LOST, "supplier lost before pickup"];
                } else {
                    if (_archetype == "relay" && {_stage in ["PICKUP", "RELAY"]} && {isNull _relay || {!alive _relay}}) then {
                        _failure = [FAILURE_TYPE_RELAY_LOST, "relay contact lost before transfer"];
                    };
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
