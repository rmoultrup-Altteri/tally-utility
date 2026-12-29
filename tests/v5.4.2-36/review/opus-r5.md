# Opus review — v5.4.2-36 r5 (2026-12-29)

**Verdict: ready.** Nothing blocks. Two things should be fixed or written down. Both are new in r5, and both need an unusual family of bills:

- **S1.** A bill the customer already holds can lose its extra time when a different bill goes out, if the customer's request named a credit memo.
- **S2.** The refusal past 64 levels reaches further than the header says. Sixty-five unsent drafts made by one utility stop the platform from closing the Texas law row that every utility uses.

Every ordinary path I built reads the right day and takes the right fee, as the owner, the application and the core. Round 4's findings are closed.

**The files.** The brief first had the two md5s swapped, so I stopped. The team lead confirmed the values and corrected the brief. Patch ec2b52f9… and battery c30ad4ff… matched at the start and at the end.

**Independence.** I opened none of this round's other reviews. I saw only the names of Codex's r5 files in listings.

"T+7" means 7 days after today (today = 2026-12-29 UTC); "-10d" means 10 days before it.

## Blocking

None.

## Should fix

### S1. A request that names a credit memo changes its starting day when the memo's bill goes out later

r5 rightly never picks a credit memo as the first bill. But a customer's request may name one: the request guard asks only for an issued bill with a sending date, a matching service and a matching premise. It does not look at the type.

Until a bill of that family goes out, the request counts from the memo. Once one does, it counts from that bill. Bills sent between the memo and the request then drop out, after the customer has been given the later date.

Steps: a memo is dated and sent -10d, naming bill A, which has not gone out. An ordinary bill B is dated and sent -8d, printed due T+7. On -6d the customer asks for extra time on "this and every later bill", naming the memo. On -1d a bill of A's family goes out.

| Due date of bill B | -35 | r4 | r5 |
|---|---|---|---|
| A held, dated -1d: before A goes out | T+7 | T+17 | T+17 |
| … after A goes out | T+7 | T+17 | **T+7** |
| A dated -10d and cancelled unsent: before its copy goes out | T+17 | T+17 | T+17 |
| … after its copy goes out | T+17 | T+17 | **T+7** |

- **Why it matters.** B's date moves ten days earlier because of another bill, so a late fee could be charged ten days early. In the cancelled case it is a loss against -35 that the header does not list. No other family I tried moves a due date this way.
- **How likely.** Low: it needs a request that names a credit memo whose bill had not gone out.
- **Why the tests miss it.** `chains-36.sql` leaves out a request naming a memo only where *no* bill of the family went out. Where one went out later than the memo, its twin moves the named day in the same way, so the two agree.

**A fix I measured.** For the bill named, keep the named bill itself if it went out before the first bill of its family. Only a memo, or a copy of one, can.

```sql
(SELECT CASE WHEN e.first_issued_at > n.first_issued_at THEN n.id ELSE coalesce(e.id, n.id) END
   FROM public.invoices n
   LEFT JOIN public.invoices e ON e.id = (SELECT public.invoice_lineage_first_issued(q.invoice_id))
  WHERE n.id = q.invoice_id) AS fq
```

B then stays at T+17 in both cases. Battery 36 passes its other 59 checks (the 60th is the fingerprint). `chains-36.sql` at N = 6000 then differs in 15 days, and all 15 are requests naming a memo sent before the family's first bill, so its twin needs the same rule. I did not test the fix under the application's role or time it.

The alternatives are to refuse a request that names a credit memo, or to list this as a known limit.

### S2. The refusal past 64 levels reaches other bills, other requests and other utilities

The header says "the question is refused". Three other places ask that question for many bills at once, and one refusal stops the whole of each.

Steps: customer X has two ordinary issued bills, P and Q, and a standing request with accepted proof that names P. As `tally_app`, insert 65 draft copies below Q, each a copy of the one before. None is sent.

| | -35 | r4 | r5 |
|---|---|---|---|
| Q's due date | read | read | refused |
| Accepting proof on a new request that names P | accepted | accepted | **refused** |
| Closing the Texas law row on due dates (`payment_due_rules`) | accepted | accepted | **refused, 23514** |
| P's and Q's due dates, with the 65 drafts below P (the bill named) | read | read | **both refused** |

- **The law row is the important one.** It belongs to the platform and serves every utility in the state. `payment_due_rule_close_floor()` asks for the day of every issued bill of every customer with a delay, so one family stops the close. The patch itself warns against this in another place: "one bill with a mistyped date would otherwise keep a whole state's law row from ever being closed".
- **Not wholly new.** On -35 the same close is refused once the 65th copy is *issued*. r5 needs only drafts.
- **It can be undone.** Deleting the last draft restores every answer. A copy that was held and then cancelled cannot be deleted; I read that in the guard and did not run it.
- **How likely.** No real family is this deep. A loop in the application that copies the last copy would make one.

**What I ask.** At least say in the header and in AC-70 what the refusal stops. AC-70 does not mention it, and names only P0002 as the reader's refusal.

**An alternative I measured.** The walk down needs no limit at all. It starts at a bill that replaces nothing, so it cannot loop, and it ends when the family ends. Without `WHERE f.n < 65` and without the refusal, all four rows above read as on -35, with nothing left out silently. Battery 36 stops at C29, which asserts the refusal, so the checks after it did not run on that version. This is a different thing from the "higher limit" the decision log turned down, but it does change the decision to refuse, so it is Ryan's to make.

## Notes

- **N1. A credit memo that names no bill can still be the first.** Where such a memo is itself the original and a copy names it, the function returns the memo, and the copy takes the memo's fee. The header says a memo "is never the first bill"; the function's COMMENT is exact ("a credit memo naming a bill"). The original is the memo on -35 too, so only the header's sentence needs a word.
- **N2. A loaded bill also stands before a copy that names the same original.** An original was never sent; one copy is loaded with no sending date, and another copy is issued normally at -30d. The second copy now takes no fee recorded at -32d (r4 took it). The decision-log rule speaks only of "any reprint of it"; the function's comment does cover this ("as soon as the bills above it"). It errs in the customer's favour.

## The five questions

1. **The search.**
   - *Credit memos:* right everywhere on the side of the bill asked about; S1 on the side of the bill named; N1 for a memo that is itself the original.
   - *Loaded bills:* pending, overdue, paid and written off all count as sent, and a reprint takes no fee recorded later. One since cancelled reads as never sent, as the brief says.
   - *The edge:* 64 levels answers and 65 refuses. Refusing blocks nothing ordinary, but see S2.
2. **The same answer as r4** where there is no credit memo, no loaded bill and at most 64 levels: yes.
   - 31,571 request-and-bill pairs as the owner: 0 different days, 0 different first bills.
   - 3,000 bills as the application and as the core: 0 differences from the owner.
3. **Late fees.** I found no fee now taken that should not be. The memo cases and the loaded cases from round 4 give the right answer.
4. **`chains-36.sql`.** Its twin is right except for a request naming a memo that went out before its family's first bill (S1). Seeds 0.11, 0.77 and -0.5 at N = 6000 ran to the end; the script stops at the first failure.
5. **Header, COMMENTs, AC-70, decision log.** True apart from S1 (a loss not listed), S2 (the reach of the refusal) and N1.

## Round 4's findings

| Finding | Closed? |
|---|---|
| Opus B1, a credit memo taken for the first bill | Yes for the bill asked about, fee and delay. The fix opens S1 on the bill named. |
| Opus S1 and Fable S4, a loaded bill and its reprint | Yes. |
| Opus S2 and Fable S3, the held original that goes out second | Yes: header i, part 3, C26, D15. |
| Opus S3, Fable S2 and Codex B1, silence past 64 levels | Yes: refused. S2 above is the side effect. |
| Fable S1, the application reads the whole table | Yes: 20 calls at about 18,000 bills took 29 ms on r5 and 3,253 ms on -35. |
| Codex S1, the COMMENT naming the original | Yes. |
| Codex S2, the generator never reaches the depth limit | Yes: C28 and C29. |
| Opus N1, re-pointing a held original | Left for a later patch, as the brief says. |

## Executed, and only read

**Executed,** on my own clones, all dropped at the end:
- the patch, applied twice; `build-invariant.py --check`, exit code 0;
- battery 36: 60, and 60 with generic plans forced; battery 35: 317;
- ten of the 48 breaks (M36, M38 to M45, M48), on a clone of my own: 10 of 10 caught;
- the random comparisons under questions 2 and 4;
- the real path as `tally_app` with generic plans: a bill held and cancelled; its copy held and cancelled; a memo sent; a second copy issued, then cancelled and corrected through `void_invoice()` and a correction run; a memo on the correction; a late copy naming the first bill; a fee recorded, with the first sent copy's date on its rows. The owner only entered the setup (the fee rows and the delay request) and moved the sending times back. Owner, application and core read the same due date at each step; another utility's operator gets NULL;
- S1, S2, N1 and N2, with S1 and S2 on -35, r4 and r5;
- a comparison of every public function, trigger, table grant and table comment with -35: only the six functions, one table comment and one new function that the patch names differ.

**Only read:** the dry-run guards' text, `void_invoice()`, the invoice guards, AC-70 and the decision log.

**Not done:** the other 38 breaks, `ci.sh`, the race scripts, any two-session test, and a consolidated bill (r4's runs covered it, and that code is unchanged).

## Script for S1 and S2

Take `battery-36-frozen-r5.sql` up to (not including) the line `H the invariants`, append this, and run it as `tally`. On -35 and r4, first remove the check statements (`SELECT pg_temp.undone(…)`, `refuses_at`, `admits`, `ok`) of parts A to D.

```sql
CREATE FUNCTION pg_temp.go(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
CREATE FUNCTION pg_temp.try(p text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN BEGIN EXECUTE p; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RETURN 'ACCEPTED'; WHEN OTHERS THEN RETURN SQLSTATE||' '||SQLERRM; END; END $$;
SAVEPOINT s;
\echo S1, held (for the cancelled case: date bill 29 today()-10, pass true, and send a dup('2b','29',...) instead of 29)
SELECT pg_temp.go(pg_temp.unsent('29',pg_temp.today()-1,pg_temp.today()+14,false));
SELECT pg_temp.go(pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days'));
SELECT pg_temp.go(pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7)||';'||pg_temp.issued('2c',now()-interval '8 days'));
SELECT pg_temp.go(pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-6,now()-interval '6 days')||';'||pg_temp.rev('QE','proof_accepted',pg_temp.today()-6,now()-interval '6 days'));
SELECT pg_temp.due_on('2c');
SELECT pg_temp.go(pg_temp.send('29',now()-interval '1 day'));
SELECT pg_temp.due_on('2c');
ROLLBACK TO s;
\echo S2 (P = 28, Q = 2c)
CREATE FUNCTION pg_temp.chain(p_orig text, p_n int) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v uuid := pg_temp.u(p_orig);
BEGIN FOR k IN 1..p_n LOOP
  INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
  SELECT pg_temp.id('x'||k), tenant_id, 'B36-x'||k, customer_id, location_id, 'duplicate', v, invoice_date, billing_period, period_start, period_end, due_date, 100 FROM public.invoices WHERE id = v;
  v := pg_temp.id('x'||k); END LOOP; END $$;
GRANT EXECUTE ON FUNCTION pg_temp.chain(text,int) TO tally_app;
SELECT pg_temp.go(pg_temp.newbill('28','c5','d6',pg_temp.today()-10,pg_temp.today()+5)||';'||pg_temp.issued('28',now()-interval '10 days'));
SELECT pg_temp.go(pg_temp.newbill('2c','c5','d6',pg_temp.today()-6,pg_temp.today()+9)||';'||pg_temp.issued('2c',now()-interval '6 days'));
SELECT pg_temp.go(pg_temp.req('QE','c5','d6','28','this_and_later',pg_temp.today()-9,now()-interval '9 days')||';'||pg_temp.rev('QE','proof_accepted',pg_temp.today()-9,now()-interval '9 days'));
SET LOCAL ROLE tally_app; SELECT pg_temp.as_user('b1'); SELECT pg_temp.chain('2c',65); RESET ROLE;
SELECT pg_temp.try('SELECT pg_temp.due_on(''2c'')');
SELECT pg_temp.try(pg_temp.req('QF','c5','d6','28','one_bill',pg_temp.today()-1)||';'||pg_temp.rev('QF','proof_accepted',pg_temp.today()-1));
SELECT pg_temp.try(pg_temp.close('payment_due_rules', pg_temp.law('payment_due_rules','municipal','residential'), pg_temp.today()+40));
ROLLBACK;
```
