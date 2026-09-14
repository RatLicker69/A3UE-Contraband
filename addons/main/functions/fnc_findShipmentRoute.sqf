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
 * Supplier position, buyer position, occupied-site markers, base risk, and final risk; empty on failure <ARRAY>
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
#define MAX_CANDIDATES 6
#define ENEMY_EXPOSURE_NEAR 500
#define ENEMY_EXPOSURE_FAR 3500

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
private _clearanceSites = (
    outposts + controlsX + seaports + milbases + airportsX
    + factories + resourcesX + milAdministrationsX
) select {
    sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders]
    && {markerPos _x isNotEqualTo [0, 0, 0]}
};
private _outsideOccupiedSites = {
    params ["_position"];
    _clearanceSites findIf {
        _position distance2D markerPos _x < ([_x] call A3A_fnc_sizeMarker) + SHIPMENT_SITE_CLEARANCE
    } == -1
};
private _riskSites = (citiesX + _clearanceSites) arrayIntersect (citiesX + _clearanceSites);
_riskSites = _riskSites select {
    sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders]
    && {markerPos _x isNotEqualTo [0, 0, 0]}
};
private _contractId = _contract getOrDefault ["id", ""];
private _tierKey = _contract getOrDefault ["tier", "small"];
private _heatConfig = ["", "heat"] call FUNC(config);
private _maximumHeat = _heatConfig get "maximum";
private _heat = 0 max ((_contract getOrDefault ["heat", 0]) min _maximumHeat);
private _heatRatio = _heat / _maximumHeat;
private _hardRouteChance = 0.1 max ((0.1 + 0.8 * _heatRatio + (_contract getOrDefault ["routeBias", 0])) min 0.9);
INFO_3("Candidates contract=%1 anchors=%2 towns=%3",_contractId,count _anchors,count _towns);

private _candidates = [];
{
    if (count _candidates >= MAX_CANDIDATES) exitWith {};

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

    private _routeDistance = _supplierPosition distance2D _buyerPosition;
    private _distanceRisk = linearConversion [
        MINIMUM_ROUTE_DISTANCE,
        MINIMUM_ROUTE_DISTANCE + (distanceMission max 3000),
        _routeDistance,
        10,
        35,
        true
    ];
    private _tierRisk = switch (_tierKey) do {
        case "standard": {12};
        case "large": {20};
        default {5};
    };

    private _enemyRisk = 0;
    if (_riskSites isNotEqualTo []) then {
        private _direction = _buyerPosition vectorDiff _supplierPosition;
        private _samples = [
            _supplierPosition,
            _supplierPosition vectorAdd (_direction vectorMultiply 0.5),
            _buyerPosition
        ];
        private _nearestEnemy = 1e10;
        {
            private _sitePosition = markerPos _x;
            {
                _nearestEnemy = _nearestEnemy min (_x distance2D _sitePosition);
            } forEach _samples;
        } forEach _riskSites;
        _enemyRisk = linearConversion [
            ENEMY_EXPOSURE_NEAR,
            ENEMY_EXPOSURE_FAR,
            _nearestEnemy,
            30,
            0,
            true
        ];
    };

    private _baseRisk = round ((_distanceRisk + _enemyRisk + _tierRisk + ([15, 0] select _roadAccessible)) min 100);
    private _heatPressure = _heatRatio * (_heatConfig get "maximumRoutePressure");
    private _finalRisk = round ((_baseRisk + _heatPressure) min 100);
    _candidates pushBack [_supplierPosition, _buyerPosition, _baseRisk, _finalRisk];
} forEach ((_anchors call BIS_fnc_arrayShuffle) select [0, MAX_ANCHORS]);

if (_candidates isEqualTo []) exitWith {[]};

private _selected = selectRandom _candidates;
if (count _candidates > 1) then {
    private _choices = (_candidates call BIS_fnc_arrayShuffle) select [0, 2];
    private _easier = _choices # 0;
    private _harder = _choices # 1;
    if (_easier # 2 > _harder # 2) then {
        _easier = _choices # 1;
        _harder = _choices # 0;
    };
    _selected = if (_easier # 2 == _harder # 2) then {
        selectRandom _choices
    } else {
        [_easier, _harder] select (random 1 < _hardRouteChance)
    };
};

_selected params ["_supplierPosition", "_buyerPosition", "_baseRisk", "_finalRisk"];
INFO_4("Route selected contract=%1 candidates=%2 baseRisk=%3 finalRisk=%4",_contractId,count _candidates,_baseRisk,_finalRisk);
[_supplierPosition, _buyerPosition, _clearanceSites, _baseRisk, _finalRisk]
