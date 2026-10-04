#include "../script_component.hpp"
/*
 * Author: Bobby
 * Initializes persistent server state and client-side ACE integration.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(init)
 *
 * Public: No
 */

if (isRemoteExecuted || {!isClass (missionConfigFile >> "A3A")}) exitWith {};
if (localNamespace getVariable [QGVAR(initRegistered), false]) exitWith {};

localNamespace setVariable [QGVAR(initRegistered), true];

if (isServer) then {
    [FUNC(initServer)] call A3A_fnc_onServerInitDone;
};
if (hasInterface) then {[] call FUNC(initClient)};
