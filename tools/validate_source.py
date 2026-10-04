#!/usr/bin/env python3
"""Validate repository-wide ACE/CBA source and public-repo invariants."""

from __future__ import annotations

import json
import math
from pathlib import Path
import re
import sys
import tomllib
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
ERRORS: list[str] = []
SKIP_PARTS = {".git", ".hemttout", ".venv", "__pycache__"}
TEXT_SUFFIXES = {".sqf", ".cpp", ".hpp", ".md", ".py", ".toml", ".yml", ".yaml", ".json", ".xml", ".txt"}
OWN_FUNCTION_NAMESPACES = ['ctb']

REQUIRED_REPO_FILES = {
    ".editorconfig",
    ".gitattributes",
    ".gitignore",
    ".hemtt/project.toml",
    ".github/workflows/ci.yml",
    ".github/workflows/release.yml",
    "AGENTS.md",
    "LICENSE",
    "README.md",
    "mod.cpp",
}


def check(condition: bool, message: str) -> None:
    if not condition:
        ERRORS.append(message)


def read(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        ERRORS.append(f"can't read {path.relative_to(ROOT)}: {exc}")
        return ""


def tracked_files() -> list[Path]:
    return [
        path for path in ROOT.rglob("*")
        if path.is_file() and not any(part in SKIP_PARTS for part in path.relative_to(ROOT).parts)
    ]


def addon_source(addon: Path) -> str:
    paths = sorted(
        path for path in addon.rglob("*")
        if path.is_file() and path.suffix.lower() in {".cpp", ".hpp", ".sqf"}
    )
    return "\n".join(read(path) for path in paths)


def required_addons(addon: Path) -> set[str]:
    source = read(addon / "CfgPatches.hpp")
    match = re.search(r"requiredAddons\[\]\s*=\s*\{(?P<body>.*?)\};", source, re.S)
    return set(re.findall(r'"([^"]+)"', match.group("body"))) if match else set()


def cpp_class_body(source: str, name: str) -> str:
    match = re.search(rf"\bclass\s+{re.escape(name)}\s*\{{", source)
    if not match:
        return ""
    depth = 1
    for index in range(match.end(), len(source)):
        if source[index] == "{":
            depth += 1
        elif source[index] == "}":
            depth -= 1
            if depth == 0:
                return source[match.end():index]
    return ""


def config_numbers(source: str) -> dict[str, float]:
    return {
        name: float(value)
        for name, value in re.findall(r"\b([A-Za-z][A-Za-z0-9]*)\s*=\s*(-?\d+(?:\.\d+)?)\s*;", source)
    }


def config_text(source: str, name: str) -> str:
    match = re.search(rf'\b{re.escape(name)}\s*=\s*"([^"]*)"\s*;', source)
    return match.group(1) if match else ""


def config_number_array(source: str, name: str) -> list[float]:
    match = re.search(rf"\b{re.escape(name)}\[\]\s*=\s*\{{(?P<body>.*?)\}};", source, re.S)
    return [float(value) for value in re.findall(r"-?\d+(?:\.\d+)?", match.group("body"))] if match else []


def config_string_array(source: str, name: str) -> list[str]:
    match = re.search(rf"\b{re.escape(name)}\[\]\s*=\s*\{{(?P<body>.*?)\}};", source, re.S)
    return re.findall(r'"([^"]+)"', match.group("body")) if match else []


for relative in sorted(REQUIRED_REPO_FILES):
    check((ROOT / relative).is_file(), f"missing repository file: {relative}")

files = tracked_files()

# Public repositories mustn't contain local credentials or private signing keys.
for path in files:
    relative = path.relative_to(ROOT)
    lower = path.name.lower()
    check(lower != "config.local.py", f"private local config is tracked: {relative}")
    check(not lower.endswith((".biprivatekey", ".hemttprivatekey")), f"private signing key is tracked: {relative}")

# Keep source deterministic across platforms and editors.
for path in files:
    if path.suffix.lower() not in TEXT_SUFFIXES and path.name != "$PBOPREFIX$":
        continue
    data = path.read_bytes()
    check(b"\r\n" not in data and b"\r" not in data, f"non-LF line endings: {path.relative_to(ROOT)}")
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError:
        continue
    check("\t" not in text, f"tab character in text source: {path.relative_to(ROOT)}")
    check(all(line == line.rstrip() for line in text.splitlines()), f"trailing whitespace: {path.relative_to(ROOT)}")
    check(not text or text.endswith("\n"), f"missing final newline: {path.relative_to(ROOT)}")

# Parse deterministic metadata and documentation formats with the standard library.
for path in (p for p in files if p.suffix.lower() == ".toml"):
    try:
        tomllib.loads(read(path))
    except tomllib.TOMLDecodeError as exc:
        ERRORS.append(f"invalid TOML {path.relative_to(ROOT)}: {exc}")
for path in (p for p in files if p.suffix.lower() == ".json"):
    try:
        json.loads(read(path))
    except json.JSONDecodeError as exc:
        ERRORS.append(f"invalid JSON {path.relative_to(ROOT)}: {exc}")
for path in (p for p in files if p.suffix.lower() == ".xml"):
    try:
        tree = ET.parse(path)
    except ET.ParseError as exc:
        ERRORS.append(f"invalid XML {path.relative_to(ROOT)}: {exc}")
        continue

    if path.name.lower() == "stringtable.xml":
        keys = list(tree.getroot().iter("Key"))
        ids = [key.attrib.get("ID", "").strip() for key in keys]
        check(all(ids), f"stringtable key without ID: {path.relative_to(ROOT)}")
        check(len(ids) == len(set(ids)), f"duplicate stringtable key ID: {path.relative_to(ROOT)}")
        for key in keys:
            english = key.find("English")
            check(
                english is not None and bool((english.text or "").strip()),
                f"empty English stringtable value {key.attrib.get('ID', '<missing>')}: {path.relative_to(ROOT)}",
            )
for path in (p for p in files if p.suffix.lower() == ".py"):
    try:
        compile(read(path), str(path), "exec")
    except SyntaxError as exc:
        ERRORS.append(f"invalid Python {path.relative_to(ROOT)}:{exc.lineno}: {exc.msg}")

addons_root = ROOT / "addons"
addons = sorted(path for path in addons_root.iterdir() if path.is_dir()) if addons_root.is_dir() else []
check(bool(addons), "repository has no addons")

project = tomllib.loads(read(ROOT / ".hemtt/project.toml"))
check(project.get("name") == "A3UE Contraband", "HEMTT project name is invalid")
project_prefix = project.get("prefix", "")
mainprefix = project.get("mainprefix", "")
check(bool(project_prefix), "HEMTT project prefix is missing")
check(mainprefix == "x", "HEMTT mainprefix must be x")

# Every component uses the repository ACE/CBA-style scaffold and shared mod header.
script_mods = sorted(addons_root.glob("*/script_mod.hpp"))
check(len(script_mods) == 1, f"expected exactly one shared script_mod.hpp, found {len(script_mods)}")
shared_component = script_mods[0].parent.name if len(script_mods) == 1 else ""
if script_mods:
    shared_mod = read(script_mods[0])
    check(f"#define MAINPREFIX {mainprefix}" in shared_mod, "script_mod.hpp MAINPREFIX differs from HEMTT mainprefix")
    check(f"#define PREFIX {project_prefix}" in shared_mod, "script_mod.hpp PREFIX differs from HEMTT prefix")
    check(re.search(r'^#define REQUIRED_VERSION\s+\d+(?:\.\d+)?$', shared_mod, re.M) is not None,
          "script_mod.hpp must define REQUIRED_VERSION once")
    check('#define MOD_AUTHOR "Bobby"' in shared_mod, "script_mod.hpp MOD_AUTHOR is invalid")
    check((script_mods[0].parent / "script_macros.hpp").is_file(), "missing shared script_macros.hpp")

check((ROOT / "tests/runtime/smoke.sqf").is_file(), "missing tests/runtime/smoke.sqf")

# Physical component names, virtual PBO paths, and HEMTT output names share one canonical namespace.
for addon in addons:
    prefix = addon / "$PBOPREFIX$"
    expected_prefix = f"{mainprefix}\\{project_prefix}\\addons\\{addon.name}"
    check(prefix.is_file() and read(prefix).strip() == expected_prefix,
          f"non-canonical $PBOPREFIX$ for {addon.relative_to(ROOT)}: expected {expected_prefix}")
    check((addon / "CfgPatches.hpp").is_file(), f"missing CfgPatches.hpp: {addon.relative_to(ROOT)}")


    component = addon / "script_component.hpp"
    check(component.is_file(), f"missing script_component.hpp: {addon.relative_to(ROOT)}")
    component_text = read(component)
    check(f"#define COMPONENT {addon.name}" in component_text,
          f"script_component.hpp COMPONENT doesn't match addon directory: {component.relative_to(ROOT)}")
    check(re.search(r'^#define COMPONENT_NAME\s+"[^"]+"$', component_text, re.M) is not None,
          f"script_component.hpp must define COMPONENT_NAME: {component.relative_to(ROOT)}")
    expected_mod_include = rf'#include "\{mainprefix}\{project_prefix}\addons\{shared_component}\script_mod.hpp"'
    check(expected_mod_include in component_text,
          f"script_component.hpp must include the shared mod header: {component.relative_to(ROOT)}")
    expected_macro_include = rf'#include "\{mainprefix}\{project_prefix}\addons\{shared_component}\script_macros.hpp"'
    check(expected_macro_include in component_text,
          f"component must include the shared project macros: {component.relative_to(ROOT)}")
    check(
        "#define FUNC(var1) FUNCMAIN(var1)" in component_text
        and "#define GVAR(var1) GVARMAIN(var1)" in component_text,
        f"component runtime namespace macros are invalid: {component.relative_to(ROOT)}",
    )

    patch_text = read(addon / "CfgPatches.hpp")
    check(re.search(r'class\s+CfgPatches\s*\{\s*class\s+ADDON\s*\{', patch_text, re.S) is not None,
          f"CfgPatches must use class ADDON: {(addon / 'CfgPatches.hpp').relative_to(ROOT)}")
    check("name = COMPONENT_NAME;" in patch_text,
          f"CfgPatches name must use COMPONENT_NAME: {(addon / 'CfgPatches.hpp').relative_to(ROOT)}")
    check("author = MOD_AUTHOR;" in patch_text,
          f"CfgPatches author must use MOD_AUTHOR: {(addon / 'CfgPatches.hpp').relative_to(ROOT)}")
    check("requiredVersion = REQUIRED_VERSION;" in patch_text,
          f"CfgPatches requiredVersion must use REQUIRED_VERSION: {(addon / 'CfgPatches.hpp').relative_to(ROOT)}")
    check(re.search(r'requiredVersion\s*=\s*\d', patch_text) is None,
          f"CfgPatches contains a literal requiredVersion: {(addon / 'CfgPatches.hpp').relative_to(ROOT)}")

    config = addon / "config.cpp"
    check(config.is_file(), f"missing config.cpp: {addon.relative_to(ROOT)}")
    cfg = read(config)
    without_comments = re.sub(r"/\*.*?\*/|//[^\n]*", "", cfg, flags=re.S)
    check(re.search(r"\bclass\s+[A-Za-z_]", without_comments) is None,
          f"config.cpp contains declarations instead of include-only composition: {config.relative_to(ROOT)}")
    for include in re.findall(r'^\s*#include\s+"([^"]+)"', cfg, re.M):
        check(
            not include.startswith("\\"),
            f"config.cpp shouldn't directly include external absolute paths: {config.relative_to(ROOT)}",
        )
        target = addon / Path(include.replace("\\", "/"))
        check(target.is_file(), f"missing include {include} from {config.relative_to(ROOT)}")


# Executable config expressions use QUOTE rather than hand-escaped string literals.
for path in (p for p in files if p.suffix.lower() in {".hpp", ".cpp"} and "generated" not in p.parts):
    source = read(path)
    for match in re.finditer(r"\b(?:condition|statement|onLoad|init)\s*=\s*\"([^\"]*)\";", source):
        check(match.group(1) == "", f"config code must use QUOTE(...): {path.relative_to(ROOT)}")

# ACE-style SQF functions and CBA XEH/PREP lifecycle.
all_function_files = sorted(addons_root.rglob("functions/*.sqf"))
function_files = [path for path in all_function_files if path.name.startswith("fnc_")]
invalid_function_names = [path for path in all_function_files if not path.name.startswith("fnc_")]
check(
    not invalid_function_names,
    "function files must use fnc_*.sqf: "
    + ", ".join(str(p.relative_to(ROOT)) for p in invalid_function_names),
)
required_header = ("Author:", "Arguments:", "Return Value:", "Example:", "Public:")

for path in function_files:
    text = read(path)
    lines = text.splitlines()
    check(bool(lines) and lines[0] == '#include "../script_component.hpp"',
          f"function must include ../script_component.hpp first: {path.relative_to(ROOT)}")
    head = "\n".join(lines[:50])
    for marker in required_header:
        check(marker in head, f"missing {marker} function header field: {path.relative_to(ROOT)}")
    check("Author: Bobby" in head, f"function author header is invalid: {path.relative_to(ROOT)}")
    public = re.search(r"Public:\s*(Yes|No)\b", head)
    check(public is not None, f"Public header must be Yes or No: {path.relative_to(ROOT)}")

    close = text.find("*/")
    body = text[close + 2:] if close >= 0 else text
    body_lines = [line for line in body.splitlines() if line.strip()]
    check(
        len(body_lines) <= 250,
        f"function body exceeds ACE 250-line limit ({len(body_lines)}): {path.relative_to(ROOT)}",
    )

    args_match = re.search(r"Arguments:\s*(?P<args>.*?)\n\s*\*\s*Return Value:", head, re.S)
    if public and public.group(1) == "Yes" and args_match and "None" not in args_match.group("args"):
        check(re.search(r"\bparams\s*\[\s*\[", body) is not None,
              f"public function arguments must use typed params: {path.relative_to(ROOT)}")

for addon in addons:
    functions_dir = addon / "functions"
    if not functions_dir.is_dir():
        continue

    component = addon / "script_component.hpp"
    prep_path = addon / "XEH_PREP.hpp"
    preinit_path = addon / "XEH_preInit.sqf"
    events_path = addon / "CfgEventHandlers.hpp"
    check(component.is_file(), f"addon with functions lacks script_component.hpp: {addon.relative_to(ROOT)}")
    check(prep_path.is_file(), f"addon with functions lacks XEH_PREP.hpp: {addon.relative_to(ROOT)}")
    check(preinit_path.is_file(), f"addon with functions lacks XEH_preInit.sqf: {addon.relative_to(ROOT)}")
    check(events_path.is_file(), f"addon with functions lacks CfgEventHandlers.hpp: {addon.relative_to(ROOT)}")

    component_text = read(component)
    check("#define FUNC" in component_text and "#define GVAR" in component_text,
          f"component runtime namespace macros are missing: {component.relative_to(ROOT)}")

    event_text = read(events_path)
    check("Extended_PreInit_EventHandlers" in event_text,
          f"function addon lacks CBA preInit XEH registration: {events_path.relative_to(ROOT)}")
    if (addon / "XEH_postInit.sqf").is_file():
        check("Extended_PostInit_EventHandlers" in event_text,
              f"postInit file isn't registered through CBA XEH: {events_path.relative_to(ROOT)}")

    preinit_text = read(preinit_path)
    check('#include "XEH_PREP.hpp"' in preinit_text,
          f"XEH_preInit doesn't compile XEH_PREP.hpp: {preinit_path.relative_to(ROOT)}")

    cfgfunctions = addon / "CfgFunctions.hpp"
    explicit_prestart: set[str] = set()
    if cfgfunctions.is_file():
        cfgfunctions_text = read(cfgfunctions)
        explicit_refs = set(re.findall(r"fnc_([A-Za-z0-9_]+)\.sqf", cfgfunctions_text))
        check(
            explicit_refs == {"preStart"},
            f"CfgFunctions is reserved for the lifecycle-required preStart exception: {cfgfunctions.relative_to(ROOT)}",
        )
        check("preStart = 1;" in cfgfunctions_text,
              f"CfgFunctions preStart exception is missing preStart = 1: {cfgfunctions.relative_to(ROOT)}")
        explicit_prestart = {"preStart"}

    prep_text = read(prep_path)
    prepped = set(re.findall(r"\bPREP\s*\(\s*([A-Za-z0-9_]+)\s*\)", prep_text))
    names = {path.stem.removeprefix("fnc_") for path in functions_dir.glob("fnc_*.sqf")}
    check(
        names - explicit_prestart == prepped,
        f"XEH_PREP doesn't exactly match addon functions in {addon.relative_to(ROOT)}: "
        f"expected {sorted(names - explicit_prestart)}, got {sorted(prepped)}",
    )

# Internal function bodies use component macros instead of spelling their own public function namespace.
for path in function_files:
    text = read(path)
    close = text.find("*/")
    body = text[close + 2:] if close >= 0 else text
    for namespace in OWN_FUNCTION_NAMESPACES:
        check(f"{namespace}_fnc_" not in body,
              f"internal call bypasses FUNC/QFUNC macros in {path.relative_to(ROOT)}: {namespace}_fnc_*")
    check(re.search(r'"(?:GVAR|QGVAR|FUNC|QFUNC)\(', body) is None,
          f"quoted macro invocation would become a literal key/name: {path.relative_to(ROOT)}")


# Contraband runtime contract suite and compatibility prefix.
ADDON = ROOT / "addons/main"
check(read(ADDON / "$PBOPREFIX$").strip() == r"x\ctb\addons\main", "Contraband PBO prefix changed")
check((ROOT / "tests/runtime/smoke.sqf").is_file(), "missing runtime smoke test")
check((ROOT / "tests/runtime/watch_contract.sqf").is_file(), "missing shipment lifecycle watcher")

# Resolve first-party function/localization references without interpreting SQF.
function_names = {path.stem.removeprefix("fnc_") for path in function_files}
try:
    string_ids = {key.attrib.get("ID", "").lower() for key in ET.parse(ADDON / "stringtable.xml").getroot().iter("Key")}
except (OSError, ET.ParseError):
    string_ids = set()  # The format pass above already records the malformed source.
for path in function_files + sorted(ADDON.glob("Cfg*.hpp")):
    source = read(path)
    for name in re.findall(r"\bQ?FUNC\((\w+)\)", source):
        check(name in function_names, f"unresolved function {name}: {path.name}")
    for name in re.findall(r"\b(?:LLSTRING|LSTRING|CSTRING)\((\w+)\)", source):
        check(f"str_ctb_main_{name}".lower() in string_ids, f"unresolved localized string {name}: {path.name}")

contraband_config = read(ADDON / "CfgContraband.hpp")
check(all(math.isfinite(float(value)) for value in re.findall(
    r"=\s*(-?\d+(?:\.\d+)?)\s*;", contraband_config
)), "Contraband numeric configuration must be finite")

# Only these three entry points are published. Runtime guards are still necessary because
# A3UE's mission CfgRemoteExec uses mode=2; a registration list is not an authority boundary.
remote_source = read(ADDON / "CfgRemoteExec.hpp")
remote_entries = re.findall(r"class FUNC\((\w+)\)\s*\{([^}]+)\}", remote_source)
expected_remote = {"request": ("SERVER", "0"), "actions": ("ANY", "1"), "useDrug": ("ANY", "0")}
check({name for name, _ in remote_entries} == set(expected_remote), "unexpected Contraband remote entry points")
for name, body in remote_entries:
    if name in expected_remote:
        target, jip = expected_remote[name]
        check(re.search(rf"allowedTargets\s*=\s*REMOTE_TARGET_{target}\s*;", body) is not None
              and re.search(rf"jip\s*=\s*{jip}\s*;", body) is not None,
              f"{name} remote target/JIP policy is invalid")
for path in function_files:
    body = read(path).split("*/", 1)[-1]
    mutates_campaign = re.search(r"(?:call\s+(?:A3A_fnc_(?:resourcesFIA|setStatVariable|addMoneyPlayer)|jn_fnc_arsenal_addItem)|localNamespace setVariable \[QGVAR\((?:contract|incident)\))", body)
    if mutates_campaign:
        check(re.search(r"if\s*\(\s*!isServer\s*\|\|\s*\{isRemoteExecuted\}", body) is not None,
              f"campaign mutation lacks local-server guard: {path.name}")

heat = config_numbers(cpp_class_body(contraband_config, "Heat"))
required_heat = {
    "maximum", "successSmall", "successStandard", "successLarge",
    "failureSmall", "failureStandard", "failureLarge", "supplierLostBonus",
    "buyerLostBonus", "cargoLostBonus", "decayAmount", "decayInterval",
    "maximumRoutePressure", "maximumRoutePremium", "maximumHeatPremium",
}
check(required_heat <= heat.keys(), f"Heat config is missing: {sorted(required_heat - heat.keys())}")
if required_heat <= heat.keys():
    check(heat["maximum"] == 100, "Heat maximum must be 100")
    check(0 < heat["decayAmount"] <= heat["maximum"], "Heat decay amount is invalid")
    check(heat["decayInterval"] > 0, "Heat decay interval must be positive")
    check(0 <= heat["maximumRoutePressure"] <= heat["maximum"], "Heat route pressure is invalid")
    check(0 <= heat["maximumRoutePremium"] <= 1, "route payout premium is invalid")
    check(0 <= heat["maximumHeatPremium"] <= 1, "direct heat payout premium is invalid")
    success = [heat[f"success{tier}"] for tier in ("Small", "Standard", "Large")]
    failure = [heat[f"failure{tier}"] for tier in ("Small", "Standard", "Large")]
    integer_heat_keys = {
        "maximum", "successSmall", "successStandard", "successLarge",
        "failureSmall", "failureStandard", "failureLarge", "supplierLostBonus",
        "buyerLostBonus", "cargoLostBonus", "decayAmount", "decayInterval",
        "maximumRoutePressure",
    }
    check(all(heat[key].is_integer() for key in integer_heat_keys), "Heat point values must be integers")
    check(success[0] < success[1] < success[2], "success Heat must increase by tier")
    check(failure[0] < failure[1] < failure[2], "failure Heat must increase by tier")
    check(all(failed > succeeded for failed, succeeded in zip(failure, success)),
          "failure Heat must exceed success Heat for every tier")
    check(all(0 <= heat[key] <= heat["maximum"] for key in (
        "supplierLostBonus", "buyerLostBonus", "cargoLostBonus"
    )), "Heat failure bonuses are invalid")

offers_body = cpp_class_body(contraband_config, "Offers")
offers = config_numbers(offers_body)
required_offers = {
    "lifetime", "minimumBoardSize", "baseBoardSize", "maximumBoardSize", "maximumReputationBoardBonus",
    "maximumHeatBoardPenalty", "maximumReputationPremium",
}
check(required_offers <= offers.keys(), f"Offers config is missing: {sorted(required_offers - offers.keys())}")
if required_offers <= offers.keys():
    check(offers["lifetime"] > 0 and offers["lifetime"].is_integer(), "offer lifetime must be a positive integer")
    check(
        0 < offers["minimumBoardSize"] <= offers["baseBoardSize"] <= offers["maximumBoardSize"],
        "offer board sizes are invalid",
    )
    check(all(offers[key].is_integer() for key in ("minimumBoardSize", "baseBoardSize", "maximumBoardSize")),
          "offer board sizes must be integers")
    check(offers["maximumReputationBoardBonus"] >= 0 and offers["maximumHeatBoardPenalty"] >= 0,
          "offer board adjustments are invalid")
    check(0 <= offers["maximumReputationPremium"] <= 1, "reputation payout premium is invalid")

market = config_numbers(cpp_class_body(contraband_config, "Market"))
required_market = {
    "minimum", "neutral", "maximum", "maximumPayoutAdjustment", "successChange", "failureChange",
    "recoveryAmount", "recoveryInterval", "bandThreshold",
}
check(required_market <= market.keys(), f"Market config is missing: {sorted(required_market - market.keys())}")
if required_market <= market.keys():
    check(market["minimum"] < market["neutral"] < market["maximum"], "market demand bounds are invalid")
    check(0 <= market["maximumPayoutAdjustment"] <= 1, "market payout adjustment is invalid")
    check(all(market[key] > 0 for key in ("successChange", "failureChange", "recoveryAmount", "recoveryInterval")),
          "market movement and recovery values must be positive")
    check(0 < market["bandThreshold"] < market["maximum"] - market["minimum"], "market band threshold is invalid")

network_stock = config_numbers(cpp_class_body(contraband_config, "NetworkStock"))
required_network_stock = {"syncInterval", "lowThreshold", "wellStockedThreshold"}
check(required_network_stock <= network_stock.keys(),
      f"NetworkStock config is missing: {sorted(required_network_stock - network_stock.keys())}")
if required_network_stock <= network_stock.keys():
    check(network_stock["syncInterval"] > 0, "network stock sync interval must be positive")
    check(0 <= network_stock["lowThreshold"] < network_stock["wellStockedThreshold"] <= 1,
          "network stock band thresholds are invalid")

network_body = cpp_class_body(contraband_config, "Network")
network = config_numbers(network_body)
network_thresholds = config_number_array(network_body, "progressThresholds")
required_network = {
    "establishedOriginPreference", "entrenchedOriginPreference", "establishedInvestmentDiscount",
    "entrenchedInvestmentDiscount", "establishedStockBonus", "entrenchedStockBonus",
    "exposedBenefitMultiplier", "exposedEndpointRisk", "genericChannelBenefitMultiplier",
    "matchingChannelPreference",
}
check(required_network <= network.keys(), f"Network config is missing: {sorted(required_network - network.keys())}")
check(len(network_thresholds) == 3, "Network must define exactly three progress thresholds")
if len(network_thresholds) == 3:
    check(0 < network_thresholds[0] < network_thresholds[1] < network_thresholds[2],
          "Network progress thresholds must be positive and strictly increasing")
    check(all(value.is_integer() for value in network_thresholds), "Network progress thresholds must be integers")
if required_network <= network.keys():
    check(0 <= network["establishedOriginPreference"] <= network["entrenchedOriginPreference"] <= 20,
          "Network origin preferences are invalid")
    check(0 <= network["establishedInvestmentDiscount"] <= network["entrenchedInvestmentDiscount"] <= 0.2,
          "Network investment discounts are invalid")
    check(0 <= network["establishedStockBonus"] <= network["entrenchedStockBonus"] <= 10,
          "Network stock bonuses are invalid")
    check(0 <= network["exposedBenefitMultiplier"] <= 1, "Network exposed benefit multiplier is invalid")
    check(0 <= network["exposedEndpointRisk"] <= 20, "Network exposed endpoint risk is invalid")
    check(0 < network["genericChannelBenefitMultiplier"] <= 1,
          "Network generic channel benefit multiplier is invalid")
    check(0 <= network["matchingChannelPreference"] <= 20, "Network channel preference is invalid")

route_exposure = config_numbers(cpp_class_body(contraband_config, "RouteExposure"))
required_route_exposure = {
    "maximum", "successIncrease", "failureIncrease", "severeFailureBonus", "decayInterval",
    "decayAmount", "maximumRiskPressure", "maximumPayoutContribution",
}
check(required_route_exposure <= route_exposure.keys(),
      f"RouteExposure config is missing: {sorted(required_route_exposure - route_exposure.keys())}")
if required_route_exposure <= route_exposure.keys():
    check(route_exposure["maximum"] == 100, "RouteExposure maximum must be 100")
    check(0 < route_exposure["successIncrease"] < route_exposure["failureIncrease"] <= route_exposure["maximum"],
          "RouteExposure success/failure increases are invalid")
    check(0 <= route_exposure["severeFailureBonus"] <= route_exposure["failureIncrease"],
          "RouteExposure severe failure bonus is invalid")
    check(route_exposure["decayInterval"] > 0 and route_exposure["decayAmount"] > 0,
          "RouteExposure decay values must be positive")
    check(0 <= route_exposure["maximumRiskPressure"] <= 40, "RouteExposure risk pressure is invalid")
    check(0 <= route_exposure["maximumPayoutContribution"] <= 0.2,
          "RouteExposure payout contribution is invalid")

incidents = config_numbers(cpp_class_body(contraband_config, "Incidents"))
required_incidents = {
    "minimumHeat", "checkInterval", "cooldown", "chance", "deadline", "minimumProgress",
    "stockLoss", "stockRecovery", "heatSuccessReduction", "heatFailureIncrease",
}
check(required_incidents <= incidents.keys(), f"Incidents config is missing: {sorted(required_incidents - incidents.keys())}")
if required_incidents <= incidents.keys():
    check(0 <= incidents["minimumHeat"] <= 100, "incident heat threshold is invalid")
    check(incidents["checkInterval"] > 0 and incidents["cooldown"] >= incidents["checkInterval"],
          "incident timing is invalid")
    check(0 < incidents["chance"] <= 1, "incident chance is invalid")
    check(incidents["deadline"] > 0, "incident deadline must be positive")
    check(incidents["minimumProgress"] in network_thresholds[1:],
          "incident minimum progress must be a developed Network threshold")
    check(all(incidents[key] >= 0 for key in (
        "stockLoss", "stockRecovery", "heatSuccessReduction", "heatFailureIncrease"
    )), "incident stock/heat changes must be non-negative")

component_contract = read(ADDON / "script_component.hpp")
for definition in (
    "#define STATE_FIELD_COUNT 3", "#define LEGACY_NETWORK_RECORD_FIELD_COUNT 3",
    "#define NETWORK_RECORD_FIELD_COUNT 4", "#define NETWORK_CHANNELS_INDEX 3",
    "#define ROUTE_RECORD_FIELD_COUNT 3",
):
    check(definition in component_contract, f"persistent-state structural definition changed or is missing: {definition}")

tiers_body = cpp_class_body(contraband_config, "Tiers")
effects_body = cpp_class_body(contraband_config, "Effects")
modifiers_body = cpp_class_body(contraband_config, "Modifiers")
channels_body = cpp_class_body(contraband_config, "Channels")
archetypes_body = cpp_class_body(contraband_config, "Archetypes")
major_deals_body = cpp_class_body(contraband_config, "MajorDeals")
commodities_body = cpp_class_body(contraband_config, "Commodities")
tier_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", tiers_body)
effect_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", effects_body)
modifier_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", modifiers_body)
channel_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", channels_body)
archetype_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", archetypes_body)
commodity_ids = re.findall(r"\bclass\s+([A-Za-z][A-Za-z0-9_]*)\s*\{", commodities_body)
for label, ids in (("tier", tier_ids), ("effect", effect_ids), ("modifier", modifier_ids),
                   ("channel", channel_ids), ("archetype", archetype_ids), ("commodity", commodity_ids)):
    check(len(ids) == len(set(ids)), f"duplicate {label} config ID")

check(set(channel_ids) == {"local", "diverted", "synthetic", "imported"}, "initial channel profile set is invalid")
check(set(archetype_ids) == {"direct", "bulk", "dead_drop", "relay"}, "initial archetype set is invalid")
for effect_id in effect_ids:
    values = config_numbers(cpp_class_body(effects_body, effect_id))
    required = {"aimCoef", "animSpeedCoef", "staminaTick", "tick"}
    check(required <= values.keys(), f"{effect_id} has incomplete effect config")
    if required <= values.keys():
        check(all(math.isfinite(value) for value in values.values()), f"{effect_id} effect values must be finite")
        check(0 < values["aimCoef"] <= 10 and 0 < values["animSpeedCoef"] <= 10,
              f"{effect_id} effect coefficients must be positive and bounded")
        check(0 < values["tick"] <= 300 and -100 <= values["staminaTick"] <= 100,
              f"{effect_id} effect tick/stamina values are invalid")

location_categories = {"city", "control", "outpost", "factory", "resource", "seaport", "milbase", "airport", "administration"}
for channel_id in channel_ids:
    channel = cpp_class_body(channels_body, channel_id)
    preferred = config_string_array(channel, "preferredCategories")
    weights = config_number_array(channel, "preferredWeights")
    fallback = config_string_array(channel, "fallbackCategories")
    values = config_numbers(channel)
    check(bool(config_text(channel, "name")) or "name = CSTRING(" in channel, f"{channel_id} channel name is missing")
    check(bool(preferred) and len(preferred) == len(weights), f"{channel_id} preferred categories/weights are invalid")
    check(len(preferred) == len(set(preferred)) and len(fallback) == len(set(fallback)),
          f"{channel_id} channel categories contain duplicates")
    check(set(preferred + fallback) <= location_categories, f"{channel_id} references an invalid location category")
    check(all(weight >= 0 for weight in weights), f"{channel_id} has a negative category weight")
    check(0 < values.get("fallbackWeight", 0) <= 1, f"{channel_id} fallback weight is invalid")

required_archetype = {
    "smallWeight", "standardWeight", "largeWeight", "minimumReputation", "crateMinimum", "crateMaximum",
    "investmentMultiplier", "payoutMultiplier", "stockMultiplier", "heatMultiplier", "exposureMultiplier",
    "deadlineMultiplier", "riskBonus",
}
for archetype_id in archetype_ids:
    body = cpp_class_body(archetypes_body, archetype_id)
    values = config_numbers(body)
    check(required_archetype <= values.keys(), f"{archetype_id} has incomplete archetype config")
    if required_archetype <= values.keys():
        check(all(values[key] >= 0 for key in ("smallWeight", "standardWeight", "largeWeight")),
              f"{archetype_id} has a negative eligibility weight")
        check(0 <= values["minimumReputation"] <= 100, f"{archetype_id} reputation threshold is invalid")
        check(1 <= values["crateMinimum"] <= values["crateMaximum"] <= 3
              and values["crateMinimum"].is_integer() and values["crateMaximum"].is_integer(),
              f"{archetype_id} crate range is invalid")
        check(all(values[key] > 0 for key in ("investmentMultiplier", "payoutMultiplier", "stockMultiplier",
                                               "heatMultiplier", "exposureMultiplier", "deadlineMultiplier")),
              f"{archetype_id} has a non-positive multiplier")
        check(0 <= values["riskBonus"] <= 25, f"{archetype_id} risk bonus is invalid")
    check(set(config_string_array(body, "preferredProfiles")) <= set(channel_ids),
          f"{archetype_id} references an invalid preferred profile")
relay_values = config_numbers(cpp_class_body(archetypes_body, "relay"))
check(relay_values.get("minimumRelayLevel") in (2, 3), "Relay maturity threshold must be Established or Entrenched")
check(1 < relay_values.get("maximumDetourMultiplier", 0) <= 2, "Relay detour bound is invalid")
bulk_values = config_numbers(cpp_class_body(archetypes_body, "bulk"))
check(0 < bulk_values.get("additionalCrateScale", 0) <= 0.5, "Bulk additional-crate scale is invalid")

major_deals = config_numbers(major_deals_body)
required_major = {"minimumReputation", "minimumSupplierLevel", "chance", "investmentMultiplier", "payoutMultiplier",
                  "stockMultiplier", "heatMultiplier", "exposureMultiplier", "reputationMultiplier"}
check(required_major <= major_deals.keys(), f"MajorDeals config is missing: {sorted(required_major - major_deals.keys())}")
if required_major <= major_deals.keys():
    check(0 <= major_deals["minimumReputation"] <= 100, "major deal reputation threshold is invalid")
    check(major_deals["minimumSupplierLevel"] in (2, 3), "major deal supplier threshold is invalid")
    check(0 < major_deals["chance"] <= 0.25, "major deal chance is invalid")
    check(all(1 <= major_deals[key] <= 2 for key in required_major if key.endswith("Multiplier")),
          "major deal multipliers must be bounded between 1 and 2")

modifier_order_match = re.search(r"\bmodifierOrder\[\]\s*=\s*\{(?P<body>.*?)\};", offers_body, re.S)
modifier_order = re.findall(r'"([^"]+)"', modifier_order_match.group("body")) if modifier_order_match else []
check(len(modifier_order) == len(set(modifier_order)), "offer modifier order contains duplicates")
check(set(modifier_order) == set(modifier_ids), "offer modifier order and definitions differ")
check(set(modifier_ids) == {"routine", "urgent", "fragile", "hot", "quiet"}, "initial modifier set is invalid")
required_modifier = {
    "smallWeight", "standardWeight", "largeWeight", "reputationWeight", "heatWeight", "payoutMultiplier",
    "heatMultiplier", "deadlineMultiplier", "routeBias", "fragileDamage",
}
for modifier_id in modifier_ids:
    modifier = config_numbers(cpp_class_body(modifiers_body, modifier_id))
    check(required_modifier <= modifier.keys(), f"{modifier_id} has incomplete modifier config")
    if required_modifier <= modifier.keys():
        check(all(modifier[key] >= 0 for key in ("smallWeight", "standardWeight", "largeWeight")),
              f"{modifier_id} has invalid tier weight")
        check(all(modifier[key] > 0 for key in ("payoutMultiplier", "heatMultiplier", "deadlineMultiplier")),
              f"{modifier_id} has invalid multiplier")
        check(-1 <= modifier["routeBias"] <= 1, f"{modifier_id} route bias is invalid")
        check(0 < modifier["fragileDamage"] <= 1, f"{modifier_id} fragile damage threshold is invalid")

for tier_id in tier_ids:
    tier = config_numbers(cpp_class_body(tiers_body, tier_id))
    check({"repReward", "repPenalty", "deadline"} <= tier.keys(), f"{tier_id} has incomplete tier config")
    if {"repReward", "repPenalty", "deadline"} <= tier.keys():
        check(0 <= tier["repReward"] <= 100 and 0 <= tier["repPenalty"] <= 100,
              f"{tier_id} reputation values are invalid")
        check(tier["deadline"] > 0 and tier["deadline"].is_integer(), f"{tier_id} deadline is invalid")

order_match = re.search(r"\border\[\]\s*=\s*\{(?P<body>.*?)\};", contraband_config, re.S)
order = re.findall(r'"([^"]+)"', order_match.group("body")) if order_match else []
check(bool(order), "Contraband commodity order is missing")
check(len(order) == len(set(order)), "Contraband commodity order contains duplicates")
check(set(order) == set(commodity_ids), "Contraband commodity order and definitions differ")
hals_config = read(ADDON / "CfgHALsAddons.hpp")

commodity_profiles: list[str] = []
for commodity_id in commodity_ids:
    commodity = cpp_class_body(commodities_body, commodity_id)
    tier = config_text(commodity, "shipmentTier")
    effect = config_text(commodity, "effectProfile")
    source_profile = config_text(commodity, "sourceProfile")
    commodity_profiles.append(source_profile)
    values = config_numbers(commodity)
    check(tier in tier_ids, f"{commodity_id} references invalid shipment tier: {tier}")
    check(effect in effect_ids, f"{commodity_id} references invalid effect profile: {effect}")
    check(source_profile in channel_ids, f"{commodity_id} references invalid source profile: {source_profile}")
    required_economy = {"personalPrice", "factionPackPrice", "effectDuration", "crashDuration", "reputationRequired"}
    check(required_economy <= values.keys(), f"{commodity_id} has incomplete economy/effect config")
    if required_economy <= values.keys():
        check(all(math.isfinite(values[key]) and values[key].is_integer() for key in required_economy),
              f"{commodity_id} economy/effect values must be finite integers")
        check(0 < values["personalPrice"] <= values["factionPackPrice"] <= 1e7,
              f"{commodity_id} personal/faction prices are invalid")
        check(0 < values["effectDuration"] <= 86400 and 0 <= values["crashDuration"] <= 86400,
              f"{commodity_id} effect durations are invalid")
        check(0 <= values["reputationRequired"] <= 100, f"{commodity_id} reputation requirement is invalid")
        item_class = config_text(commodity, "itemClass")
        check(config_numbers(cpp_class_body(hals_config, item_class)).get("price") == values["personalPrice"],
              f"{commodity_id} HALs price differs from authoritative personal price")
    payout_keys = {"smugglingBuyPrice", "smugglingSellMin", "smugglingSellMax"}
    check(payout_keys <= values.keys(), f"{commodity_id} has incomplete smuggling payout config")
    if payout_keys <= values.keys():
        check(
            0 < values["smugglingBuyPrice"] <= values["smugglingSellMin"] <= values["smugglingSellMax"],
            f"{commodity_id} has invalid smuggling payout range",
        )
    stock_keys = {"networkStockMax", "networkStockStart", "networkStockReplenish", "factionPackQuantity"}
    check(stock_keys <= values.keys(), f"{commodity_id} has incomplete network stock config")
    if stock_keys <= values.keys():
        check(all(values[key].is_integer() for key in stock_keys), f"{commodity_id} network stock values must be integers")
        check(0 <= values["networkStockStart"] <= values["networkStockMax"],
              f"{commodity_id} starting network stock is invalid")
        check(0 < values["networkStockReplenish"] <= values["networkStockMax"],
              f"{commodity_id} replenishment is invalid")
        check(0 < values["factionPackQuantity"] <= values["networkStockMax"],
              f"{commodity_id} faction pack exceeds network stock capacity")
        item_class = config_text(commodity, "itemClass")
        hals_item = cpp_class_body(hals_config, item_class)
        hals_values = config_numbers(hals_item)
        check(hals_values.get("stock") == values["networkStockStart"],
              f"{commodity_id} HALs stock differs from configured starting network stock")

check(set(commodity_profiles) == set(channel_ids), "configured commodities must exercise every source profile")


if ERRORS:
    for error in ERRORS:
        print(f"ERROR: {error}")
    sys.exit(1)

print(f"OK: repository invariants valid ({len(function_files)} SQF functions across {len(addons)} addons)")
