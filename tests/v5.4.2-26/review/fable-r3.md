# Fable review: v5.4.2-26 r3 (collections decisions and field verification)

**Date:** 2026-11-28. **Verdict: not yet.**

Round 2's eleven items are all addressed, and nine of them I could not get round. The two late-fee fixes (a late-fee line bills its charge once; a late fee on the ledger posts its charge once) each hold when statements run one after another, and each fails in a way I ran:

- **Two sessions, one of them not at READ COMMITTED, bill one late-fee charge on two bills, and post it to the ledger twice.** The new lock makes the second session wait, but it then decides from a snapshot taken before the first one committed. That is B1. It is the same class as round 1's cancelled-executed-order finding, and the patch's own lesson (`every-guard-reading-other-rows-pins-isolation`) names the fix.
- **A one-cent adjustment "undoes" a ledger late fee for the purposes of the once-only rule**, so the full fee can be posted again: $9.99 on the account from one $5 charge. That is S1.

Everything else in r3 held: the execution judged as of its arrival, the premises check, the order's own decisions, the removed meter, the closed-bill rule, the order's recorded time, the wider invariant and the race classifier.

## What I checked and how

- **Hashes:** the eight frozen files and the brief match their md5s.
- **Clone:** `rv26fable` from `tally`; TEMP revoked from PUBLIC, `tally_app`, `tally_core`; frozen r3 applied strictly, twice (second run: "already applied"). Dropped at the end; my files removed from the container. `git status` clean apart from this file. I did not read `opus-r3.md`, `codex-r3.md` or Codex's round-3 probes.
- **Reproduced:** `battery-26` 288 PASS, 0 FAIL. `collections-26.sh` on my clone: 19 PASS (CR1 to CR11b), no FAIL, no BROKEN. `battery-21` (frozen copy) 143 PASS and `battery-22` (frozen copy) 170 PASS, both with -26 applied.
- **Not run:** `migration-26.py`, `fill-manifest.py`, `ci.sh`. `mutations-26.py`: I read it. One slip to report: I invoked the frozen copy with `--selftest` only, to see the classifier's ten cases; it stopped with a file-not-found (the frozen copy's relative path to the patch) before touching any database. No mutation ran.
- **Probes:** as `tally_app` under `app.user_id`, on the fixtures the race script leaves committed on my clone; rolled back, except the two-session runs, which must commit. Each item says **executed**, **read** or **predicted**.

---

## Round 2's findings, one by one

| Plan item | What it was | State | How I tried to get round it |
|---|---|---|---|
| 1 | A late-synced execution could never be recorded | **Fixed.** The cost is residual R8 (N1) | CR10, CR10b, S1a, S1b. Executed the reverse: a block is recorded, nobody has visited, and the application then records an execution with the arrival given as before the block: admitted. That is what "judged as of its arrival" means; see N1. |
| 2 | An order carried out at premises that passed to another customer | **Fixed** | S2b, CR11, CR11b. Read the lock order (N3). The check reads the location's customer as it is now, not as of the arrival (N2). |
| 3 | One gated charge unlocks any number of late-fee lines | **Fixed sequentially; not under concurrency: B1** | Executed: amount, second line, void charge all refused one after another; two sessions get two lines. |
| 4 | A late fee on the ledger needs no decision | **Partly fixed: B1, S1, S2** | Executed. |
| 5 | The order's decision turns blocked and the order is executed anyway | **Fixed** | S5c; read the lock order. |
| 6 | A removed meter's block binds its location for good | **Fixed** | S6a to S6d; read every caller of `collections_cover_blocks` (see "What r3 may have broken"). |
| 7 | An ungated reminder reopens a closed bill | **Fixed as ruled**; the three-step detour remains and R6 says so (N4) | Executed. |
| 8 | An order's recorded time is the caller's | **Fixed** | S8a to S8d each test one bound alone. No function in the schema inserts service orders, so no definer path keeps a caller's value; only a superuser does. |
| 9 | The race classifier counts unrelated failures | **Fixed** | Read both classifiers (see "The tests"). |
| 10 | The invariant pins less than it says | **Fixed for what it lists**; its comment now claims one thing that is not so (S3) | Executed 15 kinds of drift. |
| 11 | Comments describe round 1 | **Fixed** for the five I named; r3 added new stale ones (S4) | Read. |

My round-2 notes: N1 (the no-op rewrite) has its comment; N6 (a step on a draft bill) is narrowed to void bills, and I agree (below); N10's three tests are there (A10 on an execution through S1a and F2h, the A10 race CR9, CR8e at SERIALIZABLE).

---

## B — blocking

### B1. Outside READ COMMITTED, one late-fee charge is billed on two bills and posted to the ledger twice (executed)

**What it does.** The new line guard and the new ledger guard take the charge's advisory lock and then look for another line, or another posting, of the same charge. Neither refuses a transaction that is not at READ COMMITTED. A second session at REPEATABLE READ or SERIALIZABLE waits on the lock, and when the first commits it reads from its own older snapshot, sees no other line, and is admitted.

**Run (two sessions as `tally_app`; charge R26-cr3, $5, standing, gated; FB-X1 and FB-X2 two draft bills of its customer):**

```
control, one session:   line on FB-X1, then line on FB-X2                    second refused [A12]
control, two sessions,  B at READ COMMITTED: B waits on A, then              refused [A12]
two sessions, B at REPEATABLE READ (snapshot taken before A commits):
   A: late-fee line on FB-X1 naming the charge, holds 3 s, commits
   B: late-fee line on FB-X2 naming the charge: seen blocked by A, then      admitted
   read back: FB-X1 late_fee 5.00, FB-X2 late_fee 5.00, same charge
the same with B at SERIALIZABLE                                              admitted, same read-back
ledger, B at REPEATABLE READ:
   A: late_fee posting of the charge, 5.00; B: the same                      B seen blocked by A, then admitted
   read back: two late_fee rows of 5.00 naming the one charge
```

**Why it blocks.** Round 2's blocking finding was that one decision could put more than one late fee on a customer's bills. That is still reachable, now by two billing transactions instead of two statements. The header says "the charge's advisory lock orders two lines billing it"; it orders them only at READ COMMITTED. Every other guard in this patch that reads other rows after waiting on a lock has the pin (the subject's lock, the order's status change); these two were added in r3 without it. Nothing in the application contract tells the core to write bill lines at READ COMMITTED.

**Options.**
- (a) Pin both guards to READ COMMITTED (25000 otherwise), as `collections_subject_lock` does. Two lines each. The cost: a late-fee line, and a late-fee ledger row, can then only be written at READ COMMITTED. Worth checking against how the core means to write a bill run's lines, since nothing today requires that level for bill lines.
- (b) A row-version mutex: the guard writes the charge's row (a no-op update) instead of taking a bare lock, so a snapshot writer fails with 40001 and retries. Works at every level, but fires the charge's update triggers on each line.

I would take (a): it matches the rest of the patch, and (b) drags -23's charge guards into every bill line. Either way add the race the plan promised for "two concurrent bills" (there is none: no race leg and no mutation touches the charge's lock, so removing the lock altogether would pass every test), at READ COMMITTED and at REPEATABLE READ, for the line and for the ledger.

---

## S — should fix

### S1. Any row naming a late-fee posting as reversed, of any amount, lets the full fee be posted again (executed)

**What it does.** The ledger guard allows a second posting of a charge when the first "no longer stands", and reads that as: some ledger row names the first as the entry it reverses. It does not ask how much was reversed.

**Run (as `tally_app`, rolled back):**

```
post the charge's late fee, 5.00                                             admitted
an adjustment of -0.01 naming that posting as the entry it reverses          admitted
post the charge's late fee again, 5.00                                       admitted
the customer's ledger for this charge: 5.00 - 0.01 + 5.00 = 9.99
```

It repeats: each further cent buys another $5.

**Suggested.** A posting stops counting only when it is undone in full (what is left of it is zero; `ledger_entry_remaining` already answers that). Add the battery check both ways: after a partial undo a repost is refused, after a full one it is admitted. Today neither is tested; the "posted again after a reversal" branch has no fixture at all (`every-branch-and-stated-default-tested`).

**A dead branch beside it (executed).** The guard's first branch says a `late_fee` row may undo another `late_fee` row. An earlier constraint (`account_ledger_reversal_types_only_check`, from -22/-23) allows a reversal link only on `void_reversal`, `nsf`, `write_off_recovery`, `adjustment` and `write_off` rows, so a `late_fee` row that undoes anything is always refused: -5.00, -0.01, +500, all refused by that constraint. The branch can never admit a row; battery S4f passes only because the trigger speaks before the constraint. The function's comment, the column comment ("or undoes one") and the header line "[A13] ... or undoes one" describe something the table cannot hold. Remove the branch (a `late_fee` row with a reversal link is the constraint's to refuse) or keep it as a plain refusal, and say in the comment that a late fee is undone by an adjustment or by the bill's void.

### S2. One charge can be both a line on a bill and its own late-fee row on the ledger (executed)

**What it does.** "Once on a bill" and "once on the ledger" are two separate rules that do not look at each other. One gated $5 charge was admitted as a late-fee line on a draft bill and, in the same transaction, as a `late_fee` ledger row. A bill reaches the ledger as one charge row for the bill, so if the bill's total carries the line, the account carries the fee twice. The two batteries use one route each (battery-21 a line, battery-22 a ledger row), never both.

**Why it is a question and not a plain bug.** Nothing in the schema ties a bill's ledger charge to its lines, so the database cannot tell whether the core posts a late fee on the day it is assessed and then only shows it on the next bill, or bills it. This is about where the money ends up, so it needs a stated rule either way.

**Options.** (a) The database refuses the second route: no ledger posting while a bill that is not void carries the charge's line, and no line while a posting stands. Simple, but it forbids "post now, show on the bill later" if the core wants that. (b) Leave both open and say so: a residual in the header and a line in the application contract at the mirror ("a late fee reaches the account by one route: its own ledger row, or a line on a bill whose charge includes it"). I would take (b) unless Ryan or Kyle already knows the core will use one route only; it costs nothing later to tighten.

### S3. The invariant's comment says other patches pin three helpers; none does (executed)

**What it does.** The comment on `assert_collections_guard_invariants()` says it does not pin `stamp_log_created_at`, `enforce_append_only` and `recompute_do_not_disconnect`, "which their own patches' invariants pin". I replaced each body with one that does nothing and ran every `assert_*_invariants()` function in the schema: none noticed, for any of the three (nor for `enforce_no_hard_delete`).

```
stamp_log_created_at body replaced          not caught by any assert_* function
enforce_append_only body replaced           not caught
recompute_do_not_disconnect body replaced   not caught
```

**Why it matters more in r3.** Since r3 an execution is judged against the times decisions were recorded. Those times are stamped by `stamp_log_created_at`, and the decisions stay as written because of `enforce_append_only`. Both are now load-bearing for "no block recorded by the arrival", in the same way `dunning_events`' add-only trigger became load-bearing in r2 and was pinned for it.

**Suggested.** Add the three functions to the function list (the generator already produces the line format; they are mirrored and stable), or, at the least, correct the comment to say nothing pins them. I would pin them.

Everything else I tried was caught by -26's function: the ledger guard disabled; the line guard switched to origin-only; a column grant on `dunning_events`; its add-only trigger dropped; its policy made allow-all (also caught by the tenant-isolation function); a helper made STRICT; a guard's body replaced. Not caught, and I would leave them: NOT NULL dropped on `dunning_events.record_seq` (already nullable; the guard always stamps it) and on `service_orders.created_at` (see N7); an extra trigger added to a -26 table (no invariant in the schema pins "no other trigger").

### S4. Comments that will be mirrored, and tests weaker than the claims beside them (read)

Comments, all in text that goes into `tu.sql`:

- The header's test line says "battery-26 (286 checks)"; the battery has 288.
- The comment on `enforce_field_visit()` still lists round 2's checks. It does not say that an execution is judged as of its arrival, that the premises must still be the order's customer's [F2g], or that the order's own decisions must still be eligible [F2h]. A reader of the schema would not learn the two rules r3 added to stop a wrongful disconnection.
- The comment on `enforce_dunning_event()` does not mention that a step on a void bill is refused [E2c].
- The late-fee ledger comments, as in S1.
- The battery's comment above R11a says a mutated guard body "fails R11a"; since the S10 checks were added before it, such a body fails first at S10a (the invariant is called there, and answers "function is missing" where a policy message is expected). Nothing is hidden by that: every named check still runs before S10a. Only the comment is off.

Tests:

- The charge's lock: no race and no mutation (B1).
- Stated branches with no fixture: a charge billed again after its first bill is voided; a charge posted again after its posting is undone (S1).
- "The order's decisions, as of the arrival" [F2h]: S5c tests a block recorded in the same transaction. Nothing tests that a block on the order recorded after the arrival does not stop a late sync, which is the half item 1 added. CR10b does this for the execute decision only.

---

## N — notes

- **N1. Residual R8, in plain terms (executed).** A block can be recorded against an address, with no crew having gone out, and the application can still record a disconnection there afterwards by giving an arrival time earlier than the block. Run: eligible execute decision recorded 20:09:52; blocked successor (payment pending) recorded 20:09:54; an execution citing the first decision with arrival `now()` refused [A4]; the same with arrival 20:09:53 admitted. The arrival must fall after the order and the decision were recorded, on the decision's own UTC day, and not in the future; there is no limit on how much later the sync may come. This is the price of round 2's blocking fix and I do not think the database can do better on the admission itself: it cannot know when a crew stood at a meter. Not blocking. One cheap addition would make it auditable: have the database stamp on the visit whether, as recorded at the moment of the sync, the cited decision was already superseded or a covering decision blocked (and which). Then "disconnections recorded against a later block" is one query for a supervisor's report, instead of a comparison of timestamps. Worth Ryan's yes or no, since it is the only place in the patch where a recorded protection can be passed on the application's word.
- **N2. A late sync after the premises changed hands is refused (read; battery S2b is the same refusal).** The premises check reads the location's customer as it is at the sync, with no time term. So: the crew disconnects on Monday, the location passes to a new customer on Tuesday, the tool syncs on Wednesday: refused [F2g], and the disconnection that happened has no record. It is item 1's shape through a different door, and rarer. The location row keeps no history of whose it was, so the guard cannot ask "whose was it at the arrival". Say so in R8.
- **N3. Lock order (read).** Within the patch the order is followed: the order's subject, the execute decision's subject, the order's row, the location's row; a decision, an order and a notice take one subject only; a transfer takes only the location's row; a status change only the order's row. Two things outside the guards can still deadlock, and both are covered by "writers retry 40P01" but deserve a sentence in the contract: a transfer that also cancels the location's open orders must cancel the orders first (location first, then the order, is the reverse of an execution); and a core transaction that writes an execute decision and then the execution in one transaction takes the execute subject before the order's subject, the reverse of the guard, against a re-evaluation that writes the order decision and then the execute decision. The header's step 3 says a ledger posting takes "its charge's lock; nothing else"; it also takes the tenant's close head first (the earlier freeze trigger sorts before it), which is harmless.
- **N4. The closed-bill rule (executed).** Coherent with the ladder: from resolved or written off, a reminder stays, and each gated step moves the bill to its own stage. Both reviewers' cases behave as ruled. The detour is one step longer than R6's wording suggests: resolved (or written off), then a payment plan, then a reminder ends at `reminder_sent`, all three ungated. R6 covers it; its sentence would be clearer as "resolved, then a payment plan, then a reminder". One consequence of round 2's "a disconnection is logged on each bill of its customer": a `disconnected` line logged on a bill that is resolved moves that paid bill to `disconnected`. The core chooses the bills; say in the contract that it logs the disconnection on the unpaid ones.
- **N5. Void bills only: agreed.** Gated steps already need an issued bill at the decision, a draft never returns once issued, and battery-19 has a reason to log on a draft. One effect to know: a closing step (`resolved`) is refused on a void bill too, so a bill voided while in collections keeps the stage it had. Harmless (a void bill is out of every collections read), and worth a line in R7.
- **N6. Recorded times are transaction starts (predicted).** A block written late in a long transaction carries that transaction's start time. If the crew's sync was admitted in between, the record afterwards shows a block "recorded" before the arrival and an execution after it, though the block did not exist when the sync was judged. The guard itself is right (the subject's lock orders the two); only a later report comparing the two times would be misled. `record_seq` gives the true order. One sentence in the contract.
- **N7. `service_orders.created_at` is NOT NULL today; the arrival bound would pass a NULL.** Only a superuser could put one there, and only after dropping the constraint. If S3's list is extended, add this column to the NOT NULL list; otherwise leave it.
- **N8. History loads.** R8 covers approvals and enrollments. Since r3 a loaded `late_fee` ledger row also needs its gated, standing charge at the same amount (the guard runs for a superuser and in replica mode). Add it to the DEPLOY-VERIFICATION note at the mirror.
- **N9. The late-fee gates are by label (executed in round 2, re-run).** A ledger row of type `charge` described as a late fee, $500, no decision: admitted. As in round 2 for a line typed `adhoc`: the limit of any type-based gate; the application contract's to say.
- **N10. What void-and-rebill does to a late-fee charge (read).** `void_invoice()` returns a billed charge to `pending` for four reason codes and to `void_pending_rebill` for the rest. In the second state the charge cannot be billed, posted or logged until someone moves it back to `pending`; that is the review step working as designed, and the line guard then admits it on the replacement bill because the first bill is void. A charge's amount cannot be changed once written (-23), so "at its amount" cannot be bent after the fact (executed).
- **N11. `battery-22` needing -26: acceptable,** as for `battery-21`: -26 is the only pending patch and both batteries run after it in `ci.sh`; after the mirror the dependency disappears. The board line is there.

## Answers to the brief's four questions

1. **Round 2's findings:** items 1, 2, 5, 6, 7, 8, 9, 10 and 11 fixed (with S3 and S4 on 10 and 11). Items 3 and 4 fixed for statements in sequence and not for two sessions (B1); item 4 also leaves S1 and S2.
2. **What r3 broke or left open:**
   - *Judged as of its arrival:* a caller can choose an arrival that makes a since-blocked decision pass, within the bounds; that is R8 as written (N1). A same-transaction successor still supersedes (S1b, and the comparison is "at or before"). Only executions passing the arrival is right: every other act is its own record, made at the moment it is written.
   - *Premises:* the lock order is followed; N2 and N3.
   - *The order's decisions:* lock order followed.
   - *Removed meter:* no path reads deployment wrongly that I found. A meter removed today does not bind an act dated today, and a decision for it cannot be dated today either (the same half-open range in both places). A meter that served two locations is read per location. The location-wide decision always counts.
   - *Late fee, line and ledger:* writers are `tally_app` (lines; ledger) and `tally_void` (ledger, `void_reversal` rows only, which return before any other table is read; it can read charges in any case). No other role writes either table and no function writes lines. Billed twice: yes through two concurrent bills (B1); yes on the ledger through a partial reversal (S1); a line plus a posting (S2); not through void-and-rebill (N10); a credit memo does not free the charge.
   - *Closed bills:* coherent (N4). *Void bills only:* agreed (N5).
   - *The order's recorded time:* no non-superuser path sets or changes it.
   - *The invariant:* catches Codex's four and the rest it lists; S3 is the one false statement. *The classifier:* the race script prints FAIL only with damage (B admitted where it must be refused, or refused by a guard where it must pass) and BROKEN otherwise; the mutation runner counts a catch only when the first failing line is the named check's FAIL, and BROKEN never matches. A want-pass leg refused with a deadlock or a serialization error prints BROKEN, not FAIL, which errs toward not counting.
3. **The tests:** weaker than their labels or missing: the charge's lock (B1), the two late-fee exemptions (S1, S4), F2h as of the arrival (S4). No mutation I read passes for the wrong reason: M156 and M157 both land on S1a, each for its own guard ([A4], [A10]). The invariant running last hides nothing (S4).
4. **Residuals:** R1, R6, R7, R8: none blocking. R8 wants N1's question answered and N2 added.
