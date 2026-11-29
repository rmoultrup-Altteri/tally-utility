# Fable review: v5.4.2-26 r5 (collections decisions and field verification)

**Date:** 2026-11-28. **Verdict: not yet.**

Round 4's eight items are all built, and seven of them I could not get round. Restoring a take-back, a late fee under another type, a negative fee, the charge's row lock, the race verdicts and the lock-order words all hold as the plan says. What is left is one hole in the new written-off rule, and it is the same kind of hole as the last two rounds: the rule reads a row's type where it should read where the row sits.

- **"What is written off and not recovered" is added up from the rows typed write-off or recovery, so a recovery that is itself taken back by an ordinary adjustment still counts as recovered.** A $5 fee is posted, written off, recovered, and the recovery is then reversed by an adjustment (the correction for a recovery entered by mistake). The books now say $5 written off and nothing recovered, but the helper says nothing is written off and nothing stands. The fee can then be posted a second time, and the original write-off recovered a second time: **$10 standing on the ledger from one $5 charge**. Or it can be billed on a bill while its write-off still stands. That is B1.

Two smaller things: a late-fee charge with the amount `NaN` passes the new "above zero" rule and can be posted without limit (S1), and a restoring row may carry another late-fee charge's reference (S2).

## What I checked and how

- **Hashes:** the eight frozen files and the brief match their md5s.
- **Clone:** `rv26fable` from `tally`; TEMP revoked from PUBLIC, `tally_app`, `tally_core`; frozen r5 applied strictly, twice (second run: "already applied; nothing to do"). Dropped at the end. I wrote no file in the repository except this one. I did not read `opus-r5.md`, `codex-r5.md` or anything in `codex-r5-probes/`.
- **Reproduced:** `battery-26` 354 PASS, 0 FAIL. `collections-26.sh` on my clone: 34 PASS (CR1 to CR18b), no FAIL, no BROKEN. `collections-26.sh --selftest`: all cases pass (I count 28 cases, not 30: N6). Frozen `battery-21` 143 PASS and `battery-22` 170 PASS with -26 applied.
- **Not run:** `migration-26.py`, `mutations-26.py`, `fill-manifest.py`, `ci.sh` (none, not even `--selftest`). I read the mutation, battery and race diffs.
- **Probes:** under bash, as `tally_app` under `app.user_id` (psql with a savepoint per statement), on new bills, decisions and $5 charges of the race script's tenant, every run rolled back. Each item says **executed**, **read** or **predicted**.

---

## Round 4's findings, one by one

| Plan item | What it was | State | How I tried to get round it |
|---|---|---|---|
| 1 | A restored take-back, or a write-off's recovery, held only to the amount bound | **Fixed for restorations. The written-off count that came with it is wrong one level down: B1** | Executed: after a full take-back and a line on a draft bill, a restoring row is refused [A14] whatever its type (`adjustment`, `nsf`, `void_reversal`, `write_off_recovery`, one cent) and at any depth (level 3 and level 5 of a six-row tree). A restoration for a waived charge is refused [A13]. With no line, restorations are admitted up to the amount and refused one cent over. |
| 2 | The rules read the line's label, not the charge | **Fixed; one leftover on the restoring row (S2)** | Executed: an `adhoc` and a `misc` line naming a gated charge, refused [A15]; an existing `adhoc` line updated to name one, refused; a late-fee line retyped to `adhoc`, refused; an unlinked `charge` row and an unlinked negative `adjustment` naming one, refused; a take-back in charge 1's tree naming charge 2, refused. A charge marked billed: posting refused [A14], line on another bill refused [A12], line on its own bill admitted. |
| 3 | A negative late-fee charge posts any number of times | **Fixed for 0 and negatives; `NaN` passes (S1)** | Executed: -5 and 0 refused at insert [A1]; the amount of a pending charge cannot be changed afterwards (-23's "fixed from insert"). |
| 4 | Deadlocks the header does not name | **Fixed (words)** | Read. Step 3 and the writers paragraph name each order I and the others found. One more, from the remedy itself: N3. |
| 5 | Race evidence incomplete | **Fixed** | Read every producer; ran the self-test. See "The tests". |
| 6 | Tests weaker than the claims | **Fixed, bar one row lock (N5)** | CR14b, CR16, CR16b, CR17, CR18, CR18b pass on my clone; U6a to U6d are in the battery. |
| 7 | Line lookups by charge scan the table | **Fixed** | The index exists and the invariant pins it (the battery's invariant checks pass). On my clone's few rows the planner still scans, as it should. |
| 8 | A stale comment; the microsecond tie | **Fixed; a narrower tie is left (N2)** | Read the comment. CR15c and CR15d pass. |

My own round-4 items: B1 fixed as above except the new B1 here; S1 fixed except `NaN`; S2 fixed; S3 fixed except the restoring branch's row lock; N2 built; N3 written into the header; N4, N6, N7 are in the plan's notes for the board and the mirror.

---

## B — blocking

### B1. A recovery taken back by an adjustment still counts as recovered: $10 standing from a $5 charge (executed)

**What it does.** The new helper `collections_late_fee_written_off` answers "how much of this charge is written off and not yet recovered" by adding up, with the sign turned, every row in the charge's trees whose *type* is `write_off` or `write_off_recovery`. The guard then treats a `write_off_recovery` row as adding nothing to what the charge holds, again by its type. Both are right only while nothing else is ever filed beneath a write-off. The ledger allows an ordinary negative adjustment beneath a recovery (that is how a recovery entered by mistake is taken back). After one, the money is written off and unrecovered again, but the helper still nets the write-off against the recovery and answers zero, and the ledger's net is zero too. The charge looks wholly taken back.

**Runs (as `tally_app`, one $5 charge each, rolled back; the state line is the patch's own two helpers):**

```
1. $10 from $5
   post the late fee, 5.00                                    admitted
   write_off -5.00 naming the posting                         net 0.00  written off 5.00
   write_off_recovery +5.00 naming the write-off              net 5.00  written off 0.00
   adjustment -5.00 naming the recovery                       net 0.00  written off 0.00   <- the books: 5.00 written off, none recovered
   post the late fee again, 5.00                              admitted  net 5.00
   write_off_recovery +5.00 naming the same write-off         admitted  net 10.00  written off -5.00
   rows read back: late_fee 5, write_off -5, recovery 5, adjustment -5, late_fee 5, recovery 5

2. a written-off fee on a bill
   the same first four rows                                   net 0.00  written off 0.00
   late-fee line for the charge on a draft bill               admitted  (the write-off stands, unrecovered)
   write_off_recovery +5.00 naming the write-off              refused [A14]

3. control: post, write off, then post again                  refused [A13]
            post, write off, then a line                      refused [A14]
```

**Why it blocks.** Run 1 breaks the rule the patch states without exception ("never more of it than its amount standing" [A13]): the helper itself reports $10 standing of a $5 charge, and a written-off figure of minus $5. It does not depend on how Kyle answers the written-off question: under either answer $10 may not stand. Run 2 is the state round 4's blocking item was raised for (a written-off fee billed again, its recovery then refused), reached by one more row. Both take deliberate writes, but each write is an ordinary one, and reversing a mistaken recovery is exactly when someone would next ask "can this fee be charged again?". It is the third round in which a late-fee rule held on the row's label and failed on its position (`guard-the-act-not-the-label`, `a-row-is-not-its-subtree`: "try the same money filed one level down").

**Options.**
- (a) Count by position. "Written off and not recovered" is, for each write-off row in the charge's trees that does not itself sit beneath another write-off, minus what is left of that write-off and everything filed under it (-23's `ledger_entry_remaining` of the write-off row). And a positive row adds nothing to what the charge holds when it sits anywhere beneath a write-off, whatever its type; otherwise it adds its amount. In run 1 the adjustment then leaves $5 written off, the second posting is refused, and the second recovery is admitted and brings the fee back once. Cost: a dozen lines in the helper and one in the guard, all inside -26.
- (b) Refuse the shape: in a late-fee tree, a row filed beneath a recovery must itself be a write-off (the fee is written off again), not an adjustment. Smaller, but it makes -26 dictate how the money stream corrects a recovery, and only for late fees.

I would do (a). Either way add battery checks for: a recovery taken back by an adjustment (then a posting, a line, and a second recovery), and the same with the adjustment restored; and a mutation that puts the label-based sum back.

---

## S — should fix

### S1. A late-fee charge of `NaN` passes "above zero" and posts without limit (executed)

The new rule is `NOT (amount > 0)`. In PostgreSQL `NaN` sorts above every number, so `NaN > 0` is true and the charge is admitted. The bound then never fires (`NaN` plus anything is `NaN`, and `NaN > NaN` is false):

```
late-fee charge with amount NaN under its decision            admitted
post it (late_fee NaN) three times                            admitted, admitted, admitted
read back: 3 postings of one charge; collections_late_fee_net = NaN
a line for it afterwards                                      refused [A14]
```

This is the same unlimited posting round 4's S1 found for negatives, through the one value the fix lets by. The wider gap is not -26's: a plain `charge` ledger row of `NaN` and a `NaN` tap fee are admitted today too (executed), so nothing upstream stops it; that part is the money stream's, worth a line on the board. For -26: refuse it in the same clause (`amount > 0 AND amount <> 'NaN'`), with a battery check (`PATCH-LESSONS` `check-passes-null` names NaN).

### S2. A restoring row may name a different late-fee charge (executed)

A positive row filed in charge 1's tree is checked against charge 1 (the tree's root) and its own `reference_type`/`reference_id` is never looked at. So it may say `adhoc_charge`, charge 2:

```
post charge 1; adjustment -5.00 naming the posting
adjustment +5.00 naming that adjustment, reference adhoc_charge = charge 2      admitted
the same reference on a negative row in charge 1's tree                        refused [A15]
```

No guard counts it for charge 2 (the helpers walk trees from postings), so no money moves. But the column comment that goes into `tu.sql` says a ledger row "of another type never names it", and anything that later reads ledger rows by the charge they name will count $5 for charge 2 that belongs to charge 1. One comparison in the restoring branch (the row's reference, if it names a charge, is the root's), and a battery check beside U2d.

---

## N — notes

- **N1. The Kyle question: is the alternative a small, safe change? Small, yes; but it is three terms, not two (read, and executed in round 4).** The plan says that if a written-off fee may be charged again the change is "one term in two predicates" (the ones M196 and M197 remove). That alone is not safe: with the written-off term gone, a fee can be written off, posted again, and then the old write-off recovered, and the recovery is admitted because a recovery is counted as adding nothing: $10 standing. Under the alternative the recovery must count at its amount again (the term M198 removes), which gives round 4's behaviour (the later recovery refused) and brings back the question of what to do with money received against the old write-off. So Kyle's "yes" needs a second answer: after the fee is charged again, is a recovery of the old write-off refused, or does it need another home? B1's fix (a) carries over to either answer.
- **N2. The tie that is left (predicted).** The retry now also fires when an execution's arrival equals the decision's transaction start, unless the execution's `created_at` is that same instant (taken to mean "this transaction's own"). Two different transactions that begin in the same microsecond are indistinguishable by that test: the decision written second is admitted and reads as recorded at the arrival. The caller cannot aim for it, and `created_at` is the database's (stamped by trigger), so it cannot be forged. Not worth more code; one line in residual R8.
- **N3. Lock order (read and predicted).** Step 3 is true for all three late-fee paths, including -23's tree lock in the AFTER trigger and a recovery's (also the tree lock since -23). The writers paragraph covers a charge edit, marking billed, take-back-then-repost and `void_invoice`. One order follows from the remedy itself: a transaction that calls `collections_late_fee_lock` first and then writes a ledger row takes the fee lock *before* the tenant's close head, while a plain posting takes the close head (shared) first. Shared holders do not block each other, so it needs a period close waiting between them to deadlock (three parties; 40P01, the retry is right). The sentence "the fee lock stays after the close head" should say "inside the guards".
- **N4. Marking a charge billed is not itself guarded (executed).** A charge whose posting stands on the ledger can be marked `billed` on a bill with no line. No money is doubled (a line is still refused [A14]), but from then on a take-back of the posting cannot be restored ([A14], and a charge leaves `billed` only through a void). The header's "a charge marked billed is not posted" holds in that direction only; the other is the core's contract (it bills a late fee by a line or posts it, never both). One line in residual R7.
- **N5. Tests.**
  - The battery's U section tests what it says. Nothing in it files a row beneath a recovery, which is why B1 passes all 354 checks; nothing posts or restores with a caller-supplied reference (S2); U3 has no `NaN` (S1).
  - Mutations (read): M194 to M210 each remove one r5 condition and name a check that depends on it. M198 (a recovery counts as new money) is caught where it says. The re-anchored ones match the new text. The restoring branch's own `FOR SHARE` on the charge has no race and no mutation (the line's and the posting's now do: CR16, CR16b, M206, M207); one more leg (A waives the charge and holds; B restores) would finish my round-4 S3.
  - The dropped mutation: agreed. A row naming an entry is refused outside READ COMMITTED by -23 in the same statement, so removing -26's pin on the restoring branch changes no outcome; M210 covers the lock itself.
  - Races (read and run): every `verdict` and `one` call now passes a readback and the verdict refuses to run without one; a refusal is PASS only when the row is absent, an admission only when it is present; a failed monitor is BROKEN. The self-test calls the real `verdict`, `one`, `expect` and `waiting` (and `readback` through them) with literal outputs and statuses. It does not drive `two` (it needs two live sessions), which is the right line to draw.
- **N6. Counts.** The self-test prints 28 cases (17 for `verdict`, 5 for `one`, 3 for `expect`, 3 for `waiting`); the brief and the plan say 30. The patch header gives no number. Correct the plan and the CHANGELOG, or add the two.
- **N7. `tally_void` (read; executed through the battery and one probe).** Its ledger rows are `void_reversal` rows naming `invoice_void`, so the nested test never calls `collections_is_late_fee_charge` (on which it has no EXECUTE); it has no INSERT or UPDATE on bill lines, so the line guard never runs as that role. Executed: a late-fee charge marked billed with its line on an issued bill; `void_invoice` runs, the charge returns to pending with no live line, and a line on the corrected bill is admitted. No other role writes the ledger, and no function in `tu.sql` or in pending patches -27 to -30 writes a row naming an adhoc charge (read).
- **N8. The written-off count on the paths the brief names (executed).** Apart from B1 it is right: a partial write-off of a partly taken-back posting (post 5, take back 2, write off 3: nothing stands, 3 written off; a new posting and a line refused); a partial recovery (1 of 3: 1 stands, 2 written off); restoring the 2 taken back (admitted: 3 stand, 2 written off, 5 held); recovery beyond the write-off refused by -23's cap, which the count agrees with; one cent more than the amount refused [A13]. Two postings of one charge (the first taken back, the second posted and written off): restoring the first refused while the second is written off, and again after it is recovered. A recovery for a charge waived after its write-off is refused, as residual R7 says: it fails closed, and the cash then needs another record. Acceptable as a residual; it is the same "where does the money received go" question as N1.

## Answers to the brief's four questions

1. **Round 4's findings:** items 2, 4, 5, 6, 7, 8 fixed (S2, N2, N5 are leftovers); 3 fixed except `NaN` (S1); 1 fixed for restorations, and the written-off count built with it fails one level down (B1).
2. **What r5 broke or left open:**
   - *One tail:* every positive row under a late-fee tree reaches it, at any depth and of any type (executed). No take-back, write-off or void row is refused: negative rows never reach the tail, and `tally_void`'s rows return before any charge is read. A positive row inserted in the same statement before the row it names skips the tail (its root is not found yet), but such a pair can never add to the tree, since -23 caps the positive row at the negative one (predicted).
   - *The written-off fee:* right on the brief's four paths (N8); wrong when a non-write-off row sits beneath a recovery (B1). R7's refusal is acceptable.
   - *The charge, not the label:* a gated charge no longer reaches the account under another type or an unlinked reference (executed); S2 is the one row that still names a charge it does not belong to. No earlier writer is refused (N7). The void-and-rebill clause is right (executed).
   - *Amount, index, tie:* S1; fixed; N2.
   - *Lock order:* complete and true, with N3's wording.
3. **The tests:** no new check is weaker than its label, but none looks beneath a recovery (N5). Every race verdict proves its outcome by readback; the self-test drives the real producers; the dropped mutation is right to drop.
4. **Residuals** R1, R6, R7, R8 as extended: none blocking.
