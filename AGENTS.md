# Repository rules

## Before editing

- Read the affected `config.cpp`, `script_component.hpp`, function, and direct callers first.
- Trace PREP/XEH registration and any CBA event or remote-execution path involved in the change.
- Keep changes focused on the request. Don't mix in unrelated cleanup.
- Reuse Arma, CBA, ACE, Antistasi, or existing project code before adding helpers, abstractions, or dependencies.
- Fix shared problems where they actually originate instead of adding caller-specific workarounds.

## Code style

- Follow ACE3/CBA conventions where they fit the project.
- The component is `addons/main`; `$PBOPREFIX$` is `x\ctb\addons\main`.
- Use four spaces, LF, UTF-8, no tabs, and no trailing whitespace.
- Keep `config.cpp` as an include index; put substantial config in focused headers.
- Keep one SQF function per `functions/fnc_*.sqf` file.
- Include `../script_component.hpp` first in normal SQF functions.
- Use ACE-style function headers: `Author`, `Arguments`, `Return Value`, `Example`, `Public`.
- Register normal functions with `PREP()` in `XEH_PREP.hpp` and compile them during CBA preInit.
- Use `FUNC`/`QFUNC`, `GVAR`/`QGVAR`, and path macros inside first-party code.
- Put user-facing strings in `stringtable.xml`.
- Use CBA scheduling for recurring/deferred work.
- Keep functions under 250 lines unless the structure clearly reads better otherwise.
- Don't add dependencies when the engine, CBA, ACE, or current dependencies already solve the problem.

## A3UE Contraband rules

- First-party names use `ctb_fnc_*` and `ctb_*`.
- Keep the commander path `missionMenu -> actions -> request` intact.
- Shipment creation, faction money, payouts, reputation, delivery, cleanup, and item authorization stay server-side.
- Persist only the defined campaign state. Active shipments stay runtime-only.
- Substance use stays split between server authorization/consumption and the approved local client effect.
- Keep Antistasi integration code narrow. Re-check upstream behavior before changing code marked with `ponytail:`.
- When renaming a first-party symbol or key, update every definition, caller, test, and document in the same change.

## Repository hygiene

- Don't commit credentials, local machine state, HEMTT output, caches, or private BI keys.
- Don't add contributor/process files that a one-owner repository doesn't use.
- Add a focused runnable check when changing non-trivial state, persistence, authorization, networking, or parsing logic.

## Checks

```text
python tools/validate_source.py
hemtt check --pedantic
hemtt build
```

Use `tests/runtime/smoke.sqf` and `tests/runtime/watch_contract.sqf` for behavior that needs a live Antistasi/ACE environment.
