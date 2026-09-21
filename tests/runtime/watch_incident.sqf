// Server-only, non-destructive lifecycle watcher. Start before provoking a network incident.
if (!isServer) exitWith {diag_log "[ctb][TEST] FAIL watch_incident must run on the server"};
private _allowed = createHashMapFromArray [
    ["", ["GENERATING"]],
    ["GENERATING", ["ACTIVE", "CLEANUP"]],
    ["ACTIVE", ["SUCCEEDED", "CLEANUP"]],
    ["SUCCEEDED", ["CLEANUP"]],
    ["CLEANUP", [""]]
];
private _previous = "";
private _id = "";
private _deadline = diag_tickTime + 7200;
while {diag_tickTime < _deadline} do {
    private _incident = localNamespace getVariable ["ctb_incident", createHashMap];
    private _status = if (count _incident == 0) then {""} else {_incident getOrDefault ["status", ""]};
    if (_id == "" && {count _incident > 0}) then {_id = _incident getOrDefault ["id", ""]};
    if (_status != _previous) then {
        private _ok = _status in (_allowed getOrDefault [_previous, []]);
        diag_log format [
            "[ctb][TEST] %1 incident=%2 %3 -> %4",
            ["FAIL", "PASS"] select _ok, _id, _previous, _status
        ];
        if (_status == "ACTIVE") then {
            private _crate = _incident getOrDefault ["crate", objNull];
            diag_log format ["[ctb][TEST] %1 incident physical snapshot", ["FAIL", "PASS"] select (
                !isNull _crate && {typeOf _crate == "CargoNet_01_box_F"}
                && {_incident getOrDefault ["marker", ""] != ""}
                && {_incident getOrDefault ["locationName", ""] != ""}
                && {_incident getOrDefault ["roleIndex", -1] in [1, 2]}
                && {_incident getOrDefault ["deadline", 0] > serverTime}
                && {_incident getOrDefault ["taskCreated", false]}
            )];
        };
        _previous = _status;
        if (_status == "" && {_id != ""}) exitWith {};
    };
    sleep 0.25;
};
if (_id == "") then {diag_log "[ctb][TEST] FAIL incident watcher saw no incident"};
