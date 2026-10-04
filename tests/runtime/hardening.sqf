// Run locally on the server in a disposable initialized mission. Creates and removes fixtures;
// does not fund contracts, alter durable campaign state, or replace an active activity.
if (!isServer || {isRemoteExecuted} || {!(missionNamespace getVariable ["serverInitDone", false])}) exitWith {
    diag_log "[ctb][TEST] FAIL hardening requires an initialized local server";
};
if (isNull petros) exitWith {diag_log "[ctb][TEST] FAIL hardening requires Petros"};
private _failures = [];
private _check = {
    params ["_name", "_ok"];
    diag_log format ["[ctb][TEST] %1 %2", ["FAIL", "PASS"] select _ok, _name];
    if (!_ok) then {_failures pushBack _name};
};
private _commodity = ["cannabis", "commodity"] call ctb_fnc_config;
private _cost = _commodity get "smugglingBuyPrice";
{
    _x params ["_name", "_receipt", "_expected"];
    [_name, ([_receipt] call ctb_fnc_validateEscrow) isEqualTo _expected] call _check;
} forEach [
    ["empty escrow", [], true], ["configured escrow", ["ctb_1", _cost], true],
    ["non-array escrow", objNull, false], ["negative escrow", ["ctb_1", -_cost], false],
    ["fractional escrow", ["ctb_1", _cost + 0.5], false],
    ["unbounded escrow", ["ctb_1", 1e10], false], ["empty ID", ["ctb_", _cost], false],
    ["non-numeric ID", ["ctb_fake", _cost], false], ["negative ID", ["ctb_-1", _cost], false],
    ["non-canonical ID", ["ctb_01", _cost], false], ["extra ID suffix", ["ctb_1_extra", _cost], false]
];

private _markers = (citiesX + controlsX + outposts + factories + resourcesX + seaports + airportsX + milbases) select {
    ([_x] call ctb_fnc_locationState) # 0
};
_markers = _markers arrayIntersect _markers;
if (count _markers >= 2) then {
    private _first = _markers # 0;
    private _second = _markers # 1;
    private _network = [[_first, 1, 4], [_first, 1000, -5, ["local", "invalid", "local"]], ["ctb_missing", 8, 8], objNull];
    private _routes = [[_first, _second, 20], [_first, _second, 1000], [_first, _first, 100], ["ctb_missing", _second, 50]];
    private _before = str [_network, _routes];
    private _clean = [_network, _routes] call ctb_fnc_validateNetworkState;
    ["network migration merges maxima, clamps and removes unknown channels", (_clean # 0) isEqualTo [[_first, 8, 4, ["local"]]]] call _check;
    ["routes merge maxima and remove invalid endpoints/self routes", (_clean # 1) isEqualTo [[_first, _second, 100]]] call _check;
    ["save validation preserves its input", str [_network, _routes] == _before] call _check;
} else {diag_log "[ctb][TEST] SKIP route merging requires two valid locations"};

private _position = (getPosATL petros) vectorAdd [40, 0, 0];
private _group = createGroup [civilian, true];
private _contact = _group createUnit ["C_man_1", _position, [], 0, "NONE"];
_contact disableAI "ALL";
private _first = createVehicle ["CargoNet_01_box_F", _position vectorAdd [0, 3, 0], [], 0, "CAN_COLLIDE"];
private _second = createVehicle ["CargoNet_01_box_F", _position vectorAdd [0, -3, 0], [], 0, "CAN_COLLIDE"];
private _copy = createVehicle ["CargoNet_01_box_F", _position vectorAdd [3, 0, 0], [], 0, "CAN_COLLIDE"];
private _transport = createVehicle ["C_Offroad_01_F", _position vectorAdd [30, 0, 0], [], 0, "CAN_COLLIDE"];
private _activity = createHashMapFromArray [
    ["crates", [_first, _second]], ["crateCount", 2], ["deadline", serverTime + 600],
    ["buyer", _contact], ["supplier", _contact], ["archetype", "bulk"], ["stage", "PICKUP"]
];
["intact bulk has no failure", ([_activity] call ctb_fnc_shipmentFailure) isEqualTo []] call _check;
["all original crates ready", [_activity, _contact, 10] call ctb_fnc_cargoReady == 2] call _check;
_second setPosATL (_position vectorAdd [100, 0, 0]);
_copy setVariable ["ctb_cargoId", _second getVariable ["ctb_cargoId", "same-label"]];
["replacement crate cannot satisfy delivery", [_activity, _contact, 10] call ctb_fnc_cargoReady == 1] call _check;
_second setPosATL (_position vectorAdd [0, -3, 0]);
_first hideObjectGlobal true;
["hidden cargo rejected", [_activity, _contact, 10] call ctb_fnc_cargoReady == 1] call _check;
_first hideObjectGlobal false;
_first enableSimulationGlobal false;
["disabled cargo rejected", [_activity, _contact, 10] call ctb_fnc_cargoReady == 1] call _check;
_first enableSimulationGlobal true;
_first attachTo [_transport, [0, 0, 1]];
["attached cargo rejected", [_activity, _contact, 100] call ctb_fnc_cargoReady == 1] call _check;
detach _first;
_first setPosATL (_position vectorAdd [0, 3, 0]);
// Membership query fixture only: never call native Logistics with fabricated nodes.
_transport setVariable ["Cargo", [[_first, []]]];
["registered Logistics cargo rejected even when detached", [_activity, _contact, 10] call ctb_fnc_cargoReady == 1] call _check;
_transport setVariable ["Cargo", []];
_activity set ["crates", [_first, _first]];
["duplicate cargo identity fails", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "CARGO_LOST"] call _check;
_activity set ["crates", [_first, _second]];
_activity set ["deadline", serverTime - 1];
["timeout checked before transfer", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "TIMEOUT"] call _check;
_activity set ["deadline", serverTime + 600];
_activity set ["supplier", objNull];
["supplier loss before pickup fails", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "SUPPLIER_LOST"] call _check;
_activity set ["archetype", "dead_drop"];
["dead drop needs no supplier", ([_activity] call ctb_fnc_shipmentFailure) isEqualTo []] call _check;
_activity set ["archetype", "relay"];
_activity set ["supplier", _contact];
_activity set ["relayContact", objNull];
_activity set ["stage", "RELAY"];
["relay contact loss before transfer fails", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "RELAY_LOST"] call _check;
_activity set ["stage", "DELIVERY"];
["supplier/relay loss after transfer does not fail", ([_activity] call ctb_fnc_shipmentFailure) isEqualTo []] call _check;
_activity set ["buyer", objNull];
["buyer loss fails", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "BUYER_LOST"] call _check;
_activity set ["buyer", _contact];
_activity set ["fragileDamage", 0.1];
_first setDamage 0.2;
["fragile damage checked before transfer", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "CARGO_DAMAGED"] call _check;
deleteVehicle _second;
["deleted original fails", ([_activity] call ctb_fnc_shipmentFailure) # 0 == "CARGO_LOST"] call _check;
private _cleanupCount = [0];
isNil {
    [_activity, {params ["_counter"]; _counter set [0, (_counter # 0) + 1]}, [_cleanupCount]] call ctb_fnc_cleanupCargo;
    [_activity, {params ["_counter"]; _counter set [0, (_counter # 0) + 1]}, [_cleanupCount]] call ctb_fnc_cleanupCargo;
};
["cleanup deletes cargo and calls completion exactly once", isNull _first && isNull _second && {_cleanupCount # 0 == 1}] call _check;
{deleteVehicle _x} forEach [_first, _second, _copy, _transport, _contact];
deleteGroup _group;
diag_log format ["[ctb][TEST] COMPLETE hardening failures=%1", count _failures];
_failures
