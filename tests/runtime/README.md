# Runtime verification

Run `smoke.sqf` on the dedicated server and one connected client after Antistasi initializes. The RPT must end with `[ctb][TEST] COMPLETE failures=0` where the script applies.

The smoke check verifies the packaged ACE request/callback wiring without consuming items. Verify actual networking and effects with the substance-use rows below.

For shipment tests, run `watch_contract.sqf` on the server before funding the shipment. Valid transitions are `GENERATING -> ACTIVE -> SUCCEEDED -> CLEANUP` or `GENERATING/ACTIVE -> CLEANUP`.

## Manual checks

| Scenario | Procedure | Pass |
| --- | --- | --- |
| Faction purchase / funds | Buy with sufficient funds, then repeat below the required balance. | First purchase deducts once and adds the configured quantity; second changes neither balance nor arsenal. |
| Personal Arms Dealer purchase | Buy an unlocked drug repeatedly through the HALs Arms Dealer. | Each purchase charges player money once, adds one item, and stock remains available. |
| Invalid request | Submit an unknown commodity and a malformed request. | No balance, arsenal, state, task, or contract change. |
| Concurrent faction requests | Two clients request a purchase against a balance that can fund only one. | At most one succeeds and the treasury never goes negative. |
| Offer decline | Choose a commodity, inspect the native offer menu, then decline. | Commodity, investment, sale value, route risk, and heat bands appear; decline changes no balance, task, contract, state, or escrow. |
| Offer replay / ownership | Replace or expire an offer, submit its old ID, submit another player's ID, and double-click Accept. | Stale/wrong/replayed requests fail; at most one contract starts and one investment is deducted. |
| Offer revalidation | Open an offer, then start another contract or reduce treasury below its cost before accepting. | Accept fails without double spend or a second active contract. |
| Route-generation rejection | Remove all valid anchors/towns, record faction funds and heat, then choose a shipment. | No offer or contract is created and neither faction funds nor heat changes. |
| Generation success | Accept a normal offer. | Investment and `[contractId,cost]` escrow save together; watcher logs `GENERATING -> ACTIVE`; supplier, buyer, crate, native task, route positions, base/final risk, heat snapshot, and fixed payout exist. |
| Generation failure/refund | After accepting, force supplier, buyer, crate, or task creation to fail. | Contract cleans up, the task category and escrow clear, the faction cost is refunded once, and heat doesn't change. |
| Correct delivery / success heat | Deliver the original unloaded crate within 10 m and interact within 5 m. | Payout, reputation, and configured success heat apply once; cleanup begins immediately and clears the task, physical state, contract, and escrow. |
| Failed shipment / failure heat | Let an active shipment time out. | Reputation falls once and heat rises once by the tier failure value, which is larger than its success value. |
| Failure heat modifiers | In separate shipments, lose the crate, buyer, and supplier before pickup. | Each failure adds its configured bonus exactly once on top of tier failure heat; timeout adds no bonus. |
| Duplicate delivery/cleanup | Trigger delivery or cleanup twice as closely as practical. | Payout, reputation, and heat change only once. |
| Risk and payout | Generate contracts at low and high heat across several routes. | Stored risk and payout stay bounded; higher physical risk and heat can raise payout, while the accepted payout never changes afterward. |
| Continuous route bias | Generate several offers each near heat 0, 50, and 100 and compare candidate/selected RPT risk. | Low heat strongly favors the easier of two candidates, 50 is neutral, and high heat strongly favors the harder without becoming deterministic. Enemy cities affect exposure risk but do not reject otherwise valid supplier/buyer positions. |
| Reputation premium | Compare repeated equivalent offers at reputation 0, 60, 80, and 100. | Sale values receive a small, smoothly increasing bonus through 100; route risk remains the main variable premium. |
| Heat cooldown | Set positive heat with no contract, wait through a decay interval, then repeat during `GENERATING`, `ACTIVE`, and `CLEANUP`. | Heat falls by the configured amount only on an idle tick, never below zero, and only changed ticks save state. |
| Heat bounds | Complete and fail shipments near 100 heat, then let heat fully cool. | Heat never exceeds 100 or drops below 0. |
| Wrong/copied crate | Bring another identical crate to the buyer. | Delivery fails and the original shipment stays active. |
| Lost crate/contact before pickup | Delete or destroy the crate, supplier, or buyer before pickup. | Shipment fails, reputation penalty applies once, and cleanup finishes. |
| Supplier lost after pickup | Advance the task to the buyer, then delete or destroy the supplier. | Shipment stays active and the intact crate can still be delivered. |
| Logistics cleanup, unloaded | End a shipment with the crate unloaded. | Crate, actions, JIP keys, task, and contacts are removed. |
| Logistics cleanup, loaded | Load the crate into an Antistasi vehicle, then force cleanup. | Cargo state, seats/turrets, mass, locks, and unload actions are restored. |
| Stuck `LoadingCargo` | Leave `LoadingCargo=true` during cleanup. | Cleanup waits no more than about 15 seconds, logs the timeout, then finishes. |
| Crate deleted while loaded | Delete the shipment crate while it is in Logistics Cargo. | The stored transport reference repairs the cargo entry, mass, and locks. |
| JIP | Join after the shipment reaches `ACTIVE`. | The joining client gets crate/buyer actions; no purchase, payout, or request is replayed. |
| Respawn | Use a substance and respawn during its effect or crash. | Old effect state is cleared and the `Substances` ACE action is available after respawn. |
| ACE substance request/callback | With one `ctb_BrownBrown` and no active effect, click its ACE self-action on a connected client. Repeat with cannabis after the effect/crash expires. | Each use changes item count/state from `[1, ""]` to `[0, "ACTIVE"]`; Brown Brown plays snort and cannabis plays inhale; each substance's `useMessage` appears and its gameplay effect starts once. |
| Local/forged substance callback | With one `ctb_BrownBrown` and no active effect, locally run `["brown_brown", ""] call ctb_fnc_useDrug`, then `["brown_brown", ""] remoteExecCall ["ctb_fnc_useDrug", clientOwner]` from a non-server client. | After each attempt, item count/state remains `[1, ""]` and no effect starts. |
| Blocked substance use | Try another Contraband substance during an active effect/crash and while incapacitated. | No second item is consumed and normal Arma system chat reports why use is blocked, without a mod-name prefix. |
| Substance notifications | Use a substance, then try a second dose while active. Repeat after effect/crash expiry with no radio equipped. | Success and rejection appear in the actual Arma chat box through `systemChat`, with no leading `*`, mod-name prefix, custom colors or overlay. Success preserves the localized wording after the `* ` marker; rejection reads `You can't use another substance right now.` |
| Comedown notification | Use each substance with a crash and observe `ctb_drugState` through `ACTIVE -> CRASH` and at least two subsequent crash ticks. | After the configured effect duration, exactly one localized `crashMessage` appears in normal system chat at the transition. No prefix, overlay, repeated message during crash ticks, or message at crash expiry; the configured crash duration is respected within one effect tick. |
| Caffeine expiry | Use caffeine tablets and observe expiry after 360 seconds. | State clears directly from `ACTIVE`, with no `CRASH` phase or crash message. |
| ACE Medical | Enable ACE Medical and test every effect profile. | One item is consumed; effects expire without changing wounds or persistent medical state. |
| ACE Advanced Fatigue | Enable Advanced Fatigue and test stimulant/crash profiles. | ACE fatigue responds without vanilla stamina writes; the duty factor expires. |
| ACE Medical + Advanced Fatigue | Enable both and test every profile. | Consumption, expiry, crash cleanup, and respawn cleanup succeed. |
| Legacy save load | Load a valid legacy `[enabled,reputation]` save. | It loads as `[enabled,reputation,0]` without disabling Contraband. |
| New persistence | Change heat through a shipment, save, and restart the same campaign. | `[enabled,reputation,heat]` reloads unchanged; active shipment state doesn't. |
| Escrow restart recovery | Accept an offer, confirm the deduction and saved escrow, then terminate before completion and restart the same campaign twice. | First restart refunds the investment and clears escrow; second restart issues no additional refund. |
| Campaign copy/new | Copy a campaign with heat and unresolved escrow, then start a new campaign. | Copy keeps the three main state values but neither copied nor new campaign receives an escrow refund; new starts `[false,0,0]`. |
| Invalid escrow | Put malformed `ctb_escrow` values in disposable saves and restart. | No money is created, the bad saved value is preserved, and the RPT reports the invalid escrow. |
| Invalid saved state | Put an invalid `ctb_state` value in a disposable test campaign and open the menu. | The addon stays disabled, keeps the bad value untouched, and reports that Contraband is unavailable. |

Only mark a row complete when the dedicated-server/client RPT shows the expected result.
