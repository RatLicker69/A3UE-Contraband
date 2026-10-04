#include "../script_component.hpp"
/*
 * Author: Bobby
 * Registers client ACE actions, modifiers, and respawn cleanup once.
 *
 * Arguments:
 * None
 *
 * Return Value:
 * None
 *
 * Example:
 * [] call FUNC(initClient)
 *
 * Public: No
 */

if (!hasInterface || {isRemoteExecuted} || {localNamespace getVariable [QGVAR(clientInitialized), false]}) exitWith {};
localNamespace setVariable [QGVAR(clientInitialized), true];

["ace_interact_menu_newControllableObject", {
    params ["_type"];
    if !(_type isKindOf "CAManBase") exitWith {};

    private _condition = {
        params ["_target", "_player"];
        if !([_player, _target, []] call ace_common_fnc_canInteractWith) exitWith {false};

        private _commodities = ["", "commodities"] call FUNC(config);
        (["", "order"] call FUNC(config)) findIf {
            [_player, (_commodities get _x) get "itemClass"] call ace_common_fnc_hasItem
        } != -1
    };

    private _insertChildren = {
        params ["_target", "_player"];
        private _children = [];
        private _commodities = ["", "commodities"] call FUNC(config);

        {
            private _commodity = _commodities get _x;
            private _itemClass = _commodity get "itemClass";
            if ([_player, _itemClass] call ace_common_fnc_hasItem) then {
                private _statement = {
                    params ["_target", "_player", "_params"];

                    ["use", _player, _params # 0] remoteExecCall [QFUNC(request), SERVER_OWNER_ID];
                };
                private _childCondition = {
                    params ["_target", "_player", "_params"];
                    [_player, _params # 1] call ace_common_fnc_hasItem
                };
                private _icon = getText (configFile >> "CfgWeapons" >> _itemClass >> "picture");
                private _action = [
                    format ["%1_Use_%2", QUOTE(PREFIX), _x],
                    format [LLSTRING(Use), _commodity get "displayName"],
                    _icon,
                    _statement,
                    _childCondition,
                    {},
                    [_x, _itemClass]
                ] call ace_interact_menu_fnc_createAction;
                _children pushBack [_action, [], _target];
            };
        } forEach (["", "order"] call FUNC(config));

        _children
    };

    private _action = [
        QGVAR(Substances),
        LLSTRING(Substances),
        QPATHTOF(data\ui\drug_packet_ca.paa),
        {},
        _condition,
        _insertChildren
    ] call ace_interact_menu_fnc_createAction;

    [_type, 1, ["ACE_SelfActions"], _action] call ace_interact_menu_fnc_addActionToClass;
}] call CBA_fnc_addEventHandler;

// ponytail: ACE 3.19.3 basic analgesia has no separate source API. Its vitals event and
// 1800-second fade let us retain only our unchanged contribution; replace with a source API.
["ace_medical_handleUnitVitals", {
    params ["_unit", "_deltaT"];
    private _context = _unit getVariable [QGVAR(drugContext), createHashMap];
    if (count _context == 0 || {_unit != player} || {_context getOrDefault ["basicPainSuppress", 0] <= 0}) exitWith {};
    private _current = _unit getVariable ["ace_medical_painSuppress", 0];
    private _expected = 0 max ((_context getOrDefault ["basicPainApplied", 0]) - _deltaT / 1800);
    private _contribution = if (_current == _expected) then {
        0 max ((_context getOrDefault ["basicPainContribution", 0]) - _deltaT / 1800)
    } else {0};
    _context set ["basicPainContribution", _contribution];
    _context set ["basicPainApplied", _current];
}] call CBA_fnc_addEventHandler;

[{
    if (localNamespace getVariable [QGVAR(clientModifiersRegistered), false]) exitWith {};
    localNamespace setVariable [QGVAR(clientModifiersRegistered), true];
    // ACE owns final sway calculation. Register one public multiplier source and vary only its value.
    if (!isNil "ace_common_fnc_addSwayFactor") then {
        private _registered = [
            "multiplier",
            {
                if (isNull player) exitWith {1};
                player getVariable [QGVAR(swayMultiplier), 1]
            },
            QGVAR(drug)
        ] call ace_common_fnc_addSwayFactor;
        localNamespace setVariable [QGVAR(aceSwayRegistered), _registered];
    };

    if (!isNil "ace_advanced_fatigue_fnc_addDutyFactor") then {
        // ponytail: ACE 3.19.3 duty-factor registration is private. Replace when ACE exposes a supported per-unit fatigue modifier API
        [QGVAR(drug), {
            _this getVariable [QGVAR(afDutyFactor), 1]
        }] call ace_advanced_fatigue_fnc_addDutyFactor;
        localNamespace setVariable [QGVAR(aceFatigueDutyRegistered), true];
    };

    addMissionEventHandler ["EntityRespawned", {
        params ["_newEntity", "_oldEntity"];
        if (_newEntity != player) exitWith {};

        private _coefficients = _oldEntity getVariable [QGVAR(drugCoefficients), []];
        private _context = _oldEntity getVariable [QGVAR(drugContext), createHashMap];
        if (count _context > 0) then {[_context] call FUNC(restoreDrugEffect)};
        _oldEntity setVariable [QGVAR(drugToken), (_oldEntity getVariable [QGVAR(drugToken), 0]) + 1];
        _oldEntity setVariable [QGVAR(drugState), "", true];
        _oldEntity setVariable [QGVAR(swayMultiplier), 1];
        _oldEntity setVariable [QGVAR(afDutyFactor), 1];
        _oldEntity setVariable [QGVAR(drugContext), nil];
        _oldEntity setVariable [QGVAR(drugCoefficients), nil];
        _newEntity setVariable [QGVAR(drugContext), nil];
        _newEntity setVariable [QGVAR(swayMultiplier), 1];
        _newEntity setVariable [QGVAR(afDutyFactor), 1];

        if (count _coefficients == 4) then {
            if (
                _coefficients # COEFFICIENT_APPLIED_AIM_INDEX >= 0
                && {getCustomAimCoef _newEntity == _coefficients # COEFFICIENT_APPLIED_AIM_INDEX}
            ) then {
                _newEntity setCustomAimCoef (_coefficients # COEFFICIENT_BASE_AIM_INDEX);
            };
            if (
                !(missionNamespace getVariable ["ace_advanced_fatigue_enabled", false])
                && {_coefficients # COEFFICIENT_APPLIED_ANIM_INDEX >= 0}
                && {getAnimSpeedCoef _newEntity == _coefficients # COEFFICIENT_APPLIED_ANIM_INDEX}
            ) then {
                _newEntity setAnimSpeedCoef (_coefficients # COEFFICIENT_BASE_ANIM_INDEX);
            };
        };

        _newEntity setVariable [QGVAR(drugCoefficients), nil];
        _newEntity setVariable [QGVAR(drugState), "", true];
    }];
}] call A3A_fnc_onClientInitDone;
