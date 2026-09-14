#include "../script_component.hpp"
/*
 * Author: Bobby
 * Returns Contraband economy, heat, effect, commodity, and order configuration.
 *
 * Arguments:
 * 0: Entry key <STRING> (default: "")
 * 1: Section name <STRING> (default: "tier")
 *
 * Return Value:
 * Requested configuration value <HASHMAP or ARRAY>
 *
 * Example:
 * ["cannabis", "commodity"] call FUNC(config)
 *
 * Public: No
 */

params [
    ["_key", "", [""]],
    ["_section", "tier", [""]]
];

private _cache = localNamespace getVariable [QGVAR(configCache), createHashMap];
if (count _cache == 0) then {
    _cache = call FUNC(buildConfig);
    localNamespace setVariable [QGVAR(configCache), _cache];
};

switch (toLowerANSI _section) do {
    case "commodity": {
        (_cache get "commodities") getOrDefault [toLowerANSI _key, createHashMap]
    };
    case "commodities": {
        _cache get "commodities"
    };
    case "effects": {
        _cache get "effects"
    };
    case "heat": {
        _cache get "heat"
    };
    case "smuggling": {
        _cache get "smuggling"
    };
    case "order": {
        _cache get "order"
    };
    default {
        private _tiers = _cache get "tiers";
        [_tiers, _tiers getOrDefault [toLowerANSI _key, createHashMap]] select (_key != "")
    };
};
