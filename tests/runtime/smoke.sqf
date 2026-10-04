// Run locally from an Antistasi Ultimate test mission after normal initialization.
// Non-destructive: this checks wiring/state only and doesn't buy, spawn or deliver anything.
private _failures = [];
private _check = {
    params ["_name", "_ok"];
    diag_log format ["[ctb][TEST] %1 %2", ["FAIL", "PASS"] select _ok, _name];
    if (!_ok) then { _failures pushBack _name };
};

["Antistasi mission detected", isClass (missionConfigFile >> "A3A")] call _check;
{
    [format ["function %1 exists", _x], !(isNil _x)] call _check;
} forEach [
    "ctb_fnc_acceptOffer",
    "ctb_fnc_actions",
    "ctb_fnc_applyDrugEffect",
    "ctb_fnc_authorizeDrug",
    "ctb_fnc_buildConfig",
    "ctb_fnc_cargoReady",
    "ctb_fnc_cleanup",
    "ctb_fnc_cleanupCargo",
    "ctb_fnc_config",
    "ctb_fnc_decayHeat",
    "ctb_fnc_finalizeIncident",
    "ctb_fnc_findShipmentRoute",
    "ctb_fnc_generateOffers",
    "ctb_fnc_handleRequest",
    "ctb_fnc_handleTradeRequest",
    "ctb_fnc_init",
    "ctb_fnc_initClient",
    "ctb_fnc_initServer",
    "ctb_fnc_locationState",
    "ctb_fnc_logisticsWorker",
    "ctb_fnc_missionMenu",
    "ctb_fnc_monitorIncident",
    "ctb_fnc_monitorShipment",
    "ctb_fnc_networkLevel",
    "ctb_fnc_networkMaintenance",
    "ctb_fnc_networkStatus",
    "ctb_fnc_prepareCargo",
    "ctb_fnc_processDrugEffect",
    "ctb_fnc_recoverMarket",
    "ctb_fnc_request",
    "ctb_fnc_restoreDrugEffect",
    "ctb_fnc_shipment",
    "ctb_fnc_shipmentFailure",
    "ctb_fnc_startIncident",
    "ctb_fnc_storeInit",
    "ctb_fnc_storeTransaction",
    "ctb_fnc_syncStock",
    "ctb_fnc_useDrug",
    "ctb_fnc_validateEscrow",
    "ctb_fnc_validateNetworkState"
];

private _requestCfg = configFile >> "CfgRemoteExec" >> "Functions" >> "ctb_fnc_request";
private _actionsCfg = configFile >> "CfgRemoteExec" >> "Functions" >> "ctb_fnc_actions";
private _useCfg = configFile >> "CfgRemoteExec" >> "Functions" >> "ctb_fnc_useDrug";
[
    "request remoteExec server-only/non-JIP",
    getNumber (_requestCfg >> "allowedTargets") == 2 && {getNumber (_requestCfg >> "jip") == 0}
] call _check;
[
    "actions remoteExec JIP-enabled",
    getNumber (_actionsCfg >> "allowedTargets") == 0 && {getNumber (_actionsCfg >> "jip") == 1}
] call _check;
[
    "use effect remoteExec supports clients/listen host, non-JIP",
    getNumber (_useCfg >> "allowedTargets") == 0 && {getNumber (_useCfg >> "jip") == 0}
] call _check;

// Check packaged wiring without consuming an item or starting an effect.
private _initSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_initClient.sqf";
private _useSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_useDrug.sqf";
private _requestSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_handleRequest.sqf";
_initSource = (toLower _initSource splitString toString [9, 10, 13, 32]) joinString "";
_useSource = (toLower _useSource splitString toString [9, 10, 13, 32]) joinString "";
_requestSource = (toLower _requestSource splitString toString [9, 10, 13, 32]) joinString "";
private _authorizeSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_authorizeDrug.sqf";
_authorizeSource = (toLower _authorizeSource splitString toString [9, 10, 13, 32]) joinString "";
private _serverInitSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_initServer.sqf";
_serverInitSource = (toLower _serverInitSource splitString toString [9, 10, 13, 32]) joinString "";
[
    "success callback sends commodity and empty message to requesting client",
    _authorizeSource find '[_id,"",_player,_token,servertime]remoteexeccall["ctb_fnc_usedrug",_sender]' != -1
] call _check;
[
    "rejection callback sends empty commodity and message to requesting client",
    _requestSource find '["",_this,_player,-1,-1]remoteexeccall["ctb_fnc_usedrug",_sender]' != -1
] call _check;
[
    "ACE use sends player and commodity directly to server request",
    _initSource find '["use",_player,_params#0]remoteexeccall["ctb_fnc_request",2]' != -1
    && {_initSource find "callctb_fnc_usedrug" == -1}
] call _check;
[
    "use callback rejects local, JIP and non-server execution",
    _useSource find 'if(!hasinterface||{!isremoteexecuted}||{isremoteexecutedjip})exitwith{};' != -1
    && {_useSource find 'if(remoteexecutedowner!=2)exitwith{};' != -1}
] call _check;
[
    "use callback never sends a request",
    _useSource find "ctb_fnc_request" == -1
] call _check;
[
    "substance errors use normal system chat",
    _useSource find 'if(_message!="")exitwith{systemchat_message;};' != -1
] call _check;
[
    "substance effects omit the leading marker and use normal system chat",
    _useSource find 'if(_usemessageselect[0,2]=="*")then{_usemessage=_usemessageselect[2];};' != -1
    && {_useSource find 'if(_usemessage!="")then{systemchat_usemessage;};' != -1}
] call _check;
[
    "substance notifications have no mod prefix, custom colors or overlay",
    _useSource find "str_ctb_main_projectname" == -1
    && {_useSource find "a3uecontraband" == -1}
    && {_useSource find "customchat" == -1}
    && {_useSource find "bis_fnc_displaycolorget" == -1}
    && {_useSource find "bis_fnc_colorrgbatohtml" == -1}
    && {_useSource find "ace_common_fnc_displaytextstructured" == -1}
    && {(_initSource + _requestSource + _useSource) find "ctb_drugchatchannel" == -1}
] call _check;

private _commodities = ["", "commodities"] call ctb_fnc_config;
private _order = ["", "order"] call ctb_fnc_config;
private _heat = ["", "heat"] call ctb_fnc_config;
private _offers = ["", "offers"] call ctb_fnc_config;
private _marketConfig = ["", "market"] call ctb_fnc_config;
private _stockConfig = ["", "networkStock"] call ctb_fnc_config;
private _networkConfig = ["", "network"] call ctb_fnc_config;
private _channels = ["", "channels"] call ctb_fnc_config;
private _archetypes = ["", "archetypes"] call ctb_fnc_config;
private _majorDeals = ["", "majorDeals"] call ctb_fnc_config;
private _routeConfig = ["", "routeExposure"] call ctb_fnc_config;
private _incidentConfig = ["", "incidents"] call ctb_fnc_config;
private _modifiers = ["", "modifiers"] call ctb_fnc_config;
[
    "legacy two-field state migrates in memory with zero heat",
    _serverInitSource find "count_statein[2,3]" != -1
    && {_serverInitSource find "if(count_state==2)then{_statepushback0;};" != -1}
] call _check;
[
    "trafficking channels, archetypes, and major deals are configured",
    ["local", "diverted", "synthetic", "imported"] findIf {!(_x in keys _channels)} == -1
    && {["direct", "bulk", "dead_drop", "relay"] findIf {!(_x in keys _archetypes)} == -1}
    && {_majorDeals getOrDefault ["minimumReputation", -1] >= 0}
    && {_majorDeals getOrDefault ["minimumReputation", -1] <= 100}
] call _check;
[
    "network, route exposure, and incident tuning is bounded",
    (_networkConfig getOrDefault ["progressThresholds", []]) isEqualTo [1, 4, 8]
    && {_networkConfig getOrDefault ["exposedBenefitMultiplier", -1] >= 0}
    && {_networkConfig getOrDefault ["exposedBenefitMultiplier", -1] <= 1}
    && {_routeConfig getOrDefault ["maximum", -1] == 100}
    && {_routeConfig getOrDefault ["successIncrease", 0] < _routeConfig getOrDefault ["failureIncrease", 0]}
    && {_routeConfig getOrDefault ["decayInterval", 0] > 0}
    && {_incidentConfig getOrDefault ["minimumHeat", -1] >= 0}
    && {_incidentConfig getOrDefault ["checkInterval", 0] > 0}
    && {_incidentConfig getOrDefault ["cooldown", 0] >= _incidentConfig getOrDefault ["checkInterval", 0]}
] call _check;
[
    "offer board, market, stock, and modifiers are configured",
    _offers getOrDefault ["lifetime", 0] > 0
    && {_offers getOrDefault ["minimumBoardSize", 0] > 0}
    && {_offers getOrDefault ["maximumBoardSize", 0] >= _offers getOrDefault ["baseBoardSize", 0]}
    && {_marketConfig getOrDefault ["minimum", 0] < _marketConfig getOrDefault ["neutral", 0]}
    && {_marketConfig getOrDefault ["neutral", 0] < _marketConfig getOrDefault ["maximum", 0]}
    && {_stockConfig getOrDefault ["syncInterval", 0] > 0}
    && {count _modifiers == 5}
    && {_heat getOrDefault ["maximumHeatPremium", -1] >= 0}
    && {_heat getOrDefault ["maximumHeatPremium", -1] <= 0.1}
] call _check;
["12 commodities configured", count _commodities == 12] call _check;
["every commodity has a valid source profile", _order findIf {!("sourceProfile" in (_commodities get _x)) || {!(((_commodities get _x) get "sourceProfile") in keys _channels)}} == -1] call _check;
["12 unique menu entries configured", count _order == 12 && {count (_order arrayIntersect _order) == 12}] call _check;
["config cache created", !isNil {localNamespace getVariable "ctb_configCache"}] call _check;
[
    "heat config is available and bounded",
    _heat getOrDefault ["maximum", -1] == 100
    && {_heat getOrDefault ["decayAmount", -1] > 0}
    && {_heat getOrDefault ["decayInterval", -1] > 0}
    && {_heat getOrDefault ["maximumRoutePressure", -1] >= 0}
    && {_heat getOrDefault ["maximumRoutePressure", -1] <= 100}
] call _check;
[
    "failure heat exceeds success heat by tier",
    _heat getOrDefault ["failureSmall", 0] > _heat getOrDefault ["successSmall", 0]
    && {_heat getOrDefault ["failureStandard", 0] > _heat getOrDefault ["successStandard", 0]}
    && {_heat getOrDefault ["failureLarge", 0] > _heat getOrDefault ["successLarge", 0]}
] call _check;

{
    _x params ["_id", "_effectDuration", "_crashDuration"];
    private _commodity = _commodities get _id;
    [
        format ["%1 effect/crash durations", _id],
        _commodity get "effectDuration" == _effectDuration
        && {_commodity get "crashDuration" == _crashDuration}
    ] call _check;
    private _message = _commodity getOrDefault ["crashMessage", ""];
    [
        format ["%1 crash message matches crash availability", _id],
        if (_crashDuration == 0) then {
            !("crashMessage" in _commodity)
        } else {
            _message != "" && {_message select [0, 1] != "*"}
            && {_message find "A3UE Contraband:" == -1}
        }
    ] call _check;
} forEach [
    ["caffeine_tablets", 360, 0],
    ["cannabis", 480, 60],
    ["hashish", 600, 75],
    ["khat", 480, 90],
    ["cocaine", 360, 90],
    ["amphetamines", 720, 120],
    ["methamphetamine", 900, 180],
    ["brown_brown", 300, 120],
    ["tramadol", 600, 60],
    ["morphine", 720, 90],
    ["opium", 900, 120],
    ["heroin", 720, 150]
];

private _processSource = preprocessFileLineNumbers "\x\ctb\addons\main\functions\fnc_processDrugEffect.sqf";
_processSource = (toLower _processSource splitString toString [9, 10, 13, 32]) joinString "";
private _crashChat = _processSource find "systemchat";
[
    "crash transition contains the only plain system chat notification",
    _processSource find (
        '_contextset["phase","crash"];'
        + 'private_crashmessage=_commoditygetordefault["crashmessage",""];'
        + 'if(_crashmessage!="")then{systemchat_crashmessage;};'
        + '_contextset["endtime",(_contextget"endtime")+_crashduration];'
    ) != -1
    && {_crashChat != -1 && {(_processSource select [_crashChat + 1]) find "systemchat" == -1}}
    && {_processSource find "remoteexec" == -1}
] call _check;

private _store = configFile >> "CfgHALsAddons" >> "cfgHALsStore";
private _category = _store >> "categories" >> "ctb_substances";
private _storeItems = "true" configClasses _category;
["native Arms Dealer category has 12 consumables", count _storeItems == 12] call _check;
[
    "native Arms Dealer store includes Contraband category",
    "ctb_substances" in getArray (_store >> "stores" >> "ctb_stock" >> "categories")
] call _check;
[
    "HALs store lifecycle extension registered",
    isClass (configFile >> "Extended_DisplayLoad_EventHandlers" >> "RscDisplayStore")
] call _check;
["ACE interaction dependency loaded", isClass (configFile >> "CfgPatches" >> "ace_interact_menu")] call _check;
[
    "inventory display use hook absent",
    !isClass (configFile >> "Extended_DisplayLoad_EventHandlers" >> "RscDisplayInventory")
] call _check;
{
    private _commodity = _commodities get _x;
    private _item = _commodity get "itemClass";
    [
        format ["%1 Arms Dealer price preserved", _item],
        getNumber (_category >> _item >> "price") == (_commodity get "personalPrice")
    ] call _check;
    [
        format ["%1 Arms Dealer starts at configured network stock", _item],
        getNumber (_category >> _item >> "stock") == (_commodity get "networkStockStart")
    ] call _check;
} forEach _order;
private _soundRoot = "x\ctb\addons\main\data\sound\";
["inhale positional sound packaged", fileExists format ["%1inhale.ogg", _soundRoot]] call _check;
["snort positional sound packaged", fileExists format ["%1snort.ogg", _soundRoot]] call _check;
[
    "missionMenu hook registered",
    (getText (configFile >> "missionMenu" >> "onLoad")) find "ctb_fnc_missionMenu" != -1
] call _check;

if (isServer && {missionNamespace getVariable ["serverInitDone", false]}) then {
    private _state = localNamespace getVariable ["ctb_state", []];
    [
        "server ctb_state has [enabled,reputation,heat] shape",
        _state isEqualType []
        && {count _state == 3}
        && {_state # 0 isEqualType true}
        && {_state # 1 isEqualType 0}
        && {_state # 2 isEqualType 0}
        && {_state # 2 >= 0}
        && {_state # 2 <= 100}
        && {_state # 2 == floor (_state # 2)}
    ] call _check;
    private _market = localNamespace getVariable ["ctb_market", []];
    [
        "server market state aligns with commodity order",
        count _market == count _order
        && {_market findIf {
            !(_x isEqualType 0)
            || {_x < _marketConfig get "minimum"}
            || {_x > _marketConfig get "maximum"}
        } == -1}
    ] call _check;
    private _stock = localNamespace getVariable ["ctb_stock", []];
    private _stockValid = count _stock == count _order;
    if (_stockValid) then {
        {
            private _commodity = _commodities get (_order # _forEachIndex);
            if (!(_x isEqualType 0) || {_x < 0 || {_x > _commodity get "networkStockMax"}}) exitWith {
                _stockValid = false;
            };
        } forEach _stock;
    };
    ["server network stock aligns with configured commodity bounds", _stockValid] call _check;
    private _escrow = localNamespace getVariable ["ctb_escrow", []];
    [
        "server escrow is empty or a valid contract/cost pair",
        [_escrow] call ctb_fnc_validateEscrow
    ] call _check;
    private _board = localNamespace getVariable ["ctb_offerBoard", createHashMap];
    if (count _board > 0) then {
        private _boardOffers = _board getOrDefault ["offers", []];
        [
            "shared offer board is bounded and complete",
            count _boardOffers >= _offers get "minimumBoardSize"
            && {count _boardOffers <= _offers get "maximumBoardSize"}
            && {_board getOrDefault ["expires", 0] > _board getOrDefault ["created", 0]}
            && {_boardOffers findIf {
                (_x getOrDefault ["id", ""]) == ""
                || {_x getOrDefault ["cost", 0] <= 0}
                || {_x getOrDefault ["payout", 0] <= 0}
                || {_x getOrDefault ["modifier", ""] == ""}
                || {_x getOrDefault ["sourceProfile", ""] == ""}
                || {!((_x getOrDefault ["archetype", ""]) in keys _archetypes)}
                || {_x getOrDefault ["crateCount", 0] < 1}
                || {count (_x getOrDefault ["cargoPositions", []]) != _x getOrDefault ["crateCount", 0]}
                || {_x getOrDefault ["duration", 0] <= 0}
                || {_x getOrDefault ["originId", ""] == ""}
                || {_x getOrDefault ["destinationId", ""] == ""}
                || {_x getOrDefault ["routeExposure", -1] < 0}
                || {_x getOrDefault ["routeExposure", -1] > _routeConfig get "maximum"}
            } == -1}
        ] call _check;
    };
    private _contract = localNamespace getVariable ["ctb_contract", createHashMap];
    if (count _contract > 0) then {
        [
            "active contract has known lifecycle state",
            (_contract getOrDefault ["status", ""]) in ["GENERATING", "ACTIVE", "SUCCEEDED", "CLEANUP"]
        ] call _check;
        ["active contract id is ctb-prefixed", (_contract getOrDefault ["id", ""]) find "ctb_" == 0] call _check;
        [
            "active contract snapshots route, risk, market, stock, modifier, and payout",
            count (_contract getOrDefault ["supplierPosition", []]) >= 2
            && {count (_contract getOrDefault ["buyerPosition", []]) >= 2}
            && {_contract getOrDefault ["baseRouteRisk", -1] >= 0}
            && {_contract getOrDefault ["baseRouteRisk", -1] <= 100}
            && {_contract getOrDefault ["finalRisk", -1] >= 0}
            && {_contract getOrDefault ["finalRisk", -1] <= 100}
            && {_contract getOrDefault ["originId", ""] != ""}
            && {_contract getOrDefault ["destinationId", ""] != ""}
            && {_contract getOrDefault ["routeExposure", -1] >= 0}
            && {_contract getOrDefault ["routeExposure", -1] <= _routeConfig get "maximum"}
            && {_contract getOrDefault ["heatAtCreation", -1] >= 0}
            && {_contract getOrDefault ["heatAtCreation", -1] <= 100}
            && {_contract getOrDefault ["demandAtCreation", -1] >= _marketConfig get "minimum"}
            && {_contract getOrDefault ["demandAtCreation", -1] <= _marketConfig get "maximum"}
            && {_contract getOrDefault ["stockAtCreation", -1] >= 0}
            && {_contract getOrDefault ["modifier", ""] != ""}
            && {_contract getOrDefault ["sourceProfile", ""] in keys _channels}
            && {_contract getOrDefault ["archetype", ""] in keys _archetypes}
            && {_contract getOrDefault ["crateCount", 0] >= 1}
            && {count (_contract getOrDefault ["routeLegs", []]) in [1, 2]}
            && {_contract getOrDefault ["duration", 0] > 0}
            && {_contract getOrDefault ["payout", 0] > 0}
        ] call _check;
    };
    private _network = localNamespace getVariable ["ctb_network", []];
    [
        "persistent network uses compact valid marker/progress records",
        _network findIf {
            !(_x isEqualType []) || {count _x != 4} || {!(_x # 0 isEqualType "")}
            || {!(_x # 1 isEqualType 0)} || {!(_x # 2 isEqualType 0)}
            || {!(_x # 3 isEqualType [])} || {(_x # 3) findIf {!(_x in keys _channels)} != -1}
            || {_x # 1 < 0} || {_x # 2 < 0}
        } == -1
    ] call _check;
    private _testMarker = ((citiesX + controlsX + outposts + factories + resourcesX + seaports + airportsX + milbases) select {
        !(_x in destroyedSites) && {markerPos _x isNotEqualTo [0, 0, 0]}
    }) param [0, ""];
    if (_testMarker != "") then {
        private _sanitized = [[[_testMarker, 4, 4], [_testMarker, 8, 8, ["local", "invalid", "local"]]], []] call ctb_fnc_validateNetworkState;
        [
            "legacy and malformed channel specialization sanitizes conservatively",
            count (_sanitized # 0) == 1
            && {(_sanitized # 0 # 0) # 0 == _testMarker}
            && {(_sanitized # 0 # 0) # 1 == 8}
            && {(_sanitized # 0 # 0) # 2 == 8}
            && {(_sanitized # 0 # 0) # 3 isEqualTo ["local"]}
        ] call _check;
    };
    private _routes = localNamespace getVariable ["ctb_routeExposure", []];
    [
        "persistent route exposure uses compact bounded records",
        _routes findIf {
            !(_x isEqualType []) || {count _x != 3} || {!(_x # 0 isEqualType "")}
            || {!(_x # 1 isEqualType "")} || {!(_x # 2 isEqualType 0)}
            || {_x # 2 <= 0} || {_x # 2 > _routeConfig get "maximum"}
        } == -1
    ] call _check;
    private _incident = localNamespace getVariable ["ctb_incident", createHashMap];
    if (count _incident > 0) then {
        [
            "active incident has one known lifecycle state and physical identity",
            (_incident getOrDefault ["status", ""]) in ["GENERATING", "ACTIVE", "SUCCEEDED", "CLEANUP"]
            && {(_incident getOrDefault ["id", ""]) find "ctb_" == 0}
            && {_incident getOrDefault ["marker", ""] != ""}
        ] call _check;
    };
};

if (hasInterface && {!isNull player}) then {
    ["client player is local", local player] call _check;
    if (!isNil "ace_common_fnc_addSwayFactor") then {
        ["ACE sway source registered", localNamespace getVariable ["ctb_aceSwayRegistered", false]] call _check;
    };
};

diag_log format ["[ctb][TEST] COMPLETE failures=%1", count _failures];
_failures
