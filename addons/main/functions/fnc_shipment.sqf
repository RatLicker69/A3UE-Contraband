#include "../script_component.hpp"
/*
 * Author: Bobby
 * Generates the snapshotted contacts, cargo, and task for a funded smuggling contract.
 *
 * Arguments:
 * 0: Contract <HASHMAP>
 *
 * Return Value:
 * None
 *
 * Example:
 * [_contract] call FUNC(shipment)
 *
 * Public: No
 */

#define MONITOR_DELAY 1

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_contract", createHashMap, [createHashMap]]];

private _id = _contract getOrDefault ["id", ""];
private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
if (_id == "" || {!(_contract isEqualRef _current)} || {_id != _current getOrDefault ["id", ""]} || {_contract getOrDefault ["status", ""] != CONTRACT_STATUS_GENERATING}) exitWith {
    INFO_1("Generation ignored stale contract=%1",_id);
};
private _fail = {
    params ["_reason"];
    _contract set ["failureReason", _reason];
    WARNING_2("Generation failed contract=%1 reason=%2",_id,_reason);
    [_contract] call FUNC(cleanup);
};

private _archetype = _contract getOrDefault ["archetype", "direct"];
private _crateCount = _contract getOrDefault ["crateCount", 1];
private _cargoPositions = _contract getOrDefault ["cargoPositions", []];
private _supplierPosition = _contract getOrDefault ["supplierPosition", []];
private _buyerPosition = _contract getOrDefault ["buyerPosition", []];
private _relayPosition = _contract getOrDefault ["relayPosition", []];
if (
    !(_supplierPosition isEqualType [] && {count _supplierPosition >= 2})
    || {!(_buyerPosition isEqualType [] && {count _buyerPosition >= 2})}
    || {_crateCount < 1 || {count _cargoPositions != _crateCount}}
    || {_cargoPositions findIf {!(_x isEqualType []) || {count _x < 2} || {surfaceIsWater _x}} != -1}
    || {_archetype == "relay" && {count _relayPosition < 2}}
) exitWith {"stored shipment structure unavailable" call _fail};

if ([_contract getOrDefault ["originId", ""], _contract getOrDefault ["destinationId", ""], _contract getOrDefault ["relayId", ""]] findIf {
    _x != "" && {!(([_x] call FUNC(locationState)) # 0)}
} != -1) exitWith {"stored endpoint unavailable" call _fail};

private _contactClass = A3A_faction_civ getOrDefault ["unitMan", ""];
if !(_contactClass isEqualType "" && _contactClass != "") exitWith {"civilian contact class unavailable" call _fail};
private _group = grpNull;
isNil {_group = createGroup [civilian, true]; _contract set ["group", _group]};
if (isNull _group) exitWith {"civilian group creation failed" call _fail};

private _createContact = {
    params ["_position", "_key"];
    private _contact = [_group, _contactClass, _position] call A3A_fnc_createUnit;
    if (!isNull _contact) then {
        _contract set [_key, _contact];
        removeAllWeapons _contact;
        _contact setBehaviour "CARELESS";
        {_contact disableAI _x} forEach ["AUTOCOMBAT", "AUTOTARGET", "TARGET", "MOVE"];
        _contact setUnitPos "UP";
        doStop _contact;
    };
    _contact
};
private _supplier = objNull;
if (_archetype != "dead_drop") then {_supplier = [_supplierPosition, "supplier"] call _createContact};
if (_archetype != "dead_drop" && {isNull _supplier}) exitWith {"supplier creation failed" call _fail};
private _buyer = [_buyerPosition, "buyer"] call _createContact;
if (isNull _buyer) exitWith {"buyer creation failed" call _fail};
private _relayContact = objNull;
if (_archetype == "relay") then {_relayContact = [_relayPosition, "relayContact"] call _createContact};
if (_archetype == "relay" && {isNull _relayContact}) exitWith {"relay contact creation failed" call _fail};

private _crates = [];
{
    private _crate = createVehicle ["CargoNet_01_box_F", _x, [], 0, "NONE"];
    if (isNull _crate) exitWith {};
    _crate setVariable [QGVAR(cargoId), format ["%1_%2", _id, _forEachIndex], true];
    _crates pushBack _crate;
    _contract set ["crates", +_crates];
    [_crate, _contract, QGVAR(contract), _forEachIndex] call FUNC(prepareCargo);
    [_crate] call A3A_Logistics_fnc_addLoadAction;
    [_crate, "crate"] remoteExecCall [QFUNC(actions), 0, _crate];
} forEach _cargoPositions;
if (count _crates != _crateCount) exitWith {"shipment cargo creation failed" call _fail};
_contract set ["crates", _crates];
_contract set ["crate", _crates # 0];
_contract set ["cargoPositions", _crates apply {getPosWorld _x}];
INFO_3("Cargo created contract=%1 archetype=%2 crates=%3",_id,_archetype,_crateCount);

private _duration = _contract getOrDefault ["duration", 0];
if (_duration <= 0) exitWith {"shipment duration unavailable" call _fail};
_contract set ["deadline", serverTime + _duration];
private _currency = A3A_faction_civ get "currencySymbol";
private _taskText = switch (_archetype) do {
    case "bulk": {format [LLSTRING(TaskInitialBulk), _crateCount, _contract get "payout", _currency, _contract get "reputationReward", ceil (_duration / 60)]};
    case "dead_drop": {format [LLSTRING(TaskInitialDeadDrop), _contract get "payout", _currency, _contract get "reputationReward", ceil (_duration / 60)]};
    case "relay": {format [LLSTRING(TaskInitialRelay), _contract get "relayName", _contract get "payout", _currency, _contract get "reputationReward", ceil (_duration / 60)]};
    default {format [LLSTRING(TaskInitial), _contract get "payout", _currency, _contract get "reputationReward", ceil (_duration / 60)]};
};
private _taskTarget = [_supplier, _crates # 0] select (_archetype == "dead_drop");
private _taskCreated = "";
isNil {
    _taskCreated = [
        [teamPlayer, civilian], _id,
        [_taskText, format [LLSTRING(TaskTitle), ["", LLSTRING(MajorDealPrefix)] select (_contract getOrDefault ["majorDeal", false]), _contract get "archetypeName", _contract get "commodityName"], [LLSTRING(Supplier), LLSTRING(Stash)] select (_archetype == "dead_drop")],
        [_taskTarget, true], false, 0, true, "meet", true
    ] call BIS_fnc_taskCreate;
    _contract set ["taskCreated", _taskCreated isEqualType "" && _taskCreated != ""];
};
if !(_taskCreated isEqualType "" && _taskCreated != "") exitWith {"task creation failed" call _fail};

[_buyer, "buyer", _id] remoteExecCall [QFUNC(actions), 0, _buyer];
if (_archetype == "relay") then {[_relayContact, "relay", _id] remoteExecCall [QFUNC(actions), 0, _relayContact]};
isNil {_contract set ["stage", "PICKUP"]; _contract set ["status", CONTRACT_STATUS_ACTIVE]};
INFO_2("Contract ACTIVE contract=%1 deadline=%2",_id,_contract get "deadline");
[FUNC(monitorShipment), [_contract], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
