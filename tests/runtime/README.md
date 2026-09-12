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
| Generation success | Fund a normal route. | Watcher logs `GENERATING -> ACTIVE`; supplier, buyer, crate, and native task exist. |
| Generation failure/refund | Prevent a valid route from being generated. | Contract cleans up, the task category clears, and the faction cost is refunded once. |
| Correct delivery | Deliver the original unloaded crate within 10 m and interact within 5 m. | Payout and reputation apply once; state reaches `SUCCEEDED` then `CLEANUP`. |
| Duplicate delivery | Trigger delivery twice as closely as practical. | Only the first can pay or reward. |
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
| Persistence | Establish the network/reputation, save, and restart the same campaign. | `[enabled,reputation]` reloads unchanged; active shipment state doesn't. |
| Campaign copy/new | Copy the campaign, then start a new campaign. | Copy keeps progression; new campaign starts `[false,0]`. |
| Invalid saved state | Put an invalid `ctb_state` value in a disposable test campaign and open the menu. | The addon stays disabled, keeps the bad value untouched, and reports that Contraband is unavailable. |

Only mark a row complete when the dedicated-server/client RPT shows the expected result.
