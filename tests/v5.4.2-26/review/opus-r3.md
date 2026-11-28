# Opus review — v5.4.2-26 r3 (collections decisions and field verification)

**Date:** 2026-11-28. **Reviewer:** Opus. **Verdict: not yet.**

One blocking item. B1: a late-fee charge can still reach the customer more than once. Two concurrent billing transactions at REPEATABLE READ both bill it, and both post it. On the ledger, a one-cent adjustment naming the posting lets the charge be posted again, as often as wanted. Round 2's item 3 (blocking) and item 4 are therefore only partly fixed. Four should-fix items:
- S1: a decision's recorded time is its transaction's start, so a crew that arrives while a core transaction is open can again be left with an execution that can never be recorded.
- S2: one disconnection reopens every closed bill of the customer, even a bill for other premises.
- S3: the invariant's comment says shared helpers are pinned elsewhere; nothing pins them, and an added trigger is not seen.
- S4: small corrections to the comments and tests.

Every other round-2 finding is fixed, and the arrival rule (item 1) works as designed: CR10 and CR10b reproduce.

## Integrity and reproduction

- The eight frozen md5s match the brief, and the brief matches `review-brief-26-r3.md5` (`d6d9b90db1da7194c5de15825ae37f7d`). The live patch, battery, race script, battery-21 and battery-22 have the same md5s as their frozen copies. **Executed.**
- I cloned `rv26opus` from `tally` and revoked TEMP from PUBLIC, tally_app and tally_core. The frozen r3 patch applied strictly (`search_path=''`, `check_function_bodies=on`) with no error. A second run printed "already applied (collections_decisions exists); nothing to do". **Executed.**
- `battery-26-frozen-r3.sql`: "battery-26: all checks passed", with 288 PASS lines. `battery-21-for-26-frozen-r3.sql`: 143 PASS lines, then "battery-21: complete". `battery-22-for-26-frozen-r3.sql`: 170 PASS lines, ending in I5. **Executed.**
- `collections-26-frozen-r3.sh rv26opus`: 19 PASS (CR1 to CR11b), no FAIL, no BROKEN. **Executed.**
- Not run: mutations, fill-manifest and ci.sh (the brief forbids them), and `migration-26.py` (it creates fixed-name databases). I read the mutation runner's classifier and its ten-case self-test.
- My probes ran as tally_app, under `app.user_id` set to the race fixtures' operator, on fixtures I committed on my clone next to the race script's. Single-transaction probes ended in ROLLBACK. The two-session races committed rows. The clone was dropped at the end and the container temp files removed.

## Round-2 findings, item by item (plan items 1–11)

| # | Finding | Status |
|---|---|---|
| 1 | A late-synced execution could never be recorded | **Fixed as designed** (CR10, CR10b, battery S1a/S1b reproduced). A gap remains while a core transaction is open: **S1**. |
| 2 | Execution at premises that passed to another customer | **Fixed.** Battery S2b, races CR11 and CR11b. The lock order can deadlock against a transfer that also cancels the order. The retry resolves it with the right outcome: N1. |
| 3 | One gated charge unlocks any number of late-fee lines | **Partly fixed.** The amount and standing checks hold (S3a–S3d). "Once" fails under REPEATABLE READ: **B1**. |
| 4 | A ledger late fee needs no decision | **Partly fixed.** A late fee with no charge is refused (S4a). "Once" fails under REPEATABLE READ and through a partial adjustment: **B1**. The "undoes a late fee" branch is unreachable: N4. |
| 5 | The order's own decision turns blocked; executed anyway | **Fixed** (S5c, refused at F2h). The lock order deadlocks against a core transaction that writes the execute decision before the order decision. The retry resolves it: N1. |
| 6 | A removed meter's block binds its location for good | **Fixed** (S6a–S6d). The rule now trusts `meter_deployments`' removal date, an app-written fact: N2. |
| 7 | Off the ladder, an ungated reminder reopens a closed bill | **Fixed for reminders.** But one location-level step reopens any closed bill of the customer: **S2**. |
| 8 | The order's `created_at` is the caller's | **Fixed.** Battery S8a–S8d. No non-superuser path sets or changes it: no SECURITY DEFINER function owned by a superuser touches `service_orders` (catalogue query, executed), and F4a freezes the column. |
| 9 | The race classifier counts unrelated failures | **Fixed** (read). `verdict()` prints FAIL only for B admitted where it must be refused, or refused by a class-23 guard where it must pass. Anything else is BROKEN. `classify()` counts a catch only when the first failure line is the named check's FAIL. The self-test covers a timeout, a lost connection, a permission error, a failed session A and an inconclusive sequential run. |
| 10 | The invariant pins less than it says | **Partly fixed.** Codex's round-2 probe 03, re-run on r3, is now caught on all four drifts (executed). The new comment claims more than is true: **S3**. |
| 11 | Comments describe round 1 | **Fixed**, except the header's test count: S4. |

My round-2 items map as follows: B1→1, B2→2, S1→3 and 4, S2→5, S3→6, S4→7, S5→8, N1 → CR9 (added), N3 → E2c (narrowed to void bills; I agree, N5).

---

## B — blocking

### B1. A late-fee charge can still be billed or posted more than once. Executed (two-session races, and one transaction).

Round 2's blocking item 3 was "one gated charge unlocks any number of late-fee lines". r3's answer is "a charge has one such line on a bill that is not void" [A12] and "one posting while that posting stands" [A13]. Both checks take the charge's advisory lock and then read the other rows. That holds only at READ COMMITTED, and the "standing" test counts any reversal as an undo.

**(a) Two bills at REPEATABLE READ.** Charge OP-CH7 ($5, gated), draft bills I8 and I9.
```
A  BEGIN REPEATABLE READ; snapshot; INSERT late_fee line on I8 billing CH7   20:06:43.41  holds 3 s
B  BEGIN REPEATABLE READ; snapshot; INSERT late_fee line on I9 billing CH7   starts 20:06:44.38
   B waits on the charge's lock; A commits at 20:06:46.415; B admitted at 20:06:46.42
read back:  OP-I8 draft late_fee 5.00 | OP-I9 draft late_fee 5.00
sanity:     a third line at READ COMMITTED → 23514 … already billed on a bill that is not void [A12]
```
After the wait, B's snapshot still predates A's line, so the EXISTS check misses it.

**(b) The ledger, the same way.** Two REPEATABLE READ sessions each posted a `late_fee` row of $5 for CH7. Both were admitted, and two postings stand. At READ COMMITTED, a third posting is refused [A13].

**(c) The ledger, through a partial adjustment.** One transaction, charge OP-CH7b ($5):
```
P3a late_fee posting of CH7b, $5                                   ADMITTED
P3b a late_fee row undoing it                                      REFUSED account_ledger_reversal_types_only_check
P3c an 'adjustment' of -0.01 naming the posting                    ADMITTED
P3d CH7b posted again, $5                                          ADMITTED
P3e another -0.01 adjustment, a third posting                      ADMITTED
net on CH7b: 14.98, three late_fee postings
```
A13's test for a standing posting is `NOT EXISTS (… u.reverses_ledger_entry_id = l.id)`. Any row naming the posting counts as undoing it, including a partial adjustment (-22's X1 allows `adjustment` and `write_off` to name an entry). This is the shape of `a-row-is-not-its-subtree`: "undone" is a fact about what is filed under the row, not about whether anything is.

**Fix:**
- Pin READ COMMITTED in `enforce_late_fee_line` and `enforce_late_fee_ledger` for a late-fee row (25000 otherwise), as `collections_subject_lock` does (`every-guard-reading-other-rows-pins-isolation`). Or raise 40001 when the lock was waited on under a snapshot that cannot see the holder's row.
- A13: a posting stops counting only when its subtree nets to zero (the -22/-23 remaining function, walked by link from the root), not when any row names it.
- Add a race for each check (two lines; two postings) at REPEATABLE READ and at READ COMMITTED, and a battery check for the cent adjustment.

On the writers (`triggers-run-as-every-writer`, executed against the catalogue): INSERT on `account_ledger` is held by tally, tally_app and tally_void. INSERT and UPDATE on `invoice_line_items` are held by tally and tally_app. The one SECURITY DEFINER writer is `void_invoice` (owner tally_void). It inserts `void_reversal` rows, which return at A13's first line. No path of an earlier role is refused by the two triggers. Two bills billing at once is not the common case, but nothing stops it: AC-47 fixes a run's instant, not its isolation. And (c) needs no concurrency at all.

---

## S — should fix

### S1. A decision is stamped with its transaction's start, so an execution judged at its arrival can still be left unrecordable while a core transaction is open. Executed (two sessions, committed).

Item 1 compares a successor's `created_at` with the arrival. `created_at` is the writer's transaction start (`stamp_log_created_at`), not its commit. A core transaction that begins before the crew arrives and commits after it carries a stamp from before the arrival:
```
A (core)  BEGIN at 20:08:17.357 (its now()); sleeps 3 s; inserts blocked successors at LZ and LV; commits 20:08:20.44
          both successors: created_at 20:08:17.357
B         crew arrives at LZ (tool clock 20:08:18.843); at LV the crew syncs at once (arrived 20:08:18.849)
LV  sync during A's transaction, citing the live eligible decision      ADMITTED
LZ  late sync after A committed, citing the decision live at 18.843    REFUSED 23514 … superseded by one recorded by 18.843 [A4]
```
- **LZ** is round 2's B1 again, inside the window. When the crew acted, the committed record showed the decision live and eligible. The block was committed later, yet it is stamped earlier, so A4 refuses the sync. The successor is blocked, so nothing can be cited: gas off, the order open, no record.
- **LV** goes the other way. The execution stands under a decision whose successor reads as "recorded" before the arrival. A replay of A4 as of the arrival, by an auditor or a later check, refuses what the database admitted.

This is `history-stamped-at-xact-start` (and AC-47's limit L7), now that `created_at` orders decisions against arrivals. The window is only as long as the core's transaction. A daily re-evaluation run as one batch transaction while crews are working makes it routine.

**Fix (measure first):**
- For LV, follow the lesson. A decision insert refuses 40001 when an execution citing the decision it supersedes, or covering its subject, is already recorded with `arrived_at` after the insert's own `now()`. Both hold the subject's lock, so the second writer sees the first's row.
- For LZ, no stamp fixes it: the arrival happened in the world while the core's transaction was open. Put it in R8 and the core's contract: decisions are written in short transactions, one subject at a time, never in a long batch.
- Battery S1b depends on one instant per transaction, so `clock_timestamp()` is not the fix.

### S2. One disconnection reopens every closed bill of its customer, even a bill for other premises. Executed (one transaction).

Item 7's rule is that "a closed bill reopens only on a gated step — a decision stands behind it". A `disconnected` or `shutoff_scheduled` step is a log line. Its decision is location-level, and the line checks neither the bill's location nor which bills the act concerns. "Gated" therefore does not mean "a decision about this bill":
```
P8a bill I7 (at LOC) written off                                              stage written_off
P8b a reminder on it                                                          stage written_off   (item 7 holds)
P8c 'disconnected' on I7, citing the execute decision of the execution at LV   ADMITTED  stage disconnected
P8d the same decision logged on race bill I1 too                              ADMITTED  stage disconnected
```
A bill written off at one premises reads as "disconnected" because gas was cut at another. R14's uniqueness (one line per decision and bill) allows one line per bill, so every closed bill of the customer can be reopened. My round-2 S4 was the same kind of harm: every reader of `dunning_stage` sees a closed bill as in collections.

**Fix:**
- A location act's log line goes only on a bill for that location (`invoices.location_id = d.location_id`), or for that order's customer and location.
- Or, the narrower option: from `resolved` or `written_off`, only a step whose decision names this bill (notice, late fee, referral) moves it.

Either fix is reversible. Fable's case (a payment plan resumes on any step) is untouched by both.

### S3. The invariant's comment says the shared helpers are pinned by their own patches; nothing pins them, and an added trigger is not seen. Executed (each drift in its own subtransaction, against all twelve `assert_*` functions).

| Drift | `assert_collections_guard_invariants` | all twelve invariants |
|---|---|---|
| Codex r2 03: policy made allow-all; `evidence_refs` loses NOT NULL; a column grant; a helper made VOLATILE | caught (0LP01, each by its own message) | — |
| `a_enforce_disconnect_order` switched to ORIGIN | caught | — |
| an extra BEFORE INSERT trigger `c_rewrite` on `dunning_events` nulling `new_stage` | **accepted** | **accepted** |
| `stamp_log_created_at` replaced by `RETURN NEW` (decisions and visits keep the caller's `created_at`, which F2f and R8 rest on) | **accepted** | **accepted** |
| `is_invoice_issued` replaced by `SELECT true` (C3b) | **accepted** | **accepted** |
| `recompute_do_not_disconnect` replaced by a no-op | **accepted** | **accepted** |
| `meter_deployments`' history guard disabled (item 6 now rests on it) | **accepted** | **accepted** |

The comment's sentence "which their own patches' invariants pin" is false for every helper named. The trigger list is checked one way only: each listed trigger must exist, but no other trigger may be absent, so an added one goes unseen. Policies and column grants are already compared as exact sets.

**Fix:**
- Pin the md5 of the earlier functions -26's guards call (`stamp_log_created_at`, `is_invoice_issued`, `recompute_do_not_disconnect`, `enforce_append_only`, `enforce_no_hard_delete`), or correct the comment to say they are unpinned.
- Compare the triggers on -26's tables and on `dunning_events` as an exact set, as the policies are.
- Add S10 checks for an extra trigger and for a replaced helper.

### S4. Small corrections. Read.

- The header says "battery-26 (286 checks)"; the battery prints 288 PASS lines, and the plan says 288.
- S4f ("a late fee undoing an entry that is not a late fee") is refused at [A13]. But a `late_fee` row may not name an entry at all (`account_ledger_reversal_types_only_check`), so A13's "or undoes one" branch can only refuse. Drop the branch, or say it is a fence, and reword the header line "or undoes one" (N4).

---

## N — notes

- **N1. The lock order is not deadlock-free, but a retry resolves both cases correctly. Executed (two sessions each).**
  - *A transfer that also cancels the order.* A ran `UPDATE service_locations` (to C2), slept 2 s, then cancelled the order. B executed the order in between. B took the order's row and waited on the location's row, and A then waited on the order's row. Result: `deadlock detected` in A. B's execution committed, the location stayed C1's, and A's retry would transfer after it (as CR11).
  - *A core transaction that writes the execute decision, then the order decision, at one location.* (The act names sort that way.) B's execution took the order's subject lock, then waited on the execute decision's. Result: `deadlock detected` in A, and B committed.
  - Both outcomes are right because the rule says "writers retry 40P01". Per `lock-order-as-a-rule`, say the order for these writers too: a transaction writing several decisions at one location writes `disconnect_order`'s before `disconnect_execute`'s, and one that transfers premises and closes their orders closes the orders first.
- **N2. Item 6 trusts an app-written removal. Predicted, from the catalogue.** tally_app may UPDATE `meter_deployments` and write `removal_date` once, with any date. A false removal of a blocked meter frees the location from that meter's block. The execution then expects another meter (or none), so the crew's true capture is a mismatch and needs a supervisor. This fails closed at execution, but it should be one sentence in R7 (`app-written-logs-are-not-guards`).
- **N3. Only executions pass `p_at`: agree. Predicted.** Other acts are recorded when they happen. One case is worth a sentence in the core's contract. A notice mailed by a batch and recorded after the core re-evaluated its subject fails A4, and its successor's window does not reach back to the mailing date. The utility then mails again, which fails toward protection.
- **N4. A13's undo branch is unreachable** (S4). Executed: P3b was refused by the CHECK, never by A13.
- **N5. Void bills only (E2c): agree.** The gated steps already need an issued bill (C3b). An ungated step on a draft bill is the core's (R7), and `battery-19`'s reminder on a draft bill is a real fixture.
- **N6. Closed bills (item 7): the rule is coherent with the forward-only ladder.** Fable's case (a plan resumes on any step; S7c, S7d) and mine (a reminder leaves a resolved or written-off bill; S7a, S7b, P8b) both hold. The gap is what "gated" binds (S2), not the rule. Today the rule is keyed on `reminder_sent`, the only ungated escalation step. Keying it on `collections_dunning_act(...) IS NULL` would keep it right if another ungated step is added (`guard-the-act-not-the-label`).
- **N7. Same-transaction successor (battery S1b): yes.** A successor and an arrival of `now()` share the transaction's instant, so the successor supersedes. A same-transaction successor with an arrival given earlier than `now()` does not, which is consistent with "the act came first".
- **N8. The tests.** CR10 and CR10b are sequential, not races (no lock wait is claimed), and they never hold a core transaction open across the arrival (S1). No race covers A12 or A13 (B1). With the invariant last, nothing is hidden. The runner still drops the patch's own call for behavioural mutations. S10a runs the invariant before R11a, so a behavioural mutation named at a check after S10a would show as missed rather than caught. 177/177 says none is.
- **N9. Void-and-rebill and the ledger. Predicted.** `void_invoice` reverts a billed charge to `pending` (or `void_pending_rebill`) and reverses the bill's `charge` row, not a `late_fee` posting. A corrected bill may bill the charge again (A12 skips the void bill), but its separate `late_fee` posting still stands, so a second posting is refused. That is right if a late fee is posted once per charge, whatever bill carries it. Say so in the late-fee contract, because after B1's subtree fix the only way to undo such a posting is an adjustment that nets it to zero.
- **N10. Residuals.** R1, R6 and R7 are not blocking as written. R8 is right in principle. It should also name S1's window and N3. Add N2 to R7.
