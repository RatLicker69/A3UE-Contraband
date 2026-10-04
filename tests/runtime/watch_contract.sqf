// Server-only, non-destructive lifecycle watcher. Start before funding a test shipment.
if (!isServer) exitWith {diag_log "[ctb][TEST] FAIL watch_contract must run on the server"};
// Polling can miss same-frame transitions; accept only their forward transitive closure.
private _allowed = createHashMapFromArray [
    ["", ["GENERATING", "ACTIVE", "SUCCEEDED", "CLEANUP"]], ["GENERATING", ["ACTIVE", "SUCCEEDED", "CLEANUP", ""]],
    ["ACTIVE", ["SUCCEEDED", "CLEANUP", ""]], ["SUCCEEDED", ["CLEANUP", ""]], ["CLEANUP", [""]]
];
private _complete = false;
private _previous = "";
private _previousStage = "";
private _id = "";
private _marketConfig = ["", "market"] call ctb_fnc_config;
private _deadline = diag_tickTime + 7200;
while {!_complete && {diag_tickTime < _deadline}} do {
    private _contract = localNamespace getVariable ["ctb_contract", createHashMap];
    private _status = if (count _contract == 0) then {""} else {_contract getOrDefault ["status", ""]};
    private _stage = _contract getOrDefault ["stage", ""];
    if (_id == "" && {count _contract > 0}) then {_id = _contract getOrDefault ["id", ""]};
    if (_status != _previous) then {
        private _ok = _status in (_allowed getOrDefault [_previous, []]);
        diag_log format ["[ctb][TEST] %1 lifecycle contract=%2 %3 -> %4", ["FAIL", "PASS"] select _ok, _id, _previous, _status];
        if (_status == "ACTIVE") then {
            private _archetype = _contract getOrDefault ["archetype", ""];
            private _crates = _contract getOrDefault ["crates", []];
            private _supplier = _contract getOrDefault ["supplier", objNull];
            private _buyer = _contract getOrDefault ["buyer", objNull];
            private _relay = _contract getOrDefault ["relayContact", objNull];
            diag_log format ["[ctb][TEST] snapshot profile=%1 archetype=%2 major=%3 crates=%4 stage=%5 origin=%6 relay=%7 destination=%8 legs=%9 investment=%10 payout=%11 cargo=%12", _contract getOrDefault ["sourceProfile", ""], _archetype, _contract getOrDefault ["majorDeal", false], _contract getOrDefault ["crateCount", 0], _stage, _contract getOrDefault ["originId", ""], _contract getOrDefault ["relayId", ""], _contract getOrDefault ["destinationId", ""], _contract getOrDefault ["routeLegs", []], _contract getOrDefault ["cost", 0], _contract getOrDefault ["payout", 0], _crates apply {_x getVariable ["ctb_cargoId", ""]}];
            diag_log format ["[ctb][TEST] %1 archetype contacts", ["FAIL", "PASS"] select (
                !isNull _buyer
                && {(_archetype == "dead_drop") isEqualTo (isNull _supplier)}
                && {(_archetype == "relay") isEqualTo (!isNull _relay)}
            )];
            diag_log format ["[ctb][TEST] %1 original cargo identities", ["FAIL", "PASS"] select (
                count _crates == _contract getOrDefault ["crateCount", 0]
                && {count (_crates arrayIntersect _crates) == count _crates}
                && {_crates findIf {isNull _x || {typeOf _x != "CargoNet_01_box_F"} || {(_x getVariable ["ctb_cargoId", ""]) == ""}} == -1}
            )];
            private _contacts = [_buyer];
            if (!isNull _supplier) then {_contacts pushBack _supplier};
            if (!isNull _relay) then {_contacts pushBack _relay};
            diag_log format ["[ctb][TEST] %1 stationary relaxed contacts", ["FAIL", "PASS"] select (
                _contacts findIf {_x checkAIFeature "MOVE" || {behaviour _x != "CARELESS"} || {weapons _x isNotEqualTo []}} == -1
            )];
            diag_log format ["[ctb][TEST] %1 immutable trafficking snapshot", ["FAIL", "PASS"] select (
                _contract getOrDefault ["sourceProfile", ""] in ["local", "diverted", "synthetic", "imported"]
                && {_archetype in ["direct", "bulk", "dead_drop", "relay"]}
                && {count (_contract getOrDefault ["supplierPosition", []]) >= 2}
                && {count (_contract getOrDefault ["buyerPosition", []]) >= 2}
                && {count (_contract getOrDefault ["routeLegs", []]) == ([1, 2] select (_archetype == "relay"))}
                && {_contract getOrDefault ["baseRouteRisk", -1] >= 0 && {_contract getOrDefault ["baseRouteRisk", -1] <= 100}}
                && {_contract getOrDefault ["finalRisk", -1] >= 0 && {_contract getOrDefault ["finalRisk", -1] <= 100}}
                && {_contract getOrDefault ["routeExposure", -1] >= 0 && {_contract getOrDefault ["routeExposure", -1] <= 100}}
                && {_contract getOrDefault ["demandAtCreation", -1] >= _marketConfig get "minimum"}
                && {_contract getOrDefault ["demandAtCreation", -1] <= _marketConfig get "maximum"}
                && {_contract getOrDefault ["cost", 0] > 0 && {_contract getOrDefault ["payout", 0] > 0}}
            )];
        };
        _previous = _status;
        if (_status == "" && _id != "") then {_complete = true};
    };
    if (_stage != _previousStage) then {
        if (_status == "ACTIVE") then {
            private _stages = if (_contract getOrDefault ["archetype", ""] == "relay") then {["PICKUP", "RELAY", "DELIVERY"]} else {["PICKUP", "DELIVERY"]};
            private _index = _stages find _stage;
            private _oldIndex = _stages find _previousStage;
            diag_log format ["[ctb][TEST] %1 stage cannot regress", ["FAIL", "PASS"] select (_index >= 0 && _index >= _oldIndex)];
        };
        diag_log format ["[ctb][TEST] INFO contract=%1 stage %2 -> %3", _id, _previousStage, _stage];
        _previousStage = _stage;
    };
    sleep 0.25;
};
if (_id == "") then {diag_log "[ctb][TEST] FAIL lifecycle watcher saw no contract"};
if (!_complete && {diag_tickTime >= _deadline}) then {diag_log "[ctb][TEST] FAIL lifecycle watcher timed out"};
