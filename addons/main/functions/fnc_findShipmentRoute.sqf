#include "../script_component.hpp"
/*
 * Author: Bobby
 * Finds separated supplier and buyer positions for a smuggling contract.
 *
 * Arguments:
 * 0: Contract <HASHMAP>
 * 1: Headquarters position <ARRAY>
 *
 * Return Value:
 * Supplier position, buyer position, and occupied-site markers; empty on failure <ARRAY>
 *
 * Example:
 * [_contract, getPosWorld mapX] call FUNC(findShipmentRoute)
 *
 * Public: No
 */

#define MINIMUM_ROUTE_DISTANCE 2000
#define MISSION_DISTANCE_MARGIN 3000
#define BUYER_DISTANCE_MARGIN 200
#define SUPPLIER_MIN_OFFSET 500
#define SUPPLIER_MAX_OFFSET 1500
#define BUYER_MIN_OFFSET 25
#define BUYER_MAX_OFFSET 200
#define SAFE_POSITION_OBJECT_DISTANCE 6
#define SAFE_POSITION_GRADIENT 0.25
#define ROAD_SEARCH_RADIUS 200
#define MAX_ANCHORS 20

params [
    ["_contract", createHashMap, [createHashMap]],
    ["_hqPosition", [0, 0, 0], [[]], 3]
];

private _towns = (citiesX - destroyedSites) select {
    private _position = markerPos _x;
    _position isNotEqualTo [0, 0, 0]
    && {_position distance2D _hqPosition <= distanceMission + MISSION_DISTANCE_MARGIN}
};
private _sites = switch (_contract get "tier") do {
    case "standard": {controlsX + outposts};
    case "large": {seaports + milbases + airportsX};
    default {citiesX};
};
private _anchors = (_sites - destroyedSites) select {
    sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders]
    && {markerPos _x distance2D _hqPosition <= distanceMission + MISSION_DISTANCE_MARGIN}
    && {markerPos _x isNotEqualTo [0, 0, 0]}
};
private _occupiedSites = (
    outposts + controlsX + seaports + milbases + airportsX
    + factories + resourcesX + milAdministrationsX
) select {
    sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders]
};
private _outsideOccupiedSites = {
    params ["_position"];
    _occupiedSites findIf {
        _position distance2D markerPos _x < ([_x] call A3A_fnc_sizeMarker) + SHIPMENT_SITE_CLEARANCE
    } == -1
};
private _contractId = _contract getOrDefault ["id", ""];
INFO_3("Candidates contract=%1 anchors=%2 towns=%3",_contractId,count _anchors,count _towns);

private _positions = [];
{
    private _origin = markerPos _x;
    private _radius = [_x] call A3A_fnc_sizeMarker;
    private _supplierPosition = [
        _origin,
        _radius + SUPPLIER_MIN_OFFSET,
        _radius + SUPPLIER_MAX_OFFSET,
        SAFE_POSITION_OBJECT_DISTANCE,
        0,
        SAFE_POSITION_GRADIENT,
        0,
        [],
        [[0, 0, 0], [0, 0, 0]]
    ] call BIS_fnc_findSafePos;
    if (
        _supplierPosition isEqualTo [0, 0, 0]
        || {surfaceIsWater _supplierPosition}
        || {!([_supplierPosition] call _outsideOccupiedSites)}
    ) then {continue};

    private _buyers = _towns select {
        markerPos _x distance2D _supplierPosition >= MINIMUM_ROUTE_DISTANCE + BUYER_DISTANCE_MARGIN
    };
    if (_buyers isEqualTo []) then {continue};

    private _buyerPosition = [
        markerPos selectRandom _buyers,
        BUYER_MIN_OFFSET,
        BUYER_MAX_OFFSET,
        SAFE_POSITION_OBJECT_DISTANCE,
        0,
        SAFE_POSITION_GRADIENT,
        0,
        [],
        [[0, 0, 0], [0, 0, 0]]
    ] call BIS_fnc_findSafePos;
    if (
        _buyerPosition isEqualTo [0, 0, 0]
        || {surfaceIsWater _buyerPosition}
        || {!([_buyerPosition] call _outsideOccupiedSites)}
        || {_supplierPosition distance2D _buyerPosition < MINIMUM_ROUTE_DISTANCE}
    ) then {continue};

    private _pair = [_supplierPosition, _buyerPosition];
    private _roadAccessible = _pair findIf {
        (_x nearRoads ROAD_SEARCH_RADIUS) findIf {roadsConnectedTo _x isNotEqualTo []} == -1
    } == -1;
    if (_positions isEqualTo [] || _roadAccessible) then {
        _positions = _pair;
    };
    if (_roadAccessible) exitWith {};
} forEach ((_anchors call BIS_fnc_arrayShuffle) select [0, MAX_ANCHORS]);

if (_positions isEqualTo []) exitWith {[]};
_positions + [_occupiedSites]
