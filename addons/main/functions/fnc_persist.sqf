#include "..\script_component.hpp"
// Server only: keep a per-campaign backup of the contraband state and restore it on load.
if (!isServer || {!isClass (missionConfigFile >> "A3A")}) exitWith {};

[{
    [
        { !isNil {localNamespace getVariable QGVAR(state)} },
        {
            private _key = "ctbfix_" + str A3A_saveTarget;
            private _backup = profileNamespace getVariable [_key, []];
            private _loaded = localNamespace getVariable QGVAR(state);
            diag_log format ["[ctb persist] loaded=%1 backup=%2 key=%3", _loaded, _backup, _key];

            if (count _backup == 2 && {!(_backup isEqualTo _loaded)}) then {
                localNamespace setVariable [QGVAR(state), +_backup];
                [QGVAR(state), +_backup] call A3A_fnc_setStatVariable;
                missionNamespace setVariable [QGVAR(enabled), _backup # STATE_ENABLED_INDEX, true];
            };

            [{
                params ["_key"];
                private _state = localNamespace getVariable [QGVAR(state), []];
                if (count _state == 2 && {!(_state isEqualTo (profileNamespace getVariable [_key, []]))}) then {
                    profileNamespace setVariable [_key, +_state];
                    saveProfileNamespace;
                };
            }, 5, _key] call CBA_fnc_addPerFrameHandler;
        }
    ] call CBA_fnc_waitUntilAndExecute;
}] call A3A_fnc_onServerInitDone;
