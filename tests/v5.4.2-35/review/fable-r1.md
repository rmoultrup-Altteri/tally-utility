# Fable review: v5.4.2-35 r1 (what lateness costs)

**Date:** 2026-12-23. **Verdict: not yet.** Two blocking items, six should-fix, seven notes.

Line numbers are those of `patch-35-frozen-r1.sql`.

## What I checked first

- The brief's md5 and all 45 file md5s in its two tables match.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`, both dropped at the end; the copied patch file removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35`: all checks passed;
  - `lateness-35.sh`: 14 legs pass;
  - `terms-35.py` (live copy, same md5 as the frozen one; the frozen copy cannot run from the review folder because it imports `terms-25.py` by relative path): 0 failures;
  - the three ported batteries (-21, -26, -33) pass on the patched clone.
- Not run: `mutations-35.py`, `ci.sh`, `--selftest` (the first two by the brief's rule).
- The carried -26 and -33 invariant functions differ from the base's only by added list entries (diffed against `tally`, read-only).
- The five port diffs only add citations, profiles and tariffs; nothing is loosened.
- I did not read the other reviewers' files. A `git status` near the end listed the file names of Codex's probes; I opened none of them and took nothing from the names.

My probe scripts are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable/`. Each single-session probe is `pre.sql` (lines 70 to 396 of the frozen battery: its helpers and fixtures) plus `h0.sql` (two helpers, `try` and `tryq`, that print ACCEPTED, REFUSED or RAISED) plus the probe file named below, in one transaction, rolled back. The SQL below uses the battery's helper names (`tar`, `close`, `lawrow`, `fees`, `req`, `rev`, `enr`, `terms`, `inst`, `act`, `bill`).

---

## Blocking

### B1. A late fee, or a payment plan, can rest on a tariff that is looser than the law it cites (executed)

**What goes wrong.** A tariff is measured against the law only on the day the tariff is written. When the law is tightened afterwards (the old law row closed, a stricter one started), the utility's older, looser tariff stays open, and the patch lets a fee or a plan cite the new law row together with that tariff. The commit check looks at one case only, a law that allows no late fee at all. A lower cap, a new "once on a balance" rule, a newly exempt program, and every payment-plan limit pass. The record then says, in the database's own citations, that a 5% fee was decided under a law that caps it at 3%.

**Steps** (`b1.sql`):

```sql
-- owner: the district's small-commercial law caps a late fee at 5%, from 2026-01-01
lawrow('LONE','late_fee_rules','late_fee','small_commercial', {cap one_time 5, once_per_balance true, exempt []})
-- tally_app (user b4): the utility's tariff, 5% once
tar('LF4','late_fee_tariffs','a4','small_commercial','2026-01-01', fee())
-- owner: the law is tightened to 3% from 2026-09-01
close('late_fee_rules', LONE, '2026-09-01');  lawrow('LONE3', ... {cap one_time 3 ...}, '2026-09-01')
-- tally_app: an eligible late fee on bill 10 (issued 2026-09-05), citing the 3% law and the 5% tariff
fees('DX','c6','10','2026-10-10', LONE3, LF4, 'small_commercial','a4')
```

**Output.**

```
tariff LF4 still open: true, charges 5%
eligible late fee on bill 10 (issued Sep 5) citing the 3% law and the 5% tariff => ACCEPTED
decision DX committed-equivalent, citations: 2
re-writing the same 5% tariff from Sep 1 ... => REFUSED 23514 late_fee_tariffs: looser than the law: cap: ... caps the fee at 3 percent; the tariff charges 5
```

The same for a plan: a plan law that allowed a 5% penalty is replaced on 2026-12-01 by one that allows none; a plan starting today, citing the no-penalty law and the 5%-penalty tariff, is activated:

```
plan for c6 starting today, citing the no-penalty law and the 5%-penalty tariff, activated => ACCEPTED
plan E9: active, law penalty not_allowed, tariff penalty 5%
```

**Where.** `enforce_late_fee_rules_cited` (2413 to 2419) reads only `cap.kind = 'not_allowed'` and the tariff's `charged`. `enforce_payment_plan_rules` and `require_payment_plan_rules` (2445 to 2496) compare nothing between the two rows. The battery's own D6a/D6b tests this situation for "none allowed" only.

**Suggested fix.** Where a pair is judged (the commit check for each service's pair, and R5a/R5b for a plan), run the family's own comparator on the two cited rows (`late_fee_tariff_compare`, `payment_plan_tariff_compare`) and refuse a non-empty answer. That replaces the special case for "none allowed" and keeps one definition of "looser". The alternative, refusing a stricter law row while a looser tariff is open, would block the platform on every utility and is the wrong way round.

### B2. One utility's mistyped plan can stop the platform from ever recording a change in state law (executed)

**What goes wrong.** A law row cannot be closed on or before the latest day any record rests on it. For plans that day is the plan's first day, which the caller chooses and nothing bounds. The floor counts every plan that cites the row, including one that was never activated and one that was cancelled. A cancelled plan's terms are frozen and cannot be deleted, so the mistake cannot be undone by anyone but the owner editing rows by hand. One clerk at one utility, typing 2099 for 2026, leaves the statewide law row for every Texas city unclosable before 2099; so does a bug in the core, and so could a utility on purpose.

**Steps** (`h1.sql`, as `tally_app`, user b1, except the last step):

```sql
enr('EF','c5','2099-01-01');  terms('EF', <city plan law row>, PP1);
INSERT INTO customer_program_enrollment_events (... to_status, effective_date, reason) VALUES (..., 'canceled', today, 'typed the wrong year');
UPDATE payment_plan_terms SET plan_rule_id = NULL, plan_tariff_id = NULL WHERE enrollment_id = EF;
DELETE FROM payment_plan_terms WHERE enrollment_id = EF;
close('payment_plan_tariffs', PP1, '2027-07-01');
-- owner:
close('payment_plan_rules', <city plan law row>, '2027-09-01');
```

**Output.**

```
plan EF is canceled
clear its citation after the cancel => REFUSED 23514 ... its terms and installments are fixed from activation ... [P3c] (v5.4.2-33)
delete its terms after the cancel => REFUSED 42501 permission denied for table payment_plan_terms
the utility closes its own plan tariff at 2027-07-01 => REFUSED 23514 ... a citing record needs it in force on 2099-01-01
the platform closes the statewide city plan law row at 2027-09-01 => REFUSED 23514 ... a citing record needs it in force on 2099-01-01
floor of the statewide law row: 2099-01-01
```

Two further routes to the same result (`h2.sql`):

- An **active** plan whose first day is far ahead (2031-01-01) is admitted and sets the same floor.
- A late-fee decision of any outcome may cite the law row ("may cite what it found"), and its governing date is the bill's printed date. An **unevaluable** decision on a bill dated 2031-01-01 set the statewide late-fee law floor to 2031-01-01, and the owner's close at 2027-09-01 was refused. In my probe the owner issued that bill; I did not check whether `tally_app` can issue a bill dated years ahead, so this route is executed only as far as the citation and the floor.

**Where.** `payment_plan_rule_close_floor` and `payment_plan_tariff_close_floor` (2212 to 2222): no test of the plan's status. `late_fee_rule_close_floor` (2198 to 2201): every citing decision counts, whatever its outcome.

**Suggested fix.** Count only records that actually rest on the row: plans that have been activated (an `active` event exists), and decisions whose outcome is eligible, or whatever the second patch will need. For the active plan dated years ahead, either bound the first day of a plan that cites rules (not later than some stated horizon from the day it is recorded), or say as a limit that a plan dated ahead holds its rows open until then. A pending plan needs no floor: its citation is judged again at activation, under the row's lock.

---

## Should fix

### S1. A plan signed today can be dated back under a tariff, or a law, that was replaced months ago (executed)

**What goes wrong.** The rule a plan is held to is the one in force on its first day. The first day is the caller's, and an activation only has to be dated on that day, which may be long past. So a plan recorded today can be given the harsher terms of a tariff the utility has since withdrawn, or of a law row since replaced. A late fee has no such opening, because its governing day is read from the frozen bill.

**Steps** (`a3.sql`): tariff PP0 (20% penalty) in force from 2020 and closed on 2026-03-01, PP1 (no penalty) from 2026-03-01. As `tally_app` on 2026-12-23: `enr('EB','c5','2026-02-01')`, `terms('EB', <city plan law>, PP0)`, `inst(...)`, `act('EB')`.

**Output.** `activate => ACCEPTED`; `plan EB status active, start 2026-02-01`.

**Where.** `require_payment_plan_rules` (2481, 2492) and `enforce_payment_plan_rules` (2457) judge on `effective_start_date` alone.

**Suggested fix.** For a plan that is not a history load, judge the rows on the later of the plan's first day and the day the activation is recorded, or refuse an activation whose first day is before the day it is recorded when rows are cited. If a plan may honestly be recorded a few days late, say how many. This needs Ryan's call only if a backdated plan is meant to keep the old terms.

### S2. A delay request can be accepted for a bill the reader can then never answer for (executed)

**What goes wrong.** The request is checked against the law in force on the day the customer asked. The reader looks the law up on the bill's own printed date. Where the two days fall on different sides of the start of the utility's ownership record (or of a law row), the request and its proof are accepted, and from then on every read of that bill raises an error instead of giving a date. Every job that asks whether that bill is late (fees, notices, aging) stops on it, and nothing the utility can enter clears it.

**Steps** (`a4.sql`): a new city whose ownership record (`utility_service_profiles`) starts 2026-12-10; a bill dated 2026-12-01, due 2026-12-16 (brought over from the old system, say). As `tally_app`: a one-bill request dated 2026-12-12 and its proof.

**Output.**

```
request on Dec 12 for the Dec 1 bill (its 25th day is Dec 26) => ACCEPTED
proof accepted => ACCEPTED
reader for bill 30 (printed Dec 16) => RAISED P0002 no utility profile is recorded (or visible) for tenant ..., gas (distribution) in TX on 2026-12-01 ...
reader as known before the request => 2026-12-16
```

**Where.** `enforce_due_date_delay_request` 1896 to 1897 (law on `requested_on`); `invoice_due_date_as_of` 2087 to 2089 (law on `i.invoice_date`).

**Suggested fix.** In the request guard, also resolve the law on the named bill's printed date, the day the reader will use, and refuse the request with a plain message when that fails. Count that day in the close floor's first branch as well. The reader should keep raising rather than answer "no delay".

### S3. A read "as known at an instant" does change later, for an instant inside another writer's open transaction (executed)

**What goes wrong.** Every record is stamped with the start of its transaction, not its commit. A holiday entered by a transaction that began at 10:00:00 and committed at 10:00:06 is stamped 10:00:00. A due date worked out at 10:00:02 does not see it. The same read repeated later, for the same instant 10:00:02, does. So the design's promise, that a holiday added later does not move a date already printed and that a read at an instant repeats for ever, fails for those seconds. The delay reader has the same shape. The patch closes one case of this (a correction stamped before the entry it corrects); a first entry, a request and a proof are open.

**Steps** (`race1.sh`, `race2.sh`, two sessions on `rv35fabler`). Session A as `tally_app`: `BEGIN`; insert a closed day for 2027-03-01 (and, second run, a request with proof for bill b6); `pg_sleep`; `COMMIT`. Session B, two seconds in: take `clock_timestamp()` as t1; read at t1; wait for A; read at t1 again.

**Output.**

```
B reads as known at t1 = 2026-12-23 22:53:46.180744+00        (A began 22:53:44.100069, committed 22:53:50.113415)
before A commits: 2027-03-01 business day? true
before A commits: next business day from 2027-03-01: 2027-03-01
after A commits, same instant t1: 2027-03-01 business day? false
after A commits, same instant t1: next business day from 2027-03-01: 2027-03-02

before A commits: bill b6 (issued 2026-07-03, printed due 2026-07-18) due 2026-07-18
after A commits, same instant t1: bill b6 due 2026-07-28
```

**Where.** `utility_day_open` (1992 to 2005) and `invoice_due_date_as_of` (2070 to 2076) compare `created_at` with the instant; `stamp_log_created_at` writes `now()`.

**Suggested fix.** This cannot be closed in a reader. Either state it as a numbered limit and in the application contract (a date worked out and stored is the record; a re-read at a past instant may differ by what was in flight then, and the core never re-derives a stored date), or have the core store the date it worked out and not rely on re-reading. What should not stay is the unqualified claim. `PATCH-LESSONS` already names the effect ("a settled as-known answer can be one that was never true").

### S4. A corrected bill issued while a standing delay is in force gets no delay, if the bill it corrects was issued before the one the customer named (executed; the legal reading is from memory, so unsure)

**What goes wrong.** The customer asks on November 20 for the delay on the November bill and every later one. On December 22 the utility voids the October bill and issues a corrected one, due the next day. The reader gives the printed date, because it judges a correction by its original's day (October, before the bill named). As I remember §182.003, the standing request covers the most recent bill "and each subsequent utility bill"; a corrected bill issued a month after the request is one. The patch already takes the protective reading in the mirror-image case (a request too late for one bill still reaches its later correction).

**Steps** (`a2.sql`): standing request on bill 0a (2026-11-16) asked 2026-11-20, proof the same day; `bill('2a','c1','d1','2026-12-22','2026-12-23','0b')` (0b was issued 2026-10-16).

**Output.**

```
correction 2a of 0b: printed 2026-12-23, reader says 2026-12-23
ordinary later bill 0c: printed 2026-12-31, reader says 2027-01-10
```

**Where.** `invoice_due_date_as_of` 2081 to 2084: the standing leg compares `v_root_date`, the original's date.

**Suggested fix.** For the standing leg, cover a bill when either its original's date or its own date is on or after the named bill's (and the end test likewise by its own issue). Or record the present behaviour as a stated limit beside the other one, with its reason. Worth one line to Kyle with the other §182 question; not a reason to hold the patch once it is stated.

### S5. Behaviour that only the fingerprint check protects (executed: single mutations by hand on my clone)

**What goes wrong.** The mutation runner counts a break as caught only when a behaviour check fails first, not the invariant's fingerprint. By that standard these breaks are missed: with each one applied, every behaviour check in `battery-35` passed and the run failed only at H9 (the invariant noticing the body changed). The script is `mut.py`.

| Break | What no check exercises |
|---|---|
| reader: `e.occurred_on <= v_root_date` made `<` | a bill issued on the very day a delay ended |
| due-date law floor: `e.occurred_on <= o.invoice_date` made `<` | the same day, in the floor |
| reader and floor: the standing leg's `>=` made `>` | another bill dated the same day as the bill named |
| citation guard and commit check: `AND b.status <> 'void'` removed | a consolidated bill with a void child |
| `lateness_rules_cite`: the tariff's service, its state, or its system no longer compared | a tariff of another service, state or system cited |
| commit check: state and system dropped from the law-against-tariff comparison | the two citations for one service naming different states or systems |
| reader: the law read on the original's day, not the bill's own | a law change between an original and its correction |
| plan tariff floor: pending plans no longer counted | a pending plan holding its tariff open (see B2: whether it should) |
| calendar: retry test `>` made `>=` | an entry and its correction in one transaction |
| next business day: the year's horizon cut to 30 days | a roll longer than 30 days that must succeed |

Two more of mine were equivalent (the composite foreign key refuses another utility's decision anyway; for `tally_app` the recorder is always the row's own utility), so they are not gaps.

**Suggested fix.** One check for each row above; most are one fixture bill or one statement.

### S6. The investor-owned late-fee rows say "left to the utility" where the inventory itself records a rule (executed for what the schema admits; the legal reading is unsure)

**What goes wrong.** The source inventory lists 16 TAC §7.45(4)(B): a prompt-payment discount of 5% within 10 days is allowed. The law file's header says no Texas gas rule read caps a late charge, and the three investor-owned and cooperative rows are written as delegated, citing §7.315 from a summary. A forfeited prompt-payment discount is one of the two fee types in the format. So an investor-owned system can write a 10% forfeited discount and charge under it, against a row that claims the law leaves it alone.

**Steps** (`s6.sql`, as `tally_app`, user b2, the investor-owned fixture): `tar('LFI','late_fee_tariffs','a2','residential','2026-01-01', fee({"type":"forfeited_discount","amount":{"kind":"percent","percent":10}}))`, then an eligible late fee on bill 08 citing the delegated row and that tariff.

**Output.** Both `ACCEPTED`.

**Where.** `law/late_fee/late_fee_rules.yaml`, rows `tx_gas_iou_coop_*` (seeded at 2265 to 2267).

**Suggested fix.** Read §7.45(4)(B) at its source. If it limits the discount, the rows are law rows with a cap for the forfeited-discount type (which the format cannot say today: a cap is not per type). If it does not, say so in the source note, since the inventory raises the question. Until it is read, the honest row is the one the due-date family already uses for districts: unverified, under which no tariff can be written. This matters little for launch (the first customers are cities), which is the argument for the cautious row rather than against it. Also from memory and unverified: §7.45(4)(A)'s 15 days carries "or such other period as may be provided by order of the regulatory authority", which the 15-day rows do not mention.

---

## Notes

- **N1. The class is the caller's, and the missing classes invite a wrong one (predicted).** No Texas law row exists for governmental customers in any family, so for a school or a county building no due-date tariff can be written, no late fee decided and no plan activated. Every city has such customers. Because the class named is not checked against the customer, the path of least resistance is to name them "other". Worth settling before the core is written, not in this patch.
- **N2. Limit L3 will meet the first customers (predicted).** A bill with gas and water lines can carry no late fee until water has classes and law rows. Small Texas cities commonly bill their utilities together. Not blocking for the schema; it decides what must be read before the first city goes live.
- **N3. A request may be dated before the bill it names existed (executed).** A one-bill request on a bill dated 2026-12-16, dated 2026-02-01, is accepted and counts. A request dated 2001 for a 2026 bill is accepted. Harmless to the date, but the day asked is the test of "in time", and it is entirely the clerk's. A lower bound at the bill's issue would cost nothing.
- **N4. A bill issued on the very day a delay ended loses it (executed).** End dated 2026-12-16, bill issued 2026-12-16: the reader gives the printed date. The table comment says so ("issued before"); with S5's first row it has no test either way.
- **N5. For a consolidated bill, "carries that service" and "at a premise in that state" are judged apart (predicted).** `bool_or` over the bill and its children, each on its own (2351 to 2355): gas on a child in one state and any child in the cited state pass together. Belongs with the limit on consolidated bills.
- **N6. "The same transaction" is the transaction number (predicted).** Sound under savepoints: I cited inside a savepoint, flushed the check, rolled the savepoint back, and the check was queued again and refused (`a1.sql`). It would not survive a dump and restore, after which the counter restarts and can in time equal an old decision's stamped number; that is -26's stamp, and worth a line in the restore notes only.
- **N7. Write grants on the six rule tables are not pinned by -35's invariant (executed).** `GRANT INSERT, UPDATE ON late_fee_rules TO tally_app` passed every `assert_*_invariants` function. The insert is still refused, because the area check's EXECUTE grant is pinned. Deletes, triggers and row security on those tables are caught by the -21, -17 and tenancy invariants.

---

## The brief's questions

1. **Design and rulings.** Implemented as written, the issue-day ruling included (governing date is the original's printed date through two corrections; an issued bill's date, lineage, lines, premise and parent are all frozen against `tally_app`, executed). Missed: "never looser" at the moment of use (B1).
2. **Paths around.** None found for the citations: no rule, law only, tariff only, checked early with `SET CONSTRAINTS` then cited, savepoint rollback, REPEATABLE READ, the owner's own load (refused, R4a). Plans: only the history load, which -33 closes at go-live. The openings are in what the dates are (S1, B2), not in the guards.
3. **Earlier patches.** -26's and -33's invariants hold and are carried faithfully; the ports are faithful; I found no earlier path the three new triggers refuse.
4. **Concurrency.** No lock-order cycle found: a writer takes its subject lock (or the enrollment row) and then the rule rows' shared locks; a close takes one rule row's lock and reads without locking. The open matter is S3, which locks do not reach.
5. **Tests.** S5.
6. **Limits.** L5's reason is true (executed: after a close with nothing in its place, a later covered bill raises P0002 and an earlier one still reads 2027-01-10). L3 is the one that will be felt (N2). None blocks.

The comparators themselves are sound: I ran every cap kind against every amount kind and base, with and without "once on a balance" (80 pairs), the due-date forms and the plan forms; no looser tariff was admitted and no stricter one refused (`b2.sql`). The invariant function caught 27 of the 28 tamperings that applied (`d1.sql`); the one it missed is N7.
