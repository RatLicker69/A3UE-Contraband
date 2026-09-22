#include "../script_component.hpp"
/*
 * Author: Bobby
 * Builds the immutable Contraband runtime configuration cache from CfgContraband.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * Runtime configuration <HASHMAP>
 *
 * Example:
 * call FUNC(buildConfig)
 *
 * Public: No
 */

private _root = configFile >> "CfgContraband";
private _readClass = {
    params ["_config"];

    private _values = createHashMap;
    {
        private _name = configName _x;
        if (isText _x) then {
            _values set [_name, getText _x];
        } else {
            if (isNumber _x) then {
                _values set [_name, getNumber _x];
            } else {
                if (isArray _x) then {
                    _values set [_name, getArray _x];
                };
            };
        };
    } forEach configProperties [_config, "isText _x || isNumber _x || isArray _x", false];

    _values
};

private _readSection = {
    params ["_config"];

    private _values = createHashMap;
    {
        _values set [configName _x, [_x] call _readClass];
    } forEach configProperties [_config, "isClass _x", false];

    _values
};

createHashMapFromArray [
    ["tiers", [_root >> "Tiers"] call _readSection],
    ["heat", [_root >> "Heat"] call _readClass],
    ["offers", [_root >> "Offers"] call _readClass],
    ["market", [_root >> "Market"] call _readClass],
    ["networkStock", [_root >> "NetworkStock"] call _readClass],
    ["network", [_root >> "Network"] call _readClass],
    ["channels", [_root >> "Channels"] call _readSection],
    ["archetypes", [_root >> "Archetypes"] call _readSection],
    ["majorDeals", [_root >> "MajorDeals"] call _readClass],
    ["routeExposure", [_root >> "RouteExposure"] call _readClass],
    ["incidents", [_root >> "Incidents"] call _readClass],
    ["modifiers", [_root >> "Modifiers"] call _readSection],
    ["effects", [_root >> "Effects"] call _readSection],
    ["commodities", [_root >> "Commodities"] call _readSection],
    ["order", getArray (_root >> "order")]
]
