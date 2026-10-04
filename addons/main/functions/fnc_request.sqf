#include "../script_component.hpp"
/*
 * Author: Bobby
 * Validates and executes the only client-to-server Contraband request entry point.
 *
 * Arguments:
 * 0: Operation <STRING>
 * 1: Requesting player <OBJECT>
 * 2: Commodity or contract identifier <STRING>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["status", player, ""] remoteExecCall [QFUNC(request), SERVER_OWNER_ID]
 *
 * Public: Yes
 */

if (!isServer || {!isRemoteExecuted} || {isRemoteExecutedJIP}) exitWith {};
if !(_this isEqualType [] && {count _this == 3}) exitWith {};
if !(params [["_operation", "", [""]], ["_player", objNull, [objNull]], ["_id", "", [""]]]) exitWith {};
if !(_operation in ["establish", "faction", "smuggling", "inspect", "accept", "decline", "deliver", "relay", "recover", "status", "use", "stock"]) exitWith {};

// Antistasi missions allow all remote functions. Dispatch locally so every worker
// can reject direct remote execution, including server-directed spoofed helpers.
[FUNC(handleRequest), [_operation, _player, _id, remoteExecutedOwner]] call CBA_fnc_execNextFrame;
