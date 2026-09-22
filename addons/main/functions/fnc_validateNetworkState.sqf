#include "../script_component.hpp"
/*
 * Author: Bobby
 * Sanitizes compact persistent network and route-exposure records for this map.
 *
 * Arguments:
 * 0: Network location records <ARRAY>
 * 1: Route exposure records <ARRAY>
 *
 * Return Value:
 * Sanitized network and route arrays <ARRAY>
 *
 * Example:
 * [_network, _routes] call FUNC(validateNetworkState)
 *
 * Public: No
 */

params [
    ["_network", [], [[]]],
    ["_routes", [], [[]]]
];

private _maximumProgress = selectMax ((["", "network"] call FUNC(config)) get "progressThresholds");
private _maximumExposure = (["", "routeExposure"] call FUNC(config)) get "maximum";
private _channelIds = keys (["", "channels"] call FUNC(config));
private _cleanNetwork = [];
{
    if !(
        _x isEqualType [] && {count _x in [LEGACY_NETWORK_RECORD_FIELD_COUNT, NETWORK_RECORD_FIELD_COUNT]}
        && {_x # NETWORK_LOCATION_INDEX isEqualType ""}
        && {_x # NETWORK_SUPPLIER_PROGRESS_INDEX isEqualType 0}
        && {_x # NETWORK_DISTRIBUTOR_PROGRESS_INDEX isEqualType 0}
        && {finite (_x # NETWORK_SUPPLIER_PROGRESS_INDEX)}
        && {finite (_x # NETWORK_DISTRIBUTOR_PROGRESS_INDEX)}
        && {([_x # NETWORK_LOCATION_INDEX] call FUNC(locationState)) # 0}
    ) then {continue};

    private _marker = _x # NETWORK_LOCATION_INDEX;
    private _supplier = round (0 max ((_x # NETWORK_SUPPLIER_PROGRESS_INDEX) min _maximumProgress));
    private _distributor = round (0 max ((_x # NETWORK_DISTRIBUTOR_PROGRESS_INDEX) min _maximumProgress));
    private _channels = if (count _x == NETWORK_RECORD_FIELD_COUNT && {_x # NETWORK_CHANNELS_INDEX isEqualType []}) then {
        (_x # NETWORK_CHANNELS_INDEX) select {_x isEqualType "" && {_x in _channelIds}}
    } else {[]};
    _channels = _channels arrayIntersect _channels;
    if (_supplier == 0 && _distributor == 0) then {continue};
    private _index = _cleanNetwork findIf {_x # NETWORK_LOCATION_INDEX == _marker};
    if (_index == -1) then {
        _cleanNetwork pushBack [_marker, _supplier, _distributor, _channels];
    } else {
        private _current = _cleanNetwork # _index;
        _current set [NETWORK_SUPPLIER_PROGRESS_INDEX, (_current # NETWORK_SUPPLIER_PROGRESS_INDEX) max _supplier];
        _current set [NETWORK_DISTRIBUTOR_PROGRESS_INDEX, (_current # NETWORK_DISTRIBUTOR_PROGRESS_INDEX) max _distributor];
        _current set [NETWORK_CHANNELS_INDEX, (_current # NETWORK_CHANNELS_INDEX) + _channels];
        _current set [NETWORK_CHANNELS_INDEX, (_current # NETWORK_CHANNELS_INDEX) arrayIntersect (_current # NETWORK_CHANNELS_INDEX)];
    };
} forEach _network;

private _cleanRoutes = [];
{
    if !(
        _x isEqualType [] && {count _x == ROUTE_RECORD_FIELD_COUNT}
        && {_x # ROUTE_ORIGIN_INDEX isEqualType ""}
        && {_x # ROUTE_DESTINATION_INDEX isEqualType ""}
        && {_x # ROUTE_EXPOSURE_INDEX isEqualType 0}
        && {finite (_x # ROUTE_EXPOSURE_INDEX)}
        && {([_x # ROUTE_ORIGIN_INDEX] call FUNC(locationState)) # 0}
        && {([_x # ROUTE_DESTINATION_INDEX] call FUNC(locationState)) # 0}
    ) then {continue};

    private _origin = _x # ROUTE_ORIGIN_INDEX;
    private _destination = _x # ROUTE_DESTINATION_INDEX;
    private _exposure = round (0 max ((_x # ROUTE_EXPOSURE_INDEX) min _maximumExposure));
    if (_exposure == 0 || _origin == _destination) then {continue};
    private _index = _cleanRoutes findIf {
        _x # ROUTE_ORIGIN_INDEX == _origin && {_x # ROUTE_DESTINATION_INDEX == _destination}
    };
    if (_index == -1) then {
        _cleanRoutes pushBack [_origin, _destination, _exposure];
    } else {
        private _current = _cleanRoutes # _index;
        _current set [ROUTE_EXPOSURE_INDEX, (_current # ROUTE_EXPOSURE_INDEX) max _exposure];
    };
} forEach _routes;

[_cleanNetwork, _cleanRoutes]
