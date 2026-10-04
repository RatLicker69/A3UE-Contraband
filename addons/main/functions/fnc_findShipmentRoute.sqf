#include "../script_component.hpp"
/*
 * Author: Bobby
 * Finds a profile-compatible physical route and snapshots its Antistasi endpoints and risk.
 *
 * Arguments:
 * 0: Contract context <HASHMAP>
 * 1: Headquarters position <ARRAY>
 *
 * Return Value:
 * Route snapshot; empty on failure <ARRAY>
 *
 * Example:
 * [_contract, getPosWorld mapX] call FUNC(findShipmentRoute)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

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
#define MAX_RELAY_CANDIDATES 20
#define ENEMY_EXPOSURE_NEAR 500
#define ENEMY_EXPOSURE_FAR 3500

params [
    ["_contract", createHashMap, [createHashMap]],
    ["_hqPosition", [0, 0, 0], [[]], 3]
];

private _network = localNamespace getVariable [QGVAR(network), []];
private _routes = localNamespace getVariable [QGVAR(routeExposure), []];
private _networkConfig = ["", "network"] call FUNC(config);
private _routeConfig = ["", "routeExposure"] call FUNC(config);
private _profileId = _contract getOrDefault ["sourceProfile", "local"];
private _profile = (["", "channels"] call FUNC(config)) getOrDefault [_profileId, createHashMap];
private _categories = _profile getOrDefault ["preferredCategories", []];
private _weights = _profile getOrDefault ["preferredWeights", []];
private _fallback = _profile getOrDefault ["fallbackCategories", []];
private _limits = [_routeConfig getOrDefault ["maximum", -1], (["", "heat"] call FUNC(config)) getOrDefault ["maximum", -1], _profile getOrDefault ["fallbackWeight", -1]];
if (
    _hqPosition findIf {!(_x isEqualType 0) || {!finite _x}} != -1
    || {_hqPosition isEqualTo [0, 0, 0]} || {!finite distanceMission || distanceMission <= 0}
    || {count _profile == 0} || {!(_categories isEqualType [] && {_weights isEqualType []} && {_fallback isEqualType []})}
    || {count _categories != count _weights}
    || {_weights findIf {!(_x isEqualType 0) || {!finite _x || _x < 0}} != -1}
    || {(_categories + _fallback) findIf {!(_x isEqualType "")} != -1}
    || {_limits findIf {!(_x isEqualType 0) || {!finite _x || _x <= 0}} != -1}
) exitWith {[]};
private _validPosition = {
    params ["_position"];
    _position isEqualType [] && {count _position in [2, 3]}
    && {_position findIf {!(_x isEqualType 0) || {!finite _x}} == -1}
    && {_position distance2D [0, 0, 0] > 0}
    && {_position # 0 >= 0 && {_position # 0 <= worldSize} && {_position # 1 >= 0} && {_position # 1 <= worldSize}}
    && {!surfaceIsWater _position}
};
private _markersForCategory = {
    switch (_this) do {
        case "city": {citiesX}; case "control": {controlsX}; case "outpost": {outposts};
        case "factory": {factories}; case "resource": {resourcesX}; case "seaport": {seaports};
        case "milbase": {milbases}; case "airport": {airportsX};
        case "administration": {milAdministrationsX}; default {[]};
    }
};
private _validMarker = {
    params ["_marker"];
    _marker isEqualType "" && _marker != "" && {!(_marker in destroyedSites)}
    && {markerPos _marker isNotEqualTo [0, 0, 0]}
    && {markerPos _marker distance2D _hqPosition <= distanceMission + MISSION_DISTANCE_MARGIN}
};
private _anchorData = [];
{
    private _category = _x;
    private _weight = (_profile getOrDefault ["preferredWeights", []]) param [_forEachIndex, 1];
    {if ([_x] call _validMarker) then {_anchorData pushBack [_x, _category, _weight]}} forEach (_category call _markersForCategory);
} forEach (_profile getOrDefault ["preferredCategories", []]);
if (_anchorData isEqualTo []) then {
    private _fallbackWeight = _profile getOrDefault ["fallbackWeight", 0.25];
    {
        private _category = _x;
        {if ([_x] call _validMarker) then {_anchorData pushBack [_x, _category, _fallbackWeight]}} forEach (_category call _markersForCategory);
    } forEach (_profile getOrDefault ["fallbackCategories", []]);
};
if (_anchorData isEqualTo []) then {
    {
        private _category = _x;
        {if ([_x] call _validMarker) then {_anchorData pushBack [_x, _category, 0.1]}} forEach (_category call _markersForCategory);
    } forEach ["city", "factory", "resource", "control", "outpost", "seaport", "airport", "milbase"];
};

private _weightedAnchors = [];
{
    _x params ["_marker", "_category", "_weight"];
    private _networkIndex = _network findIf {_x # NETWORK_LOCATION_INDEX == _marker};
    private _side = sidesX getVariable [_marker, sideUnknown];
    private _territoryWeight = if (_side == teamPlayer) then {1.25} else {[0.75, 1] select (_side in [Occupants, Invaders])};
    if (_networkIndex != -1) then {
        private _record = _network # _networkIndex;
        if ((_record # NETWORK_SUPPLIER_PROGRESS_INDEX) > 0) then {_weight = _weight + 0.5};
        if (_profileId in (_record # NETWORK_CHANNELS_INDEX)) then {_weight = _weight + (_networkConfig get "matchingChannelPreference")};
    };
    _weightedAnchors append [[_marker, _category], 0.01 max (_weight * _territoryWeight)];
} forEach _anchorData;
private _anchors = [];
while {_weightedAnchors isNotEqualTo [] && {count _anchors < MAX_ANCHORS}} do {
    private _selected = selectRandomWeighted _weightedAnchors;
    _anchors pushBack _selected;
    private _index = _weightedAnchors find _selected;
    if (_index == -1) exitWith {_anchors = []};
    _weightedAnchors deleteRange [_index, 2];
};

private _towns = (citiesX - destroyedSites) select {[_x] call _validMarker};
if (_anchors isEqualTo [] || {_towns isEqualTo []}) exitWith {[]};
private _clearanceSites = (outposts + controlsX + seaports + milbases + airportsX + factories + resourcesX + milAdministrationsX) select {
    !(_x in destroyedSites) && {sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders]} && {markerPos _x isNotEqualTo [0, 0, 0]}
};
private _outsideOccupiedSites = {
    params ["_position"];
    _clearanceSites findIf {_position distance2D markerPos _x < ([_x] call A3A_fnc_sizeMarker) + SHIPMENT_SITE_CLEARANCE} == -1
};
private _riskSites = ((citiesX + _clearanceSites) arrayIntersect (citiesX + _clearanceSites)) select {
    sidesX getVariable [_x, sideUnknown] in [Occupants, Invaders] && {markerPos _x isNotEqualTo [0, 0, 0]}
};
private _exposureFor = {
    params ["_origin", "_destination"];
    private _index = _routes findIf {_x # ROUTE_ORIGIN_INDEX == _origin && {_x # ROUTE_DESTINATION_INDEX == _destination}};
    if (_index == -1) then {0} else {(_routes # _index) # ROUTE_EXPOSURE_INDEX}
};
private _contractId = _contract getOrDefault ["id", ""];
private _tierKey = _contract getOrDefault ["tier", "small"];
private _heatConfig = ["", "heat"] call FUNC(config);
private _maximumHeat = _heatConfig get "maximum";
private _heat = 0 max ((_contract getOrDefault ["heat", 0]) min _maximumHeat);
private _heatRatio = _heat / _maximumHeat;
private _hardRouteChance = 0.1 max ((0.1 + 0.8 * _heatRatio + (_contract getOrDefault ["routeBias", 0])) min 0.9);
private _relayConfig = (["", "archetypes"] call FUNC(config)) get "relay";
private _maximumDetour = _relayConfig getOrDefault ["maximumDetourMultiplier", 0];
if (!(_maximumDetour isEqualType 0) || {!finite _maximumDetour || _maximumDetour <= 1}) exitWith {[]};
INFO_3("Candidates contract=%1 anchors=%2 towns=%3",_contractId,count _anchors,count _towns);

private _candidates = [];
{
    if (count _candidates >= MAX_CANDIDATES) exitWith {};
    _x params ["_originId", "_originCategory"];
    private _origin = markerPos _originId;
    private _radius = [_originId] call A3A_fnc_sizeMarker;
    private _supplierPosition = [_origin, _radius + SUPPLIER_MIN_OFFSET, _radius + SUPPLIER_MAX_OFFSET, SAFE_POSITION_OBJECT_DISTANCE, 0, SAFE_POSITION_GRADIENT, 0, [], [[0, 0, 0], [0, 0, 0]]] call BIS_fnc_findSafePos;
    if (!([_supplierPosition] call _validPosition) || {!([_supplierPosition] call _outsideOccupiedSites)}) then {continue};
    _supplierPosition set [2, 0];
    private _buyers = _towns select {_x != _originId && {markerPos _x distance2D _supplierPosition >= MINIMUM_ROUTE_DISTANCE + BUYER_DISTANCE_MARGIN}};
    if (_buyers isEqualTo []) then {continue};
    private _destinationId = selectRandom _buyers;
    private _buyerPosition = [markerPos _destinationId, BUYER_MIN_OFFSET, BUYER_MAX_OFFSET, SAFE_POSITION_OBJECT_DISTANCE, 0, SAFE_POSITION_GRADIENT, 0, [], [[0, 0, 0], [0, 0, 0]]] call BIS_fnc_findSafePos;
    if (!([_buyerPosition] call _validPosition) || {!([_buyerPosition] call _outsideOccupiedSites)} || {_supplierPosition distance2D _buyerPosition < MINIMUM_ROUTE_DISTANCE}) then {continue};
    _buyerPosition set [2, 0];
    private _cargoPositions = [];
    for "_attempt" from 0 to 11 do {
        if (count _cargoPositions >= 3) exitWith {};
        private _position = [_supplierPosition, 5, 30, SAFE_POSITION_OBJECT_DISTANCE, 0, SAFE_POSITION_GRADIENT, 0, [], [[0, 0, 0], [0, 0, 0]]] call BIS_fnc_findSafePos;
        if ([_position] call _validPosition && {[_position] call _outsideOccupiedSites} && {_cargoPositions findIf {_x distance2D _position < 4} == -1}) then {_position set [2, 0]; _cargoPositions pushBack _position};
    };
    if (_cargoPositions isEqualTo []) then {continue};

    private _roadAccessible = [_supplierPosition, _buyerPosition] findIf {(_x nearRoads ROAD_SEARCH_RADIUS) findIf {roadsConnectedTo _x isNotEqualTo []} == -1} == -1;
    private _routeDistance = _supplierPosition distance2D _buyerPosition;
    private _distanceRisk = linearConversion [MINIMUM_ROUTE_DISTANCE, MINIMUM_ROUTE_DISTANCE + (distanceMission max 3000), _routeDistance, 10, 35, true];
    private _tierRisk = switch (_tierKey) do {case "standard": {12}; case "large": {20}; default {5}};
    private _enemyRisk = 0;
    if (_riskSites isNotEqualTo []) then {
        private _direction = _buyerPosition vectorDiff _supplierPosition;
        private _samples = [_supplierPosition, _supplierPosition vectorAdd (_direction vectorMultiply 0.5), _buyerPosition];
        private _nearestEnemy = 1e10;
        {private _sitePosition = markerPos _x; {_nearestEnemy = _nearestEnemy min (_x distance2D _sitePosition)} forEach _samples} forEach _riskSites;
        _enemyRisk = linearConversion [ENEMY_EXPOSURE_NEAR, ENEMY_EXPOSURE_FAR, _nearestEnemy, 30, 0, true];
    };
    private _originState = [_originId] call FUNC(locationState);
    private _destinationState = [_destinationId] call FUNC(locationState);
    if (!(_originState # 0) || {!(_destinationState # 0)}) then {continue};
    private _originIndex = _network findIf {_x # NETWORK_LOCATION_INDEX == _originId};
    private _destinationIndex = _network findIf {_x # NETWORK_LOCATION_INDEX == _destinationId};
    private _supplierProgress = if (_originIndex == -1) then {0} else {(_network # _originIndex) # NETWORK_SUPPLIER_PROGRESS_INDEX};
    private _distributorProgress = if (_destinationIndex == -1) then {0} else {(_network # _destinationIndex) # NETWORK_DISTRIBUTOR_PROGRESS_INDEX};
    private _supplierLevel = [_supplierProgress] call FUNC(networkLevel);
    private _distributorLevel = [_distributorProgress] call FUNC(networkLevel);
    private _exposure = [_originId, _destinationId] call _exposureFor;
    private _exposurePressure = (_exposure / (_routeConfig get "maximum")) * (_routeConfig get "maximumRiskPressure");
    private _endpointRisk = ({_x} count [_originState # 4, _destinationState # 4]) * (_networkConfig get "exposedEndpointRisk");
    private _baseRisk = round ((_distanceRisk + _enemyRisk + _tierRisk + ([15, 0] select _roadAccessible)) min 100);
    private _heatPressure = _heatRatio * (_heatConfig get "maximumRoutePressure");
    private _finalRisk = round ((_baseRisk + _exposurePressure + _endpointRisk + _heatPressure) min 100);
    private _matchingChannel = _originIndex != -1 && {_profileId in ((_network # _originIndex) # NETWORK_CHANNELS_INDEX)};
    private _preference = switch (_supplierLevel) do {case 2: {_networkConfig get "establishedOriginPreference"}; case 3: {_networkConfig get "entrenchedOriginPreference"}; default {0}};
    if (!_matchingChannel) then {_preference = _preference * (_networkConfig get "genericChannelBenefitMultiplier")};
    if (_originState # 4) then {_preference = _preference * (_networkConfig get "exposedBenefitMultiplier")};

    private _relay = createHashMap;
    private _relayChoices = [];
    {
        private _record = _x;
        private _relayId = _record # NETWORK_LOCATION_INDEX;
        private _relayLevel = [((_record # NETWORK_SUPPLIER_PROGRESS_INDEX) max (_record # NETWORK_DISTRIBUTOR_PROGRESS_INDEX))] call FUNC(networkLevel);
        private _relayState = [_relayId] call FUNC(locationState);
        private _detour = (_origin distance2D markerPos _relayId) + (markerPos _relayId distance2D markerPos _destinationId);
        if (_relayId in [_originId, _destinationId] || {!(_relayState # 0)} || {_relayLevel < _relayConfig get "minimumRelayLevel"} || {_detour > _routeDistance * (_relayConfig get "maximumDetourMultiplier")}) then {continue};
        private _relayRadius = [_relayId] call A3A_fnc_sizeMarker;
        private _relayMin = [BUYER_MIN_OFFSET, _relayRadius + SUPPLIER_MIN_OFFSET] select (_relayState # 4);
        private _relayMax = [BUYER_MAX_OFFSET, _relayRadius + SUPPLIER_MAX_OFFSET] select (_relayState # 4);
        private _relayPosition = [markerPos _relayId, _relayMin, _relayMax, SAFE_POSITION_OBJECT_DISTANCE, 0, SAFE_POSITION_GRADIENT, 0, [], [[0, 0, 0], [0, 0, 0]]] call BIS_fnc_findSafePos;
        if (!([_relayPosition] call _validPosition) || {!([_relayPosition] call _outsideOccupiedSites)} || {_supplierPosition distance2D _relayPosition < BUYER_MAX_OFFSET} || {_buyerPosition distance2D _relayPosition < BUYER_MAX_OFFSET}) then {continue};
        _relayPosition set [2, 0];
        _detour = (_supplierPosition distance2D _relayPosition) + (_relayPosition distance2D _buyerPosition);
        if (_detour > _routeDistance * _maximumDetour) then {continue};
        private _firstExposure = [_originId, _relayId] call _exposureFor;
        private _secondExposure = [_relayId, _destinationId] call _exposureFor;
        private _relayExposure = (_firstExposure + _secondExposure) / 2;
        private _relayPressure = (_relayExposure / (_routeConfig get "maximum")) * (_routeConfig get "maximumRiskPressure");
        private _relayRisk = round ((_baseRisk + _heatPressure + _relayPressure + _endpointRisk + ([0, _networkConfig get "exposedEndpointRisk"] select (_relayState # 4)) + linearConversion [1, _relayConfig get "maximumDetourMultiplier", _detour / _routeDistance, 0, 12, true]) min 100);
        private _score = _relayRisk + ([0, _networkConfig get "matchingChannelPreference"] select (_relayState # 4)) - _relayLevel;
        _relayChoices pushBack [_score, _relayId, _relayState, _relayLevel, _relayPosition, _relayRisk, _relayExposure, round _relayPressure, _firstExposure, _secondExposure];
    } forEach ((_network call BIS_fnc_arrayShuffle) select [0, MAX_RELAY_CANDIDATES]);
    if (_relayChoices isNotEqualTo []) then {
        _relayChoices sort true;
        (_relayChoices # 0) params ["_relayScore", "_relayId", "_relayState", "_relayLevel", "_relayPosition", "_relayRisk", "_relayExposure", "_relayPressure", "_firstExposure", "_secondExposure"];
        _relay = createHashMapFromArray [
            ["id", _relayId], ["name", _relayState # 1], ["position", _relayPosition], ["level", _relayLevel],
            ["exposed", _relayState # 4], ["finalRisk", _relayRisk], ["routeExposure", _relayExposure],
            ["exposurePressure", _relayPressure], ["routeLegs", [[_originId, _relayId, _firstExposure], [_relayId, _destinationId, _secondExposure]]]
        ];
    };
    _candidates pushBack [
        _supplierPosition, _buyerPosition, _originId, _destinationId,
        _baseRisk, _exposure, round _exposurePressure, _finalRisk, _supplierLevel, _distributorLevel,
        _originState # 4, _destinationState # 4, _originState # 1, _destinationState # 1,
        _finalRisk - _preference, _originCategory, _cargoPositions, _relay, _matchingChannel
    ];
} forEach _anchors;

if (_candidates isEqualTo []) exitWith {[]};
private _selected = selectRandom _candidates;
if (count _candidates > 1) then {
    private _choices = (_candidates call BIS_fnc_arrayShuffle) select [0, 2];
    private _easier = _choices # 0;
    private _harder = _choices # 1;
    if (_easier # 14 > _harder # 14) then {private _swap = _easier; _easier = _harder; _harder = _swap};
    _selected = if (_easier # 14 == _harder # 14) then {selectRandom _choices} else {[_easier, _harder] select (random 1 < _hardRouteChance)};
};
_selected deleteAt 14;
INFO_4("Route selected contract=%1 origin=%2 destination=%3 risk=%4",_contractId,_selected # 2,_selected # 3,_selected # 7);
_selected
