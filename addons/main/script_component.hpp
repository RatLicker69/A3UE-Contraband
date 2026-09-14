#define COMPONENT main
#define COMPONENT_BEAUTIFIED Main
#define COMPONENT_NAME "A3UE Contraband"
#include "\x\ctb\addons\main\script_mod.hpp"

#include "\x\ctb\addons\main\script_macros.hpp"

// All components publish one compact runtime namespace: PREFIX_fnc_* / PREFIX_*.
#undef FUNC
#define FUNC(var1) FUNCMAIN(var1)
#undef GVAR
#define GVAR(var1) GVARMAIN(var1)

#ifdef DISABLE_COMPILE_CACHE
    #define PREP(fncName) FUNC(fncName) = compile preprocessFileLineNumbers QPATHTOF(functions\DOUBLES(fnc,fncName).sqf)
#else
    #define PREP(fncName) [QPATHTOF(functions\DOUBLES(fnc,fncName).sqf), QFUNC(fncName)] call CBA_fnc_compileFunction
#endif

#define SHIPMENT_SITE_CLEARANCE 200
#define REMOTE_TARGET_ANY 0
#define REMOTE_TARGET_CLIENT 1
#define REMOTE_TARGET_SERVER 2
#define SERVER_OWNER_ID REMOTE_TARGET_SERVER
#define STATE_ENABLED_INDEX 0
#define STATE_REPUTATION_INDEX 1
#define STATE_HEAT_INDEX 2
#define LEGACY_STATE_FIELD_COUNT 2
#define STATE_FIELD_COUNT 3
#define COEFFICIENT_BASE_AIM_INDEX 0
#define COEFFICIENT_BASE_ANIM_INDEX 1
#define COEFFICIENT_APPLIED_AIM_INDEX 2
#define COEFFICIENT_APPLIED_ANIM_INDEX 3
#define CONTRACT_STATUS_GENERATING "GENERATING"
#define CONTRACT_STATUS_ACTIVE "ACTIVE"
#define CONTRACT_STATUS_SUCCEEDED "SUCCEEDED"
#define CONTRACT_STATUS_CLEANUP "CLEANUP"
#define FAILURE_TYPE_TIMEOUT "TIMEOUT"
#define FAILURE_TYPE_CARGO_LOST "CARGO_LOST"
#define FAILURE_TYPE_CARGO_DAMAGED "CARGO_DAMAGED"
#define FAILURE_TYPE_BUYER_LOST "BUYER_LOST"
#define FAILURE_TYPE_SUPPLIER_LOST "SUPPLIER_LOST"
#define DRUG_STATE_ACTIVE "ACTIVE"
#define DRUG_STATE_CRASH "CRASH"
