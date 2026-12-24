# Fable review: v5.4.2-35 r3 (what lateness costs)

**Date:** 2026-12-23 (run between 02:00 and 02:20 UTC on the 24th, the evening of the 23rd in Texas). **Verdict: ready.** No blocking item, two should-fix, six notes.

Nothing I found should hold the patch back. The first should-fix item is a one-line gap in r3's own fix for plans brought over from the old system; it is reachable only through the setup-time load, which may already cite nothing at all. The second is test coverage.

Line numbers are those of `patch-35-frozen-r3.sql`.

## What I checked first

- The brief's md5, the 11 frozen files and the 34 law files all match. The live patch, battery, `terms-35.py` and `mutations-35.py` carry the frozen hashes.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`, `rv35fable_1` to `_4`; all dropped at the end, the copied patch removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35-frozen-r3.sql`: all checks passed;
  - `lateness-35-frozen-r3.sh`: all legs pass;
  - `terms-35.py` (live copy, with `tools/law/.venv`): 0 failures;
  - the three ported batteries (-21, -26, -33) pass on the patched clone.
- Not run: `mutations-35.py`, `ci.sh`, `--selftest`, the two ported race scripts.
- I did not read `opus-r3.md` or any `codex-r3*` file. A `git status` at the end listed the file names of Codex's r3 probes; I opened none.

My probe scripts and their output are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable-r3/`. Each probe is `pre.sql` (lines 73 to 436 of the frozen r3 battery: its helpers and fixtures) plus `h0.sql` (`try` and `tryq`, which print ACCEPTED, REFUSED or RAISED) plus the probe file named below, in one transaction, rolled back (`run.sh`). The SQL below uses the battery's helper names. I re-ran my r2 probes unchanged against r3 (`r2_p2.sql`, `r2_p5.sql`, `r2_p4b.sql`, `r2_p6.sql`, `r2_p10.sql`).

---

## My r2 findings: closed or not

| r2 item | State in r3 | How I know |
|---|---|---|
| B1 for a bill dated ahead of the day it was sent, an end took away a delay already given, and the customer's request was refused | **Closed.** | Executed (`r2_p2.sql`): bill 40, sent today and dated three days ahead, reads 2027-01-21 before the end and 2027-01-21 after it; the customer's request dated today is accepted. Battery S4h, S8i, S8j. What the fix leaves: notes N2, N3 |
| S1 one service whose fee was recorded late refused the fee on the whole bill | **Closed.** | Executed (`r2_p5.sql`): the gas-and-water bill now takes the fee on the gas tariff. And the other side (`pc.sql`): where gas charges nothing and the water fee was recorded late, the decision is refused ("no service on its bill can carry the fee"). I found no way for a fee to commit that no service carries: the count of services that can carry it is the only way past line 2551 |
| S2 the law tightens, the utility conforms afterwards, the bills in between take no fee | **Kept, by Ryan's ruling,** and said in L4. | Executed (`r2_p6.sql`): refused on the old 5% ([R4f]) and on the new 3% ([R4j]); battery D6d |
| S3 a plan left pending from setup was activated after go-live on a tariff since withdrawn | **Closed.** | Executed (`r2_p4b.sql`): refused with [R5e] until its terms are written again; written again, they are judged by today (battery P6e, P6f). No plan is locked out for good: the terms of a pending plan can always be written again, and an active plan's cannot be touched at all (-33 [P3c], executed in `pd2.sql`), so the new dating never reaches a plan already activated. What it costs an ordinary edit: note N1 |
| S4 eight breaks only the fingerprint caught | **Closed for those eight** (S8h, S10b2, D3d2, D9b2, D9b3, P6c, P6d, P6g, P6h). r3's new logic adds six: S2 below | Executed (`mut.py`) |
| N1 the database's day is the UTC day | Stated (L1, the day of grace). | Read |
| N2, N3 a standing request naming a correction; a second correction after an end | Stated (L6). | Read; `r2_p10.sql` unchanged |
| N4, N5 a mistyped far date; a two-row close can deadlock | Stated in AC-70 by the plan; I checked only that AC-70 exists and carries the setup, proof-retry and 40P01 lines | Read |
| N6 the class named is the core's word | Stated (L9). | Read |

---

## Blocking

None.

---

## Should fix

### S1. A plan brought over that cites its tariff alone is activated on a tariff the law forbids (executed)

**What goes wrong.** r3 says that what a brought-over plan cites is judged like any plan's. The check that the tariff is no looser than the law compares the tariff with the law row the plan cites. A brought-over plan may now cite one row without the other, so by leaving the law row out it keeps a cited tariff that the law in force forbids. The same plan citing both rows is refused. The record then says the plan rests on that tariff, which is what the r2 finding (a load activated on "one its own law forbids") was about.

**Steps** (`pb.sql`; tenant a5, being set up; `tally_app`, user b5, except the law, which the owner writes):

```sql
tar('PL1','payment_plan_tariffs','a5','residential', DATE '2026-12-10', plan('{"one_time_penalty": {"kind": "percent", "percent": 5}}'));
-- owner: the municipal plan law is closed at today-3 and replaced from today-3 by LPN, one_time_penalty not_allowed
a5(enr('EA','c1', today()-1); terms('EA', id('LPN'), id('PL1')); inst('EA', today()+40)); act('EA', true);
a5(enr('EB','c1', today()-1); terms('EB', NULL,      id('PL1')); inst('EB', today()+40)); act('EB', true);
```

**Output.**

```
load EA cites the law LPN and the tariff PL1 (5% penalty), activated as a load => REFUSED 23514 ... its plan tariff is looser than the plan law it cites: one_time_penalty: law row ... allows none; the tariff charges 5 percent [R5d] (v5.4.2-35)
load EB cites the tariff PL1 alone (no law row), activated as a load => ACCEPTED
EB: active, tariff penalty {"kind": "percent", "percent": 5}, law cited none
```

**Where.** `require_payment_plan_rules` 2635 to 2642 (a load passes with one row) and 2655 to 2656 (the comparison joins the two cited rows, so with one of them empty it finds nothing and passes).

**Suggested fix.** A load cites both rows or neither: one more refusal under [R5b] where exactly one is cited. Nothing tests a load that cites one row (S2, row 4), so no check has to change. The other way is to look up the binding law for the tariff's day when none is cited; that is more code for a case nobody needs.

**How much it matters.** Little: it needs the setup-time load, and a load that cites nothing is activated on any terms anyway. It is worth one line because r3's own check P6b reads as if this were closed.

### S2. Six breaks of r3's logic that only the fingerprint check catches (executed: single mutations by hand on my clones)

With each break below applied, every behaviour check in `battery-35` passed and the run failed only at H9, the invariant noticing that the body changed. Fifteen other hand mutations of r3's logic were caught by a behaviour check; a message-only change was the control and failed at H9 as it should.

| Break | What no check exercises |
|---|---|
| `due_date_delay_bill_day`, the bill named: its printed date alone (r2's form) | a one-bill request on a bill dated ahead, ended on the day it went out (S4h covers the standing leg only) |
| the same leg: the sending day alone | a named bill dated before the day its record was issued, with an end recorded in between |
| the correction leg of a standing request: the printed date alone | a correction dated ahead, sent on the day an end was recorded |
| `require_payment_plan_rules`: a load citing one row refused under [R5b] | a load that cites the law or the tariff alone (see S1: whichever way it is settled, pin it) |
| `enforce_payment_plan_rules`: an unchanged update of a citation already dated is judged and dated again | the comment's own promise, "an edit of the other terms leaves the citation, and its day, as they were", after setup: an edit of the amount of a plan whose tariff was closed after it was cited |
| the same: an unchanged update during setup is judged again | an edit during setup of a plan whose tariff has since been closed |

**Suggested fix.** One check each; all are one or two statements with the battery's helpers.

---

## Notes

- **N1. After go-live, correcting any term of a plan left pending from setup judges its rules by today, and the refusal does not say why (executed).** This is the brief's question "can that surprise an ordinary edit": yes, once per plan. `pb2.sql`: plan ET, written during setup on a tariff closed since; after go-live `UPDATE payment_plan_terms SET covered_amount = 130` is refused with `payment_plan_tariffs row ... is not in force on 2026-12-24 (v5.4.2-17)`, which names neither the plan nor the reason an amount edit looks at the tariff. The same edit of plan ES, whose tariff is still in force, is accepted and quietly dates the citation today. It is the intended rule; a line in AC-70 ("the first edit after go-live re-judges the rules") and the plan's id in the message would spare a support call. Adding or changing an installment does not trigger it.
- **N2. The day of grace reaches every bill dated on or after the day it went out, not only one dated ahead (executed).** The function's comment says a request is not dated before its bill's date, or, for a bill dated ahead, the day before it went out. The code (1939) takes the earlier of the printed date and the day before sending, so for an ordinary bill dated and sent on the 23rd a request dated the 22nd is accepted (`pa.sql`: bill 40 sent 20:00 UTC on the 23rd, 2 pm in Texas; a request dated the 22nd ACCEPTED, the 21st REFUSED, and the refusal prints "issued (2026-12-23)"). Harmless (r1's note: the day asked moves nothing here), and the database cannot tell a Texas evening from a UTC morning. Make the comment say what the code does.
- **N3. "This and later" still compares printed dates (executed).** Whether a bill is later than the bill named is tested on the two printed dates (1987, 1988); only the day returned uses the sending day. `pa.sql`: bill 41 went out two days ago dated tomorrow and is named in a standing request with proof; bill 42, sent today and dated today, reads its printed 2027-01-08, not the 25th day. A bill sent after the bill named, but printed with an earlier date, has no delay. It needs a bill dated ahead followed by one that is not; belongs with L6.
- **N4. A bill dated back and sent after a delay ended keeps the delay (executed; unchanged from r2).** With "issued" as the earlier of the two days, a bill sent five days after the end was recorded, dated two days before it, reads the 25th day (`pa.sql`: bill 43 reads 2027-01-11; bill 44, dated today, reads its printed date). In the customer's favour, and it follows from the definition. The table comment on `due_date_delay_events` ("every bill issued on or before the day the end was recorded keeps the delay") is true only with that meaning of issued.
- **N5. The type pin does not reach the six rule tables (executed).** The invariant now pins column types on the six new tables and on -35's columns of older tables, and any column grant on a rule table. A changed column type on a rule table is still noticed by nothing: `late_fee_tariffs.created_at` made `date` (the instant the "on record before the bill went out" test rests on), or `late_fee_rules.source_note` made `varchar(500)`, pass every `assert_*_invariants` function (`pd2.sql`; the control, a new table's column, is noticed). If rule-table columns are -17's to pin, say so; otherwise add the six tables to the column list.
- **N6. A late fee's governing day is still the printed date (read).** For the delay, r3 makes "issued" the earlier of the printed date and the sending day. The fee's governing date remains the original's printed date (2456; the header says so). For a bill sent on the 24th and dated the 27th, with the utility's fee changing on the 26th, the fee follows the rule of the 27th and the tariff must have been on record by the 24th. The two readings of "first issued" are each stated; I note only that they now differ.

---

## The brief's questions

1. **Design and rulings.** Implemented as written. Ryan's r3 ruling (no fee on the bills sent between a stricter law and the utility's own late record) holds on both sides (D6d; `r2_p6.sql`). The one gap is S1.
2. **Paths around.** None found for the citations. For plans, S1 (setup-time loads only). `first_issued_at` cannot be moved by `tally_app` (write-once, 23001) or `tally_core` (no privilege), as L10 says (`pc.sql`).
3. **Earlier patches.** -21's, -26's and -33's batteries pass on the patched clone. -33's rule that terms are fixed once a plan is not pending is what keeps r3's "dated at the next write" away from active plans.
4. **Concurrency.** The 15 race legs pass. r3 adds no lock: the unchanged update now takes the same two shared row locks, in the same order, as a changed one.
5. **Tests.** S2.
6. **Limits.** None blocks. L10 and L11 are true as stated.

The brief's five "read by nobody yet" points: the bill day (closed for B1; a backfilled bill N4, a bill with no sending instant falls back to its printed date, a correction unchanged; N3); a load's citations (S1); [R5e] (no plan is locked out); the unchanged update (N1); the service set aside (no fee commits that no service carries); the invariant's new pins (work for what they list; N5).
