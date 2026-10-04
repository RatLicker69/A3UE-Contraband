#include "../script_component.hpp"
/*
 * Author: Bobby
 * Builds Contraband command menus and installs object actions dispatched by the server.
 *
 * Arguments:
 * 0: Action target <OBJECT>
 * 1: Action kind <STRING> (default: "dealer")
 * 2: Contract identifier <STRING> (default: "")
 * 3: Offer display values <ARRAY> (default: [])
 *
 * Return Value:
 * None
 *
 * Example:
 * [player, "commander"] call FUNC(actions)
 *
 * Public: Yes
 */

#define COMMANDER_DISTANCE 8
#define ACTION_DISTANCE 4
#define ACTION_PRIORITY 1

if (!hasInterface || {isRemoteExecuted && {remoteExecutedOwner != SERVER_OWNER_ID}}) exitWith {};

params [
    ["_object", objNull, [objNull]],
    ["_kind", "dealer", [""]],
    ["_id", "", [""]],
    ["_details", [], [[]]]
];

if (!isRemoteExecuted && _kind != "commander") exitWith {};
if (isRemoteExecutedJIP && {!(_kind in ["buyer", "crate", "relay", "recovery"])}) exitWith {};
if (isNull _object) exitWith {};

if (_kind == "board") exitWith {
    if (_object != player || {count _details != 2}) exitWith {};
    _details params ["_ids", "_labels"];
    private _expression = format [
        "['inspect',player,'%%1'] remoteExecCall ['%1',%2]", QFUNC(request), SERVER_OWNER_ID
    ];
    [LLSTRING(OfferBoardTitle), QGVAR(offerBoardMenu), [_ids, _labels], "", _expression] call BIS_fnc_createMenu;
    closeDialog 0;
    showCommandingMenu format ["#USER:%1", QGVAR(offerBoardMenu)];
};

if (_kind == "offer") exitWith {
    if (_object != player || _id == "" || count _details != 15) exitWith {};
    _details params [
        "_commodity", "_profile", "_archetype", "_major", "_modifier", "_crateCount",
        "_cost", "_payout", "_risk", "_heat", "_minutes", "_route",
        "_supplierMaturity", "_distributorMaturity", "_exposure"
    ];
    [
        LLSTRING(ProjectName),
        format [
            LLSTRING(OfferDetails), _major, _commodity, _profile, _archetype, _modifier, _crateCount,
            _route, _supplierMaturity, _distributorMaturity, _exposure,
            _cost, A3A_faction_civ get "currencySymbol", _payout, _risk, _heat, _minutes
        ]
    ] call A3A_fnc_customHint;

    private _requestFunction = QFUNC(request);
    GVAR(offerMenu) = [
        [LLSTRING(OfferTitle), true],
        [
            LLSTRING(AcceptOffer), [2], "", -5,
            [["expression", format ["['accept',player,'%1'] remoteExecCall ['%2',%3]", _id, _requestFunction, SERVER_OWNER_ID]]],
            "1", "1"
        ],
        [
            LLSTRING(BackToOffers), [3], "", -5,
            [["expression", format ["['decline',player,'%1'] remoteExecCall ['%2',%3]", _id, _requestFunction, SERVER_OWNER_ID]]],
            "1", "1"
        ]
    ];
    closeDialog 0;
    showCommandingMenu format ["#USER:%1", QGVAR(offerMenu)];
};

// Build the same menus once, including if Petros opens before the client-init callback.
if (_kind == "commander" && {isNil QGVAR(commanderMenu)}) then {
    private _commodities = ["", "commodities"] call FUNC(config);
    private _order = ["", "order"] call FUNC(config);
    private _requestFunction = QFUNC(request);
    private _labels = _order apply {
        private _commodity = _commodities get _x;
        format [
            "%1 x%2 - %3", _commodity get "displayName",
            _commodity get "factionPackQuantity", _commodity get "factionPackPrice"
        ]
    };
    private _expression = format [
        "['faction',player,'%%1'] remoteExecCall ['%1',%2]", _requestFunction, SERVER_OWNER_ID
    ];
    [LLSTRING(FactionSupply), QGVAR(factionMenu), [_order, _labels], "", _expression] call BIS_fnc_createMenu;

    private _enabledVariable = QGVAR(enabled);
    GVAR(commanderMenu) = [
        [LLSTRING(ProjectName), true],
        [
            LLSTRING(EstablishContacts),
            [2],
            "",
            -5,
            [
                [
                    "expression",
                    format ["['establish',player,''] remoteExecCall ['%1',%2]", _requestFunction, SERVER_OWNER_ID]
                ]
            ],
            "1",
            format ["!(missionNamespace getVariable ['%1',false])", _enabledVariable]
        ],
        [
            LLSTRING(SmugglingContract),
            [3],
            "",
            -5,
            [["expression", format ["['smuggling',player,''] remoteExecCall ['%1',%2]", _requestFunction, SERVER_OWNER_ID]]],
            "1",
            format ["missionNamespace getVariable ['%1',false]", _enabledVariable]
        ],
        [
            LLSTRING(FactionSupply),
            [4],
            format ["#USER:%1_0", QGVAR(factionMenu)],
            -5,
            [],
            "1",
            format ["missionNamespace getVariable ['%1',false]", _enabledVariable]
        ],
        [
            LLSTRING(NetworkStatus),
            [5],
            "",
            -5,
            [
                [
                    "expression",
                    format ["['status',player,''] remoteExecCall ['%1',%2]", _requestFunction, SERVER_OWNER_ID]
                ]
            ],
            "1",
            format ["missionNamespace getVariable ['%1',false]", _enabledVariable]
        ]
    ];
};

if (_kind == "commander") exitWith {
    if (_object != player || {!(missionNamespace getVariable ["serverInitDone", false])}) exitWith {};
    if (
        !alive player
        || {lifeState player == "INCAPACITATED"}
        || {player getVariable ["incapacitated", false]}
        || {player getVariable ["ACE_isUnconscious", false]}
        || {side group player != teamPlayer}
        || {player getVariable ["owner", player] != player}
        || {!isNull objectParent player}
        || {!([player] call A3A_fnc_isMember || {player == theBoss})}
        || {isNull petros}
        || {!alive petros}
        || {leader group petros != petros}
        || {player distance petros > COMMANDER_DISTANCE}
    ) exitWith {};

    closeDialog 0;
    showCommandingMenu format ["#USER:%1", QGVAR(commanderMenu)];
};

{
    _object removeAction _x;
} forEach (_object getVariable [QGVAR(actions), []]);

private _actions = [];
switch (_kind) do {
    case "buyer": {
        _actions pushBack (_object addAction [
            LLSTRING(AttemptDelivery),
            {
                ["deliver", _this # 1, _this # 3] remoteExecCall [QFUNC(request), SERVER_OWNER_ID];
            },
            _id,
            ACTION_PRIORITY,
            true,
            true,
            "",
            "alive _target && {alive _this} && {side group _this == teamPlayer}",
            ACTION_DISTANCE
        ]);
    };
    case "crate": {
        _actions pushBack (_object addAction [
            LLSTRING(MoveShipment),
            A3A_fnc_carryItem,
            nil,
            ACTION_PRIORITY,
            true,
            true,
            "",
            "alive _target && {vehicle _this == _this} && {isNull attachedTo _target} && {isNull ropeAttachedTo _target} && {!(call A3A_fnc_isCarrying)}",
            ACTION_DISTANCE
        ]);
    };
    case "relay": {
        _actions pushBack (_object addAction [
            LLSTRING(TransferShipment),
            {
                ["relay", _this # 1, _this # 3] remoteExecCall [QFUNC(request), SERVER_OWNER_ID];
            },
            _id,
            ACTION_PRIORITY,
            true,
            true,
            "",
            "alive _target && {alive _this} && {side group _this == teamPlayer}",
            ACTION_DISTANCE
        ]);
    };
    case "recovery": {
        _actions pushBack (_object addAction [
            LLSTRING(RecoverStash),
            {
                ["recover", _this # 1, _this # 3] remoteExecCall [QFUNC(request), SERVER_OWNER_ID];
            },
            _id,
            ACTION_PRIORITY,
            true,
            true,
            "",
            "alive _target && {alive _this} && {side group _this == teamPlayer}",
            ACTION_DISTANCE
        ]);
    };
};

_object setVariable [QGVAR(actions), _actions];
