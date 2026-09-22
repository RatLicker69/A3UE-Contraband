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
    [{
        isNil {
            private _target = A3A_saveTarget;
            private _startType = A3A_saveData get "startType";
            if (_startType == "copy") then {
                A3A_saveTarget = [A3A_saveData get "serverID", A3A_saveData get "gameID", worldName];
            };

            private _order = ["", "order"] call FUNC(config);
            private _commodities = ["", "commodities"] call FUNC(config);
            private _marketConfig = ["", "market"] call FUNC(config);
            private _defaultState = [false, 0, 0]; private _defaultMarket = _order apply {_marketConfig get "neutral"}; private _defaultStock = _order apply {(_commodities get _x) get "networkStockStart"};
            private _state = if (_startType == "new") then {
                +_defaultState
            } else {
                [QGVAR(state)] call A3A_fnc_returnSavedStat
            };
            private _market = if (_startType == "new") then {+_defaultMarket} else {
                [QGVAR(market)] call A3A_fnc_returnSavedStat
            };
            private _stock = if (_startType == "new") then {+_defaultStock} else {
                [QGVAR(stock)] call A3A_fnc_returnSavedStat
            };
            private _network = if (_startType == "new") then {[]} else {[QGVAR(network)] call A3A_fnc_returnSavedStat}; private _routes = if (_startType == "new") then {[]} else {[QGVAR(routeExposure)] call A3A_fnc_returnSavedStat};
            A3A_saveTarget = _target;
            private _escrow = if (_startType in ["new", "copy"]) then {
                []
            } else {
                [QGVAR(escrow)] call A3A_fnc_returnSavedStat
            };

            if (isNil "_state") then {
                _state = +_defaultState;
            };
            if !(
                _state isEqualType []
                && {count _state in [LEGACY_STATE_FIELD_COUNT, STATE_FIELD_COUNT]}
                && {_state # STATE_ENABLED_INDEX isEqualType true}
                && {
                    _state # STATE_REPUTATION_INDEX isEqualType 0
                    && {finite (_state # STATE_REPUTATION_INDEX)}
                    && {_state # STATE_REPUTATION_INDEX >= 0}
                    && {_state # STATE_REPUTATION_INDEX <= 100}
                    && {_state # STATE_REPUTATION_INDEX == floor (_state # STATE_REPUTATION_INDEX)}
                }
                && {_state # STATE_ENABLED_INDEX || {_state # STATE_REPUTATION_INDEX == 0}}
                && {
                    count _state == LEGACY_STATE_FIELD_COUNT
                    || {
                        _state # STATE_HEAT_INDEX isEqualType 0
                        && {finite (_state # STATE_HEAT_INDEX)}
                        && {_state # STATE_HEAT_INDEX >= 0}
                        && {_state # STATE_HEAT_INDEX <= 100}
                        && {_state # STATE_HEAT_INDEX == floor (_state # STATE_HEAT_INDEX)}
                    }
                }
            ) exitWith {
                ERROR("Invalid saved Contraband state; addon disabled and saved value preserved.");
                missionNamespace setVariable [QGVAR(error), LLSTRING(InvalidSavedState), true];
                missionNamespace setVariable [QGVAR(enabled), false, true];
            };

            if (count _state == LEGACY_STATE_FIELD_COUNT) then {
                _state pushBack 0;
            };

            localNamespace setVariable [QGVAR(state), +_state];
            [QGVAR(state), +_state] call A3A_fnc_setStatVariable;
            missionNamespace setVariable [QGVAR(enabled), _state # STATE_ENABLED_INDEX, true];

            if (isNil "_market") then {_market = +_defaultMarket};
            private _validMarket = _market isEqualType [] && {count _market == count _order} && {
                _market findIf {!(_x isEqualType 0) || {!finite _x}} == -1
            };
            if (_validMarket) then {
                _market = _market apply {
                    round ((_marketConfig get "minimum") max (_x min (_marketConfig get "maximum")))
                };
            } else {
                WARNING("Invalid saved Contraband market; neutral demand restored.");
                _market = +_defaultMarket;
            };
            localNamespace setVariable [QGVAR(market), +_market];
            [QGVAR(market), +_market] call A3A_fnc_setStatVariable;

            if (isNil "_stock") then {_stock = +_defaultStock};
            private _validStock = _stock isEqualType [] && {count _stock == count _order} && {
                _stock findIf {!(_x isEqualType 0) || {!finite _x}} == -1
            };
            if (_validStock) then {
                {
                    _stock set [
                        _forEachIndex,
                        round (0 max (_x min ((_commodities get (_order # _forEachIndex)) get "networkStockMax")))
                    ];
                } forEach _stock;
            } else {
                WARNING("Invalid saved Contraband stock; configured starting stock restored.");
                _stock = +_defaultStock;
            };
            localNamespace setVariable [QGVAR(stock), +_stock];
            [QGVAR(stock), +_stock] call A3A_fnc_setStatVariable;

            if (isNil "_network" || {!(_network isEqualType [])}) then {_network = []}; if (isNil "_routes" || {!(_routes isEqualType [])}) then {_routes = []};
            private _networkState = [_network, _routes] call FUNC(validateNetworkState); _network = _networkState # 0; _routes = _networkState # 1;
            localNamespace setVariable [QGVAR(network), +_network]; [QGVAR(network), +_network] call A3A_fnc_setStatVariable; localNamespace setVariable [QGVAR(routeExposure), +_routes]; [QGVAR(routeExposure), +_routes] call A3A_fnc_setStatVariable;

            if (isNil "_escrow") then {
                _escrow = [];
            };
            private _networkConfig = ["", "network"] call FUNC(config); private _benefit = _networkConfig get "exposedBenefitMultiplier"; private _generic = _networkConfig get "genericChannelBenefitMultiplier";
            private _discounts = [0];
            {private _discount = _networkConfig get _x; {_discounts pushBackUnique (_discount * _x)} forEach [1, _benefit, _generic, _benefit * _generic]} forEach ["establishedInvestmentDiscount", "entrenchedInvestmentDiscount"];
            private _archetypes = ["", "archetypes"] call FUNC(config); private _majorInvestment = (["", "majorDeals"] call FUNC(config)) get "investmentMultiplier";
            private _validCosts = [];
            {private _price = (_commodities get _x) get "smugglingBuyPrice"; {private _archetype = _archetypes get _x; private _investment = _archetype get "investmentMultiplier"; private _scales = [[1], [1, 1 + (_archetype getOrDefault ["additionalCrateScale", 0])]] select (_x == "bulk"); {private _discount = _x; {private _scale = _x; {_validCosts pushBackUnique (round (_price * (1 - _discount) * _investment * _scale * _x))} forEach [1, _majorInvestment]} forEach _scales} forEach _discounts} forEach keys _archetypes} forEach _order;
            private _validEscrow = _escrow isEqualType [] && {
                _escrow isEqualTo [] || {
                    count _escrow == 2
                    && {_escrow # 0 isEqualType ""}
                    && {_escrow # 0 find format ["%1_", QUOTE(PREFIX)] == 0}
                    && {_escrow # 1 isEqualType 0}
                    && {finite (_escrow # 1)}
                    && {_escrow # 1 > 0}
                    && {_escrow # 1 == floor (_escrow # 1)}
                    && {_escrow # 1 in _validCosts}
                }
            };
            if (_validEscrow) then {
                localNamespace setVariable [QGVAR(escrow), +_escrow];
                if (_startType in ["new", "copy"]) then {
                    [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
                };
                if (!(_startType in ["new", "copy"]) && {count _escrow == 2}) then {
                    [0, _escrow # 1] call A3A_fnc_resourcesFIA;
                    localNamespace setVariable [QGVAR(escrow), []];
                    [QGVAR(escrow), []] call A3A_fnc_setStatVariable;
                    [] call A3A_fnc_saveLoop;
                    INFO_2("Recovered unresolved escrow contract=%1 amount=%2",_escrow # 0,_escrow # 1);
                };
            } else {
                ERROR("Invalid saved Contraband escrow; value preserved and no refund issued.");
                localNamespace setVariable [QGVAR(escrow), []];
            };

            private _heat = ["", "heat"] call FUNC(config);
            [FUNC(decayHeat), [], _heat get "decayInterval"] call CBA_fnc_waitAndExecute;
            [FUNC(recoverMarket), [], _marketConfig get "recoveryInterval"] call CBA_fnc_waitAndExecute;
            [FUNC(syncStock), [true], (["", "networkStock"] call FUNC(config)) get "syncInterval"] call CBA_fnc_waitAndExecute;
            private _incidents = ["", "incidents"] call FUNC(config); localNamespace setVariable [QGVAR(incidentCooldownUntil), serverTime + (_incidents get "cooldown")];
            localNamespace setVariable [QGVAR(nextExposureDecay), serverTime + ((["", "routeExposure"] call FUNC(config)) get "decayInterval")]; [FUNC(networkMaintenance), [], _incidents get "checkInterval"] call CBA_fnc_waitAndExecute;
        };
    }] call A3A_fnc_onServerInitDone;
};

if (hasInterface) then {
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

    [{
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
            // ponytail: relies on ACE private/internal API, replace when ACE exposes a supported per-unit fatigue modifier API
            [QGVAR(drug), {
                _this getVariable [QGVAR(afDutyFactor), 1]
            }] call ace_advanced_fatigue_fnc_addDutyFactor;
            localNamespace setVariable [QGVAR(aceFatigueDutyRegistered), true];
        };

        addMissionEventHandler ["EntityRespawned", {
            params ["_newEntity", "_oldEntity"];
            if (_newEntity != player) exitWith {};

            _oldEntity setVariable [QGVAR(drugToken), (_oldEntity getVariable [QGVAR(drugToken), 0]) + 1];
            _oldEntity setVariable [QGVAR(drugState), "", true];
            _newEntity setVariable [QGVAR(swayMultiplier), 1];
            _newEntity setVariable [QGVAR(afDutyFactor), 1];

            private _coefficients = _oldEntity getVariable [QGVAR(drugCoefficients), []];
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
};
