# v5.4.2-37 r5: review by Opus

**Verdict: not yet.** Nothing blocking. Three should-fix items: one join in a function body, one sentence in the Texas law row's note, and checks for clauses no check covers. If they are fixed as described, I would not ask for another full round. The sentence (S2) is the only one that is costly to add after the mirror.

The brief's md5 and all 36 in its tables match. I worked on `rv37opus` and `rv37opusr`, both now dropped. I opened no r5 file of another reviewer. This file is my only write in the repo.

## Blocking

None.

## Should fix

### S1. An agency's returned payment is missed when the bill it was meant for has since been corrected (executed)

[R2o] counts a payment meant for one bill only where that bill is the notice's, the one around it, or one inside it. It compares bill ids. When a bill is voided and rebilled, the correction has a new id (`replaces_invoice_id` points back), and `payments.restricted_to_invoice_id` is write-once, so the payment still names the old bill.

```
bill 7a voided; 7b is its correction (replaces 7a), sent; notice about 7b 12 days ago; cut-off on it
R0 no returned payment                                     => ACCEPTED
R1 agency payment meant for 7b, returned today             => 23514 [R2o]
R2 agency payment meant for 7a, returned today             => ACCEPTED     (wrong)
R3 agency payment meant for no bill, returned today        => 23514 [R2o]
```
The 7a to 7b step was set up as the owner; the payment, its ledger rows and its `nsf` status were written by `tally_app` with every guard on.

This is the same debt, so it is not "a payment meant for another bill", the reading the plan puts to Kyle. The customer whose bill was corrected is cut off with no fresh notice. The case is reachable: an `operator_override` application may put a restricted payment on the correction (by source), and the notice has to be about the correction, since [R2l] kills one about the voided bill.

**Fix (executed for the notice's own bill):** compare families: `public.invoice_lineage_root(b.id) = public.invoice_lineage_root(n.invoice_id)` in place of `b.id = n.invoice_id`. R2 is then refused, R0 is still accepted, and the battery passes every check up to H5, which pins the function's text. The bill around the notice's, and the bills inside it, need the same comparison (predicted). Add R0 and R2 as checks. It is a function body, so not costly later.

### S2. The law row's note does not say what a short pledge does when it is neither made up nor accepted (by reading; the note is fixed at the mirror)

r5 settles which money each end belongs to. One case can still be read two ways. Example: $100 owed, a $30 pledge received on the 5th, the billing period ends on the 15th. The customer has not paid the other $70 and no operator has accepted the pledge. May the utility cut off on the 10th?

- **The note says no:** "A pledge protects the amount pledged to the later of [the two ends]; what it does not cover, to the end of the billing period." Nothing limits this to a pledge that counts.
- **The term says yes:** `short_pledge: when_made_up_or_accepted`, and Kyle's third point: "A short pledge doesn't protect on its own."

The comment on `agency_pledge_acceptances` leans the second way ("It lets the pledge protect the amount pledged"), but then leaves "what a short one does without this" to the core, "by the rule's short_pledge". The table comment on `disconnect_rules` has the same gap.

**Fix:** one sentence in the law row's `source_note`, repeated in the table comment: "A short pledge protects nothing, not even to the end of the billing period, until the customer pays the rest or the utility accepts it." If that is not what Kyle meant, it belongs with the two readings already going to him, because his first point can be read the other way. `rule_row_seed` refuses a changed row, so the note is cheap now and not later. Table comments can change at any time.

One smaller point for the table comment only: it says of every state that the uncovered amount is protected to the end of the billing period. For a law that says `pay_by_date`, with a pay-by date before the period's end, the uncovered amount would be protected longer than the pledged one. Saying "in Texas" there, or "never longer than the amount pledged", avoids it. No row uses that value today.

### S3. Eleven clauses of the changed code have no behavior check (executed)

I planted twelve faults by hand, each on a fresh copy of the function, and ran the whole battery. One was caught by a behavior check (the line restriction not read: D2p32). The other eleven were caught only by H5, which compares the function's text and says nothing about what it does.

| Clause changed | What the fault would do |
|---|---|
| **[R2o] the ledger return's time against the notice's (`l.created_at >= n.sent_at`) dropped** | an agency return from last year spends every later notice, for good |
| **[R2o] only `nsf` rows count: any reversal counts** | the utility's own correction of a posted payment spends the notice |
| **[R2o] a return undone in part: taken as undone** | half a payment still returned leaves the old notice good |
| [R2o] a fee-only bill inside the notice's bill | its returned payment is missed |
| [R2o] a `general` line | its returned payment is missed |
| [R2l] a voided bill with no day of issue beside a fee's | the fee's notice is refused |
| [R2l] an issued bill with no day of issue beside a fee's | not counted |
| [R2l] a gas bill issued since the notice, beside a fee's | the fee's notice is refused |
| [R2k] a step's first sending: the latest taken | with two sendings for a step, the days are counted from the wrong one |
| Close floor: a notice brought over counts | a rule is held open by it |
| Close floor: the day before the rule began | the floor falls before the rule's first day |

The first three matter most. D2p17 is labelled "nor one returned before the notice went out", but it tests only the status path: its payment has no ledger rows. M179 is caught by D2p17 for the same reason, so it does not test the time either. My probes show the code itself is right in all three (A2, A4 and A5 below); what is missing is the check.

## Notes

- **N1 (executed, A5 and A6).** The two halves of [R2o] can disagree about when a payment came back. Returned on the ledger 40 days ago, notice sent 12 days ago, payment still `posted`: accepted, rightly. The same with the status moved to `nsf` today: refused, though the notice went out knowing of the return. The status half reads the day the status was moved. It is protective, a new notice mends it, and both rows are normally written together. Reading the status half only where the payment has no `nsf` row on the ledger would close it.
- **N2 (executed, A1).** A payment that has ended as `nsf` cannot have its return undone (23001, from -23). So "a return since undone does not count" holds only while the payment is still `posted`. That is consistent, and worth a line in the contracts.
- **N3 (executed, G1).** [R2o] and [R2l] treat a fee's bill differently. Beside a gas bill inside the same consolidated bill, a fee's bill does not keep the gas notice alive, but a returned payment meant for it spends that notice. Protective.
- **N4 (executed, A4).** A bank return typed `adjustment` while the payment stays `posted` is not seen. The plan's contract line (an agency's money taken back by any bank is recorded as `nsf`) covers it, and [R2o] depends on that line.
- **N5 (by reading).** A return being recorded while a cut-off is decided is not serialized; the decision may miss it. Fable noted this in r4. I found no line for it in the header's limits; one would help.
- **N6 (executed, K5).** The honest pair just after midnight in the East is refused, as L1 now says. I agree with leaving it: a new second notice mends it, and the alternative loosens the nightly batch.

## The brief's questions

1. **Is every r4 finding answered?** Rows 1 to 7: yes, all hold when run. Row 8 (the pledge's meaning): all but the case in S2. Row 9 (untested clauses): the ones named in r4, yes; the new code brought new ones (S3).
2. **Did r5 loosen anything, or refuse an honest act?** I found nothing r4 had right that r5 lost. The honest refusals left are N1, N3 and N6; all three mend with a new notice.
3. **A path around a changed rule?** S1. N4 is one only if the contract line is broken.
4. **The tests.** S3. D2p17 is weaker than its label since r5 added the ledger path.
5. **Costly after the mirror?** Only the law row's note (S2). The renamed pledge value is right, and the comparison with the law works with it (F1b and F2k pass).

**The calls to check in particular**
- *The days between two steps:* right. Two evenings two days apart, noon then the next evening, and 09:59 then 00:05 UTC are all refused at a 3-day wait; noon and then an evening three UTC days later is accepted. That last pair is two local days apart, and L1's use of UTC dates allows it.
- *The close floor:* right. After an evening's sending the rule closes on its last day and no earlier; after a noon sending it does not.
- *Drafts and bills with no day of issue:* `disconnect_services` and [R2l] now agree in each case I ran (a draft, a discarded draft, an issued bill with no day).
- *The two readings for Kyle:* fairly put. S1 is not covered by the second one.

## Reproduced

| Run | Result |
|---|---|
| Strict apply on two clones | clean |
| battery-37, default and generic plans | 355 checks pass, both |
| races disconnect-37 | every leg passes |
| terms-37.py | 0 failures |
| batteries 19, 24, 26, 33, 34 as ported | 172, 355, 428, 249, 273 pass |
| Schemas and seed embedded in the patch; the yaml's sha256 | match |
| ported races of -24, -26, -34; mutations-37.py; ci.sh | not run |

Batteries 24 and 26 each failed once with a deadlock (40P01) while I ran another battery beside them on the same clone. Run alone, both pass.

## Probe SQL

Each block below runs inside battery-37's own transaction: its lines 1 to 1321, then the block, which ends in ROLLBACK. `p()` runs a statement, reports, and undoes it.

The first block is S1:

```sql
RESET ROLE;
CREATE FUNCTION pg_temp.p(p_label text, p_sql text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE p_sql; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RAISE NOTICE 'OPUS % => ACCEPTED', p_label;
  WHEN OTHERS THEN RAISE NOTICE 'OPUS % => % %', p_label, SQLSTATE, left(SQLERRM, 300); END;
END $$;
CREATE FUNCTION pg_temp.lg(p_new text, p_under text, p_amt numeric, p_type text) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, %L, 'opus', %s, 'payment', %L, %L, 'opus')$q$, pg_temp.id(p_new), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), p_type, p_amt, pg_temp.id('PC'), pg_temp.id(p_under)) $f$;
-- backdate the ledger rows of the payment (owner), days ago
CREATE FUNCTION pg_temp.oldl(p_days int) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format($q$RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.account_ledger DISABLE TRIGGER USER; UPDATE public.account_ledger SET created_at = now() - interval '%s days' WHERE reference_id = %L; ALTER TABLE public.account_ledger ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app$q$, p_days, pg_temp.id('PC')) $f$;
CREATE FUNCTION pg_temp.nsfst(p_cause text) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format('UPDATE public.payments SET status = ''nsf'', nsf_date = %L, status_cause_id = %L WHERE id = %L', pg_temp.today(), pg_temp.id(p_cause), pg_temp.id('PC')) $f$;
-- replaces(): bill 07, standing alone at d1 for gas, is the corrected copy of 01 or not
CREATE FUNCTION pg_temp.own(p_sql text) RETURNS text LANGUAGE sql AS $$ SELECT 'RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; '||p_sql||'; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app' $$;
CREATE FUNCTION pg_temp.rebill(p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, ''B37-I7a'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('7a'), pg_temp.u('c1'), pg_temp.u('d5')),
    format('SELECT pg_temp.bill(%L, %L, ''B37-I7b'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('7b'), pg_temp.u('c1'), pg_temp.u('d5')),
    pg_temp.own(format('UPDATE public.invoices SET status=''void'', first_issued_at=now()-interval ''100 days'' WHERE id=%L; UPDATE public.invoices SET status=''sent'', invoice_type=''correction'', replaces_invoice_id=%L, first_issued_at=now()-interval ''40 days'' WHERE id=%L', pg_temp.u('7a'), pg_temp.u('7a'), pg_temp.u('7b'))),
    pg_temp.chk(pg_temp.dec('DY', 'notice', 'c1', 'd5', pg_temp.today() - 20, '7b') || '; ' || pg_temp.cite('DY', pg_temp.law('municipal'), pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DY'', interval ''15 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NY', 'c1', 'disconnection_notice', 'mail', '7b', 'd5', 'DY', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NY', pg_temp.today())), p_more, replace(pg_temp.cutk(), pg_temp.id('NK')::text, pg_temp.id('NY')::text))
$f$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app; SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.p('R0 rebilled bill, no return', pg_temp.rebill(NULL));
SELECT pg_temp.p('R1 return, payment restricted to the corrected bill', pg_temp.rebill(pg_temp.cash(20,'nsf','7b')));
SELECT pg_temp.p('R2 return, payment restricted to the bill it corrects', pg_temp.rebill(pg_temp.cash(20,'nsf','7a')));
SELECT pg_temp.p('R3 return, unrestricted', pg_temp.rebill(pg_temp.cash(20,'nsf')));
RESET ROLE;
ROLLBACK;
```

The second block is the rest (its R lines use a bill code already taken; the block above replaces them):

```sql
RESET ROLE;
CREATE FUNCTION pg_temp.p(p_label text, p_sql text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  BEGIN EXECUTE p_sql; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RAISE NOTICE 'OPUS % => ACCEPTED', p_label;
  WHEN OTHERS THEN RAISE NOTICE 'OPUS % => % %', p_label, SQLSTATE, left(SQLERRM, 300); END;
END $$;
CREATE FUNCTION pg_temp.lg(p_new text, p_under text, p_amt numeric, p_type text) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format($q$INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
    VALUES (%L, %L, %L, %L, %L, 'opus', %s, 'payment', %L, %L, 'opus')$q$, pg_temp.id(p_new), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), p_type, p_amt, pg_temp.id('PC'), pg_temp.id(p_under)) $f$;
-- backdate the ledger rows of the payment (owner), days ago
CREATE FUNCTION pg_temp.oldl(p_days int) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format($q$RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.account_ledger DISABLE TRIGGER USER; UPDATE public.account_ledger SET created_at = now() - interval '%s days' WHERE reference_id = %L; ALTER TABLE public.account_ledger ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app$q$, p_days, pg_temp.id('PC')) $f$;
CREATE FUNCTION pg_temp.nsfst(p_cause text) RETURNS text LANGUAGE sql STABLE AS $f$
 SELECT format('UPDATE public.payments SET status = ''nsf'', nsf_date = %L, status_cause_id = %L WHERE id = %L', pg_temp.today(), pg_temp.id(p_cause), pg_temp.id('PC')) $f$;
-- replaces(): bill 07, standing alone at d1 for gas, is the corrected copy of 01 or not
CREATE FUNCTION pg_temp.own(p_sql text) RETURNS text LANGUAGE sql AS $$ SELECT 'RESET ROLE; SET LOCAL session_replication_role = replica; ALTER TABLE public.invoices DISABLE TRIGGER USER; '||p_sql||'; ALTER TABLE public.invoices ENABLE TRIGGER USER; SET LOCAL session_replication_role = origin; SET LOCAL ROLE tally_app' $$;
CREATE FUNCTION pg_temp.rebill(p_more text) RETURNS text LANGUAGE sql STABLE AS $f$
  SELECT concat_ws('; ', 'RESET ROLE', format('SELECT pg_temp.bill(%L, %L, ''B37-I7'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('07'), pg_temp.u('c1'), pg_temp.u('d5')),
    format('SELECT pg_temp.bill(%L, %L, ''B37-I8'', %L, %L, false)', pg_temp.u('a1'), pg_temp.u('08'), pg_temp.u('c1'), pg_temp.u('d5')),
    pg_temp.own(format('UPDATE public.invoices SET status=''void'', first_issued_at=now()-interval ''100 days'' WHERE id=%L; UPDATE public.invoices SET status=''sent'', invoice_type=''correction'', replaces_invoice_id=%L, first_issued_at=now()-interval ''40 days'' WHERE id=%L', pg_temp.u('07'), pg_temp.u('07'), pg_temp.u('08'))),
    pg_temp.chk(pg_temp.dec('DY', 'notice', 'c1', 'd5', pg_temp.today() - 20, '08') || '; ' || pg_temp.cite('DY', pg_temp.law('municipal'), pg_temp.id('TA'))),
    'RESET ROLE; SELECT pg_temp.backdate_dec(''DY'', interval ''15 days''); SET LOCAL ROLE tally_app',
    pg_temp.chk(pg_temp.com('NY', 'c1', 'disconnection_notice', 'mail', '08', 'd5', 'DY', 'VAen', p_sent => now() - interval '12 days') || '; ' || pg_temp.fact('NY', pg_temp.today())), p_more, replace(pg_temp.cutk(), pg_temp.id('NK')::text, pg_temp.id('NY')::text))
$f$;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA pg_temp TO tally_app; SET ROLE tally_app; SELECT pg_temp.as_user('b1');
SELECT pg_temp.p('A0 full return, status nsf', pg_temp.cash(20,'nsf')||'; '||pg_temp.cut('N1'));
SELECT pg_temp.p('A1 return undone, payment ended nsf: undo then cut', concat_ws('; ',pg_temp.cash(20,'nsf'),pg_temp.lg('U1','PCR',-20,'adjustment'),pg_temp.cut('N1')));
SELECT pg_temp.p('A2 half of a return undone', concat_ws('; ',pg_temp.cash(20),pg_temp.lg('U1','PCR',-10,'adjustment'),pg_temp.cut('N1')));
SELECT pg_temp.p('A3 undone, then returned again under the undo', concat_ws('; ',pg_temp.cash(20),pg_temp.lg('U1','PCR',-20,'adjustment'),pg_temp.lg('U2','U1',20,'nsf'),pg_temp.cut('N1')));
SELECT pg_temp.p('A3b undone, undo undone as adjustment', concat_ws('; ',pg_temp.cash(20),pg_temp.lg('U1','PCR',-20,'adjustment'),pg_temp.lg('U2','U1',20,'adjustment'),pg_temp.cut('N1')));
SELECT pg_temp.p('A4 return typed adjustment, still posted', concat_ws('; ',pg_temp.cash(0),pg_temp.lg('U1','PCL',20,'adjustment'),pg_temp.cut('N1')));
SELECT pg_temp.p('A5 returned on the ledger 40 days ago, notice since, still posted', concat_ws('; ',pg_temp.cash(20),pg_temp.oldl(40),pg_temp.cut('N1')));
SELECT pg_temp.p('A6 same, status set to nsf today', concat_ws('; ',pg_temp.cash(20),pg_temp.oldl(40),pg_temp.nsfst('PCR'),pg_temp.cut('N1')));
SELECT pg_temp.p('A7 utility corrects a misposting (adjustment), then bank return under other part', concat_ws('; ',pg_temp.cash(0),pg_temp.lg('U1','PCL',5,'adjustment'),pg_temp.lg('U2','PCL',15,'nsf'),pg_temp.cut('N1')));
SELECT pg_temp.p('R0 rebilled bill, no return', pg_temp.rebill(NULL));
SELECT pg_temp.p('R1 return, payment restricted to the corrected bill', pg_temp.rebill(pg_temp.cash(20,'nsf','08')));
SELECT pg_temp.p('R2 return, payment restricted to the bill it corrects', pg_temp.rebill(pg_temp.cash(20,'nsf','07')));
SELECT pg_temp.p('R3 return, unrestricted', pg_temp.rebill(pg_temp.cash(20,'nsf')));
SELECT pg_temp.p('G1 return for a fee bill beside a gas bill inside the notice''s', pg_temp.cons('sent',concat_ws('; ',pg_temp.kid('07','d5','general','sent'),pg_temp.bounced('1 day',p_bill=>'07'),pg_temp.cutk())));
SELECT pg_temp.p('G2 return for a gas bill beside the notice''s 05, same premises', pg_temp.inner5(concat_ws('; ',pg_temp.kid('07','d5','gas','sent'),pg_temp.bounced('1 day',p_bill=>'07'))));
SELECT pg_temp.p('G3 return for a gas bill issued inside it after the notice', pg_temp.cons('sent',concat_ws('; ',pg_temp.kid('07','d5','gas','sent','2 days'),pg_temp.bounced('1 day',p_bill=>'07'),pg_temp.cutk())));
-- drafts
SELECT pg_temp.p('V1 fee + gas draft: services', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','draft'),pg_temp.svc('{gas,water}'))));
SELECT pg_temp.p('V2 fee + discarded gas draft: the cut', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','void',NULL),pg_temp.cutk())));
SELECT pg_temp.p('V3 fee + gas with no day of issue, sent: cut', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','sent',NULL),pg_temp.own(format('UPDATE public.invoices SET first_issued_at=NULL WHERE id=%L',pg_temp.u('07'))),pg_temp.cutk())));
SELECT pg_temp.p('V4 same: services', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','sent',NULL),pg_temp.own(format('UPDATE public.invoices SET first_issued_at=NULL WHERE id=%L',pg_temp.u('07'))),pg_temp.svc('{gas}'))));
SELECT pg_temp.p('V5 fee + gas issued since the notice: cut', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','sent','2 days'),pg_temp.cutk())));
SELECT pg_temp.p('V6 fee, gas paid: services gas', pg_temp.cons('sent',concat_ws('; ',pg_temp.line('05','general'),pg_temp.kid('07','d5','gas','paid'),pg_temp.svc('{gas}'))));
SELECT pg_temp.p('V7 a draft gas bill alone beside void issued', pg_temp.cons('void',concat_ws('; ',pg_temp.kid('07','d5','gas','draft'),pg_temp.svc(NULL))));
-- steps
SELECT pg_temp.p('K1 7pm/7pm 2 days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '1 hour',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('K2 noon then evening, 2 local days (UTC 3)', pg_temp.pair(date_trunc('day',now())-interval '16 days'+interval '18 hours',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('K3 noon then evening, 1 local day (UTC 2)', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '18 hours',date_trunc('day',now())-interval '13 days'+interval '1 hour'));
SELECT pg_temp.p('K4 9:59 UTC then 0:05 UTC, 2 UTC days', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '9 hours 59 min',date_trunc('day',now())-interval '13 days'+interval '5 min'));
SELECT pg_temp.p('K5 9pm then 12:30am ET +3 local: UTC 2 days apart', pg_temp.pair(date_trunc('day',now())-interval '15 days'+interval '2 hours',date_trunc('day',now())-interval '13 days'+interval '5 hours 30 min'));
-- floor
SELECT pg_temp.p('F1 evening of the last day, closed there', pg_temp.floored(date_trunc('day',now())-interval '3 days'+interval '1 hour', pg_temp.today()-3));
SELECT pg_temp.p('F2 same, closed a day before', pg_temp.floored(date_trunc('day',now())-interval '3 days'+interval '1 hour', pg_temp.today()-4));
SELECT pg_temp.p('F3 noon, closed that day', pg_temp.floored(date_trunc('day',now())-interval '3 days'+interval '18 hours', pg_temp.today()-3));
RESET ROLE;
ROLLBACK;
```

The planted faults: `pg_get_functiondef()` with one clause edited, created right after the battery's `BEGIN;`, then the whole battery. The edits:

```python
M=[("ledger return time dropped",C,"AND l.created_at >= n.sent_at\n","\n"),
("a fee's line restricted no longer counts",C,"l.service_type IN (v_service, 'general')","l.service_type IN (v_service)"),
("line restriction not read at all",C,"l.id = p.restricted_to_line_item_id AND l.service_type IN (v_service, 'general')","l.id = p.restricted_to_line_item_id"),
("nsf type not asked (any reversal)",C,"AND l.transaction_type = 'nsf' AND l.created_at","AND l.created_at"),
("undone in part counts as undone",C,"WHERE u.id = ANY (public.ledger_tree_ids(l.id))), 0) > 0","WHERE u.id = ANY (public.ledger_tree_ids(l.id))), 0) >= l.amount"),
("floor: loaded notices count",F,"AND n.copies_communication_id IS NULL AND NOT n.is_load","AND n.copies_communication_id IS NULL"),
("floor: before effective_from",F,"max(greatest(d.earliest, t.effective_from))","max(d.earliest)"),
("fee clause: void loaded gas bill with no day counts",C,"CASE WHEN o.status <> 'void' AND public.is_invoice_issued(o.status) THEN","CASE WHEN public.is_invoice_issued(o.status) THEN"),
("fee clause: issued with no day not counted",C,"coalesce(o.first_issued_at, CASE WHEN o.status <> 'void' AND public.is_invoice_issued(o.status) THEN '-infinity'::timestamptz END) <= n.sent_at","o.first_issued_at <= n.sent_at"),
("fee clause: gas issued since counts",C,"AND coalesce(o.first_issued_at, CASE WHEN o.status <> 'void' AND public.is_invoice_issued(o.status) THEN '-infinity'::timestamptz END) <= n.sent_at","AND (o.first_issued_at IS NOT NULL OR (o.status <> 'void' AND public.is_invoice_issued(o.status)))"),
("a step's first sending: latest taken",C,"v_begun := least(v_begun,","v_begun := greatest(v_begun,"),
]
("a fee-only bill inside no longer counts",C,"OR NOT EXISTS (SELECT 1 FROM public.invoice_line_items l WHERE l.invoice_id = b.id AND l.service_type <> 'general'))))))","OR false)))))")
```
