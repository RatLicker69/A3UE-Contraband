#include "../script_component.hpp"
/*
 * Author: Bobby
 * Validates and funds one offer from the shared server-owned board.
 *
 * Arguments:
 * 0: Offer identifier <STRING>
 * 1: Remote owner ID <NUMBER>
 * 2: Reply callback <CODE>
 * 3: Logging callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * ["ctb_offer_1", clientOwner, {}, {}] call FUNC(acceptOffer)
 *
 * Public: No
 */

if (!isServer || {isRemoteExecuted}) exitWith {};

params [
    ["_id", "", [""]],
    ["_sender", 0, [0]],
    ["_reply", {}, [{}]],
    ["_log", {}, [{}]]
];

private _board = localNamespace getVariable [QGVAR(offerBoard), createHashMap];
private _offers = _board getOrDefault ["offers", []];
private _index = _offers findIf {_x getOrDefault ["id", ""] == _id};
if (serverTime >= (_board getOrDefault ["expires", 0]) || {_index == -1}) exitWith {
    localNamespace setVariable [QGVAR(offerBoard), nil];
    LLSTRING(OfferUnavailable) call _reply;
};
if (
    QUOTE(PREFIX) in A3A_activeTasks
    || {!isNil {localNamespace getVariable QGVAR(contract)}}
    || {!isNil {localNamespace getVariable QGVAR(incident)}}
) exitWith {
    localNamespace setVariable [QGVAR(offerBoard), nil];
    LLSTRING(ShipmentAlreadyActive) call _reply;
};
if (savingServer || resourcesIsChanging) exitWith {
    LLSTRING(TreasuryBusy) call _reply;
};

private _offer = _offers # _index;
private _archetypeId = _offer getOrDefault ["archetype", ""];
private _cost = _offer getOrDefault ["cost", 0];
private _payout = _offer getOrDefault ["payout", 0];
private _valid = _cost isEqualType 0 && {finite _cost && _cost > 0} && {_cost == floor _cost}
    && {_payout isEqualType 0 && {finite _payout && _payout >= _cost} && {_payout == floor _payout}}
    && {([_offer getOrDefault ["originId", ""]] call FUNC(locationState)) # 0}
    && {([_offer getOrDefault ["destinationId", ""]] call FUNC(locationState)) # 0}
    && {
        _archetypeId != "relay" || {
            (_offer getOrDefault ["relayId", ""]) != ""
            && {count (_offer getOrDefault ["relayPosition", []]) >= 2}
            && {([_offer get "relayId"] call FUNC(locationState)) # 0}
        }
    };
if (!_valid) exitWith {
    localNamespace setVariable [QGVAR(offerBoard), nil];
    ERROR("Invalid server offer rejected.");
    LLSTRING(OfferUnavailable) call _reply;
};

if ((server getVariable ["resourcesFIA", 0]) < _cost) exitWith {
    format [LLSTRING(ShipmentNeeds), _cost, A3A_faction_civ get "currencySymbol"] call _reply;
};

private _taskId = format ["%1_%2", QUOTE(PREFIX), A3A_taskCount toFixed 0];
private _contract = createHashMapFromArray ((keys _offer) apply {[_x, _offer get _x]});
_contract set ["id", _taskId];
_contract set ["status", CONTRACT_STATUS_GENERATING];
_contract set ["requester", _sender];

[_taskId, QUOTE(PREFIX), "CREATED"] call A3A_fnc_taskUpdate;
localNamespace setVariable [QGVAR(contract), _contract];
localNamespace setVariable [QGVAR(offerBoard), nil];
private _escrow = [_taskId, _cost];
localNamespace setVariable [QGVAR(escrow), _escrow];
[QGVAR(escrow), +_escrow] call A3A_fnc_setStatVariable;
[0, -_cost] call A3A_fnc_resourcesFIA;
[] call A3A_fnc_saveLoop;
format ["offer accepted contract=%1 commodity=%2 cost=%3 payout=%4", _taskId, _contract get "commodityId", _cost, _contract get "payout"] call _log;
format [
    LLSTRING(FundedShipment), _contract get "commodityName", _cost,
    A3A_faction_civ get "currencySymbol", _contract get "payout"
] call _reply;

[{
    params ["_contract"];
    [_contract] call FUNC(shipment);
    private _current = localNamespace getVariable [QGVAR(contract), createHashMap];
    if (
        _contract isEqualRef _current
        && {(_contract get "id") == (_current getOrDefault ["id", ""])}
        && {_current getOrDefault ["status", ""] == CONTRACT_STATUS_GENERATING}
    ) then {
        _current set ["failureReason", "generation worker exited before completion"];
        [_current] call FUNC(cleanup);
    };
}, [_contract]] call CBA_fnc_execNextFrame;
