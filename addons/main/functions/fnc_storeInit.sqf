#include "../script_component.hpp"
/*
 * Author: Bobby
 * Restores Contraband's fixed HALs prices and synchronizes reputation-gated stock when the store opens.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(storeInit)
 *
 * Public: No
 */


if (!hasInterface || {isRemoteExecuted}) exitWith {};

[{
    private _display = uiNamespace getVariable ["HALs_store_display", displayNull];
    if (isNull _display) exitWith {};

    // ponytail: HALs bundled with A3UE v12.0.3 uses a private price cache; replace when HALs exposes a supported fixed-price hook or changes its pricing internals
    if (isNil "HALs_store_item_price" || {isNil "HALs_store_fnc_hashSet"} || {isNil "HALs_store_fnc_main"}) exitWith {
        WARNING("HALs store internals changed; fixed Contraband pricing wasn't applied.");
    };

    // HALs applies the global weapon discount while building this cache. Contraband prices are fixed gameplay values.
    private _commodities = ["", "commodities"] call FUNC(config);
    {
        private _commodity = _commodities get _x;
        [HALs_store_item_price, _commodity get "itemClass", _commodity get "personalPrice"] call HALs_store_fnc_hashSet;
    } forEach (["", "order"] call FUNC(config));
    ["update"] call HALs_store_fnc_main;

    ["stock", player, ""] remoteExecCall [QFUNC(request), SERVER_OWNER_ID];
}] call CBA_fnc_execNextFrame;
