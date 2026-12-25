# Opus review — v5.4.2-36 r2 (2026-12-24)

**Verdict: ready.** Nothing blocks. The rewritten function gives the right answer on every path I ran, through the real functions and as the app role as well as the owner. One sentence of the header is incomplete (S1). It changes no behaviour, and can be settled in the DECISION-LOG if the frozen bytes are to stay.

Frozen md5s matched before I started and at the end (patch 9dc9bd16…, battery 15069231…).

## Blocking

None.

## Should fix

### S1. The date on a never-sent bill also helps on the named side, and neither the header nor a test says so

The header says the new reading is "better in one way", and its consequence is a copy sent after the delay ended. The same rule has a second effect. Where the request names a copy, the early date on the never-sent bill moves the start of "every later bill" back. The request then reaches a different bill that went out *before* the bill named.

Measured (today = December 25 UTC), a standing request made December 24:

| | Bill named (2a) | Bill 2c, dated and sent December 17 |
|---|---|---|
| 2a is a copy sent December 23 of a bill dated December 13, never sent | sent December 23 | **reached** (day counted: December 17) |
| Control: 2a is an ordinary bill of the same dates | sent December 23 | not reached |

-35 answers the same, so this is not a regression, and it favours the customer. It matters because it sits beside Ryan's "go with no", which says a request does not reach a copy the customer had before the bill named went out. A reader would expect the same of 2c. The DECISION-LOG says that taking the early date away "was not put to Ryan", but does not mention this effect.

No behavioural check pins it. I removed the never-sent date from the named side (`least(qr.invoice_date, fq.day, …)` to `least(fq.day, …)`). Battery 36 passed every check up to H1 and battery 35 every check up to H9; both stopped only at the function's fingerprint.

Suggested: one sentence in the header (or the DECISION-LOG) and one check beside C11. Steps: block R3 of the script below.

## Notes

- **N1. "First" means first in the chain, not first in time; the two differ if a copy goes out while its original is only held.** The database lets the app role issue a copy of a bill that is held and not void, and then issue the original too. In that order the copy's due date moves after the customer has it. Measured: 2a, sent December 22, reads January 22; once the original also goes out on December 25, 2a reads January 12, because the delay ended December 23. -35 reads January 12 before and after, so nothing is worse than today. Two live bills for one charge is the real fault, and it is outside this patch: nothing requires the bill a copy replaces to be void. Steps: block R2.
- **N2. chains-36.sql is sound, within limits it does not state.** It compares bills with the chain's never-sent head removed, reads only the day, stops at three bills, and leaves out chains where nothing was sent. I covered all four (question 2) and found nothing.

## Round 1's findings

| Round 1 | Closed? |
|---|---|
| S1, the second copy loses the delay | Yes. Real path below: 2c reads January 18 (-35: January 8, as printed). C5, C6. |
| S2, the named side | Yes. C8, C9. |
| N1, a delay taken away | Yes. Decided by Ryan, in the header, C10. |
| N2, "not with none" | Yes, in the header, the lesson and the DECISION-LOG. |
| N3, battery 23 under generic plans | Yes. ci.sh lists 10, 11, 19–23, 25, 26, 34 and 35, which matches the header. |
| N4, battery 22's timing under load | Not the patch's; nothing to close. |

## The brief's questions

1. **No.** Where the original went out, 0 bills differ from -35 (20,000 chains of up to three bills, and 20,000 of up to seven).
2. **No bill is worse off.**
   - *Longer chains:* up to seven bills, 47,661 pairs, 12,716 with a never-sent original. 0 worse than the ordinary twin, 0 lost where the twin has a day.
   - *The due date itself:* `invoice_due_date_as_of` on 9,449 bills, with proof accepted and about 70% of requests ended. 0 earlier than the twin's, 73 later.
   - *Read before it is sent:* 726 bills in chains where nothing went out, 298 of them copies. 0 worse than the same bill alone.
   - *By reasoning:* each branch gives a day no later than the twin's as long as the bills of a chain go out in order, and `named` can only move earlier. This does not depend on the chain's length.
3. **It is one rule with two effects.** The header gives only the first (S1).
4. **No.** A chain cannot leave its utility: the foreign key is on `(replaces_invoice_id, tenant_id)`, and the row-security policy on bills is by utility only. So a caller sees the whole chain or none of it. Executed: the app role, the core role and the owner read the same day and due date for five bills. An operator of another utility, and a user id that names nobody, see no bill and get NULL.
5. **Yes, apart from S1.** The function's comments and its COMMENT match the code. `build-invariant.py --check` passes.

**The real path.** As tally_app under row security with generic plans forced: a bill dated December 28 is drafted, held and cancelled; its copy likewise; a second copy is issued, cancelled through `void_invoice()` (reversal -100.00) and replaced by a third. The owner then backdated the second copy's sending to December 22 and the delay's end to December 23, which no other role can do.

| Bill | Went out | Printed due | Read under -35 | Read under -36 |
|---|---|---|---|---|
| 2b | December 22 | January 12 | January 12 | **January 22** |
| 2c | December 25 | January 8 | January 8 | **January 18** |

The two never-sent bills write no ledger entry, as they should.

## Executed, and only read

**Executed**, on rv36r2opus_a (patched, applied twice) and rv36r2opus_b (-35), both dropped:
- battery 36: 23 passed, and 23 again under generic plans; battery 35: 317 passed;
- chains-36.sql with N = 20000, every "must be 0" is 0; my longer version of it;
- the script below on both clones;
- a comparison of every public function (body, comment, owner, grants), table grant and trigger between the clones: only the four functions the patch names differ.

**Only read:** the two guards, unchanged since round 1, where I tested them; mutations-36.py; ci.sh; the DECISION-LOG entry and the lesson. I did not run ci.sh, mutations-36.py or the race scripts. I did not repeat round 1's sweep for other plan-dependent refusals.

I did not open this round's other reviews. The environment moved my shell into this review folder partway through; I read nothing there but my own files and the round-1 ones.

## Script (R1 the real path, R2 for N1, R3 for S1)

Take `battery-36-frozen-r2.sql` up to (not including) the line `A the dry-run guards still refuse`, append this, and run it as `tally`. On a -35 clone, remove the `plan_cache_mode` line, or the void is refused.

```sql
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;
CREATE FUNCTION pg_temp.show(p text) RETURNS text LANGUAGE sql AS $$
 SELECT coalesce(string_agg(format('%s day=%s due=%s printed=%s sent=%s st=%s', x, public.due_date_delay_bill_day(pg_temp.id('QE'), pg_temp.u(x)), public.invoice_due_date_as_of(pg_temp.u(x), now()), i.due_date, (i.first_issued_at at time zone 'UTC')::date, i.status), E'\n'),'(sees nothing)') FROM unnest(string_to_array(p,',')) x JOIN public.invoices i ON i.id=pg_temp.u(x) $$;
CREATE FUNCTION pg_temp.appbill(p_id text, p_repl text, p_date date, p_due date, p_issue boolean) RETURNS void LANGUAGE plpgsql AS $$ BEGIN
 INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
 VALUES (pg_temp.u(p_id), pg_temp.u('a1'), 'RP-'||p_id, pg_temp.u('c5'), pg_temp.u('d6'), CASE WHEN p_repl IS NULL THEN 'regular' ELSE 'duplicate' END, pg_temp.u(p_repl), p_date, '2026-12', DATE '2026-12-01', DATE '2026-12-20', p_due, 100);
 INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (pg_temp.u('a1'), pg_temp.u(p_id), 0,'gas','base_charge','g',100,100,'regulated');
 IF p_issue THEN PERFORM pg_temp.snap(pg_temp.u(p_id), DATE '2026-12-20', now()); UPDATE public.invoices SET status='pending' WHERE id=pg_temp.u(p_id); 
  INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id) VALUES (pg_temp.u('a1'), pg_temp.u('c5'), CURRENT_DATE,'charge','RP',100,'invoice',pg_temp.u(p_id)); END IF; END $$;
CREATE FUNCTION pg_temp.hold(p_id text) RETURNS void LANGUAGE sql AS $$ UPDATE public.invoices SET status='held', held_at=now(), held_by=pg_temp.u('b1'), hold_reason='x' WHERE id=pg_temp.u(p_id) $$;
CREATE FUNCTION pg_temp.v(p_id text) RETURNS jsonb LANGUAGE sql AS $$ SELECT public.void_invoice(pg_temp.u(p_id), pg_temp.u('b1'), 'wrong_read','r',true) $$;
CREATE FUNCTION pg_temp.go(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app, tally_core;
SELECT pg_temp.go(pg_temp.standing());
SET CONSTRAINTS ALL DEFERRED;
SAVEPOINT s0;
\echo ### R1 app role, all three bills through the real functions, generic plans, three never sent in a row
SET LOCAL plan_cache_mode=force_generic_plan;
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.appbill('29',NULL,pg_temp.today()+3,pg_temp.today()+18,false); SELECT pg_temp.hold('29'); SELECT pg_temp.v('29')->>'ledger_entry_id' AS never_charged;
SELECT pg_temp.appbill('2a','29',pg_temp.today()+3,pg_temp.today()+18,false);
SELECT pg_temp.show('2a') AS draft_copy;
SELECT pg_temp.hold('2a'); SELECT pg_temp.v('2a')->>'ledger_entry_id' AS never_charged2;
SELECT pg_temp.appbill('2b','2a',pg_temp.today()+3,pg_temp.today()+18,true); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
RESET ROLE; SELECT pg_temp.go(pg_temp.issued('2b',now()-interval '3 days')||';'||pg_temp.rev('QE','ended',pg_temp.today()-2,now()-interval '2 days')); SET ROLE tally_app;
SELECT pg_temp.v('2b')->>'reversal_amount' AS reversed;
SELECT pg_temp.appbill('2c','2b',pg_temp.today()-1,pg_temp.today()+14,true); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
SELECT pg_temp.show('28,29,2a,2b,2c') AS app;
RESET ROLE; SELECT pg_temp.show('28,29,2a,2b,2c') AS owner;
SET ROLE tally_core; SELECT pg_temp.show('28,29,2a,2b,2c') AS core; RESET ROLE;
SET ROLE tally_app; SELECT pg_temp.as_user('b2'); SELECT pg_temp.show('28,2c') AS other_utility, public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2c')) AS d;
SELECT set_config('app.user_id',gen_random_uuid()::text,true); SELECT pg_temp.show('28,2c') AS nobody, public.due_date_delay_bill_day(pg_temp.id('QE'),pg_temp.u('2c')) AS d; RESET ROLE;
ROLLBACK TO s0;
\echo ### R2 copy issued while the original is only held (not void); original then issued
SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.appbill('29',NULL,pg_temp.today()+3,pg_temp.today()+18,false); SELECT pg_temp.hold('29');
SELECT pg_temp.appbill('2a','29',pg_temp.today()+3,pg_temp.today()+18,true); SET CONSTRAINTS ALL IMMEDIATE; SET CONSTRAINTS ALL DEFERRED;
RESET ROLE; SELECT pg_temp.go(pg_temp.issued('2a',now()-interval '3 days')||';'||pg_temp.rev('QE','ended',pg_temp.today()-2,now()-interval '2 days'));
SET ROLE tally_app; SELECT pg_temp.show('2a') AS before_original_goes_out;
SELECT pg_temp.snap(pg_temp.u('29'), DATE '2026-12-20', now()); UPDATE public.invoices SET status='pending' WHERE id=pg_temp.u('29'); SET CONSTRAINTS ALL IMMEDIATE;
SELECT pg_temp.show('29,2a') AS after_original_goes_out; RESET ROLE;
ROLLBACK TO s0;
\echo ### R3 named side: request (made today-1) on copy 2a sent 2 days ago of 29 never sent dated 12 days ago; 2c dated+sent 8 days ago
SELECT pg_temp.go(pg_temp.copyof('2a','29',pg_temp.today()-2,pg_temp.today()+13,pg_temp.today()-12,pg_temp.today()+3,now()-interval '2 days')||';'||pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7)||';'||pg_temp.issued('2c',now()-interval '8 days'));
SELECT pg_temp.go(replace(pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-1,now()-interval '1 day'),pg_temp.id('QE')::text,pg_temp.id('QF')::text)||';'||pg_temp.rev('QF','proof_accepted',pg_temp.today()-1,now()-interval '1 day'));
SELECT public.due_date_delay_bill_day(pg_temp.id('QF'),pg_temp.u('2c')) AS day_2c_never_sent_in_front;
\echo ### R3 control: 2a an ordinary bill of the same dates
ROLLBACK TO s0;
SELECT pg_temp.go(pg_temp.newbill('2a','c5','d6',pg_temp.today()-2,pg_temp.today()+13)||';'||pg_temp.issued('2a',now()-interval '2 days')||';'||pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7)||';'||pg_temp.issued('2c',now()-interval '8 days'));
SELECT pg_temp.go(pg_temp.req('QF','c5','d6','2a','this_and_later',pg_temp.today()-1,now()-interval '1 day')||';'||pg_temp.rev('QF','proof_accepted',pg_temp.today()-1,now()-interval '1 day'));
SELECT coalesce(public.due_date_delay_bill_day(pg_temp.id('QF'),pg_temp.u('2c'))::text,'none') AS day_2c_control;
ROLLBACK;
```
