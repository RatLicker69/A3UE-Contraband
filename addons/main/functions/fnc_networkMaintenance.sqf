#include "../script_component.hpp"
/*
 * Author: Bobby
 * Decays route memory and occasionally starts one exposed-network recovery incident.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(networkMaintenance)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

private _network = localNamespace getVariable [QGVAR(network), []];
private _routes = localNamespace getVariable [QGVAR(routeExposure), []];
private _clean = [_network, _routes] call FUNC(validateNetworkState);
if (_clean isNotEqualTo [_network, _routes]) then {
    localNamespace setVariable [QGVAR(network), _clean # 0];
    localNamespace setVariable [QGVAR(routeExposure), _clean # 1];
    [QGVAR(network), _clean # 0] call A3A_fnc_setStatVariable;
    [QGVAR(routeExposure), _clean # 1] call A3A_fnc_setStatVariable;
    [] call A3A_fnc_saveLoop;
};

private _routeConfig = ["", "routeExposure"] call FUNC(config);
if (serverTime >= localNamespace getVariable [QGVAR(nextExposureDecay), 0]) then {
    private _routes = localNamespace getVariable [QGVAR(routeExposure), []];
    private _decayed = _routes apply {
        [_x # ROUTE_ORIGIN_INDEX, _x # ROUTE_DESTINATION_INDEX,
            0 max ((_x # ROUTE_EXPOSURE_INDEX) - (_routeConfig get "decayAmount"))]
    };
    _decayed = _decayed select {_x # ROUTE_EXPOSURE_INDEX > 0};
    if (_decayed isNotEqualTo _routes) then {
        localNamespace setVariable [QGVAR(routeExposure), _decayed];
        [QGVAR(routeExposure), +_decayed] call A3A_fnc_setStatVariable;
        [] call A3A_fnc_saveLoop;
    };
    localNamespace setVariable [QGVAR(nextExposureDecay), serverTime + (_routeConfig get "decayInterval")];
};

private _incidents = ["", "incidents"] call FUNC(config);
private _state = localNamespace getVariable [QGVAR(state), []];
private _canStart = count _state == STATE_FIELD_COUNT
    && {_state # STATE_ENABLED_INDEX}
    && {_state # STATE_HEAT_INDEX >= _incidents get "minimumHeat"}
    && {serverTime >= localNamespace getVariable [QGVAR(incidentCooldownUntil), 0]}
    && {isNil {localNamespace getVariable QGVAR(contract)}}
    && {isNil {localNamespace getVariable QGVAR(incident)}}
    && {!(QUOTE(PREFIX) in A3A_activeTasks)}
    && {!isNull petros && {alive petros} && {leader group petros == petros}};
if (_canStart && {random 1 < _incidents get "chance"}) then {
    private _candidates = [];
    {
        private _location = [_x # NETWORK_LOCATION_INDEX] call FUNC(locationState);
        if (_location # 4) then {
            if (_x # NETWORK_SUPPLIER_PROGRESS_INDEX >= _incidents get "minimumProgress") then {
                _candidates pushBack [_x # NETWORK_LOCATION_INDEX, NETWORK_SUPPLIER_PROGRESS_INDEX, _location # 1];
            };
            if (_x # NETWORK_DISTRIBUTOR_PROGRESS_INDEX >= _incidents get "minimumProgress") then {
                _candidates pushBack [_x # NETWORK_LOCATION_INDEX, NETWORK_DISTRIBUTOR_PROGRESS_INDEX, _location # 1];
            };
        };
    } forEach (localNamespace getVariable [QGVAR(network), []]);
    if (_candidates isNotEqualTo []) then {[selectRandom _candidates] call FUNC(startIncident)};
};

[FUNC(networkMaintenance), [], _incidents get "checkInterval"] call CBA_fnc_waitAndExecute;
