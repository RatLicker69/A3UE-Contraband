#include "../script_component.hpp"
/*
 * Author: Bobby
 * Validates and funds one offer from the shared server-owned board.
 *
 * Arguments:
 * 0: Requesting player <OBJECT>
 * 1: Offer identifier <STRING>
 * 2: Remote owner ID <NUMBER>
 * 3: Reply callback <CODE>
 * 4: Logging callback <CODE>
 *
 * Return Value:
 * None
 *
 * Example:
 * [player, "ctb_offer_1", clientOwner, {}, {}] call FUNC(acceptOffer)
 *
 * Public: No
 */

params [
    ["_player", objNull, [objNull]],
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
private _tier = [_offer getOrDefault ["tier", ""]] call FUNC(config);
private _modifiers = ["", "modifiers"] call FUNC(config);
private _modifier = _modifiers getOrDefault [_offer getOrDefault ["modifier", ""], createHashMap];
private _commodityId = _offer getOrDefault ["commodityId", ""];
private _commodity = [_commodityId, "commodity"] call FUNC(config);
private _valid = count _tier > 0
    && {count _commodity > 0}
    && {_offer getOrDefault ["cost", 0] > 0}
    && {_offer getOrDefault ["payout", 0] > 0}
    && {_offer getOrDefault ["duration", 0] > 0}
    && {count _modifier > 0}
    && {count (_offer getOrDefault ["supplierPosition", []]) >= 2}
    && {count (_offer getOrDefault ["buyerPosition", []]) >= 2}
    && {_offer getOrDefault ["occupiedSites", []] isEqualType []}
    && {([_offer getOrDefault ["originId", ""]] call FUNC(locationState)) # 0}
    && {([_offer getOrDefault ["destinationId", ""]] call FUNC(locationState)) # 0};
if (!_valid) exitWith {
    localNamespace setVariable [QGVAR(offerBoard), nil];
    ERROR("Invalid server offer rejected.");
    LLSTRING(OfferUnavailable) call _reply;
};

private _cost = _offer get "cost";
if ((server getVariable ["resourcesFIA", 0]) < _cost) exitWith {
    format [LLSTRING(ShipmentNeeds), _cost, A3A_faction_civ get "currencySymbol"] call _reply;
};

private _taskId = format ["%1_%2", QUOTE(PREFIX), A3A_taskCount];
private _contract = createHashMapFromArray [
    ["id", _taskId], ["status", CONTRACT_STATUS_GENERATING], ["tier", _offer get "tier"],
    ["tierName", _offer get "tierName"], ["commodityId", _commodityId],
    ["commodityName", _offer get "commodityName"], ["cost", _cost], ["payout", _offer get "payout"],
    ["heatAtCreation", _offer get "heatAtCreation"], ["reputationAtCreation", _offer get "reputationAtCreation"],
    ["demandAtCreation", _offer get "demandAtCreation"], ["stockAtCreation", _offer get "stockAtCreation"],
    ["baseRouteRisk", _offer get "baseRouteRisk"], ["finalRisk", _offer get "finalRisk"],
    ["routeExposure", _offer get "routeExposure"], ["exposurePressure", _offer get "exposurePressure"],
    ["supplierPosition", _offer get "supplierPosition"], ["buyerPosition", _offer get "buyerPosition"],
    ["originId", _offer get "originId"], ["destinationId", _offer get "destinationId"],
    ["originName", _offer get "originName"], ["destinationName", _offer get "destinationName"],
    ["supplierLevel", _offer get "supplierLevel"], ["distributorLevel", _offer get "distributorLevel"],
    ["originExposed", _offer get "originExposed"], ["destinationExposed", _offer get "destinationExposed"],
    ["stockBonus", _offer get "stockBonus"],
    ["occupiedSites", _offer get "occupiedSites"], ["modifier", _offer get "modifier"],
    ["modifierName", _offer get "modifierName"], ["heatMultiplier", _offer get "heatMultiplier"],
    ["fragileDamage", _offer get "fragileDamage"], ["duration", _offer get "duration"],
    ["reputationReward", _offer get "reputationReward"], ["reputationPenalty", _offer get "reputationPenalty"],
    ["requester", _sender]
];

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
        (_contract get "id") == (_current getOrDefault ["id", ""])
        && {_current getOrDefault ["status", ""] == CONTRACT_STATUS_GENERATING}
    ) then {
        _current set ["failureReason", "generation worker exited before completion"];
        [_current] call FUNC(cleanup);
    };
}, [_contract]] call CBA_fnc_execNextFrame;
