# Opus review — v5.4.2-26 r4 (collections decisions and field verification)

**Date:** 2026-11-28. **Reviewer:** Opus. **Verdict: not yet.**

Round 3's nine items are fixed as built, and every reproduction holds. Two blocking items remain. Both let one $5 late-fee charge reach the customer's account more than once, through ordinary writes made one after another by `tally_app`.

- **B1.** The "once" and "one route" rules look at the bill line's label, not at the charge the line names. A gated late-fee charge billed as an `adhoc` line, which is the line type for one-off charges, passes every late-fee check. It can then also be posted to the ledger, and billed again as an `adhoc` line on a second bill: $15 from one $5 charge. The charge's own row says `billed`, and the posting guard reads that row and ignores it.
- **B2.** A row that restores a reversal is held to the amount bound but not to the one-route rule. So: post the charge, write it off in full, bill it as a line, then record the write-off recovery. The fee stands on the ledger and on the bill: $10 from $5.

There are three should-fix items: the lock order against billing (S1, a deadlock was executed), two r4 properties no test or mutation checks (S2), and the line lookup has no index (S3). The notes are not blocking.

## Integrity and reproduction (executed)

- The eight frozen md5s match the brief. The brief matches `review-brief-26-r4.md5` (`c4faecc189e91d8e0653154284cf8d3b`). The live patch has the frozen patch's md5.
- I cloned `rv26opus` from `tally` and revoked TEMP from PUBLIC, tally_app and tally_core. The frozen r4 patch applied strictly (`search_path=''`, `check_function_bodies=on`) with exit 0. The second run printed "already applied (collections_decisions exists); nothing to do".
- `battery-26-frozen-r4.sql`: 323 PASS lines and "battery-26: all checks passed". `battery-21-for-26-frozen-r4.sql`: 143 PASS lines, ending "battery-21: complete". `battery-22-for-26-frozen-r4.sql`: 170 PASS lines.
- `collections-26-frozen-r4.sh rv26opus`: 26 PASS (CR1 to CR15b), no FAIL and no BROKEN, exit 0.
- Not run, as the brief requires: mutations, fill-manifest and ci.sh. I also did not run `migration-26.py` (it creates fixed-name databases), but I read the new mutations M181 to M193 and the re-anchored M168 to M173.
- My probes ran as tally_app with `app.user_id` set to the race fixtures' operator, on the fixtures the race script committed in my clone. Single-transaction probes ended in ROLLBACK. The one two-session probe (S1) committed rows on the clone. The clone is dropped. I did not read `fable-r4.md`, `codex-r4.md` or Codex's r4 probes.

## Round 3, item by item

| # | Round-3 finding | Status in r4 |
|---|---|---|
| 1 | A late-fee charge billed or posted twice by two sessions outside READ COMMITTED (my B1a, B1b) | **Fixed.** `collections_late_fee_lock` refuses with 25000 outside READ COMMITTED (CR7c and CR7d executed), and takes the lock before the charge is read. CR12 and CR13 wait on the charge, then refuse. The charge is read `FOR SHARE` after the lock, but nothing tests that read (S2). |
| 2 | A partial reversal lets the full fee post again (my B1c, the one-cent adjustment) | **Fixed for late_fee-typed rows.** T1a to T1i reproduce. My probes P4a to P4h (executed): a restoration filed one or two levels down, or naming the posting directly, or under `reference_type 'manual'`, is bounded at the charge's amount. A partial take-back of a restoration and its re-restoration net exactly 5.00. An over-reversal is refused by -23's cap, and then the repost is refused by the bound. The bound stops at the line's and the ledger row's type: see B1. |
| 3 | One charge both a bill line and its own posting | **Partly fixed.** T3a to T3d hold, and CR14 holds under concurrency. Two routes are still open: a line or ledger row of another type that names the charge (**B1**), and a restoration that brings a posting back while the charge is billed (**B2**). |
| 4 | One disconnection reopens every closed bill of the customer (my S2) | **Fixed.** T4a to T4g. Notice, late-fee and referral decisions always name the bill (A5 refuses otherwise), and disconnect decisions name a location. The rule therefore reduces to "from resolved or written_off, only a notice, a late fee or a referral about this bill moves it". A written-off bill can still be resolved (E2-6, E2-7), and E2's ladder holds (E2-1 to E2-8). |
| 5 | A decision's recorded time is its transaction's start (my S1) | **Fixed for the case a stamp can fix** (my round-3 LV case; CR15 and CR15b executed). The other case (LZ) is now stated in R8 and the core's contract. See N1 for why the check is complete. |
| 6 | The race verdicts could manufacture catches | **Fixed** (read). `two()` keeps both exit statuses. `verdict()` reports BROKEN when A failed, when B failed for another reason, when a readback failed, or when a write touched zero rows. `one()` and `expect()` treat a failed call as BROKEN. CR12 to CR14 prove an admission by reading the row back. |
| 7 | The invariant left shared helpers unpinned, and an added trigger went unseen (my S3) | **Fixed.** S10i to S10l. N3 covers what this means for later patches. |
| 8 | A13's undo branch could never admit anything | **Fixed.** The branch is gone, and S4f expects the ledger's CHECK. |
| 9 | Stale comments, weak tests (my S4) | **Fixed.** The header says 323 and CR1 to CR15b. The comments on `enforce_field_visit` and `enforce_dunning_event` are current. The battery-21 and battery-22 headers name -26. |

My other round-3 notes: N1 (the lock order for writers outside the guards) is in the header, though S1 adds one more writer. N2 (an app-written meter removal) is in R7. N3 and N9 are contract lines for the mirror, as the plan says.

---

## B — blocking

### B1. The once and one-route rules key on the line's type, not on the charge it names. A late-fee charge billed as an `adhoc` line reaches the account three times. Executed (one transaction).

`enforce_late_fee_line` returns at once unless the line's own `charge_type` is `late_fee` or `penalty`. A12's and A14's searches for "a line of this charge" likewise count only lines of those two types. But `invoice_line_items.adhoc_charge_id` names the charge whatever the line's type, and `adhoc` is the vocabulary's type for a one-off charge's line. A billing run that bills pending one-off charges generically would write exactly this. The ledger has the same gap: `collections_late_fee_net` counts only rows typed `late_fee`.

```
gated $5 late-fee charge c1 (its decision live and eligible):
P1a  'adhoc' line on draft bill DA, adhoc_charge_id = c1, $5          ADMITTED
P1b  late_fee ledger posting of c1                                     ADMITTED   (A14 sees no late_fee line)
P1c  late_fee line on draft bill DB billing c1                         refused [A14] (the posting stands)
P1d  a second 'adhoc' line on DB billing c1                            ADMITTED
     -> c1 is on the account three times: two bill lines and one posting.

c2:
P2a  late_fee posting of c2                                            ADMITTED
P2b  a 'charge' ledger row, +5, reference adhoc_charge c2              ADMITTED
P2c  an 'adjustment' row, +5, no link, reference adhoc_charge c2       ADMITTED
     collections_late_fee_net(c2) = 5.00, though $15 of c2 is on the ledger

Q1   c marked billed on DA (status 'billed', billed_on_invoice_id DA),
     billed there as an 'adhoc' line, then posted as late_fee          ADMITTED
     readback: status billed | billed on DA | 1 line | net 5.00
```

This is round 3's blocking harm (one charge reaching the account more than once) by another route. The patch's own lesson describes it: "list every route by which a fact reaches the money … a 'once' rule is one rule over all of them" (`once-on-each-route-is-twice`). It is also `guard-the-act-not-the-label`: what the database knows is which charge the row bills, and the check reads the label the caller chose.

R7's new line, "a late fee written under another charge or ledger type", does not cover this. That line is about a fee the database cannot recognise as a late fee. Here the row names the gated charge by its id, so the database can see it.

**Fix (one predicate on each side; reversible):**
- A line or ledger row that names a gated charge (`adhoc_charge_id`, or `reference_type = 'adhoc_charge'`, pointing at a charge with `collections_decision_id`) goes through the late-fee guard whatever its own type. Either refuse it unless it is typed `late_fee` or `penalty`, or count it in A12, A14 and the net. Refusing is simpler and fails closed.
- In the posting guard, also refuse while the charge itself says `billed` on a bill that is not void. The guard already holds that row `FOR SHARE`, so this costs no extra read and does not depend on how the line is labelled.
- Tests: an `adhoc` line of a gated charge, a `charge` or `adjustment` ledger row referencing one, and a posting of a charge marked `billed`.

### B2. Restoring a reversal brings a posting back while the charge is billed as a line. Executed (one transaction).

The restoration branch of `enforce_late_fee_ledger` (a positive row whose tree's root is a late-fee posting) checks only the amount bound. A14's line check, "no posting while a bill that is not void carries the charge's line", runs only on a new posting. T3e allows billing a charge once its posting has been taken back in full. Restoring that take-back is then nothing but the amount check:

```
c4:
P3e  late_fee posting of c4, $5                                        ADMITTED
P3f  write_off -5 naming it                                            ADMITTED   (net 0)
P3g  late_fee line billing c4 on draft bill DA                         ADMITTED   (T3e: nothing stands)
P3h  write_off_recovery +5 under the write-off                         ADMITTED
     collections_late_fee_net(c4) = 5.00, and the line on DA stands: $10 from one $5 charge
```

The same holds for an `adjustment` reversal followed by an `adjustment` restoration, which is the same branch. A write-off followed by a recovery is the ordinary path when a customer pays a written-off debt. A clerk undoing a reversal made in error is also ordinary. Billing the charge in between needs only the core to see "nothing stands" and pick it up.

**Fix:** in the restoration branch, apply A14's line check (and B1's "charge marked billed" check) before admitting, under the charge's lock as now. Add a battery check: posting, full write-off, line, recovery refused; and the same with an adjustment pair.

---

## S — should fix

### S1. The lock order deadlocks against billing that marks a charge billed before it writes the charge's line. Executed (two sessions, committed).

Step 3 of the header puts the charge's advisory lock before the charge's row. A billing transaction that first runs `UPDATE adhoc_charges SET status = 'billed', billed_on_invoice_id = …`, and then inserts the line, takes them the other way round:

```
A  UPDATE adhoc_charges (charge cq -> billed on DA)       23:45:52.601  holds the row
B  late_fee posting of cq                                 23:45:53.61   takes the charge's lock, waits on cq's row (FOR SHARE)
A  INSERT the late_fee line on DA                         -> waits on the charge's lock
A  ERROR 40P01 deadlock detected (… waits for ExclusiveLock on advisory lock … blocked by B)
B  posted at 23:45:56.618; readback: 0 lines, 1 posting, charge pending
```

The outcome is right: A's retry is refused by A14, and the charge is posted once. The rule still says "writers retry 40P01". But `lock-order-as-a-rule` asks that each writer's place in the rule be stated, and charge attachment is the core's ordinary billing write.

**Fix:** add a sentence to step 3 and to the core's contract. A transaction that bills a late-fee charge writes its line before it marks the charge billed, or calls `collections_late_fee_lock` first (tally_app may execute it). Predicted, same shape: -22/-23's tree lock, which `enforce_ledger_reversal` takes in an AFTER trigger, comes after the charge's lock for a restoration but before it for a transaction that writes a reversal and then a restoration. State where it falls too.

### S2. Two r4 properties are checked by no test and no mutation. Read, and one executed probe.

- **The charge read `FOR SHARE`** (item 1's second half) is not raced. Removing `FOR SHARE` from either guard would survive every check. Without it, a charge voided or waived in a transaction still in flight is read as standing and is billed or posted. Add a race: A voids the charge and holds, B bills it, B waits and is refused. Add the mutation.
- **The caller's `later_blocks` is overwritten.** Executed: an aborted visit inserted with `later_blocks = 'forged by caller'` stores NULL, and tally_app cannot UPDATE the table (42501), so the property holds today. But no battery check passes a caller value, so a mutation that drops `NEW.later_blocks := NULL` would survive (an execution overwrites the value anyway; an aborted visit would keep it). Add one check.
- The restoration branch's isolation pin is shared with the posting's (M183 removes the helper's lock for both). No test runs a restoration at REPEATABLE READ. That is minor, but it is a one-line addition to CR7d.

### S3. The line lookups by charge have no index. Read and EXPLAIN (executed on a small clone; the cost at scale is predicted).

A12's and A14's searches (`invoice_line_items WHERE adhoc_charge_id = …`) run on every late-fee line and every late-fee posting. The table has no index on `adhoc_charge_id`: EXPLAIN shows a sequential scan of `invoice_line_items`. As the owner role, that scan covers every tenant. tally_app's row security narrows it, at best, to the tenant's late-fee lines through `(tenant_id, charge_type)`. A partial index `(adhoc_charge_id) WHERE adhoc_charge_id IS NOT NULL` makes each lookup a point read. Following `measure-the-real-shape-before-limiting`: time one posting on a realistic line count before deciding, but the index is cheap and additive.

---

## N — notes

- **N1. Item 5's check is complete for the case it can fix. Read and executed (CR15).** It runs after `collections_subject_lock`. A disconnect decision's key (act, customer, no bill, location) is the same key the execution takes for its order's subject, and, through `collections_act_check`, for its execute decision's subject (A5 forces the decision's location to be the order's). So the decision either waits for an in-flight execution or sees a committed one. It is keyed on location and customer, not on meter, so a meter-level decision and a location-wide one are treated alike. It cannot refuse forever: F2f refuses an arrival after the visit's own `now()`, so a retry begun after the visit commits has a later `now()` than any arrival on record. A caller cannot supply a future arrival. An eligible decision is also refused once and passes on retry, which is harmless.
- **N2. `later_blocks` is right for what it says. Executed (T6a, T6b, T8c reproduced; caller probe above).** It is computed while the execution holds both subjects' locks, so no decision is in flight. It records blocks, not an eligible supersession after the arrival. That is the plan's wording ("not eligible"), and A4 admits an eligible supersession by design.
- **N3. The pinned helpers bind later patches of every stream. Read.** None of the nine helpers' bodies is pinned anywhere else in `tu.sql` (grep). -22 and -23 pin only the plan settings of the ledger walks. Every later battery runs the earlier invariants (R11e). So a later money-stream patch that replaces `ledger_entry_remaining`, or a disputes patch that adds a trigger on `dunning_events`, fails -26's invariant until it carries -26's manifest forward (`carried-invariant-shares-list-names`). That is the intent, but the board should say so for the other streams. The exact trigger set covers -26's four tables and `dunning_events` only. A later trigger on `account_ledger` or `invoice_line_items` that sorts after -26's guard and rewrites a guarded column goes unseen. That is acceptable (those tables carry many patches' triggers), and the comment says no more than this.
- **N4. A repost after a write-off. Executed (P3a to P3d).** After a full write-off, the charge may be posted again (net 0). The later write-off recovery is then refused by the bound. The money stands once either way, but the fee comes back as a fresh posting rather than as a recovery under the write-off. Worth one line in the late-fee contract: a written-off late fee returns by its recovery, not a new posting.
- **N5. The closed-bill rule leaves open bills as before.** A bill on a payment plan, or one still current, for other premises still moves to `disconnected` when a disconnection is logged on it (T4f and T4g; "a plan resumes on any step"). That is the settled narrower option, so it is not reopened here. It is recorded only so the choice is visible at the mirror.
- **N6. Writers of the touched tables (`triggers-run-as-every-writer`). Read.** `tally_void`'s rows (`void_reversal`, negative, under bill-charge trees) return before the root lookup. No path of `void_invoice` writes a positive row whose root is a late-fee posting, so it never reaches `collections_late_fee_lock`, which tally_void may not execute. `void_invoice` takes the charge's row but never the charge's advisory lock, so it cannot deadlock against the guards: it waits on, or is waited on by, a line or posting holding the row `FOR SHARE`.
- **N7. Race CR15 is sequential by construction** (B commits while A sleeps before its insert). Its label claims no lock wait, which is right. The case where the execution is in flight when the decision checks is covered by the lock reasoning in N1, not by a race.
- **N8. Residuals.** R1, R6, R7 and R8 as extended are not blocking. R8 now states the transaction-start window, `record_seq` and the late sync after a transfer. R7's "a late fee written under another charge or ledger type" should stay limited to fees the database cannot recognise. After B1's fix, a row that names a gated charge is the guard's, whatever its type.
