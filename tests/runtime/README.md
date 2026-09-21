# Runtime verification

Run `smoke.sqf` on the dedicated server and one connected client after Antistasi initializes. The RPT must end with `[ctb][TEST] COMPLETE failures=0` where the script applies.

The smoke check verifies the packaged ACE request/callback wiring without consuming items. Verify actual networking and effects with the substance-use rows below.

For shipment tests, run `watch_contract.sqf` on the server before funding the shipment. Valid transitions are `GENERATING -> ACTIVE -> SUCCEEDED -> CLEANUP` or `GENERATING/ACTIVE -> CLEANUP`. The watcher also checks accepted endpoint IDs, route exposure, market, stock, modifier, duration, and payout snapshots. Run `watch_incident.sqf` before provoking a recovery incident; it checks the equivalent lifecycle and physical stash snapshot.

## Manual checks

| Scenario | Procedure | Pass |
| --- | --- | --- |
| Faction purchase / funds | Buy with sufficient funds, then repeat below the required balance. | First purchase deducts once and adds the configured quantity; second changes neither balance nor arsenal. |
| Personal Arms Dealer purchase | Buy an unlocked drug through the HALs Arms Dealer and compare `ctb_stock` before and after. | The purchase charges player money once, adds one item, and consumes exactly one authoritative network-stock unit. |
| Shared offer board | Open Smuggling concurrently on two clients, close/reopen it repeatedly, and inspect every entry. | Both clients see the same offer IDs and fixed details until acceptance or expiry; reopen does not reroll. |
| Offer decline | Back out of one offer and reopen the board. | The board, route, modifier, investment, and payout are unchanged; no balance, task, state, or escrow changes. |
| Offer expiry | Record the board, wait past its configured lifetime without accepting, then reopen it. | The next request replaces the expired board once and both clients see the replacement. |
| Offer acceptance | Let both clients view the board, accept one offer, then request Smuggling again. | Acceptance invalidates the whole board and no usable board appears while the shipment is active. |
| Simultaneous Accept | Both clients accept the same or different current offers as closely as practical. | At most one shipment starts, one investment is deducted, one escrow exists, and treasury never goes negative. |
| Invalid request | Submit an unknown commodity and a malformed request. | No balance, arsenal, state, task, or contract change. |
| Concurrent faction requests | Two clients request a purchase against a balance that can fund only one. | At most one succeeds and the treasury never goes negative. |
| Offer replay / fabrication | Replace or expire a board, submit its old ID and a fabricated ID, then double-click Accept on a current offer. | Stale/fabricated/replayed requests fail; at most one contract starts and one investment is deducted. |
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
| Network access pressure | Compare boards at low reputation/high heat and high reputation/low heat, including CRITICAL heat. | Pressure reduces board size and premium access, trust broadens it, and CRITICAL still permits at least one offer when a route is available. |
| Heat cooldown | Set positive heat with no contract, wait through a decay interval, then repeat during `GENERATING`, `ACTIVE`, and `CLEANUP`. | Heat falls by the configured amount only on an idle tick, never below zero, and only changed ticks save state. |
| Heat bounds | Complete and fail shipments near 100 heat, then let heat fully cool. | Heat never exceeds 100 or drops below 0. |
| Wrong/copied crate | Bring another identical crate to the buyer. | Delivery fails and the original shipment stays active. |
| Lost crate/contact before pickup | Delete or destroy the crate, supplier, or buyer before pickup. | Shipment fails, reputation penalty applies once, and cleanup finishes. |
| Supplier lost after pickup | Advance the task to the buyer, then delete or destroy the supplier. | Shipment stays active and the intact crate can still be delivered. |
| Demand response | Complete the same commodity repeatedly, then fail one active shipment and inspect `ctb_market`. | Success lowers only that commodity's demand; gameplay failure raises it modestly; generation failure and decline do not change it. |
| Demand recovery | Move values above and below neutral, leave Contraband idle, and wait through recovery ticks. | Every changed value moves one configured step toward neutral, neutral remains fixed, and unrelated commodity values stay independent. |
| Demand-priced snapshot | Generate a comparable offer at low, normal, and high demand, then change demand before accepting one. | Payout follows demand by the configured modest multiplier and acceptance keeps the exact displayed payout and demand snapshot. |
| Shipment stock replenishment | Complete a shipment near and at its commodity's stock maximum. | Cleanup adds the configured replenish amount exactly once and clamps stock at maximum. |
| Faction stock consumption | Buy a faction pack with enough stock, then retry with less than the configured pack quantity. | Success consumes the pack quantity and charges once; rejection changes neither stock, faction money, nor arsenal. |
| Stock bounds and recovery | Exhaust one commodity through purchases, inspect HALs and faction supply, then request Smuggling for it. | Consumer purchases stop at zero, stock never exceeds max, and upstream offers remain possible so a successful shipment can replenish it. |
| Routine modifier | Accept a routine offer. | Baseline payout, heat, route selection, cargo rules, and tier deadline apply. |
| Urgent modifier | Compare an urgent offer with its tier baseline. | Its accepted deadline is materially shorter and its fixed payout is moderately higher. |
| Fragile modifier | Damage the tracked crate beyond the offer threshold before delivery. | The monitor records `CARGO_DAMAGED`; normal failure cleanup applies exactly once and no payout is granted. |
| Hot modifier | Compare hot and routine offers/routes and complete or fail one. | Hot biases toward physical danger, pays more, and multiplies resulting heat as configured. |
| Quiet modifier | Compare quiet and routine offers/routes and complete or fail one. | Quiet biases safer, pays less, and reduces resulting heat as configured. |
| Tier deadlines | Inspect and accept small, standard, and large offers, including non-routine modifiers. | Accepted durations derive from the configured tier deadline and modifier; task text shows the same minute limit. |
| Network status | Inspect status with and without an active contract and under varied demand/stock. | The native hint remains concise and readable while showing reputation, heat, offer count, market extremes, low stock, and current contract details. |
| Network progression | Start with empty `ctb_network`; complete the same endpoint pair once, four times, and eight times, then separately fail and invoke cleanup twice. | Supplier/distributor roles progress deterministically through Contact, Established, and Entrenched; failure creates nothing and duplicate cleanup adds nothing. |
| Network persistence/copy | Save and restart with network/route records, load an old save without them, copy the campaign, then inject malformed/duplicate/foreign-marker records in a disposable save. | Valid compact records survive restart/copy; missing values become empty; malformed, duplicate, and unavailable-location data is safely sanitized without rewards. |
| Territory response | Develop a relationship, switch its Antistasi owner between rebels and an enemy, then recapture it. | The same record remains; benefits are full when secured, reduced when exposed, and return after recapture. |
| Route memory | Complete and fail the same corridor, including a severe cargo loss; generate comparable offers, then accelerate decay to zero. | Success adds the small configured amount, failure adds more, severe loss adds its bonus, risk/selection respond, exposure clamps at 100, and zero records are pruned. |
| Immutable endpoint snapshot | Accept an offer, then change territory and mutate the persistent route record. | The contract retains its displayed origin, destination, exposure, component risks, benefits, investment, and payout. |
| Incident eligibility/exclusion | Test below minimum heat, with no exposed developed relationship, during a shipment, and then at high heat with one valid exposed relationship after cooldown. | Only the last case can create one incident; shipment and incident state never overlap. |
| Incident physical recovery | Run `watch_incident.sqf`, load/move the stash with Logistics, try a copied crate, then unload the original within 10 m of Petros and report within 5 m. | The copied crate is rejected; the original completes once, preserves the relationship, applies configured stock/heat recovery once, and cleans task/actions/JIP/cargo. |
| Incident failure | In separate runs, time out and destroy a loaded stash while recording both roles and unrelated records. | Only the threatened role falls exactly one maturity level, stock loss and heat penalty apply once, zero is the floor, and unrelated relationships do not change. |
| Incident multiplayer/JIP | Join during ACTIVE and have two players submit recovery together. | JIP receives crate and Petros interactions; only one request resolves state and no reward, stock, heat, or cleanup replays. |
| Incident Logistics cleanup | Resolve/fail incidents with the stash unloaded, loaded, deleted while loaded, and with stale `LoadingCargo=true`. | Cargo list, nodes, seats/turrets, mass, locks, actions and JIP keys recover; the 15-second guard prevents deadlock. |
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
| New persistence | Change heat, market demand, and network stock, save, and restart the same campaign. | `[enabled,reputation,heat]`, market, and stock reload unchanged; the board and active shipment do not. |
| Missing/invalid economic state | Load old saves without `ctb_market`/`ctb_stock`, then malformed or out-of-range values in disposable saves. | Missing/invalid market initializes neutral, stock initializes configured starts, values clamp safely, and valid main state remains enabled. |
| Escrow restart recovery | Accept an offer, confirm the deduction and saved escrow, then terminate before completion and restart the same campaign twice. | First restart refunds the investment and clears escrow; second restart issues no additional refund. |
| Campaign copy/new | Copy a campaign with heat, market, stock, and unresolved escrow, then start a new campaign. | Copy preserves valid main/market/stock progression without copying escrow; new starts `[false,0,0]` with neutral demand, configured stock, and empty escrow. |
| Invalid escrow | Put malformed `ctb_escrow` values in disposable saves and restart. | No money is created, the bad saved value is preserved, and the RPT reports the invalid escrow. |
| Invalid saved state | Put an invalid `ctb_state` value in a disposable test campaign and open the menu. | The addon stays disabled, keeps the bad value untouched, and reports that Contraband is unavailable. |

Only mark a row complete when the dedicated-server/client RPT shows the expected result.
