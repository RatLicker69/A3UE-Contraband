#include "../script_component.hpp"
/*
 * Author: Bobby
 * Generates the physical supplier, buyer, crate, and task for a funded smuggling contract.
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

#define CRATE_EMPTY_MIN_DISTANCE 3
#define CRATE_EMPTY_MAX_DISTANCE 20
#define MONITOR_DELAY 1

if (!isServer || {isRemoteExecuted}) exitWith {};
params [["_contract", createHashMap, [createHashMap]]];

private _id = _contract getOrDefault ["id", ""];
private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
if (
    _id == ""
    || {_id != _current getOrDefault ["id", ""]}
    || {_contract getOrDefault ["status", ""] != CONTRACT_STATUS_GENERATING}
) exitWith {
    INFO_1("Generation ignored stale contract=%1",_id);
};

private _fail = {
    params ["_reason"];
    _contract set ["failureReason", _reason];
    WARNING_2("Generation failed contract=%1 reason=%2",_id,_reason);
    [_contract] call FUNC(cleanup);
};

private _tierKey = _contract getOrDefault ["tier", ""];
INFO_2("Generation started contract=%1 tier=%2",_id,_tierKey);

private _supplierPosition = _contract getOrDefault ["supplierPosition", []];
private _buyerPosition = _contract getOrDefault ["buyerPosition", []];
private _occupiedSites = _contract getOrDefault ["occupiedSites", []];
if (
    !(_supplierPosition isEqualType [] && {count _supplierPosition >= 2})
    || {!(_buyerPosition isEqualType [] && {count _buyerPosition >= 2})}
    || {!(_occupiedSites isEqualType [])}
) exitWith {"stored shipment route unavailable" call _fail};
INFO_3("Route selected contract=%1 supplier=%2 buyer=%3",_id,_supplierPosition,_buyerPosition);

private _outsideOccupiedSites = {
    params ["_position"];
    _occupiedSites findIf {
        _position distance2D markerPos _x < ([_x] call A3A_fnc_sizeMarker) + SHIPMENT_SITE_CLEARANCE
    } == -1
};
private _cratePosition = _supplierPosition findEmptyPosition [
    CRATE_EMPTY_MIN_DISTANCE,
    CRATE_EMPTY_MAX_DISTANCE,
    "CargoNet_01_box_F"
];
if (
    _cratePosition isEqualTo []
    || {surfaceIsWater _cratePosition}
    || {!([_cratePosition] call _outsideOccupiedSites)}
) exitWith {"shipment crate position unavailable" call _fail};

private _contactClass = A3A_faction_civ getOrDefault ["unitMan", ""];
if !(_contactClass isEqualType "" && _contactClass != "") exitWith {"civilian contact class unavailable" call _fail};

private _group = grpNull;
isNil {
    _group = createGroup [civilian, true];
    _contract set ["group", _group];
};
if (isNull _group) exitWith {"civilian group creation failed" call _fail};

private _supplier = objNull;
isNil {
    _supplier = [_group, _contactClass, _supplierPosition] call A3A_fnc_createUnit;
    _contract set ["supplier", _supplier];
};
if (isNull _supplier) exitWith {"supplier creation failed" call _fail};

private _buyer = objNull;
isNil {
    _buyer = [_group, _contactClass, _buyerPosition] call A3A_fnc_createUnit;
    _contract set ["buyer", _buyer];
};
if (isNull _buyer) exitWith {"buyer creation failed" call _fail};

{
    private _contact = _x;
    removeAllWeapons _contact;
    _contact setBehaviour "CARELESS";
    {_contact disableAI _x} forEach ["AUTOCOMBAT", "AUTOTARGET", "TARGET", "MOVE"];
    _contact setUnitPos "UP";
    doStop _contact;
} forEach [_supplier, _buyer];

private _crate = objNull;
isNil {
    _crate = createVehicle ["CargoNet_01_box_F", _cratePosition, [], 0, "NONE"];
    _contract set ["crate", _crate];
};
if (isNull _crate) exitWith {"shipment crate creation failed" call _fail};

_contract set ["crateKey", (str _crate splitString ":") joinString ""];
clearWeaponCargoGlobal _crate;
clearMagazineCargoGlobal _crate;
clearItemCargoGlobal _crate;
clearBackpackCargoGlobal _crate;
_crate lockInventory true;
INFO_2("Crate created contract=%1 position=%2",_id,getPosWorld _crate);

// Preserve the transport reference before a deleted object becomes objNull.
_crate addEventHandler ["Deleted", {
    params ["_crate"];

    private _contract = localNamespace getVariable [QGVAR(contract), createHashMap];
    if (_crate != _contract getOrDefault ["crate", objNull]) exitWith {};

    private _transport = attachedTo _crate;
    if (isNull _transport) then {
        _transport = (vehicles select {
            (_x getVariable ["Cargo", []]) findIf {(_x # 0) == _crate} != -1
        }) param [0, objNull];
    };
    _contract set ["transport", _transport];

    if (
        !isNull _transport
        && {!(_transport isKindOf "CAManBase")}
        && {(_transport getVariable ["Cargo", []]) findIf {(_x # 0) == _crate} != -1}
        && {!(_transport getVariable ["LoadingCargo", false])}
    ) then {
        private _baseMass = _transport getVariable ["default_mass", getMass _transport];
        [_transport, ((getMass _transport) - getMass _crate) max _baseMass] remoteExecCall ["setMass", _transport];
        _contract set ["massRemoved", true];
    };
}];

private _duration = _contract getOrDefault ["duration", 0];
if (_duration <= 0) exitWith {"shipment duration unavailable" call _fail};
_contract set ["deadline", serverTime + _duration];

private _taskCreated = "";
isNil {
    _taskCreated = [
        [teamPlayer, civilian],
        _id,
        [
            format [
                LLSTRING(TaskInitial),
                _contract get "payout",
                A3A_faction_civ get "currencySymbol",
                _contract get "reputationReward",
                ceil (_duration / 60)
            ],
            format [LLSTRING(TaskTitle), _contract get "tierName"],
            LLSTRING(Supplier)
        ],
        [_supplier, true],
        false,
        0,
        true,
        "meet",
        true
    ] call BIS_fnc_taskCreate;

    _contract set ["taskCreated", _taskCreated isEqualType "" && _taskCreated != ""];
};

if !(_taskCreated isEqualType "" && _taskCreated != "") exitWith {
    "task creation failed" call _fail
};

[_crate] call A3A_Logistics_fnc_addLoadAction;
[_crate, "crate"] remoteExecCall [QFUNC(actions), 0, _crate];
[_buyer, "buyer", _id] remoteExecCall [QFUNC(actions), 0, _buyer];

isNil {
    _contract set ["status", CONTRACT_STATUS_ACTIVE];
};
_contract set ["taskAdvanced", false];
INFO_2("Contract ACTIVE contract=%1 deadline=%2",_id,_contract get "deadline");

[FUNC(monitorShipment), [_contract], MONITOR_DELAY] call CBA_fnc_waitAndExecute;
