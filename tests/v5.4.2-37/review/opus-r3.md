# v5.4.2-37 r3: review by Opus

**Verdict: not yet.** Nothing blocking. Three should-fix items, each a few lines of trigger or function body; none changes the format or a seeded row. Two let a notice serve that the patch's own rule says must not. One refuses honest notices for good.

The brief's md5 and all 36 in its tables match. Work was done on `rv37opus` and `rv37opusr`, both dropped. I read no r3 file of another reviewer. This file is my only write.

## Blocking

None.

## Should fix

### S1. In a consolidated bill, a notice outlives the bill it was about when another bill stands beside it (executed)

[R2l] now asks whether **every** bill inside for the premises is void or paid. One live bill there keeps the notice alive, whatever it charges and whenever it was issued:

```
B2b the only gas bill inside is voided, no replacement          => 23514 [R2l]   (right)
B2a … and its replacement is issued inside the same parent      => ACCEPTED      (wrong)
L4  the same correction to an ordinary bill: 01 voided          => 23514 [R2l]
B1  gas bill void, a water bill for the same premises still owed; gas cut off  => ACCEPTED (wrong)
B1p gas bill PAID, the water bill still owed; gas cut off       => ACCEPTED      (wrong)
B1n a new gas notice in B1's state                              => 23514 [R1e]   (right)
```
In B2a the application itself inserts, links and issues the replacement as `tally_app`; the void is set by the owner. The function's own comment says "what is owed since then has had none", and an ordinary corrected bill does lose its notice. B1p is a cut-off of gas for a gas bill that is paid. So finding 6 is closed for the single-child example, not by the rule.

**Fix:** count as live only a child that charges for the service being cut off (or for no service) and was first issued by the day the notice went out. Add B1p and B2a as checks.

### S2. A rule entered afterwards, with an earlier start, makes a too-short notice good (executed)

[R3f] now reads the tariff in force on the sending's day, as the table stands at the cut-off. Nothing holds that row: the close floor counts decisions and medical holds, not sendings. So the row can be closed before the sending and another put in its place.

```
rule: 10 days. Decided 20 days ago; notice sent 12 days ago, naming a day 3 days off.
L1 cut-off today                                                              => 23514 [R3f]
L2 today: close that rule as of 13 days ago, enter a 3-day rule from that day => ACCEPTED
L3 the reverse: an honest 6-day notice under 5 days; a 10-day rule entered late => 23514 [R3f]
```
All steps are ordinary `tally_app` writes. In r2 this path was shut, because the row read was the one the notice's decision cited, and that row could not close before the decision (from the r2 text; not run). r3 is right to read the rule of the sending's day, but it lost that hold. It also means a past cut-off can no longer be explained from the tables once the row it was measured by is moved.

**Fix:** let `disconnect_tariff_close_floor` also count the sending days of disconnection notices this row governs (the join R3f already uses), so a rule cannot be closed on or before a day a notice went out under it. That stops L2 and L3. A late-entered rule then starts after the last such notice, which is a policy the application contract should state.

### S3. The evening allowance covers the day a notice names, but not the days between two steps, nor which rule was in force (executed)

r3 gives a sending before 10:00 UTC the day before, because it "refuses for good". Two other places also refuse for good and still use the UTC date:

```
Days between steps [R2k]; step 1 waits 3 days for step 2:
E2 step 1 at noon Central, step 2 at noon three days later                    => ACCEPTED
E1 step 1 at 7 p.m. that same day, step 2 the same                            => 23514 [R2k]
The rule in force [R3f]; 5 days through day D, 10 days from D+1; the notice names D+5:
T1 sent at noon Central on D                                                  => ACCEPTED
T2 sent at 7 p.m. Central on D                                                => 23514 [R3f], "at least 10 days"
```
Waiting mends neither. E1 hits every evening batch of a first notice whose second goes out on the first allowed day. T2 hits one evening per rule change. Both err toward protection, which is why this does not block, but it is the fault r3 set out to fix (finding 3).

**Fix:** in R2k, let the earlier step's last sending count as the day before when it was before 10:00 UTC. In R3f, for such a sending, take the smaller wait of the two days' rules. Otherwise, say both in L1 and the application contract.

## Notes

- **N1 (executed, C1).** A first notice that waits 5 days for the next step, followed by a 10-day step, may name a day 5 days off, though no cut-off can lawfully come for 15. The second notice protects the customer, so nothing is cut off early. But the notice's day is one "the rule" does not allow, which is what R3f says it checks. Either add the waits of the steps after a `next_step` step, or say R3f measures each step alone.
- **N2 (executed, R1).** The old rule: `n1` 10 days, `n2` 3 days. The new rule: one step, `n2`, 10 days. A notice naming a day 3 days off, cited as `n2`, passes. It cannot be told from an honest `n2`, because a sending does not record which step it was. This is the plan's stated choice (D2o6). If the owner wants it closed, the place is a step name on `disconnect_notice_facts`; as a nullable column it can be added later, but old rows would never have it.
- **N3 (executed, K1).** A notice decided for class `other` (3 days) serves a cut-off for class `residential` (10 days). R3f measures by the class the notice was decided on, and nothing compares the two classes. That is right for a customer reclassified since, wrong for one misclassified. The core owns the class; put it in the contract.
- **N4 (executed, B3, B6).** A new notice for premises whose bill inside charges only a fee is refused [R1e] when a bill for **other** premises was voided in the same parent; it is accepted without that void. The `silent` test should look at voided children of these premises only.
- **N5 (executed, M1).** Two meters there all along; the first is cut off, the second is later exchanged. The new meter cannot be cut off on the notice. Protective; one new notice mends it.
- **N6 (predicted).** The visit guard counts any recorded cut-off on the notice, even one that happened later in the day. If the second visit is synced first, the first, lawful one can never be recorded. -26 handles its own case the other way (`later_blocks` records what came after the arrival and does not refuse). It needs two orders for one meter in one day, so it is rare; consider comparing `arrived_at`.
- **N7 (predicted).** On an approved meter mismatch, the guard uses the meter expected, not the one captured. The notice counts as spent for a meter that was not cut, and as good for the one that was, if it was there before.
- **N8 (executed, T3).** The allowance is exact for Hawaii (10:00 UTC is midnight there), so no day is given that no US clock had, save American Samoa's extra hour, which it leaves out. For Texas it also reaches a batch run between midnight and about 4 a.m.: sent at 3 a.m., a notice naming the ninth day passes a ten-day rule. The ten days must still pass before the cut-off. `premise_time_zone_as_of` (-28) could make this exact.
- **N9 (executed, E4).** Two steps sent on one day are in order whatever their hours; the second may be six hours before the first. Fine for steps that wait for the cut-off; say it in the header.

## The brief's questions

1. **Is every r2 finding answered?** Findings 1, 4, 7 (a parent whose own line charges everywhere), 8, 9 and 10: yes. Finding 2: yes, but reopened by S2. Finding 3: for the named day only, S3. Finding 5: yes (B1's case refused, two standing meters still served, V2). Finding 6: for one bill inside, not for several, S1. Finding 11: the listed clauses are covered; new ones are not, see 5.
2. **Broken, loosened, or an honest act refused?** Loosened: S2. Refused: S3, L3, N4.
3. **Paths around a new rule?** S1 and S2. For the visit guard I found none: two visits in one INSERT (V1) and in one writable CTE (V1c) are both refused at the second; other isolation levels are refused by -26's lock function; `tally_core` cannot insert visits.
4. **Concurrency.** Sound. -26's guard runs first by name and takes both the order's and the execution's lock for the customer and premises, which no meter is part of. The new guard's query then takes a fresh snapshot. DR9 shows the second crew waiting and being refused. The bill's status is still read without a lock, as in r2.
5. **Tests.** I planted 15 faults and one control by hand, inside the battery's own transaction. Two of the 15 and the control were caught by a behavior check. Thirteen reached only H5, which pins the function's text and tests no behavior:
   - the "already used" test: the other meter's premises; the other meter's removal; a decision that names no meter; a visit whose meter nobody named; counting only visits that were carried out;
   - the visit guard given no meter (no check has two standing meters both visited; V2 is that check);
   - bills inside a consolidated one: the premises filter, drafts (in R2l and in `disconnect_services`), and "paid" only for nonpayment;
   - R3f: the ground of the rule it finds; the 10:00 boundary, moved to noon and to 02:00.
6. **Costly after the mirror?**
   - `wait_until` is the right shape, and required is right: an omitted value would have to mean something. The comparison ranks the two correctly, and [F1e] closes the last-step case. Mixed steps, several sendings and equal days behave as described, apart from S3.
   - `service_type` on the citations is right; every reader uses it, and a wrong service is refused as an unknown step.
   - The pledge term is the one format that needs settling first.

## The three points not yet answered: what else they touch

- **Pledges.** `protects` needs a second value, for example `later_of_period_end_and_pay_by`, and a term for a short pledge, for example `short_pledge: refused | operator_may_accept`, kept apart from `part_award_counts` (what the award covers is another question from who may accept it). Three things follow. The comparison tests `protects` for **equality**, so a tariff more protective than the law's `billing_period` would be refused; it must rank the two. The acceptance needs a record of who, when and why, which `agency_pledges` does not have. `pay_by` exists only with an agreement, so the term must say what happens without one.
- **Held money.** The condition's own description says "past its service level" (`aged_suspense`, from -26), and [F1c] does not ask a tariff to list it.
- **An agency's bounced payment.** The r3 plan tells the core that "a payment later reversed makes the notice serve again". The ruling says the opposite for an agency's payment. R2l reads only the bill's status today, so the old notice would serve; that contract line should not be written as it stands.

## Reproduced

| Run | Result |
|---|---|
| Strict apply on two clones | clean |
| battery-37, default and generic plans | 286 checks pass, both |
| races disconnect-37 | all legs pass, DR9 included |
| terms-37.py on my clone | 0 failures |
| batteries 19, 24, 26, 33, 34 as ported | 172, 355, 428, 249, 273 pass |
| ported races of -24, -26, -34; mutations-37.py; ci.sh | not run |

## Probe SQL

Each block runs inside battery-37's own transaction: its lines 1 to 1141, then the block, then ROLLBACK. `p()` runs a statement, checks constraints, reports, and undoes it. In the first block, C1 is a flawed probe (the notice was decided under another class's rule); the second block has the right one.

```sql
-- state here: role tally_app, user b1
-- ===== visit guard
SELECT pg_temp.try('Va1 control: done()', pg_temp.done());
SELECT pg_temp.try('Va2 a second executed visit on the same order and the same execution decision', concat_ws('; ', pg_temp.done(), pg_temp.visited('VI2', 'SO1', 'X2', 'H2')));
SELECT pg_temp.try('Va3 a second executed visit, same execution decision, a second order on the same order decision', concat_ws('; ', pg_temp.done(), pg_temp.so('SO2', 'c1', 'd1', 'e1', 'x'), pg_temp.visited('VI2', 'SO2', 'X2', 'H2')));
-- two decisions on one notice, two orders, both visits in ONE statement
SELECT pg_temp.try('Vb two visits in one INSERT', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.again('X4', 'disconnect_order', 'e1'), pg_temp.again('X5', 'disconnect_execute', 'e1'), pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.so('SO2', 'c1', 'd1', 'e1', 'X4'),
  pg_temp.com('H1', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.com('H2', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'),
  pg_temp.visit('VI1', 'SO1', 'X2', 'H1', '71') || ', ' || substring(pg_temp.visit('VI2', 'SO2', 'X5', 'H2', '71') from 'VALUES (\(.*)$')));
SELECT pg_temp.try('Vc two visits, one in a WITH', concat_ws('; ', pg_temp.cut('N1', 'disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.again('X4', 'disconnect_order', 'e1'), pg_temp.again('X5', 'disconnect_execute', 'e1'), pg_temp.so('SO1', 'c1', 'd1', 'e1', 'x'), pg_temp.so('SO2', 'c1', 'd1', 'e1', 'X4'),
  pg_temp.com('H1', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'), pg_temp.com('H2', 'c1', 'door_hanger', 'door_hanger', p_loc => 'd1', p_var => 'VHen'),
  'WITH a AS (' || pg_temp.visit('VI1', 'SO1', 'X2', 'H1', '71') || ' RETURNING 1) ' || pg_temp.visit('VI2', 'SO2', 'X5', 'H2', '71')));
-- location-wide second decision, after a cut-off naming the meter; and a meter-named one for a meter there all along but the first order named no meter
SELECT pg_temp.try('Vd after done(): a location-wide execution on N1', concat_ws('; ', pg_temp.done(), pg_temp.again('X4', 'disconnect_execute', NULL)));
-- ===== R3f
SELECT pg_temp.try('Ta1 sent 7 p.m. Central nine UTC days ago, naming today (the 10th local day): the cut-off on the day it names', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 0, p_at => date_trunc('day', now()) - interval '9 days' + interval '1 hour'));
SELECT pg_temp.try('Ta2 the same, ten UTC days ago naming yesterday, cut off today', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 1, p_at => date_trunc('day', now()) - interval '10 days' + interval '1 hour'));
SELECT pg_temp.try('Tb1 sent 09:30 UTC (3:30 a.m. Central, the same local day) naming 9 days off', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3, p_at => date_trunc('day', now()) - interval '12 days' + interval '9 hours 30 minutes'));
SELECT pg_temp.try('Tb2 sent 10:00 UTC naming 9 days off', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 3, p_at => date_trunc('day', now()) - interval '12 days' + interval '10 hours'));
-- a gap the day it was sent (D2o9), then a rule for the gap entered afterwards, 1 day
SELECT pg_temp.try('Tc1 control D2o9: gap', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 9, 15, 3));
SELECT pg_temp.try('Tc2 the gap filled afterwards by a 1-day rule', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1', 9, 15, 3,
  p_then => replace(replace(pg_temp.tar('T3', 'a1', 'other', pg_temp.city(pg_temp.steps(pg_temp.step('{"wait": {"count": 1, "unit": "calendar_days"}}'))), 'nonpayment', pg_temp.today() - 15),
     'effective_from, tariff_reference', 'effective_from, effective_to, tariff_reference'), '''battery tariff''', quote_literal(pg_temp.today() - 3) || ', ''battery tariff''')));
-- ===== service_type fence
SELECT pg_temp.try('Sa a sending cited for a service the decision does not stop', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1'), pg_temp.cn('x', 'n1', 'N10', p_service => 'electric'))));
SELECT pg_temp.try('Sb the only sending cited under another service', pg_temp.chk(concat_ws('; ', pg_temp.dec('x', 'disconnect_execute', 'c1', 'd1', pg_temp.today()),
  pg_temp.cite('x', pg_temp.law('municipal'), pg_temp.id('TA')), pg_temp.cn('x', 'n1', 'N1', p_service => 'water'))));

-- second block (needs the helpers above)
SELECT pg_temp.p('C1 n1 5 days until the next step, n2 10 until the cut-off; n1 went out 17 days ago naming 5 days off', replace(
  pg_temp.ren(pg_temp.steps(pg_temp.step('{"wait_until":"next_step","wait":{"count":5,"unit":"calendar_days"}}'),pg_temp.step('{"id":"n2"}')),pg_temp.steps(pg_temp.step('{"wait_until":"next_step","wait":{"count":5,"unit":"calendar_days"}}'),pg_temp.step('{"id":"n2"}')),'n1',12,3,3,pg_temp.day(17,18)),
  pg_temp.cn('x','n1','NB'), pg_temp.cn('x','n1','NB')||'; '||pg_temp.cn('x','n2','N1')));
-- V2: two meters, both decided before either visit; the second crew at e9
SELECT pg_temp.p('V2 e1 and e9 there all along, decided per meter on one notice before either visit; both visits', concat_ws('; ',pg_temp.meter('e9',DATE '2020-01-01'),
  format('RESET ROLE; INSERT INTO public.meter_readings (id,tenant_id,meter_id,reading_date,reading_value,reading_purpose) VALUES (%L,%L,%L,%L,50,''final_read''); SET LOCAL ROLE tally_app',pg_temp.u('72'),pg_temp.u('a1'),pg_temp.u('e9'),pg_temp.today()),
  pg_temp.again('O1','disconnect_order','e1'),pg_temp.again('E1','disconnect_execute','e1'),pg_temp.again('O2','disconnect_order','e9'),pg_temp.again('E2','disconnect_execute','e9'),
  pg_temp.so('SO1','c1','d1','e1','O1'),pg_temp.so('SO2','c1','d1','e9','O2'),
  pg_temp.com('H1','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'),pg_temp.com('H2','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'),
  pg_temp.visit('VI1','SO1','E1','H1','71'),pg_temp.visit('VI2','SO2','E2','H2','72',p_serial=>'SN-e9')));
-- B2 by the application: the replacement child inserted, linked and issued as tally_app
CREATE FUNCTION pg_temp.appkid() RETURNS text LANGUAGE sql STABLE AS $f$ SELECT concat_ws('; ','SET LOCAL ROLE tally_app',
 format('SELECT pg_temp.bill(%L,%L,''B37-RB'',%L,%L,false)',pg_temp.u('a1'),pg_temp.u('07'),pg_temp.u('c1'),pg_temp.u('d5')),
 format('UPDATE public.invoices SET parent_invoice_id=%L, is_consolidated_child=true WHERE id=%L',pg_temp.u('04'),pg_temp.u('07')),
 format('SELECT pg_temp.snap(%L,DATE ''2026-02-28'',now()); UPDATE public.invoices SET status=''pending'' WHERE id=%L',pg_temp.u('07'),pg_temp.u('07'))) $f$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app;
SELECT pg_temp.p('B2a child voided, its replacement issued by the application inside the same parent; old notice', pg_temp.cons('void',pg_temp.appkid()||'; '||pg_temp.cutk()));
SELECT pg_temp.p('B2b control: no replacement', pg_temp.cons('void',pg_temp.cutk()));
ROLLBACK;
```

The planted faults: `pg_get_functiondef()` of the function with one clause edited, created right after the battery's `BEGIN;`, then the whole battery. The clauses are named under question 5.
