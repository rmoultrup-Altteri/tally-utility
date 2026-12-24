# Fable review: v5.4.2-35 r2 (what lateness costs)

**Date:** 2026-12-23 (run between 01:15 and 01:30 UTC on the 24th, which is the evening of the 23rd in Texas). **Verdict: not yet.** One blocking item, four should-fix, six notes.

The blocking item is small: two of r2's new date tests take the date printed on a bill as the day it was sent. Everything else r1 found is closed. If Ryan rules that a bill is never dated ahead of the day it is sent (and something refuses one), B1 drops to a note and the verdict is "ready" with the should-fix items.

Line numbers are those of `patch-35-frozen-r2.sql`.

## What I checked first

- The brief's md5 and all 45 file md5s in its two tables match.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`; both dropped at the end, the copied patch removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35-frozen-r2.sql`: all checks passed;
  - `lateness-35-frozen-r2.sh`: 15 legs pass;
  - `terms-35.py` (live copy, same md5 as the frozen one, run with `tools/law/.venv`): 0 failures;
  - the three ported batteries (-21, -26, -33) pass on the patched clone; the three frozen ports and `terms-35` are byte-identical to r1's.
- Not run: `mutations-35.py`, `ci.sh`, `--selftest`.
- I did not read `opus-r2.md` or any `codex-r2*` file. A `git status` at the end listed the file names of Codex's r2 probes; I opened none.

My probe scripts are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable-r2/`. Each probe is `pre.sql` (lines 73 to 427 of the frozen r2 battery: its helpers and fixtures) plus `h0.sql` (`try` and `tryq`, which print ACCEPTED, REFUSED or RAISED) plus the probe file named below, in one transaction, rolled back (`run.sh`). The SQL below uses the battery's helper names.

---

## My r1 findings: closed or not

| r1 item | State in r2 | How I know |
|---|---|---|
| B1 a fee or plan could rest on a tariff looser than the law it cites | **Closed.** The comparison is repeated at the fee's commit and at activation | Executed (`p6.sql`): a 5% tariff under a law lowered to 3% is refused with [R4f]; battery D6c, P5f |
| B2 one record dated 2099 kept a state's law row open for ever | **Closed.** A plan never activated holds nothing; a plan is not activated before its first day; a decision cites nothing for a day to come | Executed (`p3.sql`): after activation the first day cannot be moved at all (-33 [F1]), and there is no pause or reactivation in -33's lifecycle, so the floor cannot be pushed later. A loaded plan dated 2099 citing nothing cannot cite afterwards (-33 [P3c], `p4.sql`). One residue, note N4 |
| S1 a plan signed today dated back under a withdrawn tariff | **Closed for a plan written after go-live.** One way left, S3 below | Executed (`p4b.sql`) |
| S2 a request accepted for a bill the reader can never answer for | **Closed** | Battery S8g; my hand mutation H14 (below) is caught by it |
| S3 a read "as known at" changes for an instant inside an open transaction | **Closed as a stated limit** (L8, and the table comment no longer promises it) | Read |
| S4 a correction issued during a standing delay got none | **Closed** | Battery S3f; `p10.sql` |
| S5 behaviour only the fingerprint protected | **Mostly closed, though the r2 plan does not mention it.** Nine of my ten rows now have a check that catches the break (I re-ran three by hand: calendar retry, the 30-day horizon, the end test). One row is still open and r2's new logic adds eight more: S4 below | Executed (`mut2.py`, `mut3.py`) |
| S6 investor-owned rows said "left to the utility" | **Closed by removal** (L9). Residue: note N6 | Read; battery K2, K3, K8 |
| N3 a request dated before its bill | Closed by [R2g], which opens half of B1 below | Executed |
| N4 a bill issued on the day a delay ended | Changed and tested (S4f) | Read |
| N5 service and state judged apart on a consolidated bill | Stated (L7) | Read |
| N7 write grants on the six rule tables not pinned | **Closed** | Executed (`p9.sql`): four grant tamperings all noticed; so were 12 other tamperings of r2's new objects |
| N1, N2, N6 | Unchanged, and not this patch's to fix | |

---

## Blocking

### B1. For a bill dated ahead of the day it is sent, an end takes away a delay already given, and the customer's request is refused (executed)

**What goes wrong.** r2's rule is that an end reaches only bills issued after the day it was recorded, and that a request is not dated before its bill was issued. Both tests use the date printed on the bill (`invoice_date`) as the day it was issued. The application can send a bill whose printed date is days ahead (a run on the 24th dated the 27th); nothing refuses it, and the database itself records the real moment in `first_issued_at`. For such a bill:

1. The bill is sent and the reader gives the customer the delayed date. The delay is then ended (the customer moved, say) on a day before the printed date. The reader now gives the printed date for a bill the customer already holds. This is r1's finding 5 again by another road: an end reaching back to a bill already sent.
2. The customer, bill in hand, asks for the delay. The request cannot be recorded with any date: today is "before the bill it names was issued", and the printed date "has not come". The clerk has to wait for the printed date, and a one-bill request has only 25 days.

**Steps** (`p2.sql`, everything as `tally_app`, user b1):

```sql
req('QP','c5','d6','14','this_and_later', DATE '2026-10-05');  rev('QP','proof_accepted', DATE '2026-10-05');
SELECT pg_temp.bill('40','c5','d6', today()+3, today()+18);      -- sent now, printed date three days ahead
SELECT invoice_due_date_as_of(u('40'), 'infinity');
rev('QP','ended', today());
SELECT invoice_due_date_as_of(u('40'), 'infinity');
SELECT pg_temp.bill('41','c1','d1', today()+3, today()+18);
req('QR','c1','d1','41','one_bill', today());
req('QR','c1','d1','41','one_bill', today()+3);
```

**Output.**

```
bill 40: dated 2026-12-27, printed due 2027-01-11, first sent 2026-12-24 01:18:40+00
reader, bill 40, before any end => 2027-01-21
the delay is ended today (customer moved), recorded now => ACCEPTED
reader, bill 40, after the end => 2027-01-11
c1 asks today for the delay on bill 41, which they hold in their hand => REFUSED 23514 ... dated 2026-12-24, before the bill it names was issued (2026-12-27) [R2g]
... dated as the bill is dated (today+3) => REFUSED 23514 ... dated 2026-12-27, which has not come [R2g]
```

**Where.** `invoice_due_date_as_of` 2150 to 2152 (`(e.created_at AT TIME ZONE 'UTC')::date < v_day`, and `v_day` is a printed date); the same test in `payment_due_rule_close_floor` 2251; `enforce_due_date_delay_request` 1920.

**Suggested fix.** For these two tests, a bill was "issued" on the earlier of its printed date and the day it was first sent. In the reader and the floor: an end reaches a bill only when the day the end was recorded is before both. In the request guard: refuse a day before the earlier of the two, less one day for the UTC evening (note N1), or drop the lower bound to the sending day. One battery check each, with `issued()` to set the instant. The other way to close it is a rule that a bill is not dated ahead of its sending, which is not this stream's table and is Ryan's call.

**Unsure of:** how common a post-dated bill will be in the core. The schema admits one today, and r1's finding 3 (bills dated 2072) was treated as reachable.

---

## Should fix

### S1. On a bill of two services, one service's late-recorded fee refuses the whole late fee (executed)

**What goes wrong.** The patch's stated rule for a bill of several services is that the fee stands while one service can carry it (L4): a water tariff that is looser than its law, or charges nothing, does not stop the gas fee. The new "on record before the bill went out" test does not follow that rule: it raises at once. So where the gas fee was on record in time and the water fee was typed in afterwards with an earlier start date, the bill can carry no late fee at all, while a gas-only bill sent the same minute takes the gas fee. The core cannot cite its way round it, because the late-recorded water tariff is the only one in force for that day and a tariff must be cited for every service.

**Steps** (`p5.sql`; the owner sets the three instants as fixtures, the rest as `tally_app`): gas tariff G recorded 23:20, bills 0f (gas and water) and 1d (gas) sent 00:20, water tariff W (5%, dated from 2020) recorded 01:20.

**Output.**

```
a gas-only bill sent at the same time (1d) takes the gas fee => ACCEPTED
the gas-and-water bill 0f, citing gas law+G and water law+W => REFUSED 23514 ... its water tariff row ... was recorded 2026-12-24 01:20:19+00, after the bill first went out (2026-12-24 00:20:19+00) ... [R4j]
... citing no water tariff => REFUSED 23514 ... no tariff row is cited for its water charges [R4b]
```

**Where.** `enforce_late_fee_rules_cited` 2517 to 2522: a RAISE inside the loop, where the looser-than-law case at 2526 only sets the service aside.

**Suggested fix.** Treat a tariff not on record in time as the looser one is treated: that service cannot carry the fee (add its reason to `v_barred`), and the decision is refused only when no service can. Only gas has law rows today, so this is met when a second service gets them; it costs one branch now.

### S2. When the law tightens and the utility conforms afterwards, the bills in between carry no fee at all, not even the lower lawful one (executed; a question for Ryan, not a defect of the build)

**What goes wrong.** Two r2 rules meet. A fee is measured against the law again when it is decided, so the utility's old 5% tariff cannot be used under a law lowered to 3%. And a tariff recorded after a bill went out does not reach it, so the utility's new 3% tariff cannot be used either. Every bill sent between the day the stricter law starts and the day the utility records a conforming tariff takes no late fee. The utility can avoid this only by rewriting its tariff before the law's first day, which it cannot do when the platform itself records the law row late or corrects one with an earlier start. Ryan's ruling was framed for a utility adding a fee after the fact; here the utility is lowering one to obey the law.

**Steps** (`p6.sql`): district a4, 5% law and 5% tariff from 2026-01-01 (tariff recorded in January); bill 25 dated November 5, sent an hour ago. Today the owner closes the 5% law at 2026-11-01 and starts a 3% law from 2026-11-01; a4 then closes its 5% tariff at 2026-11-01 and writes 3% from 2026-11-01.

**Output.**

```
fee on bill 25 under the 3% law and the old 5% tariff => REFUSED 23514 ... caps the fee at 3 percent; the tariff charges 5 [R4f]
a4 conforms: closes 5% at 2026-11-01, writes 3% from 2026-11-01 => ACCEPTED
fee on bill 25 under the 3% law and the 3% tariff => REFUSED 23514 ... was recorded ... after the bill first went out ... [R4j]
```

The same gap opens with no change of law when a utility replaces its own tariff with a start date a few days back: the old one is closed for those days and the new one is too late for them.

**Suggested fix.** Either state it as a limit (a bill sent under a tariff the law no longer allows carries no fee until the utility's conforming tariff is on record), or admit a later-recorded tariff where it is no looser, term by term, than the one that was on record for that day. The second is real work and I would not hold the patch for it; the first needs Ryan to say it is meant.

### S3. A plan left pending is judged by the day its rules were written, however long ago; one written during setup, by its first day alone, for ever (executed)

**What goes wrong.** r1's S1 was closed by judging a plan on the later of its first day and the day its rules were cited. Neither is the day the plan is activated. Two consequences:

- A pending plan whose rules were written while the utility was being set up has no cited day. After go-live it is activated as an ordinary plan, judged on its first day alone, and its first day can still be moved while it is pending. So it takes a tariff withdrawn before go-live.
- After go-live the same holds in a weaker form: a plan written in January and activated in December is judged on its January day, under a tariff since withdrawn (a pending plan holds nothing open, so the tariff could be closed meanwhile). This one I did not execute: the stamp is the database's and I could not age it in one transaction.

**Steps** (`p4b.sql`, tenant a5, go-live today; `tally_app`, user b5): tariff PL1 (20% penalty) from Dec 10, closed Dec 13; PL2 from Dec 13. Plan ET, first day Dec 11, cites PL1, left pending. The owner then sets the go-live to yesterday (standing in for the clock). `act('ET')`.

**Output.**

```
ET rules_cited_on: NULL
a5 window open: false
ET activated as a load after go-live => REFUSED 23514 ... loads from the old system close when go-live has passed [M2] (v5.4.2-33)
ET activated as an ordinary plan after go-live (20% penalty tariff withdrawn Dec 13) => ACCEPTED
ET: active, start 2026-12-11, tariff penalty {"kind": "percent", "percent": 20}, cited_on NULL
after go-live: a NEW plan dated Dec 11 citing PL1 => REFUSED 23514 ... is not in force on 2026-12-24
```

**Where.** `require_payment_plan_rules` 2626 to 2627: `greatest(v_on, t.rules_cited_on)`, with nothing for the day of activation.

**Suggested fix.** At an activation that is not a load, where `rules_cited_on` is empty, judge on the later of the first day and today (and stamp it). Whether a plan cited months ago should also be judged again on the day it is activated is a smaller question; if a quote is meant to hold, say for how long.

### S4. r2 behaviour that only the fingerprint check protects (executed: single mutations by hand on my clone)

With each break below applied, every behaviour check in `battery-35` passed and the run failed only at H9, the invariant noticing that the body changed. By the mutation runner's own standard these are missed.

| Break | What no check exercises |
|---|---|
| plan tariff floor, and plan law floor: `greatest(first day, rules_cited_on)` made the first day alone | a plan dated back, activated, holding its rows to the day they were cited |
| `lateness_tariff_on_record`: a bill with no sending instant admits any tariff (`coalesce(..., false)` made `true`) | the NULL case the brief asks about |
| request guard: `requested_on < invoice_date` made `<=` | a request made on the bill's own day |
| due-date floor: the end test `<` made `<=` | a bill dated the day the end was recorded, in the floor (the reader's is tested) |
| [R5c] applied to a plan that cites nothing | a loaded plan dated ahead that cites no rule, which must be admitted |
| [R5c] not applied to loads | a load that cites rows, dated ahead (the brief names this case) |
| [R4k]: `>` made `>=` | a decision on a bill dated today |
| commit check: state and system dropped from the comparison of the two citations (r1's row, still open) | the law and the tariff of one service cited for different states or systems |

Nine other hand mutations of r2's logic were caught by a behaviour check (the activation's judging day, the go-live day itself, strictly-before, the two legs of `due_date_delay_bill_day`, the bill-day law check, [R5c] on the first day itself, and three of r1's).

**Suggested fix.** One check for each row; most are one statement.

---

## Notes

- **N1. The database's day is the UTC day, which in Texas begins at 6 or 7 in the evening (executed).** A plan signed this evening with today's Texas date, citing the tariff in force today, is refused where that tariff ends tomorrow: `rules_cited_on` is already tomorrow (`p8.sql`: "not in force on 2026-12-24" for a plan dated 2026-12-23). The same shift ends "setup" at 6 pm on the go-live day for [R4j], and lets a bill dated the next morning keep a delay ended the evening before. Each errs by hours and mostly in the customer's favour; worth one line in the application contract.
- **N2. A standing request that names a corrected bill reaches bills issued before it (executed).** The reach is measured from the original of the bill named. Naming correction 42 (dated Dec 20, of the Oct 16 bill) delays bill 0c of Dec 16 to Jan 10 and bill 11 of Dec 18 to Jan 12, though both were issued before the bill named; battery S3b2 says an earlier bill is not reached (`p10.sql`). In the customer's favour. To match S3b2, measure the standing leg from the named bill's own date.
- **N3. A correction issued after the end keeps the delay only if its original was on or after the bill named (predicted).** For an older original, a first correction issued during the delay is covered by its own date, and a second correction issued after the end is not, though it corrects a covered bill. S4e covers the other branch. Belongs with L6.
- **N4. An issued bill with a mistyped far date still holds the state's due-date law row open, under a standing delay with proof, until the utility voids it (predicted from battery S10d, which shows the void releasing it).** The platform cannot clear it alone. A decision and a plan no longer have this shape.
- **N5. A deadlock is possible only for a transaction that closes two rows (predicted).** A proof takes shared locks on several due-date law rows in day order; a citation takes the law row then the tariff row. A close takes one row. An owner's transaction that closes two law rows later-day first, or a tariff and then its law, while a proof or citation is in flight, deadlocks and one side is aborted. Not ordinary use; a line in the migration notes. I found no cycle among a close, a request and a proof each in its own transaction, and the 15 race legs pass.
- **N6. L9 is as strong as the class named (predicted).** The investor-owned and cooperative row for class `other` remains (delegated, read through a summary), and the class a decision names is not checked against the customer. A fee for a residential customer named `other` is admitted. Left to the core by the patch's own statement; say so beside L9.

---

## The brief's questions

1. **Design and rulings.** Implemented as written, except that "issued" means the printed date in the two new delay tests (B1). The setup exception of [R4j] is sound: I tried a cleared go-live and a moved one (the platform's alone; `tally_app` is refused), a tariff's recording instant (the application's value is overwritten, the row is never edited), reopening or re-dating a closed tariff (refused: a close is written once), and an empty tariff recorded early and filled later (refused). A bill with no sending instant admits only a setup tariff.
2. **Paths around.** None found for the citations or the plan's rows by role, statement shape or load. The openings are S3 (a pending plan from setup) and B1.
3. **Earlier patches.** -21's, -26's and -33's batteries pass; the ports are unchanged from r1. -33's own rules close two of the brief's questions: an activated plan's dates are fixed, and there is no pause or reactivation.
4. **Concurrency.** N5.
5. **Tests.** S4.
6. **Limits.** None blocks. L8 and L9 are stated truthfully. L4 is contradicted by [R4j] in one case (S1).

`due_date_delay_bill_day()` is used by the reader, the floor and the proof's locks alike, and I found no bill on which the three disagree other than the cases L5 states (a voided or unissued bill, which the reader still reads). The repeated comparison did not refuse any fee or plan that was right on its own day in my probes: a bill issued before the law tightened cites the earlier law row and passes.
