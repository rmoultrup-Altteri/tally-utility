# Opus review — v5.4.2-36 r6 (2026-12-29)

**Verdict: ready.** Nothing blocks. Round 5's findings are closed, and for ordinary bills the answers are the same as r5's. One thing should be fixed, in the code or in the words: a request that names a credit memo now keeps its reach over *other* bills, but the memo itself, and a reprint of it, can still lose the extra time when a bill of the memo's family goes out later. Three sentences say more than the code does (S1, N1, N2).

**The files.** Patch 62dd2061… and battery 9fea0840… matched the brief at the start and at the end.

**Independence.** I opened none of this round's other reviews. I saw only the names of Codex's r6 log and probe folder in a listing.

"T+7" means 7 days after today (2026-12-29 UTC); "-10d" means 10 days before it.

## Blocking

None.

## Should fix

### S1. The credit memo a request names, and a reprint of it, still move when a bill of the family goes out later

The header (part 2) says "a bill of the family that goes out later moves nothing", and the decision log's heading says the request "keeps its day". That holds for the customer's other bills. It does not hold for the memo's own family: there `due_date_delay_bill_day()` returns the day of the first bill of the family (`WHEN k.ir = k.qr THEN d.first`), and r6 gave only the *named* side the new CASE.

Steps: bill A is dated -10d and cancelled unsent. A credit memo naming A is sent -10d, printed due T+5. A reprint of the memo is sent -9d, printed due T+6. On -8d the customer asks for extra time, naming the memo, with proof. The delay is ended on -5d. On -1d a copy of A goes out.

| Due date read | -35 | r4 | r6 |
|---|---|---|---|
| The memo, before the copy goes out | T+15 | T+15 | T+15 |
| … after | T+15 | T+15 | **T+5** |
| The memo's reprint, before | T+16 | T+16 | T+16 |
| … after | T+16 | T+16 | **T+6** |

The same happens where A is only held, dated -1d, and is itself sent on -1d. There -35 gave no delay before or after, and r4 gave it both times.

- **Why it is not blocking.** A credit memo asks for no payment, so its due date should decide nothing. It needs a memo sent before any bill of its family, a request naming that family or reaching it, and an end recorded in between. In the cancelled case it is a loss against -35 that the header does not list.
- **The smallest answer** is words. In the header and the decision log: a bill that goes out later moves no bill outside the memo's family; the memo and its copies then count from that bill.
- **Or the same rule on the other side.** I tried this in place of `JOIN public.invoices fi ON fi.id = k.fi`:

```sql
JOIN public.invoices f0 ON f0.id = k.fi
JOIN public.invoices fi ON fi.id = CASE WHEN i.first_issued_at < f0.first_issued_at THEN i.id ELSE f0.id END
```

The memo and its reprint then stay at T+15 and T+16. All 63 battery checks before H1 pass (H1 pins the fingerprint). Over random families, no day changes in a family set without a credit memo (19,500 bills); 233 of 12,140 change where there is one. `chains-36.sql` would need the same rule in its twin. I did not time it or run it as the application.

## Notes

- **N1. The header's sentence on a memo's late fee is wrong for the ordinary memo.** Part 3 says "A credit memo, or a copy of one, has no first bill: its own date, and only a fee recorded during the setup." That is so only while no bill of its family has gone out. With a bill sent -40d, a memo naming it sent -30d, and fees recorded -60d, the memo and its reprint both take the bill's fee (5%), recorded after setup. The memo's own date (10%) is refused: "not in force on 2026-11-19". The code is sensible and the function's COMMENT is right. Add "where no bill of its family went out".
- **N2. "A condition that calls it reads every bill" is not what causes the full read.** The function's COMMENT and AC-70 both say this. As `tally_app`, with sequential scans priced out, `WHERE i.id = invoice_lineage_first_issued($1)` uses the primary key, under custom and generic plans. `WHERE i.id = coalesce(invoice_lineage_first_issued($1), $1)` reads the whole table. The `coalesce` around the call is the cause. `enforce_late_fee_rules_cited()` in this same patch uses the first form, and rightly. The advice (call it first) is safe; the reason given would make a reader think that guard is slow. A call on a *column* of the table would also read everything; I did not test that.

## The four questions

1. **Round 5's findings are closed**, apart from S1's remainder. The new CASE on the bill named is right for:
   - an ordinary bill and a copy: the same days as r5;
   - a memo and a copy of a memo: 1,711 bills outside the memo's family read the same day as with the request pointed at a stand-alone ordinary bill bearing the date and sending the rule calls for;
   - a memo whose family's first bill was loaded with no sending date: 455 more bills, no difference;
   - a memo that names no bill: a later copy of it moves nothing.
2. **The same answers as r5.** 84,278 bills in random families: no difference in the day or in the first bill. Of these, 51,761 were in sets with no credit memo. The rest had memos, but the request never named one that went out before its family's first bill. For 8,000 of them the application and the core each read the same as the owner. No family here was deeper than 7; depth is C28, C29 and C31.
3. **Cost.** With about 30,000 bills in one utility, as the application: 20 due-date reads took 22 ms (14 ms with generic plans) and one late-fee decision 3 to 5 ms. `payment_due_rule_close_floor()`, as the owner, took 2 ms, and 11 ms after 1,500 unsent copies were chained below a bill.
4. **The words.** True apart from S1, N1 and N2.

| Round 5 finding | Closed? |
|---|---|
| Opus S1, a request naming a memo loses other bills' extra time | Yes: T+17 before and after. The memo itself: S1 above. |
| Opus S2, Fable N1, the refusal past 64 levels | Yes: C29, C31, and 1,500 levels read. |
| Opus N1, Codex B1, a memo that names no bill | Yes: D18, and my own run. |
| Fable S1, a full read at each rule cited | Yes: D17, and the times above. |
| Opus N2, Fable N3, a loaded bill before its sibling | Left, as the brief says. |

## Executed, and only read

**Executed,** on my own clones, all dropped at the end:
- the patch, applied twice; `build-invariant.py --check`, exit code 0;
- battery 36: 64, and 64 with generic plans; battery 35: 317;
- `chains-36.sql` at N = 6000 with seeds 0.36, 0.21 and -0.6: X1 to X6 pass;
- eleven of the 55 breaks (M36, M42, M45, M48 to M55): 11 of 11 caught, each at its named check;
- the comparisons, probes and times above; S1's cases on -35, r4 and r6;
- the real path, written as `tally_app`: a bill held and cancelled through `void_invoice()`, its copy issued, a memo on the copy, a second copy naming the first bill. A late fee is accepted on the copy, the memo and the second copy. The owner entered the setup and moved the first copy's sending time back. Owner, application and core read the same due dates; another utility's operator gets nothing;
- a consolidated bill held and cancelled, its copy with one child bill, sent -30d: parent and child each take the fee of their own first bill, as the application;
- every public function, trigger, table grant and table comment compared with -35: only the six functions, one table comment and one new function the patch names differ.

**Only read:** `void_invoice()`, the invoice and request guards, AC-70, the decision log.

**Not done:** the other 44 breaks, `ci.sh`, the race scripts, any two-session test, and a delay on a consolidated bill with no premise.

## Script for S1, N1 and N2

Take `battery-36-frozen-r6.sql` up to (not including) the line `H the invariants`, append this, and run it as `tally`. On -35 and r4, first remove the check statements of parts A to D.

```sql
CREATE FUNCTION pg_temp.go(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
CREATE FUNCTION pg_temp.try(p text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN BEGIN EXECUTE p; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RETURN 'ACCEPTED'; WHEN OTHERS THEN RETURN SQLSTATE||' '||SQLERRM; END; END $$;
SAVEPOINT s;
\echo S1 (held case: date 29 today()-1, due today()+14, pass false, and send 29 itself at the end)
SELECT pg_temp.go(pg_temp.unsent('29',pg_temp.today()-10,pg_temp.today()+5,true));
SELECT pg_temp.go(pg_temp.memo('2a','29',pg_temp.today()-10,pg_temp.today()+5,now()-interval '10 days'));
SELECT pg_temp.go(pg_temp.dup('2b','2a',pg_temp.today()-9,pg_temp.today()+6,now()-interval '9 days'));
SELECT pg_temp.go(pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-8,now()-interval '8 days')||';'||pg_temp.rev('QE','proof_accepted',pg_temp.today()-8,now()-interval '8 days')||';'||pg_temp.rev('QE','ended',pg_temp.today()-5,now()-interval '5 days'));
SELECT pg_temp.due_on('2a'), pg_temp.due_on('2b');
SELECT pg_temp.go(pg_temp.dup('2c','29',pg_temp.today()-1,pg_temp.today()+14,now()-interval '1 day'));
SELECT pg_temp.due_on('2a'), pg_temp.due_on('2b');
ROLLBACK TO s;
\echo N1
SELECT pg_temp.go(pg_temp.feerows(now()-interval '60 days'));
SELECT pg_temp.go(pg_temp.newbill('29','c5','d6',pg_temp.today()-40,pg_temp.today()-25)||';'||pg_temp.issued('29',now()-interval '40 days'));
SELECT pg_temp.go(pg_temp.memo('2a','29',pg_temp.today()-30,pg_temp.today()-15,now()-interval '30 days'));
SELECT y, pg_temp.try(pg_temp.latefee('2a',y)) FROM unnest('{LF5,LF10}'::text[]) y;
ROLLBACK TO s;
\echo N2
SELECT pg_temp.as_user('b1'); SET LOCAL enable_seqscan = off; SET LOCAL ROLE tally_app;
EXPLAIN (COSTS OFF) SELECT 1 FROM public.invoices i WHERE i.id = public.invoice_lineage_first_issued(pg_temp.u('0a'));
EXPLAIN (COSTS OFF) SELECT 1 FROM public.invoices i WHERE i.id = coalesce(public.invoice_lineage_first_issued(pg_temp.u('0a')), pg_temp.u('0a'));
ROLLBACK;
```
