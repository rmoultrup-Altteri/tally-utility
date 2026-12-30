# v5.4.2-37 r2: review by Opus

**Verdict: not yet.** Nothing blocking. Four should-fix items, each in a clause r2 added: three let a notice serve that r2's own rule says must not, and one refuses a cut-off that a real tariff allows. They are small, but the patch cannot be edited after the mirror and the format is fixed there, so I would fix them first.

The brief's md5 and all 36 in its tables match. Work was done on `rv37opus` and `rv37opusr`, both dropped. No repo file was written but this one.

## Blocking

None.

## Should fix

### S1. A voided bill inside a consolidated bill does not take its notice with it (executed)

[R2l] looks only at the status of the bill the notice names. For a consolidated bill that is the parent; the charges for the premises are on the child. When the child is voided through `void_invoice()` and the parent stands, two things pass that are refused for a single bill:

- **D6:** the notice already sent still grounds a cut-off at those premises.
- **D7:** a **new** notice decision for those premises is accepted. `disconnect_services` drops the voided child, finds no service charge at all, and answers "nobody says" (`{}`), so the premises' meters answer instead. The honest answer is "this bill charges for nothing here" (NULL, [R1e]). This is r1's item 3 again, by another route.

```
D0 consolidated bill, child still owed                             => ACCEPTED (right)
D6 the application voids the child with void_invoice(), then cuts off => ACCEPTED (wrong)
D7 a NEW gas-meter notice decision on that bill                    => ACCEPTED (wrong)
D4 the parent voided instead                                       => 23514 [R2l]
D8 a new notice on a single void bill                              => 23514 [C3b]
D2 the child marked paid, parent not (status forced by the owner)  => ACCEPTED
```
**Fix:** in R2l, also refuse where the bill has children at the notice's premises and none is live (for nonpayment: all void or paid). In `disconnect_services`, a bill with a voided child at the premises, and no live charge there, answers NULL. Add D6 and D7 as checks; N4d covers only live children.

### S2. A notice that named a day too soon passes [R3f] once the utility renames or renumbers its steps (executed)

The wait is looked up in the old rule by the **new** rule's step id. Two ways it fails open:

- **A2:** the old rule used that id for another kind of notice. The filter finds the id, then drops it for its kind, the wait is NULL, and nothing is checked.
- **A3:** the id is not in the old rule, which had two disconnection notices. The smallest wait is used, so the first notice (10 days) is measured by the final one's 3.

Each notice below went out 12 days ago and named a day 3 days off, under a rule giving 10:
```
A0 same id in both rules                                            => 23514 [R3f]
A1 one step, renamed n1 -> cutoff                                   => 23514 [R3f]
A2 old: n1 door hanger, n2 the notice; new: n1 the notice           => ACCEPTED (wrong)
A3 old: first (10 days), final (3 days); new: one step n1, 10 days  => ACCEPTED (wrong)
```
**Fix:** match id **and** kind; where that finds nothing, take the largest wait of the old rule's disconnection notices, or (less strict) the wait of the step whose position the sending held. A NULL wait should refuse. Largest can refuse an honest final notice across a rename; that fails toward protection and costs one new notice.

### S3. The steps-in-order rule refuses a cut-off that a real tariff allows, and the format cannot say so (executed)

[R2k] makes each step's days run before the **next step**. But the comparison with the law reads the same `wait` as days before the **cut-off** ("at least N days before"), and so does [R2g]. Laws and tariffs we hold count each notice back from the cut-off:

- CPS, III.C (`cps-tc.txt`, about line 1116): the certified letter goes "ten (10) calendar days before the … **scheduled disconnection date**", "in addition to" the other notice.
- 52 Pa. Code 56.91 and 56.93: written notice at least 10 days, personal contact at least 3 days, each "prior to" the termination.
- 7.45(4)(C) has one notice; a gas company that adds a door hanger the day before now waits longer than its rule says.

```
S1 both 10 days before the cut-off, sent 12 and 10 days ago (the CPS example's two steps) => 23514 [R2k]
S3 notice 10 days before, door hanger 1 day before                                      => 23514 [R2k]
```
Under r2 the project's own CPS example needs 20 days where CPS asks for 10. Writing the first step shorter does not help where law sets it: the comparison measures that step alone.

It errs toward protection, so it does not block. But `wait` now has two meanings, and the format is fixed at the mirror. **Fix, one of:** (a) keep only the order (a step is not sent before the one before it, and one sending is not two steps) and let each wait count to the cut-off, as [R2g] and the comparison do; or (b) add a term saying what the wait counts to, the cut-off or the next step. I recommend (b): a chain such as "15 days, then a second notice" is also real. If neither, say it as a limit.

### S4. A notice serves a second cut-off when the meter was changed in between (executed)

[R2m] compares meter ids. Where service is cut by taking the meter out and restored with another, the new meter's id differs, so a decision naming it may rest on the used notice. With a notice good without limit and a bill part-paid, that is a second cut-off on one warning.
```
B0 second cut-off, same meter                                   => 23514 [R2m]
B1 e1 taken out at the cut-off, e9 set the same day; e9 cut on N1 => ACCEPTED (wrong)
B3 two meters there all along; the second cut on the same notice  => ACCEPTED (right)
```
**Fix:** the notice still serves a meter only if that meter was deployed at the premises on the day of the earlier cut-off's visit and is not the one cut.

## Notes

- **N1 (read). The CPS example misstates CPS.** Its `shorter_by_agreement: false` contradicts the text we hold: "up to 63 calendar days … **or such shorter period as may be agreed upon** by CPS Energy and Customer or physician". It should be `true`. Not seeded, so it binds nobody, but r2 added the term and this is its only city example with a real source.
- **N2 (executed, C3).** If a premises-wide and a meter-level pair of order and execute decisions are all recorded before the first visit, both visits pass the same day on one notice. [R2m] is asked at the decision, not at the visit. It needs two orders for one meter and a reconnection the same day. One order visited twice (C2), or one decision used for two orders (C1), is refused by unique keys. A check at the visit would close it.
- **N3 (executed, G1).** A bill paid after the execute decision and before the crew arrives does not stop the visit. This is how every fact behaves here (the decision holds for its day), but the header could say the core decides again when a payment posts.
- **N4 (executed, B2).** With two gas meters and decisions that name no meter, cutting the first uses up the notice for the second; naming the second meter works (B3). Worth a line for the core.
- **N5 (executed, J1).** The day a shorter hold was agreed may be long before the request: 400 days before, for a 1-day hold, passes. The rule speaks of agreeing on this hold; consider refusing a day before the earlier of request and statement.
- **N6 (predicted).** A bill paid by a payment later reversed is owed again, and its old notice serves again. Defensible; say whose call it is.
- **N7 (predicted).** `collections_decision_notices` names a step but no service. If gas and water each have a step `n1` and separate notices, one premises-wide cut-off cannot cite both: each is refused [R2b] for the other service. Deciding per meter works, and no water law row exists yet (L3).
- **N8 (executed, J2).** One active medical hold per customer (an older constraint) means a renewal is activated only after the first ends, yet [R6g] wants it to start by the day its papers came. Back-dating the start satisfies both; the core should know.

## The brief's questions

1. **Is every r1 finding answered?** Items 1, 4 and 7 to 14 of the plan: yes. Item 2 (too soon): half, S2. Items 3 and 5: yes for a single bill, not for a consolidated one, S1. Item 6: yes for the same meter, S4. Item 4 is closed but over-reaches, S3.
2. **Loosened or refusing an honest act?** Nothing loosened. S3 refuses one; N4 is avoidable.
3. **Paths around?** S1, S2, S4, N2. A notice whose own decision cites no rule is refused earlier ([R2b], [R3d]); one citing several has one tariff per service by a unique index. A tariff **shortened** in between (A4: 10 days to 5, the notice gave 6) is refused by the rule it was sent under. That fits the plan and does not contradict Ryan's ruling, which is about the wait and is asked separately.
4. **Concurrency.** All ten legs pass. Two cut-offs on one notice at once: every decision of one act at a premises takes one lock whatever its meter, and the visit takes both the order's and the execution's, so the later writer sees the first (read, not raced; no leg tests it). The bill is read without a lock, so a payment or void in flight may land just after; that is a valid order of events.
5. **Tests.** Missing: S1, S2 (only an unchanged step id is tested), S4, a race for [R2m], and any two-step rule whose waits both count to the cut-off.
6. **Limits.** None blocks. L2 (calendar days for working days) is safe: it refuses less than the core must, never more, and the core counts. The scenarios' three points can wait: each is additive.

**Also checked, no finding:** the weather clauses (hours from the day's first moment, one station); the stops list, where I found no honest tariff refused and no stated protection left out; the medical hold's later-of-two day in terms, rule and close floors; the law rows (senior's delay for city and district homes, three unread district rows, the city rows' start); the ports of -19 and -33, which add the new terms and weaken nothing.

## Reproduced

| Run | Result |
|---|---|
| Strict apply on two clones; second run | clean; skipped by its marker |
| battery-37, default and generic plans | 256 checks pass, both |
| races disconnect-37 | all ten legs pass |
| terms-37.py | 0 failures |
| batteries 19, 24, 26, 33, 34 as ported | pass |
| ported races of -24, -26, -34; mutations-37.py; ci.sh | not run |

## Probe SQL

Each block runs inside battery-37's own transaction: everything above its section Q, then the block, then ROLLBACK. `p()` runs a statement, reports it and undoes it. Bill statuses are set by the owner with triggers off, as D2p does, except in D6. (S2 in the first block is a flawed probe of mine and supports nothing here.)

```sql
-- first block (A, B, C, D, G, S1, J)
RESET ROLE;
CREATE FUNCTION pg_temp.p(l text, q text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE q; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RAISE NOTICE 'PROBE % => ACCEPTED', l;
  WHEN OTHERS THEN RAISE NOTICE 'PROBE % => % %', l, SQLSTATE, left(SQLERRM,330); END;
END $$;
GRANT EXECUTE ON FUNCTION pg_temp.p(text,text) TO tally_app;
-- old(): city tariff T1 (from 2026-01-01, closed 3 days ago) whose steps are p_old; a notice NB sent 12 days ago under it naming 9 days ago (3 days' warning);
-- T2 from 3 days ago with one step p_new; a cut-off today under T2 on NB for step p_id.  Class other.
CREATE FUNCTION pg_temp.ren(p_old jsonb, p_new jsonb, p_id text, p_names int DEFAULT 9) RETURNS text LANGUAGE sql AS $f$
 SELECT concat_ws('; ', 'SET LOCAL ROLE tally_app', pg_temp.tar('T1','a1','other',pg_temp.city(p_old)),
  pg_temp.chk(pg_temp.next(pg_temp.dec('DB','notice','c1','d1',pg_temp.today()-20,'01'),'DN') || '; ' || pg_temp.cite('DB',pg_temp.law('municipal','other'),pg_temp.id('T1'),'other')),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DB'', interval ''15 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(replace(pg_temp.sent('NB',12,pg_temp.today()-p_names), pg_temp.id('DN')::text, pg_temp.id('DB')::text)),
  pg_temp.close('T1', pg_temp.today()-3), pg_temp.tar('T2','a1','other',pg_temp.city(p_new),'nonpayment',pg_temp.today()-3),
  pg_temp.chk(concat_ws('; ', pg_temp.dec('x','disconnect_execute','c1','d1',pg_temp.today()), pg_temp.cite('x',pg_temp.law('municipal','other'),pg_temp.id('T2'),'other'), pg_temp.cn('x',p_id,'NB')))) $f$;
SELECT pg_temp.p('A0 same step id n1 in both rules, 10 days, notice gave 3', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step()), 'n1'));
SELECT pg_temp.p('A1 step renamed n1 -> cutoff', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step('{"id":"cutoff"}')), 'cutoff'));
SELECT pg_temp.p('A2 old rule: n1 a door hanger, n2 the notice (10 days); new rule: n1 the notice', pg_temp.ren(
  pg_temp.steps(pg_temp.step('{"notice":"door_hanger","channels":["door_hanger"],"contents":[],"wait":{"count":1,"unit":"calendar_days"}}'), pg_temp.step('{"id":"n2"}')), pg_temp.steps(pg_temp.step()), 'n1'));
SELECT pg_temp.p('A3 old rule: first (10 days), final (3 days); new rule: one step n1, 10 days', pg_temp.ren(
  pg_temp.steps(pg_temp.step('{"id":"first"}'), pg_temp.step('{"id":"final","wait":{"count":3,"unit":"calendar_days"}}')), pg_temp.steps(pg_temp.step()), 'n1'));
SELECT pg_temp.p('A4 shortened: 10 -> 5 days, notice gave 6 (honest under today''s)', pg_temp.ren(pg_temp.steps(pg_temp.step()), pg_temp.steps(pg_temp.step('{"wait":{"count":5,"unit":"calendar_days"}}')), 'n1', 6));

-- B/C: the crew's visit, then the notice again
CREATE FUNCTION pg_temp.done(p_meter text DEFAULT NULL) RETURNS text LANGUAGE sql AS $f$
 SELECT concat_ws('; ', 'SET LOCAL ROLE tally_app', pg_temp.cut('N1','disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.so('SO1','c1','d1','e1','x'), pg_temp.com('H1','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'), pg_temp.visit('VI1','SO1','X2','H1','71')) $f$;
CREATE FUNCTION pg_temp.again(p_meter text, p_act text) RETURNS text LANGUAGE sql AS $f$
 SELECT pg_temp.chk(concat_ws('; ', pg_temp.dec('X4',p_act,'c1','d1',pg_temp.today(),p_meter=>p_meter), pg_temp.cite('X4',pg_temp.law('municipal'),pg_temp.id('TA')), pg_temp.cn('X4','n1','N1'))) $f$;
SELECT pg_temp.p('B0 same meter named', pg_temp.done()||'; '||pg_temp.again('e1','disconnect_execute'));
SELECT pg_temp.p('B1 meter e1 taken out at the cut-off, e9 set at reconnection; second cut-off of e9 on N1', pg_temp.done()||'; RESET ROLE; '||
  format($q$UPDATE public.meters SET end_date = %L WHERE id = %L; INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES (%L, %L, 'B37-M9','SN-E9', %L,'gas', %L)$q$,
   pg_temp.today(), pg_temp.u('e1'), pg_temp.u('e9'), pg_temp.u('a1'), pg_temp.u('d1'), pg_temp.today())||'; SET LOCAL ROLE tally_app; '||pg_temp.again('e9','disconnect_execute'));
SELECT pg_temp.p('C1 a second order and a second executed visit, same day, same execute decision', pg_temp.done()||'; '||pg_temp.so('SO2','c1','d1','e1','x')||'; '||
  pg_temp.com('H2','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen')||'; '||pg_temp.visit('VI2','SO2','X2','H2','71'));
SELECT pg_temp.p('C2 the same order visited twice, both executed', pg_temp.done()||'; '||
  pg_temp.com('H2','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen')||'; '||pg_temp.visit('VI2','SO1','X2','H2','71'));

-- D: consolidated bill whose only child for these premises is voided or paid after the notice
CREATE FUNCTION pg_temp.cons(p_child text) RETURNS text LANGUAGE sql AS $f$
 SELECT concat_ws('; ', format('SELECT pg_temp.bill(%L,%L,''B37-I4'',%L,NULL,false); SELECT pg_temp.bill(%L,%L,''B37-I5'',%L,%L,false)', pg_temp.u('a1'),pg_temp.u('04'),pg_temp.u('c1'),pg_temp.u('a1'),pg_temp.u('05'),pg_temp.u('c1'),pg_temp.u('d5')),
  format('UPDATE public.invoice_line_items SET service_type=''general'' WHERE invoice_id=%L; UPDATE public.invoices SET parent_invoice_id=%L WHERE id=%L', pg_temp.u('04'),pg_temp.u('04'),pg_temp.u('05')),
  format('SET LOCAL session_replication_role=replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status=''sent'', first_issued_at=now()-interval ''100 days'' WHERE id IN (%L,%L); ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role=origin; SET LOCAL ROLE tally_app',pg_temp.u('04'),pg_temp.u('05')),
  pg_temp.chk(pg_temp.dec('DC','notice','c1','d5',pg_temp.today()-20,'04')||'; '||pg_temp.cite('DC',pg_temp.law('municipal'),pg_temp.id('TA'))),
  'RESET ROLE; SELECT pg_temp.backdate_dec(''DC'', interval ''20 days''); SET LOCAL ROLE tally_app',
  pg_temp.chk(pg_temp.com('NK','c1','disconnection_notice','mail','04','d5','DC','VAen',p_sent=>now()-interval '12 days')||'; '||pg_temp.fact('NK',pg_temp.today())),
  format('RESET ROLE; SET LOCAL session_replication_role=replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status=%L WHERE id=%L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role=origin; SET LOCAL ROLE tally_app',p_child,pg_temp.u('05')),
  pg_temp.chk(concat_ws('; ',pg_temp.dec('x','disconnect_execute','c1','d5',pg_temp.today(),p_meter=>'e5'),pg_temp.cite('x',pg_temp.law('municipal'),pg_temp.id('TA')),pg_temp.cn('x','n1','NK')))) $f$;
SELECT pg_temp.p('D0 consolidated bill, child still owed', pg_temp.cons('sent'));
SELECT pg_temp.p('D1 the child bill for these premises voided since', pg_temp.cons('void'));
SELECT pg_temp.p('D2 the child bill for these premises paid since', pg_temp.cons('paid'));

-- G: the bill paid between the execute decision and the visit
SELECT pg_temp.p('G1 bill paid after the decision, before the crew', concat_ws('; ','SET LOCAL ROLE tally_app',pg_temp.cut('N1','disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text), pg_temp.so('SO1','c1','d1','e1','x'),
  format('RESET ROLE; SET LOCAL session_replication_role=replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status=''paid'' WHERE id=%L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role=origin; SET LOCAL ROLE tally_app',pg_temp.u('01')),
  pg_temp.com('H1','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'), pg_temp.visit('VI1','SO1','X2','H1','71')));

SET ROLE tally_app; SELECT pg_temp.as_user('b1');
-- S: two notices that both go out at least 10 days before the act, 2 days apart (CPS's shape)
SELECT pg_temp.p('S1 CPS shape: both 10 days before the cut-off, sent 12 and 10 days ago', pg_temp.two(10,'N1','N10'));
SELECT pg_temp.p('S2 first 10 days before, a second 1 day before; sent 12 and 9 days ago', pg_temp.oth(pg_temp.steps(pg_temp.step(), pg_temp.step('{"id":"n2","wait":{"count":1,"unit":"calendar_days"}}')), pg_temp.cn('x','n1','N1')||'; '||pg_temp.cn('x','n2','N9')));
-- J: medical
SELECT pg_temp.p('J1 shorter hold agreed 400 days before the request', concat_ws('; ', pg_temp.hold('EM'), pg_temp.short(pg_temp.holdterms('EM', 1), pg_temp.today()-400), pg_temp.act('EM')));
SELECT pg_temp.p('J2 a second hold while the first is active', concat_ws('; ', pg_temp.hold('EM'), pg_temp.holdterms('EM'), pg_temp.act('EM'), pg_temp.hold('EN'), pg_temp.holdterms('EN'), pg_temp.act('EN')));
ROLLBACK;

-- second block (B2, B3, C3, D4; needs done(), again(), cons() from the first)
-- D5: a new notice decision on that consolidated bill, its child void
SELECT pg_temp.p('D5 a NEW notice decision for these premises on the bill whose child is void', pg_temp.cons('void')||'; '||pg_temp.chk(pg_temp.next(pg_temp.dec('DE','notice','c1','d5',pg_temp.today(),'04'),'DC')||'; '||pg_temp.cite('DE',pg_temp.law('municipal'),pg_temp.id('TA'))));
-- C3: two order decisions (premises; meter e1), two execute decisions, all on N1, all before the first visit; both visits the same day
SELECT pg_temp.p('C3 two orders and two visits, all decided before the first cut-off', concat_ws('; ','SET LOCAL ROLE tally_app',
  pg_temp.cut('N1','disconnect_order'), replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X2')::text),
  pg_temp.again('e1','disconnect_order'), replace(replace(pg_temp.again('e1','disconnect_execute'), pg_temp.id('X4')::text, pg_temp.id('X5')::text),'fp-X4','fp-X5'),
  pg_temp.so('SO1','c1','d1','e1','x'), pg_temp.so('SO2','c1','d1','e1','X4'),
  pg_temp.com('H1','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'), pg_temp.visit('VI1','SO1','X2','H1','71'),
  pg_temp.com('H2','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen'), pg_temp.visit('VI2','SO2','X5','H2','71')));
-- B2: two gas meters at the premises, one notice, decisions naming no meter, on two days/decisions
SELECT pg_temp.p('B2 honest: second gas meter e7 cut after e1, the second decision naming no meter', format($q$INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES (%L, %L, 'B37-M7', 'SN-E7', %L, 'gas', DATE '2020-01-01'); $q$, pg_temp.u('e7'), pg_temp.u('a1'), pg_temp.u('d1'))
  || pg_temp.done()||'; '||pg_temp.next(replace(replace(pg_temp.cut('N1'), pg_temp.id('x')::text, pg_temp.id('X6')::text),'fp-x','fp-X6'),'X2'));
SELECT pg_temp.p('B3 ... naming e7', format($q$INSERT INTO public.meters (id, tenant_id, meter_number, serial_number, location_id, service_type, start_date) VALUES (%L, %L, 'B37-M7', 'SN-E7', %L, 'gas', DATE '2020-01-01'); $q$, pg_temp.u('e7'), pg_temp.u('a1'), pg_temp.u('d1'))
  || pg_temp.done()||'; '||pg_temp.again('e7','disconnect_execute'));
ROLLBACK;
SELECT pg_temp.p('D4 ... the parent then', replace(pg_temp.cons('sent'), format('UPDATE public.invoices SET status=''sent'' WHERE id=%L; ALTER TABLE',pg_temp.u('05')), format('UPDATE public.invoices SET status=''void'' WHERE id=%L; ALTER TABLE', pg_temp.u('04'))));

-- third block (D6 to D8)
SELECT pg_temp.p('D6 the application voids the child with void_invoice(), then cuts off', replace(pg_temp.cons('sent'), format('RESET ROLE; SET LOCAL session_replication_role=replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status=''sent'' WHERE id=%L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role=origin; SET LOCAL ROLE tally_app',pg_temp.u('05')),
  format('RESET ROLE; INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, amount, reference_type, reference_id, description) VALUES (%L,%L,DATE ''2026-03-01'',''charge'',60.00,''invoice'',%L,''probe charge''); SET LOCAL ROLE tally_app; SELECT public.void_invoice(%L,%L,''wrong_rate'',''probe'',true)', pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.u('05'),pg_temp.u('05'),pg_temp.u('b1'))));
SELECT pg_temp.p('D7 a NEW gas-meter notice decision on the consolidated bill whose child here is void', pg_temp.cons('void')||'; '||pg_temp.chk(pg_temp.dec('DE','notice','c1','d5',pg_temp.today(),'04',p_meter=>'e5')||'; '||pg_temp.cite('DE',pg_temp.law('municipal'),pg_temp.id('TA'))));
SELECT pg_temp.p('D8 the same for the single void bill', format('RESET ROLE; SET LOCAL session_replication_role=replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; UPDATE public.invoices SET status=''void'' WHERE id=%L; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role=origin; SET LOCAL ROLE tally_app; ', pg_temp.u('02'))||pg_temp.chk(pg_temp.dec('DE','notice','c1','d5',pg_temp.today(),'02',p_meter=>'e5')||'; '||pg_temp.cite('DE',pg_temp.law('municipal'),pg_temp.id('TA'))));
ROLLBACK;

-- fourth block (S3)
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
RESET ROLE; CREATE FUNCTION pg_temp.hang(d int) RETURNS text LANGUAGE sql AS $f$ SELECT pg_temp.com('HG','c1','door_hanger','door_hanger',p_loc=>'d1',p_var=>'VHen',p_sent=>now()-make_interval(days=>d))||'; '||
 pg_temp.oth(pg_temp.steps(pg_temp.step(), pg_temp.step('{"id":"n2","notice":"door_hanger","channels":["door_hanger"],"contents":[],"wait":{"count":1,"unit":"calendar_days"}}')), pg_temp.cn('x','n1','N10')||'; '||pg_temp.cn('x','n2','HG')) $f$;
GRANT EXECUTE ON FUNCTION pg_temp.hang(int) TO tally_app; SET ROLE tally_app; SELECT pg_temp.p('S3 notice 10 days before the cut-off, door hanger 1 day before', pg_temp.hang(1));
ROLLBACK;
```
