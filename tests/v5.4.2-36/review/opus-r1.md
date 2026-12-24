# Opus review — v5.4.2-36 r1 (2026-12-24)

**Verdict: not yet.** Nothing blocks. The bill-cancelling fix (part 1) is right and complete: I found no other path where tally_void, tally_seal, tally_close or tally_dispute can be refused. Part 2 closes the gap for one shape only. Two neighbouring shapes still lose a customer's extra ten days, and the function's catalogue comment says they do not. Both were wrong under -35 as well, so neither is a regression. They are worth fixing now because it is the same line, and `tu.sql` is append-only.

Frozen md5s matched before I started and at the end (patch 3e673582…, battery 4f86d36e…).

## Blocking

None.

## Should fix

### S1. The second copy of a bill that never went out still loses the delay

The new day is `least(original's date, day THIS bill went out)`. It is not the day the first bill of the chain went out. With a chain of never-sent original, then sent copy, then second copy, the second copy is measured by its own sending day. If the delay ended between the two copies, the first copy has the delay and the second loses it.

Measured on the patched clone (today = December 24; a standing request asked and proved on December 15, ended December 22):

| Bill | Dated | First sent | Day counted | Due date read |
|---|---|---|---|---|
| 29, original | Dec 27 | never | | |
| 2a, copy of 29 | Dec 27 | Dec 21 | Dec 21 | **January 21** |
| 2b, copy of 2a | Dec 27 | Dec 23 | Dec 23 | **January 11** |

Control: the same chain with no never-sent bill in front (2a is itself the original). 2b then counts from December 21 and reads **January 21**. So the cancelled bill nobody received still costs the customer ten days, which is the defect part 2 was written to remove. The late fee could be charged ten days early.

The comments are wrong for this case. The code says "no later than the day the later bill went out", and the catalogue comment says "the day the bill that replaced it went out". The bill that replaced 29 is 2a (December 21), but 2b is counted from December 23. L6 as reworded does not cover it either: no original "first went out after the delay ended".

### S2. The bill named in the request is not given the same rule

`named` is still `least(qr.invoice_date, qr.first_issued_at)`. Where the request names a copy of a never-sent bill, `named` is the date on the bill nobody received, with no upper limit. The bill's own day (`root`) is now limited, so the two sides no longer use one meaning of issued, which the comment just above says they do ("One meaning of issued on both sides (r4)"). The catalogue comment also says "Every issue day here, the named bill's too, is the bill's date, or the UTC day it first went out where it was dated ahead".

Measured on the patched clone: copy 2a, dated and sent December 14, of bill 29 (never sent, dated December 22). Bill 2c is dated and sent December 18. On December 20 the customer asks on 2a for that bill and every later one, and proof is accepted.

- 2c gets no delay: it reads **January 2**. The function returns NULL, although 2c went out four days after the bill named.
- Control, with 2a an ordinary bill of the same dates: 2c reads **January 12**.

### A fix that covers both

Use the earliest `first_issued_at` in the chain, from the bill back to its original, wherever the original itself was never sent:

- `root`: `least(ir.invoice_date, day of coalesce(s.root_at, <earliest first_issued_at from i up to its root>, s.own_at))`
- `named`: `least(qr.invoice_date, day of coalesce(qr.first_issued_at, <earliest first_issued_at from q.invoice_id up to its root>))`

I tried this with a small recursive read of `replaces_invoice_id`. S1's 2b then reads January 21, S2's 2c reads January 12, and both controls and N1 are unchanged. With the fingerprint updated, the whole patch applies and batteries 35 (317) and 36 (16) pass. That is evidence it is workable, not a review of it. It needs a check and a break for each case. If you prefer to leave either case, state it as a limit and correct the two comments.

### Steps for S1, S2 and N1

Take `battery-36-frozen-r1.sql` up to (not including) the line `A the dry-run guards still refuse`, then append the following and run it as `tally` on a clone with -36:

```sql
CREATE FUNCTION pg_temp.show(p text) RETURNS text LANGUAGE sql AS $$
 SELECT string_agg(format('%s: bill_day=%s due_as_read=%s printed_due=%s date=%s sent=%s', x, public.due_date_delay_bill_day(pg_temp.id('QE'), pg_temp.u(x)), public.invoice_due_date_as_of(pg_temp.u(x), now()), i.due_date, i.invoice_date, (i.first_issued_at at time zone 'UTC')::date), E'\n') FROM unnest(string_to_array(p,',')) x JOIN public.invoices i ON i.id=pg_temp.u(x) $$;
CREATE FUNCTION pg_temp.run(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
CREATE FUNCTION pg_temp.recopy(p_id text, p_orig text, p_date date, p_due date, p_sent timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
 SELECT 'SET CONSTRAINTS ALL DEFERRED; '||format($q$INSERT INTO public.account_ledger (tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id) VALUES (%5$L, %6$L, CURRENT_DATE, 'charge','x',100,'invoice',%2$L); SELECT pg_temp.as_user('b1'); SELECT public.void_invoice(%2$L, %7$L, 'wrong_read','r',true);
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
         SELECT %1$L, tenant_id, 'B36-copy2', customer_id, location_id, 'duplicate', id, %3$L, billing_period, period_start, period_end, %4$L, 100 FROM public.invoices WHERE id = %2$L;
       INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%5$L, %1$L, 0, 'gas', 'base_charge', 'gas service', 100, 100, 'regulated');
       SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = 'pending' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE$q$, pg_temp.u(p_id), pg_temp.u(p_orig), p_date, p_due, pg_temp.u('a1'), pg_temp.u('c5'), pg_temp.u('b1'))||'; '||pg_temp.issued(p_id,p_sent) $$;
\echo -- X1 chain: orig 29 (never sent, dated today+3) > copy 2a (sent 3 days ago) > second copy 2b (sent yesterday); delay ended 2 days ago
SAVEPOINT s;
SELECT pg_temp.run(pg_temp.standing()||'; '||pg_temp.copyof('2a','29',pg_temp.today()+3,pg_temp.today()+18,pg_temp.today()+3,pg_temp.today()+18,now()-interval '3 days'));
SELECT pg_temp.run(pg_temp.rev('QE','ended',pg_temp.today()-2,now()-interval '2 days'));
SELECT pg_temp.show('28,2a');
SELECT pg_temp.run(pg_temp.recopy('2b','2a',pg_temp.today()+3,pg_temp.today()+18,now()-interval '1 day'));
SELECT pg_temp.show('28,2a,2b');
ROLLBACK TO s;
\echo -- X3 named side: copy 2a (sent 10d ago) of 29 (never sent, dated today-2); bill 2c dated+sent 6d ago; standing request on 2a made 4d ago
SELECT pg_temp.run(pg_temp.copyof('2a','29',pg_temp.today()-10,pg_temp.today()+5,pg_temp.today()-2,pg_temp.today()+13,now()-interval '10 days')||'; '||pg_temp.newbill('2c','c5','d6',pg_temp.today()-6,pg_temp.today()+9)||'; '||pg_temp.issued('2c',now()-interval '6 days'));
SELECT pg_temp.run(pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-4,now()-interval '4 days')||'; '||pg_temp.rev('QE','proof_accepted',pg_temp.today()-4,now()-interval '4 days'));
SELECT pg_temp.show('2a,2c');
ROLLBACK TO s;
\echo -- X5 lost: copy 2a (sent 14d ago, before the named bill 28 of 10d ago) of 29 never sent, dated today-5; request made 9d ago
SELECT pg_temp.run(pg_temp.standing()||'; '||pg_temp.copyof('2a','29',pg_temp.today()-14,pg_temp.today()+1,pg_temp.today()-5,pg_temp.today()+10,now()-interval '14 days'));
SELECT pg_temp.show('28,2a');
ROLLBACK;
```

## Notes

- **N1. Part 2 does take a delay away from some bills that had one under -35 (question 3), and the header does not say so.** The bill is a copy that went out *before* the bill named, of a never-sent original dated on or after it. Example (X5 above): 2a sent December 10, its original dated December 19 and never sent, the bill named sent December 14, the customer asked December 15. -35 read January 4; -36 reads December 25, the printed date. This follows the settled rule in L6 (a bill already sent when the one named went out is not a later bill), so I think the new answer is right. Add a sentence to the header.
- **N2. "Not with none" is not generally true (question 5).** The header, DECISION-LOG and the lesson say the void was refused with 3 billing runs but not with none. With none on record it was refused at the sixth ledger row once the empty table had been vacuumed or analysed (`VACUUM (FULL, ANALYZE) billing_runs`, or a plain VACUUM after that). It passes on a table never analysed. After a clean `VACUUM (FULL, ANALYZE)` and an ANALYZE: 0, 1 and 3 runs refused at row 6; 10, 30 and 100 passed. The same counts on a table with leftover empty pages (10 or more) all passed. The accurate statement is that it depends on the table's size and statistics, and few or no runs is the risky end. "From the sixth" is right.
- **N3. ci.sh's generic-plan list leaves out battery 23**, which cancels a bill through `void_invoice()` and fails on the unpatched schema under generic plans ("X3 the void reverses the 60 left of the charge"). Batteries 28, 29 and 30 call `assert_reference_version()` and are left out too, though they passed unpatched. So the header's "ci.sh now runs those that act as one of these roles that way each time" is not exact. Battery 23 took 250 s in my generic run on this loaded machine, so leaving it out may be deliberate; if so, say it.
- **N4. One timing check is sensitive to load.** Battery 22's R11d (one correction at depth 500 within a second) took 1.17 s once under generic plans with the machine loaded, then passed in two more generic runs and two ordinary ones. Not caused by this patch.

## The brief's questions

1. **The guards refuse the same things.** Old and new bodies ran side by side on scratch tables: 4 reference types (NULL and empty included) by 4 ids (real run, dry run, unknown, NULL), and 16 old/new lock pairs. As the superuser under both plan modes, and as tally_app of the same and of another utility: 0 differences in each, message and SQLSTATE included. `is_dry_run` is NOT NULL. Grants, settings and triggers are unchanged: comparing every public function, trigger and table grant between a patched and an unpatched clone, only the four functions differ (and one function's comment).
2. **No other path found.** See below.
3. **Bills whose original went out, or with no original: no change.** 960 date combinations by five bills, old function against new. Where the original was sent, 0 of 3,600 answers differ. Where it was not, only its copies change: earlier day in 132, no longer reached in 36, newly reached in 0. All 36 are N1's shape. S1 is the case where the change does not go far enough.
4. **Yes.** `build-invariant.py --check` passes, and the function text from the two databases differs in the one fingerprint line.
5. True except N2 and N3, and the comments under S1 and S2. "8 failed before" agrees with my run: 10, 11, 19, 20, 21, 23, 26 and 34, plus 35, which is newer than that count may cover.

### How question 2 was worked out

- **From the catalogue.** For each role I took every table and column it may write, every trigger those writes can fire (`UPDATE OF` columns included), and every function those triggers or the role's own functions call, following calls to the end. Then I listed each table the role may not read and each function it may not execute. I read the bodies of the trigger functions on that list.
- **tally_void.** Many names are reachable on paper (payments, credits, bill lines, snapshots, exceptions, meters), but each sits in a statement of its own behind an IF that a void does not pass. The table checks keep it so: a void's row is always `void_reversal`/`invoice_void`, and a `charge` row can never itself be a reversal (`account_ledger_reversal_types_only_check`), so the tree a void joins always starts at the bill's own charge and never at a payment or a late fee.
- **The four checks on bills that normally run at commit** can run as tally_void if a caller sets constraints immediate first. They return before reading anything when the new status is void. Executed.
- **tally_seal.** The version-table read in the rate-schedule guard is nested behind a status change, which that role cannot make; the dynamic one in the header guard likewise.
- **tally_close and tally_dispute.** Column grants cover every column read.
- **No other routes.** There are no event triggers or rules on these tables, no CHECK constraint calls a function, and the row-security helpers are SECURITY DEFINER.
- **By execution, as the role.** 216 direct ledger rows as tally_void (type, reference, sign, parent), each under both plan modes: 0 differ by plan on the patched clone; on the unpatched one the generic plan refused rows the custom plan took. The rows still refused both ways are ones `void_invoice()` never writes, such as a reversal under a payment.
- **By execution, `void_invoice()`.** 146 scenarios under both modes, all passed: 7 reasons, 5 bill statuses, constraints immediate before or after, as tally_app and as the owner, with a locked reading and two billed charges; also a charge partly or wholly adjusted, written off, or negative, and a held bill never issued.
- **Out of scope, clean.** The same catalogue sweep for tally_app and tally_core found no unreadable table behind any trigger they can fire. Functions with dynamic SQL are flagged by the sweep, not analysed, for those two roles.

## Executed, and only read

**Executed**, on clones rv36opus_a (patched, applied twice), _b (unpatched) and _c (the trial fix), all dropped:
- everything above marked measured or executed;
- all 23 plain batteries with generic plans forced on the patched clone: 22 passed first time, and battery 22 on rerun (N4);
- the same batteries on the unpatched clone;
- `assert_reference_version()` on a draft and an active rate schedule as tally_app, generic plan.

**Only read:** the trigger functions named above, `mutations-36.py`, the ci.sh change, AC-70 and L6. I did not run ci.sh, `mutations-36.py`, the race scripts, or batteries 15, 17 and 18. The close and dispute roles were exercised through batteries 22 and 25, not by scenarios of my own.

I did not open this round's other reviews. My shell's working directory was moved into `codex-r1-probes/out` partway through by the environment; I listed and read nothing there.
