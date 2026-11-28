# Fable review: v5.4.2-26 r4 (collections decisions and field verification)

**Date:** 2026-11-28. **Verdict: not yet.**

Round 3's nine items are all addressed, and seven of them I could not get round. The two-session double billing and the one-cent adjustment are both closed. What is left is in the two new late-fee rules ("what stands on the ledger never exceeds the charge" and "a charge reaches the account by one route"), each of which holds on the paths the battery takes and fails on a path it does not:

- **A reversal that is put back is not held to the one-route rule or to the charge's status.** A fee is posted, taken back in full, billed on a bill (allowed, since nothing stands), and then the take-back is itself reversed: the charge is now on a bill and standing on the ledger, $10 from one $5 charge. The same works through a write-off and its recovery, and for a charge that was waived in between. That is B1.
- **The "never more than its amount" bound only looks upward.** A late-fee charge may be written with a negative amount, and a negative charge can then be posted any number of times: three postings of a -$5 charge were admitted, -$15 on the account. Round 3's rule refused the second one, so this is new in r4. That is S1.

Everything else in r4 held when I tried it: the READ COMMITTED pin and the charge's lock on both late-fee routes, the charge read under a row lock, the closed-bill rule, the retry refusal for a decision begun before an execution, the database-written note of later blocks, the wider invariant, and the race script's exit statuses.

## What I checked and how

- **Hashes:** the eight frozen files and the brief match their md5s.
- **Clone:** `rv26fable` from `tally` (which has no -26); TEMP revoked from PUBLIC, `tally_app`, `tally_core`; frozen r4 applied strictly, twice (second run: "already applied"). Dropped at the end. I wrote no file in the repository except this one. I did not read `opus-r4.md`, `codex-r4.md` or anything in `codex-r4-probes/`.
- **Reproduced:** `battery-26` 323 PASS, 0 FAIL. `collections-26.sh` on my clone: 26 PASS (CR1 to CR15b), no FAIL, no BROKEN. Frozen `battery-21` 143 PASS and `battery-22` 170 PASS, both with -26 applied.
- **Not run:** `migration-26.py`, `mutations-26.py` (not even `--selftest`), `fill-manifest.py`, `ci.sh`. I read the mutation and race diffs.
- **Probes:** under bash, as `tally_app` under `app.user_id`, on fixtures of the race script's tenant in my clone; rolled back, except the two-session runs and the later-blocks run, which must commit. Each item says **executed**, **read** or **predicted**.

---

## Round 3's findings, one by one

| Plan item | What it was | State | How I tried to get round it |
|---|---|---|---|
| 1 | Two sessions outside READ COMMITTED bill or post one charge twice | **Fixed** | CR7c, CR7d, CR12, CR13, CR14 pass. Executed the reverse of CR14 (A bills a line and holds, B posts: B seen blocked, then refused [A14]); a restoring row against a fresh posting (B seen blocked, then refused [A13]); a restoring row from a REPEATABLE READ snapshot that cannot see the reversal it names (refused, by the ledger's foreign key; -23's own pin stands behind it). Two postings, and a line plus a posting, inside one statement (multi-row and `WITH`), both orders: refused. |
| 2 | A partial reversal lets the full fee post again | **Fixed for postings; the restoring row is not held to the rest of the posting's rules: B1. One-sided: S1** | T1a to T1i hold. Executed B1 and S1. |
| 3 | One charge both a bill line and its own ledger row | **Partly fixed: B1** | Line then posting, posting then line, in sequence, in one statement and in two sessions: all refused. Posting, full take-back, line, then the take-back put back: admitted. |
| 4 | A disconnection logged on one bill reopens any closed bill | **Fixed** | Executed: a resolved bill and a written-off bill each stay where they are on `disconnected` and on `shutoff_scheduled` (the row records resolved to resolved); a caller naming `shutoff_scheduled` as the new stage is refused [E2b]; the bill's own late fee reopens a resolved bill; a written-off bill still moves to resolved, and a resolved one to written off; an open bill still moves to disconnected. |
| 5 | A decision's recorded time is its transaction's start | **Fixed in the direction a stamp can fix** | CR15, CR15b. Executed with a meter-level order decision (the brief's "meter-level and location-wide alike"): A begins, B records an execution at the location, A writes a blocked `disconnect_order` decision for the location's meter: refused 40001; the retry is admitted. N2 is a one-microsecond tie. |
| 6 | Race verdicts can manufacture catches | **Fixed** | Read every producer (see "The tests"). |
| 7 | The invariant pins less than its comment says | **Fixed** | Executed: each of the nine earlier helpers and both new ones with its body changed: caught (0LP01), ten of ten; `meter_deployments`' history trigger disabled, and set to origin-only: caught; a trigger added on `collections_decisions`: caught; a helper's volatility changed: caught. N4 is what it now also refuses. |
| 8 | A dead "a late fee undoes a late fee" branch | **Fixed** | Branch gone; S4f now expects the ledger's own CHECK and gets it. |
| 9 | Stale comments and weak tests | **Fixed, with one new stale comment (S2)** | Header counts match (323, 26 results, 190). The tests I asked for are there: T3f to T3i (billed again after a void), T1f (repost after a full reversal), T8b and T8c (the order's block after the arrival). |

My round-3 notes: N1 (an auditable mark for an execution admitted against a later block) is built as `later_blocks`, and it works (below). N2, N3, N5, N6, N8, N9 are in the header's residuals and lock-order paragraph as written. N7 is in the NOT NULL list and S10l tests it.

---

## B — blocking

### B1. A take-back that is put back is not held to "one route" or to the charge still standing (executed)

**What it does.** The ledger guard has two branches. A new late-fee posting must find its charge standing, not billed on a live bill, and with nothing of it left on the ledger. A row that restores part of a reversal under a late-fee posting (a positive row filed beneath it) is checked for one thing only: that the charge's total on the ledger stays at or below its amount. It does not ask whether the charge has since been billed as a line, or whether the charge is still standing. So everything a new posting is refused for can be reached by posting first, taking the posting back, and later putting the take-back back.

**Runs (as `tally_app`, one charge of $5 each, rolled back):**

```
1. one route
   post the charge's late fee, 5.00                                  admitted
   adjustment -5.00 naming that posting                              admitted   (nothing stands: 0.00)
   late-fee line for the charge on a draft bill                      admitted   (as T3e allows)
   adjustment +5.00 naming the -5.00 adjustment                      admitted
   read back: 1 line on a bill that is not void, and 5.00 standing on the ledger
   control: a fresh posting at this point                            refused [A13]

2. the same through a write-off
   post 5.00; write_off -5.00 naming the posting                     admitted   (0.00 stands)
   late-fee line for the charge on a draft bill                      admitted
   write_off_recovery +5.00 naming the write-off                     admitted
   read back: 1 line, 5.00 standing

3. a waived charge
   post 5.00; adjustment -5.00 naming it; charge set to waived       admitted
   control: a fresh posting of the waived charge                     refused [A13]
   adjustment +5.00 naming the -5.00 adjustment                      admitted
   read back: charge waived, 5.00 of it standing on the ledger
```

**Why it blocks.** Run 1 ends in exactly the state round 3's item 3 was raised for (one charge on a bill and on the ledger as its own fee), and it gets there by restoring a reversal, which is the path round 3's blocking item 2 named ("so restoring a reversal cannot bring a second posting back"). The header states both rules without exception ("a charge reaches the account by one route, a posting or a bill line [A14]"). It takes four deliberate writes, so it is narrower than what round 3 found, and the fix is small; but it is the same damage, a customer carrying one fee twice, on a rule this round added to prevent it. Run 2 is the one I would expect to happen without anyone trying: a fee is written off, appears on a later bill, and a payment against the old debt is then recorded as a recovery.

**Options.**
- (a) Hold the restoring row to what a posting is held to: refused while a live bill carries the charge's line, and while the charge is void, waived or void pending a rebill. A few lines in the second branch (it already holds the charge's lock and its row). The cost: in run 2 the recovery is then refused, and the money received has to be recorded another way, which is right only if the write-off should have stopped the fee from being billed in the first place. That is (b).
- (b) Also decide what a write-off does to "what stands". Today a written-off posting counts as nothing standing, so the fee may be billed on a bill, or posted again in full (executed: post, write off, post again: admitted; the later recovery is then refused as "$10 of a $5 charge"). A write-off gives up collecting a fee; it does not take the fee back. If the rule is "a written-off late fee is not charged again", the one-route check and the repost check should treat a posting whose take-back is a write-off as still the charge's route. This is about where money ends up, so it is Ryan's to say; my default would be that a written-off fee is not billed or posted again, and its recovery is always admitted.

I would do (a) now and ask (b) as one question. Either way add the battery checks: a restoring row while the charge is billed, and for a waived charge; a line and a repost after a write-off, whichever way (b) is settled. The restoring branch also admits silently when it finds no charge row for the posting it sits under (the comparison is against a NULL amount); it cannot happen through the guard, but it should fail closed (predicted).

---

## S — should fix

### S1. A negative late-fee charge can be posted any number of times (executed; new in r4)

**What it does.** Nothing stops a late-fee charge from being written with a negative amount (executed: a `late_fee` charge of -5.00 under an eligible late-fee decision is admitted; the table has no rule on the amount's sign). The posting check is "what stands plus this posting is not more than the charge's amount". For a negative charge that is always true: -5 plus -5 is not more than -5.

```
late-fee charge of -5.00 under its decision                          admitted
post it: late_fee -5.00                                              admitted
post it again                                                        admitted
post it again                                                        admitted
read back: 3 postings, -15.00 on the account from one -5.00 charge
```

Round 3's rule ("no other posting of it standing") refused the second posting whatever the sign, so this is a regression. It moves money toward the customer, not onto them, which is why I have not marked it blocking; but it is the same "one decision, one fee" rule, broken without limit.

**Suggested.** Either refuse a late-fee or penalty charge that is not more than zero (a late fee is an amount owed; taking one back is an adjustment), in `enforce_adhoc_charge_decision`, or make the bound two-sided (what stands, after the row, lies between zero and the charge's amount). I would do the first: it removes the case from the line route too. A battery check either way.

### S2. One mirrored comment still describes round 3 (read)

The column comment on `adhoc_charges.collections_decision_id` ends "It reaches a bill as one line at its amount, and the ledger as one posting (r3)". Since r4 it is one or the other. This text goes into `tu.sql`.

### S3. Tests weaker than the claims beside them (read)

- **The charge's row lock has no test.** Both guards now read the charge `FOR SHARE` "so a status change waits or is seen". No race waives or voids a charge against a posting or a line, and no mutation removes any of the three `FOR SHARE`s; with all three gone every check passes. I ran it: a waiver against a posting in flight is seen blocked and proceeds after the commit. One race leg and one mutation.
- **The restoring branch** has one mutation (M184 removes the whole branch). Nothing removes its lock call, its pin, or its test that the tree's root is a late-fee posting; and after B1 it will have more conditions to cover.
- **The one-route race runs one way** (CR14: A posts, B bills). The other way holds (executed) and costs one more leg.
- **The retry refusal (item 5)** is tested for a location-wide execute decision only (CR15). A meter-level decision and an order decision take the same code (executed), so this is a note more than a gap.
- **S10j** replaces one of the nine pinned helpers; all nine are caught (executed), so the list is right, and a loop over the nine would keep it right.
- **T4** tests a written-off bill; a resolved bill, and `shutoff_scheduled`, behave the same (executed) and have no check.

---

## N — notes

- **N1. `later_blocks` does what R8 says (executed).** A late sync with an arrival given before two blocks (the execute decision's blocked successor and the order decision's) is admitted, and the visit records both, by id, as "blocked, the whole location". The caller's own text in the column is overwritten, on an execution and on an aborted visit (NULL); a later UPDATE is refused (no grant, and the table is add-only). An execution with no later block records NULL. The text does not say which act each listed decision is for; the ids answer that.
- **N2. A tie at the microsecond (read).** An execution counts a decision recorded at or before its arrival; the retry refusal fires when an arrival is after the decision's transaction start. A decision whose transaction began at exactly the arrival's instant, written after the execution, is admitted and then reads as recorded by the arrival. The caller cannot aim for it. `>=` in the refusal closes it.
- **N3. Lock order (read and predicted).** The header's step 3 is followed by all three late-fee paths: close head (shared), the charge's advisory lock, the charge's row. Two orders the header does not mention, both ending in 40P01 and a correct retry: a restoring row then takes -23's ledger tree lock (in the AFTER trigger), while a transaction that takes back a posting and posts the charge again holds the tree lock first and the charge's lock second; and a late-fee line holds the charge's row and then its bill's key (the foreign key), while `void_invoice` holds the bill and then updates the bill's charges. Neither can change an outcome. `tally_void` gains no read it lacks: its rows are negative or sit under a bill's charge, so they return before a charge is read, and it could not take the charge's lock or row lock in any case (no EXECUTE on the lock helper, SELECT only on charges). T3h runs `void_invoice` with the guard in place.
- **N4. What the invariant now refuses that is legitimate (executed).** By design, a later patch that adds a trigger to one of the four new tables or `dunning_events`, or replaces any of the nine pinned helpers (three of them are the money stream's ledger walks from -23), must refill -26's lists. No pending patch (-27 to -30) touches any of them (read). One side effect: four of the pinned helpers are pinned with PUBLIC's EXECUTE grant, so a later hardening that revokes it is refused until the list is refilled (executed on `enforce_append_only`). A trigger added to `service_orders` or `adhoc_charges` is not seen (executed on `service_orders`); the exact set covers the five tables only, as the comment says. Worth a line on the board.
- **N5. Closed bills (executed).** A location act logged on a closed bill is recorded as a stage row from resolved to resolved. `collections_dunning_stage()` on its own still answers `disconnected` for a resolved bill; only the event guard knows the decision. Both comments say so. The three-step detour (closed, a payment plan, then any step) is unchanged and R6 names it.
- **N6. A posting does not hold the charge after it commits (executed).** While a posting is in flight a waiver waits; after the commit the charge can be waived or voided with its fee still standing on the ledger. Nothing ties a charge's status change to its ledger rows. Unchanged from r3; the core's contract (take the posting back when a fee is waived).
- **N7. History loads.** R8's line on a loaded `late_fee` row is right. Since r4 a loaded positive row under a late-fee posting also takes the charge's lock and the pin, and a loaded posting of a charge that is billed on a live bill is refused [A14]. One more sentence in DEPLOY-VERIFICATION at the mirror.
- **N8. Race admissions.** Every psql status is read, and every wrongful admission is proved by a readback. The legs that should pass (CR3, CR6, CR11, CR15b) are judged by exit status and the wait alone; CR6b and CR8d read their rows back. Enough: none of them can be a mutation's catch.

## Answers to the brief's four questions

1. **Round 3's findings:** items 1, 4, 5, 6, 7, 8 fixed; 9 fixed with S2; 2 and 3 fixed on the posting and the line, not on the restoring row (B1), and 2's bound is one-sided (S1).
2. **What r4 broke or left open:**
   - *Isolation and the charge's lock:* every late-fee write (line, posting, restoring row) goes through `collections_late_fee_lock` before it reads a charge, a line or a posting; the restoring row reads only its own tree's root first, which cannot change. A status change waits for the row lock (executed) and an amount cannot change (-23).
   - *The net bound:* no chain of adjustments pushes a positive charge's total over its amount (T1, and -23's cap keeps each tree between zero and its posting). It is passed by a negative charge (S1), and the restoring row skips the posting's other rules (B1). A take-back is never refused: negative linked rows return before any read. The root lookup adds one walk up the tree for a positive linked row, for every writer, and no lock or refusal unless the root is a late-fee posting.
   - *One route:* symmetric under concurrency (both directions executed). A credit memo's negative late-fee line is refused by the amount check; a rebill after a void works (T3f to T3i); a bill voided in the same transaction frees the charge, as ruled. Passed by B1.
   - *Closed bills:* as ruled; a resolved bill is resolvable and a written-off bill recoverable; E2's ladder holds (battery).
   - *A decision begun before an unseen execution:* read under the location's subject lock, which the execution holds for both acts; reaches meter-level and location-wide decisions (executed); cannot refuse a decision that should pass, since no execution is recorded with an arrival after its own transaction's start, so only a transaction already open is affected.
   - *`later_blocks`:* the caller cannot set it or change it (executed).
   - *The invariant:* catches what its comment says; N4 for what it refuses.
   - *Lock order:* deadlock-free within the guards; N3 for the two orders outside them.
3. **The tests:** S3. The race producers read every exit status; no mutation I read passes for the wrong reason (M169's move to a $1 posting is right: at $500 the new bound would also have refused it).
4. **Residuals:** R1, R6, R7, R8 as extended: none blocking. R8's new sentences match what I ran.
