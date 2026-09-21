// Server-only, non-destructive lifecycle watcher. Start before funding a test shipment.
if (!isServer) exitWith { diag_log "[ctb][TEST] FAIL watch_contract must run on the server" };
private _allowed = createHashMapFromArray [
    ["", ["GENERATING"]],
    ["GENERATING", ["ACTIVE", "CLEANUP"]],
    ["ACTIVE", ["SUCCEEDED", "CLEANUP"]],
    ["SUCCEEDED", ["CLEANUP"]],
    ["CLEANUP", [""]]
];
private _previous = "";
private _id = "";
private _marketConfig = ["", "market"] call ctb_fnc_config;
private _deadline = diag_tickTime + 7200;
while {diag_tickTime < _deadline} do {
    private _contract = localNamespace getVariable ["ctb_contract", createHashMap];
    private _status = if (count _contract == 0) then {""} else {_contract getOrDefault ["status", ""]};
    if (_id == "" && {count _contract > 0}) then { _id = _contract getOrDefault ["id", ""] };
    if (_status != _previous) then {
        private _ok = _status in (_allowed getOrDefault [_previous, []]);
        diag_log format [
            "[ctb][TEST] %1 lifecycle contract=%2 %3 -> %4",
            ["FAIL", "PASS"] select _ok,
            _id,
            _previous,
            _status
        ];
        if (_status == "ACTIVE") then {
            private _supplier = _contract getOrDefault ["supplier", objNull];
            private _buyer = _contract getOrDefault ["buyer", objNull];
            private _crate = _contract getOrDefault ["crate", objNull];
            diag_log format [
                "[ctb][TEST] %1 shipment objects",
                ["FAIL", "PASS"] select (!isNull _supplier && {!isNull _buyer} && {!isNull _crate})
            ];
            diag_log format [
                "[ctb][TEST] %1 civilian cargo class",
                ["FAIL", "PASS"] select (typeOf _crate == "CargoNet_01_box_F")
            ];
            diag_log format ["[ctb][TEST] %1 stationary relaxed contacts", ["FAIL", "PASS"] select (
                !(_supplier checkAIFeature "MOVE") && {!(_buyer checkAIFeature "MOVE")}
                && {behaviour _supplier == "CARELESS"} && {behaviour _buyer == "CARELESS"}
                && {weapons _supplier isEqualTo []} && {weapons _buyer isEqualTo []}
            )];
            diag_log format [
                "[ctb][TEST] %1 supplier task destination",
                ["FAIL", "PASS"] select ((_id call BIS_fnc_taskDestination) distance2D _supplier < 2)
            ];
            diag_log format ["[ctb][TEST] %1 route snapshot", ["FAIL", "PASS"] select (
                count (_contract getOrDefault ["supplierPosition", []]) >= 2
                && {count (_contract getOrDefault ["buyerPosition", []]) >= 2}
                && {_contract getOrDefault ["baseRouteRisk", -1] >= 0}
                && {_contract getOrDefault ["baseRouteRisk", -1] <= 100}
                && {_contract getOrDefault ["finalRisk", -1] >= 0}
                && {_contract getOrDefault ["finalRisk", -1] <= 100}
                && {_contract getOrDefault ["originId", ""] != ""}
                && {_contract getOrDefault ["destinationId", ""] != ""}
                && {_contract getOrDefault ["originName", ""] != ""}
                && {_contract getOrDefault ["destinationName", ""] != ""}
                && {_contract getOrDefault ["routeExposure", -1] >= 0}
                && {_contract getOrDefault ["routeExposure", -1] <= 100}
                && {_contract getOrDefault ["heatAtCreation", -1] >= 0}
                && {_contract getOrDefault ["heatAtCreation", -1] <= 100}
                && {_contract getOrDefault ["demandAtCreation", -1] >= _marketConfig get "minimum"}
                && {_contract getOrDefault ["demandAtCreation", -1] <= _marketConfig get "maximum"}
                && {_contract getOrDefault ["stockAtCreation", -1] >= 0}
                && {_contract getOrDefault ["modifier", ""] != ""}
                && {_contract getOrDefault ["duration", 0] > 0}
                && {_contract getOrDefault ["payout", 0] > 0}
            )];
        };
        _previous = _status;
        if (_status == "" && {_id != ""}) exitWith {};
    };
    sleep 0.25;
};
if (_id == "") then { diag_log "[ctb][TEST] FAIL lifecycle watcher saw no contract" };
