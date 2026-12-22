# Fable review: v5.4.2-34 r3 (one record of everything sent)

**Date:** 2026-12-22. **Verdict: not yet.** One blocking item, five should-fix, notes.

Worked alone; did not read `opus-r3.md` or `codex-r3.md`.

Round 3 closes most of round 2. The late notice step, the notice's own decision, the meterless final read, the retirement dead end, the exact delivery columns, the race harness and the missing checks all hold under the probes below. What is left:

- **B1.** The retirement rule now lets an end date that was already set move *later*. An operator can stretch a wording that ended months ago up to today, and a notice dated in the stretched days is then admitted in it. r3 opened this by dropping the clause "never later than an end already set" as implied by the others; it is not implied.
- **S1.** A notice that was mailed while a successor decision's transaction was open, and recorded after that transaction committed, cannot be recorded under the decision it went out under. If the successor is a block, it cannot be recorded at all.
- **S2.** A setting row written by hand before go-live with a date after go-live switches the notice-left requirement off later, with the utility's settings saying "on".
- **S3.** A notice loaded before go-live was never checked against its decision, and r3 no longer checks its step either.
- **S4.** The backfill function left in the schema is not safe to run twice, and leaves a sent bill with zero attempts disagreeing with the record.
- **S5.** Tests: one label is wider than its check; a few branches have no check.

## What I checked first

- The brief's md5 (`faa2d14afa061dad3cf0dae9bc57c383`) and all nine frozen md5s match.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on fresh clones of `tally` (`rv34fable`, `rv34fabler`), TEMP revoked right after creating each: clean; a second apply prints "already applied (communications exists); nothing to do".
- `battery-34-frozen-r3.sql`: 254 PASS, "battery-34: all checks passed".
- `communications-34-frozen-r3.sh` on `rv34fabler`: 35 PASS (CM1 to CM19), exit 0; `--selftest`: "all cases pass".
- Ported: battery-13 94, battery-26 428, battery-33 249, race -26 35 of 35 (on a fresh `rv34fabler`).
- All fourteen zero-argument `assert_*_invariants()` pass on the patched clone.
- Carried functions against `tally` (`prosrc` diff): `enforce_dunning_event` differs by seven comment lines and the one live-flag argument; `assert_collections_guard_invariants` by three triggers, two foreign keys and the dunning guard's md5; `assert_enrollment_guard_invariants` by three triggers, one foreign key, one column, one index. Nothing else.
- **Not run:** `ci.sh`, the mutation runner (read only).
- Both clones and my patch copy in the container are dropped. No role changed; `tally` only read; the frozen patch's md5 is unchanged after my work.

"Executed" means I ran it and quote what came back. Single-session probes ran appended to battery-34's own end state inside its transaction (the battery without its last two lines, my statements, ROLLBACK), as `tally_app` under `app.user_id` unless stated; the backfill probe ran on the battery's fixtures only (its first 321 lines). Two-session probes ran on `rv34fabler` with the race fixtures and committed there.

---

## B: blocking

### B1. Retirement can move an end date later, so a wording that ended is put back in effect for days it was not. Executed. New in r3 (departure 2).

r2 refused any change to an end date once set. r3 lets the retirement update change it, and bounds the new value only by today (a version in effect) or the day before its start (a version not yet in effect). Nothing compares the new end with the old one. The comment's proof ("an end is at least its start, so a version in effect has today at most") bounds the new end by today, not by the end already set; when the old end is in the past, today is later.

As operator `b1` (not a supervisor):

```
PA0 reminder wording VP1, in effect 2026-09-13 .. 2026-11-02 (ended 50 days ago), approved   ADMITTED
PA1 a reminder dated 2026-12-02 citing VP1        REFUSED 23514 … in effect on the day sent (2026-12-02) [L2b]
PA2 UPDATE … SET status = 'retired', effective_end = today - 10                            ADMITTED
    VP1 now: retired 2026-09-13 .. 2026-12-12
PA3 the same reminder dated 2026-12-02 citing VP1                                           ADMITTED
```

So the record now says a notice went out on 2 December in wording that ended on 2 November. The move is open to any user of the utility (approval needs a supervisor; retirement needs nobody), it is silent, and it cannot be undone (a retired version is frozen). Only the no-overlap rule limits it, so any gap between two versions can be claimed by the older one. Battery R3-5b is labelled "retirement never moves the end later" but tests only an end after today, which the today-bound refuses.

A second consequence of the same missing bound, executed: a version that has been in effect for 100 days and was never cited can be retired with the empty bracket (end = start - 1), after which a new version claims those 100 past days:

```
PA5 retire VW1 (start 2026-09-13, open, in effect 100 days) with end = start - 1   ADMITTED   (retired 2026-09-13 .. 2026-09-12)
PA6b version 2 of the template from 2026-09-13, approved                           ADMITTED
```

The history of which wording was in effect is rewritten. No sending can be hung on it (a non-load sending must not predate its wording's approval), so this half is a note; but the empty bracket was meant for a version not yet in effect.

**Fix to measure:** in the retirement test add "never later than an end already set" (`OLD.effective_end IS NOT NULL AND NEW.effective_end > OLD.effective_end` refuses), and allow the empty bracket only when `OLD.effective_start > today`. Battery: PA2 refused; PA5 refused; a mutation for each (both are now catchable). The plan's item 5 wording ("retirement may bring a future end date earlier … the one move an end date may make after it is set") is then what the code does.

Retirement twice is refused ([T2b], executed PA6). An empty bracket is never citable (L2b's two comparisons refuse every day) and never reaches the exclusion's `daterange` (the partial predicate is tested before the index expression; T2t, R3-5e and M90 cover it).

---

## S: should fix

### S1. A notice mailed while a successor decision's transaction was open, and recorded after it committed, cannot be recorded under its decision. Executed, two sessions. Plan item 2, third bullet.

r3's retry rule (`c_enforce_decision_after_notices`) catches a successor that inserts after the notice is on record. It cannot catch the other order: the successor's transaction begins, the notice is mailed (nothing recorded yet), the successor inserts and commits, the mailing is recorded later with its true instant. The successor's `created_at` is its transaction's start, so it sorts before the mailing although no reader could see it then.

```
A (successor of …34da) txn start     19:30:32.52
mailing instant                      19:30:34.56   live decision for the bill, to every reader: …34da
A inserted the successor at          19:30:36.56, committed
B records the mailing, sent_at 19:30:34.56, citing …34da:
ERROR: … decision …34da is superseded by one recorded by 2026-12-22 19:30:34.556917+00 … [A4]
B2 the same mailing citing the successor: admitted (sent 19:30:34.56, successor created_at 19:30:32.52)
```

With a successor that blocks (same schedule, executed), neither is possible: citing the old decision is refused [A4], citing the successor is refused [A3], "notices on record: none". A termination notice that truly went out under the decision every reader saw as live is then not recordable with its true instant, which is what item 2 set out to end (Kyle 5.1, CI-095). And in the first run a false fact is admitted: the notice cites a decision nobody could see when it was mailed.

How likely: the mailing instant must fall inside the span of a decision transaction that supersedes that very decision, and the recording must come after its commit. Decisions are written in runs (one transaction, many customers), and recording a day's mail later is ordinary, so the shape is real but narrow. The way out today is to misstate the instant (executed: the same mailing with `sent_at` one second before the successor's transaction start is admitted under the old decision).

No stamp fixes this fully, because a decision's stamp is a transaction start and a mailing is a wall-clock claim. Two honest choices: (a) state it as a residual, with what the clerk does (the notice cannot tell this case from a successor truly recorded before the mailing, so the refusal's message can only name the possibility); or (b) give decisions a database-clock stamp taken under the subject's lock and compare mailings with that, which shrinks the window from "transaction start to commit" to "insert to commit". I would take (a) for -34 and note (b) for -26's next touch. Either way the brief's sentence "a notice is always checked against the decision live at its mailing" is too strong as written.

Departure 1 otherwise holds. With both writers under -26's subject lock and READ COMMITTED, I found no schedule that leaves a notice on record under a decision whose successor is stamped at or before its mailing: notice first, the successor is retried (CM18, reproduced); successor first, the notice is refused as of `sent_at` (R3-2c). The trigger runs as `tally_app` (only it holds INSERT on `collections_decisions`; `tally_core` has SELECT only), and the `communications` policy shows it every notice of its own utility. `>=` agrees with the notice's own `<=`. See N1 and N2 for the two things the boundary costs.

### S2. A setting row written by hand before go-live, dated after it, switches the requirement later with the utility's settings untouched. Executed. Plan item 3.

r3 refuses a hand-written row once go-live has passed, and before go-live lets rows "load with their own dates". Nothing says the date is in the past. Utility `a2` (no go-live date yet), as its operator:

```
PG2 INSERT … 'settings.disconnect_notice_left_required', new_value false, effective_from clock + 3 s, 'manual'   ADMITTED
    (the owner sets a2's go-live to yesterday: load window closed)
PG4 the supervisor sets the requirement ON through tenants.settings                                                ADMITTED
    … 3 seconds pass …
PG5 tenants.settings says                  true
PG6 required as of the clock now           false
PG7 history: false @2020 backfill | true @2021 manual | true @19:29:27 trigger | false @19:29:30 manual
```

`enforce_visit_notice_and_read` reads exactly that function, so from the planted instant an executed disconnect needs no notice left, until the utility next changes the setting. The row carries no name. This is round 2's hand-written switch, prepared in advance; "the history always agrees with the setting" does not hold. The lesson `history-stamped-at-xact-start` asks for a planted future-stamped row in the battery; there is none.

Related, predicted (I cannot move the clock): `tenant_load_window_open` compares the go-live day with `now()`, the transaction's start. A transaction begun on or before the go-live day and held open still counts as inside the load window days later, so it can write a hand-dated row (for this key, any date) after go-live. Communications loaded with `is_load` share this; it is -33's rule restated.

**Fix to measure:** before go-live, a row for this key takes effect no later than the database clock when written (a load is history, not a schedule). For the held transaction, compare the go-live day with the clock's day in this trigger. Battery: the planted future row refused; mutation.

The rest of item 3 holds. The only writer of the key's history after go-live is `record_tenant_configuration_change` at depth 2 (onboarding inserts and settings updates; -33's closure trigger writes another table); a direct insert is refused even dated now (R3-3a); the stamp is the clock (R3-3d); CM17 to CM17c reproduce, and the share lock is taken by any user of the utility (the `tenants` policy admits them and `tally_app` holds UPDATE). Clock stamps are sound here because every writer holds the utility's row and every reader waits on it.

### S3. A step citing a notice loaded before go-live is never checked against its decision. Executed. Item 1.

The step is now a log line because "its notice was checked when recorded". A loaded notice (`is_load`) skips that check, and `enforce_dunning_communication` does not look at `is_load`. Utility `a2`, before go-live: decision PB1 for bill 05, superseded by PB2; a loaded disconnection notice citing PB1 with no wording (admitted, as loads are). After go-live:

```
PB2 control: shutoff_notice_sent under PB1 citing no communication   REFUSED 23514 … [N1b]
PB3 shutoff_notice_sent under superseded PB1 citing the loaded notice   ADMITTED
PB4 bill 05 stage: shutoff_warning
```

Under r2 this step was checked as of the notice's recording and refused. The harm is small (the stage of one bill, from history loaded before go-live) but the reason given for dropping the check is false for this case. **Fix to measure:** skip the live check only when the cited communication is not a load (one conjunct in the carried `enforce_dunning_event`, or refuse a loaded notice in N1b after go-live). Check and mutation.

Otherwise the log line loses nothing I could find: a void bill is still refused under the bill's lock (E2c); the decision must still be eligible, about this bill, and cover the step's day (A3, A5, A6, which run with the live flag off); the binding (utility, customer, bill, kind, not a copy, the notice's decision, the notice's UTC day) is complete for a notice that was itself checked; one step per communication (the unique index). R3-1c0 to R3-1c2 reproduce.

### S4. `backfill_bill_sendings()` as left in the schema: not safe to run twice, and it leaves a sent bill with zero attempts disagreeing with the record. Executed (as the owner). Departure 3.

On the battery's fixtures, with one planted pre-34 sent bill (bill 03, `delivery_attempts` 0, the column's default):

```
PE1 first backfill returns 1
PE2 bill 03: sent | attempts on the bill 0 | sendings on record 1
PE3 a1 sends bill 01 through the record            (bill 01: attempts 1 | sendings 1)
PE5 the owner runs the backfill a second time      ADMITTED
PE6 bill 01: attempts 1 | sendings 2
PE7 bill 03: attempts 0 | sendings 2
PE9 bill 03 after its next real sending: attempts 3 | sendings 3
```

Two things. (a) The function inserts a loaded sending for every sent bill each time it is called, with the record's guard and the projection switched off, so a second call (a re-run by hand, a restore script) doubles the record and bypasses the closed load window; its refusals stop it only when some bill happens to have two attempts or an outcome. (b) A sent bill with zero attempts passes the refusal and gets one sending, so "the delivery columns are the record's, exactly" is false for it until its next sending, when the count jumps by two.

A function left in the schema is acceptable, and its grant is right (`{tally=X/tally}`; R3-6b). **Fix to measure:** insert only for bills with no bill sending on record (then a second call inserts nothing), and either refuse a sent bill whose attempts are not exactly one or write the count. Checks for both; the refusal's failure and confirmation legs also have no check (R3-6a plants attempts only; M91 disables only the attempts leg).

### S5. Tests and mutations.

- **R3-5b is narrower than its label** ("retirement never moves the end later"): it tries an end after today. B1 passes the whole suite.
- **No check:** a planted future-dated setting row (S2); a step citing a loaded notice after go-live (S3); the backfill's failure and confirmation refusals and a second call (S4); the schedule in S1.
- **No mutation:** N1b's utility and customer conjuncts (M105 to M107 cover decision, copy and bill); the `c.kind = 'disconnection_notice'` filter in the retry rule; the load-window conjunct in `enforce_dunning_communication` when a communication *is* cited.
- The race harness changes are right: `staggered()` stops with "race34 barrier" unless B's row is visible to A before A's statement, and each caller reports that as BROKEN; `seqleg` tells the named regression from infrastructure and its seven literal cases pass; CM14 matches its guard. CM17 and CM18 name their damage.
- M11 and M102 renamed to the checks that catch them, and the equivalence argument for not mutating the exact projection, are sound given the fence and the backfill's refusal (S4(b) is the one bill shape where exact and monotone would differ, and it is the backfill's, not the projection's).

---

## N: notes

- **N1. A notice's `sent_at` is now compared as an instant with its decision's stamp. Executed.** A decision recorded today at 19:28; its notice entered with a mail date (today 00:00 UTC): `REFUSED 23514 … the notice was mailed 2026-12-22 00:00:00+00, before its decision … was recorded (2026-12-22 19:28:38) [N1a]`. Everything else in -34 judges by UTC day. This is right for the rule, but the application must store a real instant for a mailed notice, at or after its decision's stamp and before any successor's; a date alone is refused on the decision's own day. Worth one line in the application contracts.
- **N2. A notice sent "now" and its decision's successor in one transaction is refused 40001 on every retry. Executed** (PC2, PC3; it is what R3-2d tests). Both stamps are the same instant, so the retry meets the same refusal; the message says "retry". -26's own rule exempts the transaction's own execution. Here the refusal is defensible (at that instant the stamps cannot say which came first), but the core must not compose the two, and the message should say so.
- **N3. Locks: no inversion found.** A visit takes -26's subject lock and rows, then its utility's row FOR SHARE, and nothing after. A settings change takes the utility's row, then inserts history (whose triggers only read). A go-live change takes the row FOR UPDATE, then inserts a closure. A successor decision takes the subject lock and then only reads the notices. A notice takes its version (share), the subject lock, the bill (share). None takes a -26 or -33 lock after the utility's row within one statement. What the share lock costs: every update of the utility's row, whatever the column (a phone number, the aging buckets, go-live), waits for visits in flight, and a visit without a notice waits for any such update in flight; a transaction that records such a visit and then changes the utility's row can deadlock with another doing the same (40P01, as the header says). The foreign keys' KEY SHARE locks do not conflict with it. Predicted from the lock modes; CM17 shows the intended wait.
- **N4. Two settings changes in one transaction leave their interval in the history** (off at one clock instant, on at the next, both named). A visit later recorded with an arrival between them reads "not required". This is the utility changing its own setting, with names; whether an operator may is the policy point I raised in round 2 (N8), not -34's.
- **N5. A10 as of `sent_at`** (a block at the location binds every meter): consistent with the notice's own decision being read as of the mailing. The retry rule covers only the direct successor; a covering location-wide decision begun before a mailing and committed after the notice is not retried, so its stamp can precede a notice that did not see it. Predicted; nobody re-reads it.
- **N6. Item 4 (the final read):** closed. `coalesce(…, false)`; R3-4b refuses another customer's meter's read for an order naming no meter; M86.
- **N7. Item 6 (exact delivery columns):** the projection writes the record's count, latest failure and first delivery under the bill's lock; the fence still refuses direct writes (B3b to B3e, M93 to M96). Closed but for S4.
- **N8. Item 10 (header):** "within one statement"; composed transactions retry 40P01, a decision 40001; R15 now states the load exemptions. Present.
- **N9. Residuals R1 to R15:** none blocking. S1 needs a residual of its own; R15's "a utility with no go-live date keeps its load window open" also means hand-written setting rows stay possible there for as long as it has none.

---

## Round 2's findings, one by one (r3 plan items)

| Item | State | Evidence |
|---|---|---|
| 1. Faithful late notice log refused | closed | R3-1a to R3-1c, CM18b (the step logged under the decision the notice went out under); carried function differs by the live flag only. S3 for a loaded notice |
| 2. Notice recorded late cites its own decision, never a later one | partly closed | R3-2a to R3-2d, CM18 reproduce; S1 (successor's transaction open at the mailing, notice recorded after); N1, N2 |
| 3. Notice-left setting reaches backward | partly closed | R3-3a to R3-3e, CM17 to CM17c reproduce; direct insert refused, clock stamp, share lock; S2 (row planted before go-live, dated after) |
| 4. Final read for an order naming no meter | closed | R3-4b, M86 |
| 5. Retirement dead end; a version retired before its start | closed, and opens B1 | R3-5a to R3-5g reproduce; an end already set can move later; an in-effect version can take the empty bracket |
| 6. Pre-34 delivery values | closed, with S4 | refusal by name (R3-6a), exact projection; a sent bill with zero attempts, and a second call |
| 7. Race harness | closed | barrier in `staggered()`, `seqleg` with seven literal cases, CM14's tag; `--selftest` passes |
| 8. Missing checks | closed | R3-8a (a read under review), R3-8b (one door hanger, one visit), R3-4c |
| 9. Mutations | mostly closed | 96 read; S5 lists what is still absent |
| 10. Header and notes | closed | lock sentence, R15 |

## The three departures

1. **The retry is on the decision, not the notice:** right, and the only side that can see the other. `>=` is the right boundary. It covers one of the two orders in which a successor's open transaction can straddle a mailing; the other is S1.
2. **"Never later than an end already set" dropped as implied:** it is not implied (B1, executed).
3. **The backfill as an owner-only function:** acceptable; grants right; make it safe to call again and exact for a sent bill with zero attempts (S4).
