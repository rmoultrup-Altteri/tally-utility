# Fable review: v5.4.2-37 r3 (when service may be cut off)

**Date:** 2026-12-30 (the database's UTC day throughout the run). **Reviewer:** Fable, alone; `opus-r3.md`, `codex-r3.md`, `codex-r3.log` and `codex-r3-probes/` were not read.

**Verdict: ready.** Nothing blocking: I found no path to a cut-off without its rule rows, its notices, its wait or its weather, and nothing wrong in a format, key or column that the mirror would freeze. Four should-fix items. S1 is a mistake r3 itself introduced (an honest cut-off refused); S2 is an r2 finding closed only for the example given; S3 is a way around the new "rule of the day it was sent" check; S4 is tests. Each of S1 to S3 is a few lines of a trigger body and can also follow in a later patch, but they are cheaper now. The one thing that is costly after the mirror is the pledge term, which the brief already lists as waiting on Kyle's rulings (last section): the mirror should wait for that, not for my items.

## What was done

- The brief's md5 matches `review-brief-37-r3.md5`; all 36 md5s in its two tables match (16 frozen files, 20 law files).
- Clones `rv37fable` and `rv37fabler` from `tally`, TEMP revoked, frozen r3 applied strictly. Both are dropped, and the copied patch file in the container removed. `tally`, the `ci_*` databases, `sql/tu.sql` and the repo are untouched; this file is my only write.
- **Reproduced:** `battery-37` 286 PASS under default plans and under `plan_cache_mode=force_generic_plan`; `disconnect-37.sh` on `rv37fabler`: DR1 to DR9 pass, rc 0; `terms-37.py` (the live copy, byte-identical to the frozen one, with `LAWC_DB=rv37fable`): 0 failures.
- **Not run**, per the brief: `ci.sh`, `mutations-37.py`. Six single faults were planted by hand, each inside the battery's own rolled-back transaction (S4).
- **Probes** ran as the battery's own fixtures and checks (its lines 61 to 1008) plus the statements below, in one rolled-back transaction, as `tally_app` under `app.user_id` unless marked owner. `try()` runs a statement in a subtransaction and prints ACCEPTED, or the SQLSTATE and message. Helper names (`tar`, `dec`, `cite`, `cn`, `com`, `fact`, `cut`, `cutk`, `chk`, `next`, `close`, `ren`, `done`, `again`, `so`, `visit`, `visited`, `meter`, `billst`, `lawrow`, `lawdoc`, `city`, `steps`, `step`) are the battery's.

---

## S1. A cut-off of two services is refused when the second service's notice went out before the first's (executed; new in r3)

**What it does.** The new "steps in order" check compares a step's first sending with the last sending of the step before it. The "step before" is reset for each service; the date of its last sending (`v_gone`) is not. So the first notice step of the second service (services are taken in alphabetical order: gas, then water) is compared with the last gas sending. Where the water notice went out a day or more before the gas notice, an honest cut-off of both is refused, for good, with a message that names no step: "step n1 went out 2026-12-16, before step  (2026-12-18), which comes first [R2k]". r2 did not do this: its comparison was against the prior step's wait, which is NULL for a first step. The battery's own check of this arrangement (D2t2) sends both notices on the same day, so it passes.

Only gas has law rows today (limit L3), so this cannot fire until a second service gets rows. It then fires for every premises with two services whose notices were not sent on one day.

**Evidence.** D2t2's fixture, with the water notice's sending moved:

```sql
-- wat(p_days): D2t2 exactly, NW sent p_days ago (D2t2 has 12; the gas notice N5 went out 12 days ago)
SELECT pg_temp.try('P1a', pg_temp.wat(12));   -- ACCEPTED
SELECT pg_temp.try('P1b', pg_temp.wat(14));   -- REFUSED 23514 … step n1 went out 2026-12-16, before step  (2026-12-18), which comes first [R2k]
SELECT pg_temp.try('P1c', pg_temp.wat(11));   -- ACCEPTED
```

**Fix:** `v_gone := NULL` beside `v_prior := NULL` at the top of each service, or `IF v_prior IS NOT NULL AND v_first < v_gone`. I planted the second form: the battery runs clean to the fingerprint pin (H5), so no behavior test objects. Add D2t2 with the two notices on different days.

## S2. A consolidated bill's notice outlives the voided bill it was about, where another bill for the same premises is still owed (executed)

**What it does.** r2's finding (a voided bill inside a consolidated one kept its notice alive) is closed where the premises has one bill inside the consolidated one. The new clause asks whether **every** bill inside it for these premises is void or paid. Where the premises has two (a gas bill and a water bill, the ordinary arrangement at a city that sells both), voiding the gas bill leaves the notice good as long as the water bill is owed, and gas is cut off on it. The rule the patch states ("a bill cancelled takes its notice with it: what is owed since then has had none") does not hold for the gas debt: the re-issued gas bill has had no notice. For a single bill the same void refuses [R2l].

The paid case behaves the same way (gas bill paid, water bill owed, gas cut off on the notice). That one matches what a single bill carrying both services does when part paid, and whether one service may be cut off for another's debt is a debt code the core judges, so I count only the void.

**Evidence** (owner for the fixture; `cons2()` is the battery's `cons()` with a second child, 07, charging water at d5, a water law row and tariff as in D2t, and the notice decision citing both services):

```sql
SELECT pg_temp.try('Ca1', pg_temp.cons2('sent', pg_temp.cutk()));   -- ACCEPTED (control)
SELECT pg_temp.try('Ca2', pg_temp.cons2('void', pg_temp.cutk()));   -- ACCEPTED: the gas bill inside is void, gas is cut off on its notice
SELECT pg_temp.try('Ca3', pg_temp.cons2('paid', pg_temp.cutk()));   -- ACCEPTED
-- the battery's D2p3 (one bill inside, void or paid): REFUSED [R2l]
```

Predicted, not run: the same with the notice decided for the gas meter alone, which needs no water law row and so is reachable with today's rows.

**Fix:** count, of the bills inside it for these premises, those that charge the service being stopped (a line of `v_service`), and refuse where all of those are void (or, for nonpayment, paid).

## S3. The rule a notice is measured by can be written after the notice went out (executed)

**What it does.** The check on the day a notice names [R3f] now reads the utility's tariff row in force on the day of the sending. Nothing ties that row to what was in force when the notice actually went out: a tariff row may be entered with a start date in the past, and a row's end may be set back as far as the last decision that cited it. The close floor counts decisions and medical holds, not sendings. So:

- a notice sent under a 10-day rule, naming a day 3 days off, is refused; after the utility closes that rule back to a day before the sending and enters a 1-day rule from that day, the same notice serves;
- a notice sent on a day the utility had no rule is refused "for good"; after a 1-day rule is entered for the gap, it serves.

The cut-off's own day still decides how many days must have passed, and nothing is cut off before the named day, so what is lost is only the "too short when it went out is not mended" promise. It takes the utility's own administrator rewriting its tariff history. An honest late entry (the council's rule took effect on the 1st, the clerk keyed it on the 5th) goes through the same door and is right to.

**Evidence.**

```sql
-- T1: 10 days. NB decided 20 days ago under T1, sent 12 days ago naming 3 days later. Cut-off today.
SELECT pg_temp.try('Tc3', pg_temp.rewr(false));   -- REFUSED … named 2026-12-21; the rule it was sent under gives at least 10 days … [R3f]
-- the same, then: close('T1', today - 15); tar('T2', …, wait 1 day, from today - 15); the cut-off cites T2
SELECT pg_temp.try('Tc4', pg_temp.rewr(true));    -- ACCEPTED
-- D2o9's gap (T1 closed 15 days ago, T2 from 3 days ago), then a 1-day row entered for [today - 15, today - 3)
SELECT pg_temp.try('Tc2', pg_temp.ren(…, 'n1', 9, 15, 3, p_then => <tar T3 with effective_to>));   -- ACCEPTED (Tc1, without T3: REFUSED "had no rule")
```

**Fix, either:** add to `disconnect_tariff_close_floor` the latest day a disconnection notice went out on a decision that cited the row (closes the first case with one more term); or have R3f take, where the row in force that day was entered after the sending (`created_at > sent_at`), the longer of its wait and the wait of the row the notice's decision cited. If neither, a line in the application contract: a tariff's dates are not moved under notices in the mail.

## S4. Tests: four new clauses no behavior test covers, and one check narrower than its label (executed)

By hand: `CREATE OR REPLACE` of the function with one edit, inside the battery's transaction, then the frozen battery. Each of these ran clean (281 PASS) to H5, the function-fingerprint pin, which catches any edit and tests no behavior. One control was caught.

| Edit | First failure |
|---|---|
| R2l: a consolidated bill's inner bills counted at every premises (`AND b.location_id = n.location_id` removed) | H5 only |
| R2m: a meter since removed still counts as "there before the cut-off" (the `removal_date` condition removed) | H5 only |
| R2m: an earlier cut-off whose visit named no meter no longer uses the notice up (`f.expected_meter_id IS NULL OR` removed) | H5 only |
| R2m at the visit: the visit's meter not passed (`NEW.expected_meter_id` made `NULL`), which refuses the honest visit to a second meter | H5 only |
| S1's fix (`v_prior IS NOT NULL AND`) | H5 only |
| control, R3f: the class dropped from the join to the tariff of the day | D2o8 |

**Add:** two bills inside a consolidated one, at two premises, one paid; a second meter removed before the first cut-off; a premises-wide cut-off at a two-meter premises, then the other meter; the second meter's order, decision and visit after the first cut-off (I ran it: accepted, both when decided after the first visit and when all four decisions came before either visit); S1's and S2's cases. D2t2's label ("each rule calling its step n1") is true but its two notices share a day (S1).

---

## Notes

- **N1. Every r2 finding is answered; one only for the example given, and one answer broke something.** Finding 6 (a voided bill inside a consolidated one): S2. Finding 8 (what a step's days run until) is right, and the rewrite beside it introduced S1. My own r2 items: S1 (evening sending) closed, with N2 and N3 below; S2 (rule of the day sent) closed for the sequence I gave, open to S3; S3 (no step matched) closed: no wait found now refuses, and the longest of the kind is taken (D2o3 to D2o6); S4 (a consolidated bill's own line) closed (N4d, N4f); S5 closed for the five clauses named. N7 (the Pennsylvania fixture): corrected by the plan's account; I did not run it against the database check again.
- **N2. The hour before which a sending is given the day before (executed).** Before 10:00 UTC it is still the day before only in Hawaii and American Samoa at every such hour; in Alaska until 09:00, Pacific 08:00, Mountain 07:00, Central 06:00 (05:00 in summer), Eastern 05:00 (04:00). So no notice passes that no US clock allows, as the plan says. For a Texas utility, a batch run between midnight and 4 a.m. Central is given a day it is not owed: sent 09:30 UTC naming 9 days off under a 10-day rule is accepted (`Tb1`); at 10:00 UTC it is refused (`Tb2`). The check is a floor and the core counts local days, so this is the plan's stated reading, not a fault. A tighter floor is possible later without a format change: the premises' time zone has been stored since -28. Two further edges, by the code: Guam and the Northern Marianas are ahead of UTC, where the UTC date undercounts in the other direction (as limit L1 already implies for every day count); and the tariff "in force that day" is looked up on the UTC date, so an evening sending on the eve of a rule change is measured by the new rule.
- **N3. An evening notice cannot be carried out on the day it names (executed).** Sent at 7 p.m. Central (01:00 UTC next day) naming the 10th local day after: R3f now passes it, but on that day the wait check counts 9 UTC days and refuses [R2g] (`Ta1`); the day after is accepted (`Ta2`). It mends itself in a day, as in r1. The contract line the plan drafts ("a notice names a day at least the rule's days after its sending, counted in local days") should add: for a sending after 6 p.m. Central the cut-off is one day later than the day named, or the notice names one day more.
- **N4. One notice, one cut-off, at the visit (executed and by the code).** Two visits on one notice in one INSERT, and one of them in a WITH: the second is refused [R2m] (`Vb`, `Vc`); each row's trigger sees the row before it. A second executed visit on the same order is refused by -26's unique index, and a second order on one order decision by `service_orders_one_per_decision` (`Va2`, `Va3`), so "the decision's own cut-off" cannot be used twice. Trigger order is right: `b_enforce_field_visit` takes the premises' lock and fills the expected meter, `b_enforce_visit_notice_and_read` follows, `c_enforce_visit_notice_unused` is last and ENABLE ALWAYS. The lock refuses any isolation level but READ COMMITTED, so a stale snapshot cannot be brought to it (by the code; DR9 passes). Visits are add-only, so no visit is turned into an executed one later. A visit that names no meter (a premises-wide order where two meters stand) uses the notice up for both, as the plan's contract line says. **A visit recorded late (predicted):** "already" means recorded earlier, not earlier on the clock. If a first cut-off is keyed after a second one on the same notice was recorded, the first, true visit is refused. Both cut-offs happened; the record then lacks one. If that matters, compare `arrived_at`, or let the late visit in and mark it.
- **N5. `collections_decision_notices.service_type` (executed and by the code).** Every reader takes the service: the commit check, the missing-languages function (and through it the exemption's end), the unknown-step check. `disconnect_notice_used` reads by sending, not by service, which is right: a sheet that warned of two services is used up meter by meter. The column has no fence of its own (free text, no foreign key); an eligible decision's rows are held by the commit check: a sending cited for a service the act does not stop is refused "its tariff has no step n1 for electric [R2a]" (`Sa`), and one cited only under another service is refused "no sending is cited" (`Sb`). A blocked decision may carry anything, as its comment says.
- **N6. `wait_until`: the shape is right for what has been read.** The comparison ranks correctly: days that run before the next step have run by the cut-off, so a tariff's "until the next step" meets a law's "before the cut-off", and not the reverse (F2j); the last step cannot wait for a next one [F1e]. At the cut-off every step's days are counted to the act whatever it says, so "next_step" adds a condition and never removes one. Equal days: two steps that both count to the cut-off may go out the same day; a step that waits for the next cannot (the least wait is 1). Several sendings in a step: the next step is measured from the last of them, and must not precede it (protective; a late Spanish sending of step 1 after step 2 went out means step 2 is sent again). One shape it cannot say: a step with both a count to the cut-off and a different count to the next step ("10 days before the cut-off, and the reminder no sooner than 5 days after it"). Nothing read so far needs it; it would be a version 2 of the format, which the template allows for.
- **N7. A step chosen after the fact (by the code).** The database does not record which step a sending was sent as; the decision says. A notice too short for the first step's wait can be cited as the final step if that step's wait is shorter (D2o6 is this). Each step still needs its own sending, so nothing is saved by it.
- **N8. Consolidated bills, the rest (by the code; N4d to N4f reproduce).** Where a bill has bills inside it, only those say what is charged and where; all of them void refuses a new notice; a draft one is not counted. One odd corner: a voided bill inside it for **other** premises, and a bill for these premises that charges only non-service lines, refuses a notice here that would have been accepted before the void. Protective, and rare.

## Kyle's rulings of 2026-12-02 (not findings)

What else in -37 they touch, beyond the three points the brief names:

- **The plan's own contract line contradicts the bounced-payment ruling.** The plan drafts for the application contracts: "A payment later reversed makes the notice serve again." Kyle rules that when an agency's payment bounces, the old notice's date is spent and a fresh notice of five working days is due. In r3 the database does what the plan's line says: the bill is unpaid again and the old notice passes [R2l]. Either the line is narrowed to a customer's own payment, or a notice dies once its bill has been paid, whatever happens to the payment after. The second needs a record that the bill was once paid (the database reads only the bill's status today).
- **The seeded Texas row for investor-owned and cooperative systems states the pledge rule Kyle replaced** (`protects: billing_period`, `part_award_counts: false`). A mirrored law row is closed and re-entered, never edited, so that row should be right at the mirror.
- **The pledge term.** A shape that says both rulings: `protects_until`: `billing_period_end`, `pay_by_date`, or `later_of_billing_period_end_and_pay_by_date`; `pay_by_moves_to`: `next_business_day` or `as_written`; and in place of the yes/no `part_award_counts`, `short_pledge`: `no_protection`, `with_customer_payment` (protects once the customer pays the difference) or `operator_may_accept` (with a recorded reason). The comparison with the law then ranks the first by how long it protects and the third by how much it lets through. The pay-by date itself is not a rule term: `agency_pledges.pay_by` already holds it. Accepting a short pledge needs who and why on the pledge, which is a new column, additive.
- **Held money, and an agency's eligibility check, are stops.** A candidate for held money is protected from the day the money arrives; an agency's review is a dated hold. `aged_suspense` is a condition already; if the first is a platform rule and not a city's choice, it belongs in the stops lists of the seeded rows (the check that a stated protection is in the list, F1c, would then ask it of every tariff). The review hold has no condition yet.
- **"Never disconnects on a day the office is closed"** (batch 9, the Pecan Flat calendar) is `closed_days`, delegated for a city today: a city that says nothing may cut off on a Sunday. If Kyle means it as a platform default, it is the same kind of rule as the one written notice.

## Answers to the brief's six questions

1. **Every r2 finding answered?** Yes, one only for the example given: a voided bill inside a consolidated one (S2).
2. **Did r3 break, loosen or refuse an honest act?** One honest act refused: a cut-off of two services whose notices went out on different days (S1), not reachable until a second service has law rows. Nothing loosened.
3. **A path around a new rule?** The rule of the day a notice was sent can be rewritten afterwards (S3). None reaches a cut-off without its rows, notices, wait or weather. Roles, isolation levels and statement shapes: N4.
4. **Concurrency of the visit guard.** Nothing wrong found (N4); the late-recorded visit is a question of record, not of safety.
5. **The tests.** Four untested clauses and one check narrower than its label (S4).
6. **Costly after the mirror.** Nothing in my items: each is a trigger or function body. The pledge term and the seeded Texas pledge rule are (Kyle's rulings, above); `wait_until` is sound (N6).
