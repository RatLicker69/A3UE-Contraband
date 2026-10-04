#include "../script_component.hpp"
/*
 * Author: Bobby
 * Rejects saved escrow that cannot describe an original funded contract.
 *
 * Arguments:
 * 0: Saved escrow <ANY>
 *
 * Return Value:
 * Valid empty value or contract/cost receipt <BOOLEAN>
 *
 * Example:
 * [["ctb_1", 1800]] call FUNC(validateEscrow)
 *
 * Public: No
 */

params ["_escrow"];
private _order = ["", "order"] call FUNC(config);
private _commodities = ["", "commodities"] call FUNC(config);
private _validId = {
    params ["_id"];
    private _parts = _id splitString "_";
    if (count _parts != 2 || {_parts # 0 != QUOTE(PREFIX)}) exitWith {false};
    private _number = parseNumber (_parts # 1);
    finite _number && _number >= 0 && {_id == format ["%1_%2", QUOTE(PREFIX), _number toFixed 0]}
};
private _networkConfig = ["", "network"] call FUNC(config);
private _benefit = _networkConfig get "exposedBenefitMultiplier";
private _generic = _networkConfig get "genericChannelBenefitMultiplier";
private _discounts = [0];
{
    private _discount = _networkConfig get _x;
    {_discounts pushBackUnique (_discount * _x)} forEach [1, _benefit, _generic, _benefit * _generic];
} forEach ["establishedInvestmentDiscount", "entrenchedInvestmentDiscount"];
private _archetypes = ["", "archetypes"] call FUNC(config);
private _majorInvestment = (["", "majorDeals"] call FUNC(config)) get "investmentMultiplier";
private _validCosts = [];
{
    private _price = (_commodities get _x) get "smugglingBuyPrice";
    {
        private _archetypeId = _x;
        private _archetype = _archetypes get _x;
        private _minimum = _archetype get "crateMinimum";
        for "_count" from _minimum to (_archetype get "crateMaximum") do {
            private _scale = 1 + (_count - _minimum) * (_archetype getOrDefault ["additionalCrateScale", 0]);
            {
                private _discounted = _price * (1 - _x) * (_archetype get "investmentMultiplier") * _scale;
                _validCosts pushBackUnique round _discounted;
                if (_archetypeId in ["bulk", "relay"]) then {_validCosts pushBackUnique round (_discounted * _majorInvestment)};
            } forEach _discounts;
        };
    } forEach keys _archetypes;
} forEach _order;
private _valid = _escrow isEqualType [] && {
    _escrow isEqualTo [] || {
        count _escrow == 2
        && {_escrow # 0 isEqualType ""}
        && {[_escrow # 0] call _validId}
        && {_escrow # 1 isEqualType 0}
        && {finite (_escrow # 1)}
        && {_escrow # 1 > 0}
        && {_escrow # 1 == floor (_escrow # 1)}
        && {_escrow # 1 in _validCosts}
    }
};
_valid
