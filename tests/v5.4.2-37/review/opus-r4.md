# v5.4.2-37 r4: review by Opus

**Verdict: not yet.** Nothing blocking. Five should-fix items. Four are one clause each in a function body; the fifth is wording about the pledge terms that should be settled before the format is fixed. Two of them (S1, S2) are new in r4: the evening allowance now also shortens an honest interval, and the new close floor lacks the allowance.

The brief's md5 and all 36 in its tables match. Work was done on `rv37opus` and `rv37opusr`, both dropped. I opened no r4 file of another reviewer. The scratchpad turned out to be shared: another agent wrote over three of my probe files while I worked. I saw a few lines of battery text in them, no finding, and reran the probes below from a folder of my own on a fresh clone; every result was the same. This file is my only write in the repo.

## Blocking

None.

## Should fix

### S1. Two evening notices may now go out a day too close together (executed; new in r4)

[R2k] counts the earlier step's last sending from the day before when it went out before 10:00 UTC, but leaves the later step on its UTC day. When both go out in the evening, both UTC dates are a day ahead, so the gap was already right and r4 adds a day to it.

```
step 1 waits 3 days for step 2
K0 noon Central, and noon two days later                      => 23514 [R2k]
K1 7 p.m. Central, and 7 p.m. two days later (exactly 48 h)   => ACCEPTED
K3 9 p.m., and 6:30 p.m. two days later (45.5 h)              => ACCEPTED
K1 with r3's comparison (v_first - v_gone) put back           => 23514 [R2k]
```
No US clock makes K1 three days. A utility that always sends in the evening gets this on every pair. The act itself still waits each step's own days (R2g), so what is lost is a day between the two notices.

**Fix (executed):** compare like with like. Take the larger of the plain UTC gap, and the gap with each sending moved back by its own allowance:
`greatest(v_first - v_gone, (v_first - early_of_first) - v_since) < wait`.
With it K1 is refused, 7 p.m. to 7 p.m. three days later passes, 7 p.m. to noon three local days later passes, and every behavior check in battery-37 still passes (only H5, the text pin, fails). Add K1 as a check.

### S2. The close floor refuses to end a rule on its true last day after an evening batch (executed; new in r4)

The floor counts a notice on its UTC day. The allowance that R3f and R2k give is missing, and this too refuses for good, since a close is written once.

```
a rule's last day is D-1; the new rule starts on D
F2 last notice at noon Central on D-1; close the old rule from D    => ACCEPTED
F1 last notice at 7 p.m. Central on D-1; close the old rule from D  => 23514 "cannot close on"
```
The utility would then have to record its new rule as starting a day late. Checks D2o14 to D2o16 cover this same night, but `ren()` closes the rule before it sends, so they do not meet it. The plan's contract line ("dates are not moved under notices in the mail") does not describe it: nothing is moved, the notice went out under the old rule on its last day.

**Fix (executed):** in `disconnect_tariff_close_floor`, take the day before for a sending before 10:00 UTC. F1 then passes, a notice at noon on D still blocks the close, and battery-37's behavior checks all pass.

### S3. An agency's returned payment is missed when it was meant for the consolidated bill and the notice was about a bill inside it (executed)

[R2o] looks from the notice's bill down to the bills inside it, not up to the one around it.

```
notice about bill 05, which sits inside consolidated bill 04; cut-off on that notice
P2 no returned payment                                    => ACCEPTED
P3 agency payment restricted to 05, returned yesterday    => 23514 [R2o]
P4 agency payment restricted to 04, returned yesterday    => ACCEPTED
```
P4's money was for a bill that includes 05, so Kyle's ruling asks for a fresh notice.

**Fix (predicted):** also match when `restricted_to_invoice_id` is the parent of the notice's bill. Add P4 as a check.

### S4. The utility's own refund to an agency, returned, counts as an agency's bounced payment (executed)

A refund is a `payments` row too, with a negative amount. A refund of agency money must name the agency; `payer_class` on it is free. If the application writes `agency`, a refund check that comes back refuses the customer's honest cut-off until a new notice goes out. No payment to the customer's account bounced.

```
all written by tally_app, through its real path (pending, ledger row, posted, nsf):
RP1 agency payment returned                                         => 23514 [R2o]   (right)
RR  agency payment stands; the refund to the agency is returned:
      refund written with payer_class 'agency'                      => 23514 [R2o]   (wrong)
      refund written with payer_class 'customer'                    => ACCEPTED
```
**Fix (predicted):** add `AND p.payment_method <> 'refund'`. Add the case as a check.

### S5. The pledge terms leave out half of Kyle's first ruling, and can be read two ways (by reading)

The ruling has two ends for two amounts: the **pledged amount** is protected to the later of the billing period and the pay-by date; a delinquent amount **the pledge does not cover** can ground a cut-off once the billing period ends. `protects: later_of_billing_period_and_pay_by` gives one end and does not say of what.

Example: $100 owed, a $30 pledge accepted by an operator, the billing period ends on the 15th, pay-by is the 30th. On the 20th, may the utility cut off for the other $70? Kyle's text says yes. The term, with a table comment that calls the pledge "accepted as enough", reads as no.

Nothing that ships says which: not the schemas, the law row's note, the patch header, the table's comment, nor the plan's contract list. Two more meanings are only in the plan or nowhere:
- with no pay-by date, `later_of…` and `pay_by_date` both mean the billing period (plan only);
- the billing period is the one the received date falls in (Kyle's point 2; the column comment on `received_on` comes close).

**Fix:** the enum values can stay. Say in the law row's note or the terms' comment, and in the contracts, that `protects` is the end for the pledged amount, that what a pledge does not cover is protected to the end of the billing period only, and what an acceptance changes. The last may need a line from Kyle: he did not say whether accepting a short pledge also protects the uncovered part to the pay-by date. If a utility could ever set the uncovered part's end differently, that needs its own field, and now is the cheap time to add it.

## Notes

- **N1 (executed, V2b, V2c).** Inside a consolidated bill, a **draft that was discarded** counts as "voided here". With a fee-only bill still owed and a discarded gas draft beside it, no new notice can be written [R1e], and the old one cannot serve [R2l]. The customer was never sent that draft. `first_issued_at IS NOT NULL` on the void test tells them apart. Protective, but nothing mends it.
- **N2 (executed, V1a, V1b).** The two functions disagree about drafts. With a fee-only bill owed and a gas bill still in draft beside it, `disconnect_services` lets a notice go out for gas and water; [R2l] then refuses the gas cut-off, because its last test counts drafts as having "charged this service". Both should count issued bills alone.
- **N3 (executed, L1, L2).** A bill inside a consolidated one that was brought over without `first_issued_at` refuses its notice, with a message saying the bill "has been paid or voided". A single bill without it is accepted. The history-load contract already requires the column, so only the message misleads.
- **N4 (executed, B4).** A returned agency payment restricted to no bill counts against every notice to that customer, including one for other premises, even when the pledge it pays names another bill (`agency_pledges.toward_invoice_id`, by reading). Protective, one new notice mends it, and the plan says so. The same holds for an agency's returned deposit (B5).
- **N5 (executed, A1).** A pledge made by phone can be accepted. Kyle's fourth point is that a phone call protects only once the writing arrives, and [R7a] demands a `received_on` for a phone pledge too. The core must not count either as protection while `form` is `verbal`. Neither the plan's contract list nor the column comment says it.
- **N6 (by reading).** An acceptance can never be withdrawn. If one is keyed in error, the only way out is to end the pledge, and a pledge that a payment names cannot be recorded in error. Protective; adding an ending later is additive.
- **N7 (by reading).** A returned payment is recognised by `nsf`, or by `reversed` with a NACHA code. A recalled wire or a card chargeback has no such code, so recorded as `reversed` it is missed. One contract line: an agency's money taken back by any bank is recorded as `nsf`.
- **N8 (by reading).** No index on `communications` names the decision, so each close of a tariff row may read the whole table while holding the row's lock. Closes are rare; I did not time it.

## The brief's questions

1. **Is every r3 finding answered?**
   - An evening sending on the night a rule changed: yes.
   - Days between steps: half. The refused case now passes, but S1.
   - Which bills keep a notice alive: yes. All my r3 cases are refused or accepted rightly; N1 and N2 are corners.
   - Gas and water each in their own order: yes.
   - Closing a rule back under a notice: yes, but S2.
   - What a notice would stop: yes, apart from N1.
   - Untested clauses: the listed ones, yes; new ones are below.
2. **Loosened, broken, or an honest act refused?** Loosened: S1. Honest acts refused: S2, S4, N1.
3. **A path around a new rule?** S3 is the only one I found. For acceptances: an upsert is refused for lack of UPDATE (A4), a caller's `created_by` is overwritten with the session's user (executed; not in the block below), another utility's pledge is not visible (L2i), and `tally_core` holds SELECT only (from the grants). Withdrawing after an acceptance is allowed, rightly (A3).
4. **Do the terms and the bounced-payment rule say what Kyle ruled?**
   - Short pledge: yes, and the ranking (none, then made up or accepted, then always) is right.
   - Which end meets which: right. The later of two meets either; one never meets the other.
   - What a pledge protects: half, S5.
   - Bounced payment: yes for the usual case, S3 and S4 aside. Applying it to cities matches "default a fresh notice", and a later term for a city that differs is additive.
5. **The tests.** I planted eight faults by hand in the new code. All eight were caught only by H5, which pins the function's text and tests no behavior:
   - R2o: `reversed` with a return code; the fall-back to `created_at`; the payment being this customer's; nonpayment only; disconnection notices only.
   - The close floor: the notice's day within the row's own dates; disconnection notices only; the same ground.

   Of these, "reversed with a return code" and "this customer's" most deserve a check: without the second, one customer's returned payment would stop every other customer's cut-off. My B3 shows the first works today.
6. **Costly after the mirror?** The pledge terms (S5), because they are in the format and in a seeded row. The acceptance table's key and columns are fine: one per pledge is right while an acceptance is final. S1 to S4 are function bodies and cheap to change at any time.

**"Left as they are":** I agree with each reason given. The one about an evening notice not serving on the very day it names is right, because waiting a day mends it.

## Reproduced

| Run | Result |
|---|---|
| Strict apply on two clones | clean |
| battery-37, default and generic plans | 333 checks pass, both |
| races disconnect-37 | every leg passes, DR10 included |
| terms-37.py against my clone | 0 failures |
| batteries 19, 24, 26, 33, 34 as ported | 172, 355, 428, 249, 273 pass |
| ported races of -24, -26, -34; mutations-37.py; ci.sh | not run |

## Probe SQL

The block runs inside battery-37's own transaction: its lines 1 to 1253, then this, which ends in ROLLBACK. `p()` runs a statement, reports, and undoes it. The last part puts in the fixes of S1 and S2 and asks again.

```sql
RESET ROLE;
CREATE FUNCTION pg_temp.p(p_label text, p_sql text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE p_sql; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RAISE NOTICE 'OPUS % => ACCEPTED', p_label;
  WHEN OTHERS THEN RAISE NOTICE 'OPUS % => % %', p_label, SQLSTATE, left(SQLERRM, 330); END;
END $$;
CREATE FUNCTION pg_temp.own(p_sql text) RETURNS text LANGUAGE sql AS $$ SELECT 'RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.payments DISABLE TRIGGER USER; ALTER TABLE public.invoices DISABLE TRIGGER USER; '||p_sql||'; ALTER TABLE public.payments ENABLE TRIGGER USER; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app' $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app;

CREATE FUNCTION pg_temp.post(p_pay uuid, p_entry uuid) RETURNS void LANGUAGE plpgsql AS $$
DECLARE p public.payments%ROWTYPE;
BEGIN
  SELECT * INTO p FROM public.payments WHERE id = p_pay;
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id)
  VALUES (p_entry, p.tenant_id, p.customer_id, p.payment_date,
          CASE WHEN p.refunds_payment_id IS NOT NULL OR p.refunds_customer_credit_id IS NOT NULL THEN 'refund' WHEN p.is_deposit THEN 'deposit' ELSE 'payment' END,
          p.payment_number || ' posted', -p.amount, 'payment', p.id);
  UPDATE public.payments SET status = 'posted', status_cause_id = p_entry,
         effective_date = coalesce(effective_date, payment_date), effective_date_method = coalesce(effective_date_method, 'other')
   WHERE id = p_pay;
END $$;
CREATE FUNCTION pg_temp.bounce(p_pay uuid, p_entry uuid, p_on date) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_row uuid := gen_random_uuid();
BEGIN
  INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id)
  SELECT v_row, l.tenant_id, l.customer_id, p_on, 'nsf', 'returned', -l.amount, 'payment', l.reference_id, l.id FROM public.account_ledger l WHERE l.id = p_entry;
  UPDATE public.payments SET status = 'nsf', nsf_date = p_on, status_cause_id = v_row WHERE id = p_pay;
END $$;
CREATE OR REPLACE FUNCTION pg_temp.fl(p_at timestamptz, p_close date) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ','SET LOCAL ROLE tally_app',pg_temp.tar('T1','a1','other',pg_temp.city()),
   pg_temp.chk(pg_temp.next(pg_temp.dec('DB','notice','c1','d1',pg_temp.today()-20,'01'),'DN')||'; '||pg_temp.cite('DB',pg_temp.law('municipal','other'),pg_temp.id('T1'),'other')),
   'RESET ROLE; SELECT pg_temp.backdate_dec(''DB'', interval ''20 days''); SET LOCAL ROLE tally_app',
   pg_temp.chk(pg_temp.com('NB','c1','disconnection_notice','mail','01','d1','DB','VAen',p_sent=>p_at)||'; '||pg_temp.fact('NB',pg_temp.today()+20)),
   pg_temp.close('T1',p_close)) $f$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app; SELECT pg_temp.as_user('b1'); SET ROLE tally_app;
SELECT pg_temp.p('RP1 the application itself: agency payment pending, posted, returned; cut-off on N1', concat_ws('; ',format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RP',%L,%L,20,'check','agency',%L,%L,'other')$q$,pg_temp.id('RP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-9,pg_temp.id('AG'),pg_temp.today()-9),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RP'),pg_temp.id('LE')),format('SELECT pg_temp.bounce(%L,%L,%L)',pg_temp.id('RP'),pg_temp.id('LE'),pg_temp.today()),pg_temp.cut('N1')));
SELECT pg_temp.p('RP2 posted only', concat_ws('; ',format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RP',%L,%L,20,'check','agency',%L,%L,'other')$q$,pg_temp.id('RP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-9,pg_temp.id('AG'),pg_temp.today()-9),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RP'),pg_temp.id('LE')),pg_temp.cut('N1')));
SELECT pg_temp.p('RR agency: the application refunds the agency, the refund comes back; cut-off on N1', concat_ws('; ',format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RP',%L,%L,20,'check','agency',%L,%L,'other')$q$,pg_temp.id('RP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-9,pg_temp.id('AG'),pg_temp.today()-9),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RP'),pg_temp.id('LE')),format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,refunds_payment_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RR',%L,%L,-20,'refund','agency',%L,%L,%L,'other')$q$,pg_temp.id('RR'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-5,pg_temp.id('AG'),pg_temp.id('RP'),pg_temp.today()-5),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RR'),pg_temp.id('LR9')),format('SELECT pg_temp.bounce(%L,%L,%L)',pg_temp.id('RR'),pg_temp.id('LR9'),pg_temp.today()),pg_temp.cut('N1')));
SELECT pg_temp.p('RR customer: the application refunds the agency, the refund comes back; cut-off on N1', concat_ws('; ',format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RP',%L,%L,20,'check','agency',%L,%L,'other')$q$,pg_temp.id('RP'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-9,pg_temp.id('AG'),pg_temp.today()-9),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RP'),pg_temp.id('LE')),format($q$INSERT INTO public.payments (id,tenant_id,payment_number,customer_id,payment_date,amount,payment_method,payer_class,agency_id,refunds_payment_id,effective_date,effective_date_method) VALUES (%L,%L,'B37-RR',%L,%L,-20,'refund','customer',%L,%L,%L,'other')$q$,pg_temp.id('RR'),pg_temp.u('a1'),pg_temp.u('c1'),pg_temp.today()-5,pg_temp.id('AG'),pg_temp.id('RP'),pg_temp.today()-5),format('SELECT pg_temp.post(%L,%L)',pg_temp.id('RR'),pg_temp.id('LR9')),format('SELECT pg_temp.bounce(%L,%L,%L)',pg_temp.id('RR'),pg_temp.id('LR9'),pg_temp.today()),pg_temp.cut('N1')));
RESET ROLE;
CREATE FUNCTION pg_temp.noissue(c text) RETURNS text LANGUAGE sql AS $$ SELECT pg_temp.own(format('UPDATE public.invoices SET first_issued_at=NULL WHERE id=%L',pg_temp.u(c))) $$;
-- a notice NZ about bill 05, which sits inside consolidated bill 04; then p_more; then the cut-off on it
CREATE FUNCTION pg_temp.inner5(p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', pg_temp.cons('sent','SELECT 1'),
    pg_temp.chk(pg_temp.dec('DZ','notice','c1','d5',pg_temp.today()-20,'05')||'; '||pg_temp.cite('DZ',pg_temp.law('municipal'),pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DZ'', interval ''15 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NZ','c1','disconnection_notice','mail','05','d5','DZ','VAen',p_sent=>now()-interval '12 days')||'; '||pg_temp.fact('NZ',pg_temp.today())), p_more, replace(pg_temp.cutk(),pg_temp.id('NK')::text,pg_temp.id('NZ')::text)) $f$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app; SET ROLE tally_app;
SELECT pg_temp.p('K0 noon and noon, 2 days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '18 hours',date_trunc('day',now())-interval '13 days'+interval '18 hours'));
SELECT pg_temp.p('K1 7 p.m. and 7 p.m. Central, 2 days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '1 hour',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('K3 9 p.m. and 6:30 p.m., 2 days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '3 hours',date_trunc('day',now())-interval '13 days'+interval '30 minutes'));
SELECT pg_temp.p('F1 evening of D-1, closed from D', pg_temp.fl(date_trunc('day',now())-interval '3 days'+interval '1 hour', pg_temp.today()-3));
SELECT pg_temp.p('F2 noon of D-1, closed from D', pg_temp.fl(date_trunc('day',now())-interval '4 days'+interval '18 hours', pg_temp.today()-3));
SELECT pg_temp.p('P2 control', pg_temp.inner5(NULL));
SELECT pg_temp.p('P3 payment for bill 05 returned', pg_temp.inner5(pg_temp.bounced('1 day',p_bill=>'05')));
SELECT pg_temp.p('P4 payment for bill 04, around it, returned', pg_temp.inner5(pg_temp.bounced('1 day',p_bill=>'04')));
SELECT pg_temp.p('B3 reversed with a return code', replace(pg_temp.bounced('1 day',p_status=>'reversed'),'SET LOCAL session_replication_role = origin',format('UPDATE public.payments SET return_code=''R01'' WHERE id=%L; SET LOCAL session_replication_role = origin',pg_temp.id('PB')))||'; '||pg_temp.cut('N1'));
SELECT pg_temp.p('B4 unrestricted', pg_temp.bounced('1 day')||'; '||pg_temp.cut('N1'));
SELECT pg_temp.p('B5 a deposit', pg_temp.bounced('1 day')||'; '||pg_temp.own(format('UPDATE public.payments SET is_deposit=true WHERE id=%L',pg_temp.id('PB')))||'; '||pg_temp.cut('N1'));
SELECT pg_temp.p('L1 bill inside, first_issued_at empty', pg_temp.cons('sent',pg_temp.noissue('05')||'; '||pg_temp.cutk()));
SELECT pg_temp.p('L2 single bill, first_issued_at empty', pg_temp.noissue('01')||'; '||pg_temp.cut('N1'));
SELECT pg_temp.p('V1a fee bill, gas draft beside it: a notice stops gas and water', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','draft'),pg_temp.svc('{gas,water}'))));
SELECT pg_temp.p('V1b … the cut-off on it', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','draft'),pg_temp.cutk())));
SELECT pg_temp.p('V1c control, no draft', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.cutk())));
SELECT pg_temp.p('V2b fee bill, gas draft discarded: a new notice', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','void'),pg_temp.noissue('07'),pg_temp.chk(pg_temp.next(pg_temp.dec('DE','notice','c1','d5',pg_temp.today(),'04'),'DC')||'; '||pg_temp.cite('DE',pg_temp.law('municipal'),pg_temp.id('TA'))))));
SELECT pg_temp.p('V2c … the old notice', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','void'),pg_temp.noissue('07'),pg_temp.cutk())));
SELECT pg_temp.p('A1 a phone pledge accepted', replace(pg_temp.pledge('PV',pg_temp.today()-3,pg_temp.today()-3),'''written''','''verbal''')||'; '||pg_temp.accept('PV',pg_temp.today()));
SELECT pg_temp.p('A3 accepted, then withdrawn', pg_temp.pledge('PV',pg_temp.today()-3,pg_temp.today()-3)||'; '||pg_temp.accept('PV',pg_temp.today())||format('; INSERT INTO public.agency_pledge_events (tenant_id,agency_pledge_id,event,event_on,reason,recorded_by) VALUES (%L,%L,''withdrawn'',%L,''x'',%L)',pg_temp.u('a1'),pg_temp.id('PV'),pg_temp.today(),pg_temp.u('b1')));
SELECT pg_temp.p('A4 upsert', pg_temp.accept('P1',pg_temp.today())||' ON CONFLICT (agency_pledge_id) DO UPDATE SET reason=''y''');
RESET ROLE;
DO $d$ DECLARE f text := pg_get_functiondef('public.enforce_disconnect_rules_cited()'::regprocedure); BEGIN IF position($m$v_first - v_since <$m$ in f)=0 THEN RAISE EXCEPTION 'NOMATCH'; END IF; EXECUTE replace(f,$m$v_first - v_since <$m$,$m$greatest(v_first - v_gone, v_first - (SELECT CASE WHEN (min(c.sent_at) AT TIME ZONE 'UTC')::time < '10:00' THEN 1 ELSE 0 END FROM public.collections_decision_notices x JOIN public.communications c ON c.id = x.communication_id WHERE x.decision_id = NEW.id AND x.service_type = v_service AND x.step_id = s ->> 'id') - v_since) <$m$); END $d$;
DO $d$ DECLARE f text := pg_get_functiondef('public.disconnect_tariff_close_floor(uuid)'::regprocedure); BEGIN IF position($m$(SELECT max((n.sent_at AT TIME ZONE 'UTC')::date)$m$ in f)=0 THEN RAISE EXCEPTION 'NOMATCH'; END IF; EXECUTE replace(f,$m$(SELECT max((n.sent_at AT TIME ZONE 'UTC')::date)$m$,$m$(SELECT max((n.sent_at AT TIME ZONE 'UTC')::date - CASE WHEN (n.sent_at AT TIME ZONE 'UTC')::time < '10:00' THEN 1 ELSE 0 END)$m$); END $d$;
SET ROLE tally_app;
SELECT pg_temp.p('FIX K1 7pm/7pm 2 days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '1 hour',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('FIX K5 7pm/7pm 3 days', pg_temp.pair(date_trunc('day',now())-interval '16 days'+interval '1 hour',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('FIX K6 7pm then noon, 3 local days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '1 hour',date_trunc('day',now())-interval '13 days'+interval '18 hours'));
SELECT pg_temp.p('FIX F1 evening D-1, closed from D', pg_temp.fl(date_trunc('day',now())-interval '3 days'+interval '1 hour', pg_temp.today()-3));
SELECT pg_temp.p('FIX F3 noon D, closed from D', pg_temp.fl(date_trunc('day',now())-interval '3 days'+interval '18 hours', pg_temp.today()-3));
RESET ROLE; ROLLBACK;
```

The planted faults: `pg_get_functiondef()` with one clause edited, created right after the battery's `BEGIN;`, then the whole battery. The clauses are named under question 5.
