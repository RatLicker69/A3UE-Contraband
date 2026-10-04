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
if (_id == "" || {!(_contract isEqualRef _current)} || {_id != _current getOrDefault ["id", ""]}) exitWith {};
private _status = _contract getOrDefault ["status", ""];
if (_status != CONTRACT_STATUS_ACTIVE || {_contract getOrDefault ["failurePending", false]}) exitWith {[_contract] call FUNC(cleanup)};

private _failure = [_contract] call FUNC(shipmentFailure);
if (_failure isNotEqualTo []) exitWith {
    _contract set ["failurePending", true];
    _contract set ["failureType", _failure # 0];
    _contract set ["failureReason", _failure # 1];
    WARNING_2("ACTIVE shipment failed contract=%1 reason=%2",_id,_failure # 1);
    [_contract] call FUNC(cleanup);
};

private _crates = _contract getOrDefault ["crates", []];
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

[FUNC(monitorShipment), [_contract], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
