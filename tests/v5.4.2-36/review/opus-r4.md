# Opus review — v5.4.2-36 r4 (2026-12-29)

**Verdict: not yet.** One thing blocks. The search for "the first bill that went out" also counts a credit memo. A bill whose credit memo went out before it then takes its late fee and its extra time from the memo's day. The mirrored schema (-35) does not do this, and the app role can build the case. A one-line change fixes it.

The main path is right: bills cancelled unsent, their copies and second copies, through the real functions, as the app role, the core role and the owner.

Both frozen md5s matched at the start and at the end (patch a793c241…, battery 13c4bef5…).

**Independence.** I opened none of this round's other reviews. The commit list my session starts with did show me one line of Codex's result: the search stops at 64 levels without saying so. S3 below is therefore not an independent find, though I reproduced it myself.

"-Nd" below means N days before today (today = 2026-12-29 UTC).

## Blocking

### B1. A credit memo is taken for "the first bill that went out"

`invoice_lineage_first_issued()` walks every row whose `replaces_invoice_id` names a member of the family. A credit memo may carry that link (the snapshot guard admits `credit_memo` and `duplicate`), but it does not replace the bill. If it goes out while its bill is still held, or after its bill was cancelled unsent, it is the "first bill".

| Case | -35 | -36 r4 |
|---|---|---|
| Fee 5% until -36d, 10% from -35d, both recorded -60d. Bill held; credit memo dated and sent -40d; bill dated and sent -30d | 10% accepted, 5% refused | **5% accepted, 10% refused** |
| Standing delay ended -3d. Credit memo sent -5d; bill dated and sent -1d, printed January 12 | due January 12 | **due January 22** |

- **It is a regression.** The bill is itself the original, it did go out, and no copy of it exists. The header says such a bill is "judged as before".
- **It can cost the customer.** The database now accepts only the fee of the memo's day. If the fee had gone down in between, that is the higher one. (By reasoning; I ran only a fee going up.)
- **The app role can do it.** I ran both cases as `tally_app` under row security with generic plans. The owner only set the sending times back.
- **After a cancelled bill it is the same.** With the bill cancelled unsent, a memo sent -40d and the real copy sent -30d, the copy takes the memo's 5%.
- **How likely:** low, since it needs a memo sent before its bill. I still hold it back because it is a wrong fee, new in this patch, in a function about to become append-only.

**Fix, measured:** keep walking through credit memos, but never choose one. Carry `invoice_type` in the walk and add `AND f.kind <> 'credit_memo'` to the last `WHERE`. With that, both fee cases give 10%, and battery 36 passes its other 47 checks (I left out the fingerprint check, which must change). I did not re-run the delay case on the fix. It needs a check in part C and one in part D, and a word in the COMMENT.

`chains-36.sql` cannot see this. It makes only `regular` and `duplicate` bills, and its twin picks the first bill by the same rule as the function.

*Steps:* blocks "B1 fee" and "B1 delay" of the script.

## Should fix

### S1. A bill known to be issued, but with no sending time, now changes when a reprint of it goes out

The header says a bill loaded as issued without `first_issued_at` "is taken for one that never went out", "as in -35". For late fees the effect is the opposite of -35's, and for the due date it moves a bill the customer already holds.

The original is `pending`, dated -40d, `first_issued_at` NULL. The new 10% fee applies from -35d and was recorded -32d, after the bill went out. A reprint goes out -30d.

| | -35 | -36 r4 |
|---|---|---|
| 10% fee on the original, before the reprint | refused | refused |
| 10% fee on the **original**, after the reprint | refused | **accepted** |
| 10% fee on the reprint | refused | **accepted** |

With the sending time on record, both versions refuse the 10% fee on the reprint. So this is a fee that can now be taken and should not be: it was entered after the bill went out.

For the delay: the original is dated -6d, the delay ended -3d, and the reprint goes out -1d. The original's own due date moves from January 17 to **January 7** when the reprint is sent. Under -35 it stays January 17.

Only a superuser can make such a row, by writing NULL or loading with triggers off. A load through draft and then `pending` is stamped, so this does not block. At least:
- say it in the header, without "as in -35" for fees;
- add to AC-70 that a history load must write `first_issued_at` on every issued bill.

*Steps:* blocks "S1 fee" and "S1 delay".

### S2. The header's list of losses leaves out an original that goes out after its copy

Gains a to c and losses d to h all assume a bill "cancelled unsent". The fourth case is an original only held, whose copy goes out first and which then goes out too. The function's COMMENT covers it and C19 tests the side that helps the customer. The losing side is neither listed nor tested.

Original dated -8d and held; delay ended -5d; copy dated and sent -3d; original sent -1d:

| | -35 | -36 r4 |
|---|---|---|
| Original (printed January 5) | January 15 | **January 5** |
| Copy (printed January 10) | January 20 | **January 10** |

The fee moves in the same way: with the original dated -40d and the copy -30d, -35 accepts 5% on both and -36 accepts 10% on both.

The behaviour follows from the settled rule, and I do not question it. It needs one more line in the list, and one in part 3.

*Steps:* block "S2".

### S3. Past 64 levels the search gives a wrong answer instead of an error

`invoice_lineage_root()` refuses a chain of more than 64 steps. The new function stops at 64 and answers from what it has seen. In a chain of 65 replacements where only the last was sent, asking about bills 0, 30 or 64 gives NULL ("none has gone out"); asking about bill 65 is refused. If bill 1 was also sent, later than bill 65, bill 1 is returned as the first.

No real family is this long, so nothing will meet it soon. The comment, "The depth is invoice_lineage_root()'s, which refuses a longer chain", is not true of another branch or of bills further down. Raise there, or correct the comment.

*Steps:* insert 66 bills, each a `duplicate` of the one before; set `first_issued_at` on the last only; call the function on the first.

## Notes

- **N1. Outside this patch: the app can move the day of a bill already sent, by re-pointing its held original.** A held bill is editable, so `tally_app` can set `replaces_invoice_id` on it to some other bill after its copy went out. The copy then takes that family's day. Measured on both versions: a copy dated November 29 is then judged by October 1. -35 has the same hole; it belongs in a later patch.
- **N2. Cost.** For 50 customers with 100 bills each and one standing request, reading a due date takes about 0.7 ms a bill, against 0.4 ms under -35. `due_date_delay_bill_day()` alone takes 0.39 ms against 0.05 ms. That is acceptable.

## The five questions

1. **The day and the due date.** Yes against the twin: `chains-36.sql` with N = 20000 (78,038 bills) passes X1 to X4. The twin is right for copies. The generator leaves out two families the guards admit: a credit memo (B1), and an issued bill with no sending time (S1).
2. **`invoice_lineage_first_issued()`.** Always one bill or none, and the order is complete, so the answer does not depend on the plan. It is not always the right one (B1, S3). *Row security:* the app role, the core role and the owner got the same answer for six bills; another utility's operator gets NULL and sees no bill. *Correction, final and consolidated bills:* only `credit_memo`, `duplicate` and `correction` can be issued while naming another bill, and a correction needs a replaced bill that went out.
3. **Late fees.**
   - *Original first:* exactly -35's answer. In random families judged by the real guards, 536 attempts (78 accepted) show 0 differences.
   - *All families against the twin under -35's two functions:* 2,486 attempts (281 accepted), 0 differences.
   - *Copy, second copy, third copy naming the first bill:* all take the first sent bill's fee.
   - *Never-sent bill:* no fee can be taken on it once it is void (C3b refuses).
   - *Consolidated:* a copy of a cancelled consolidated bill takes its own day, and its child bill keeps the child's. Under -35 the copy could take no fee at all.
   - *No sending on record in the whole family:* as in -35.
   - *A fee that should not be taken:* B1 and S1.
4. **Other readers of `invoice_lineage_root()`.** None has the fault. The remaining two are `validate_calculation_snapshot()` and `calculation_snapshot_coordinate_violation()`. I read both uses: the first locks the root row, the second looks for another live correction. Neither asks when a bill went out.
5. **Header and comments.** Incomplete at S1 and S2; the COMMENT needs a word on credit memos (B1). The "byte for byte" claim holds: a diff of the two late-fee functions shows one statement and its comment changed in each.

## Round 2's findings (Opus)

| Round 2 | Closed? |
|---|---|
| S1, the never-sent date also helped on the named side | Yes. Removed by Ryan's decision; header g, C15. |
| N1, first in the chain and not first in time | Yes for the behaviour (C19). Its losing side is not in the header (S2 above). |
| N2, the limits of `chains-36.sql` | Yes: it now compares due dates, up to seven bills, branches, and families with nothing sent. New limits under question 1. |

## Executed, and only read

**Executed,** on my own clones, all dropped:
- the patch, twice;
- battery 36: 48, and 48 with generic plans forced; battery 35: 317; `chains-36.sql` with N = 20000;
- `build-invariant.py --check`: exit code 0;
- the real path as `tally_app` with generic plans: a bill dated ahead is held and cancelled; so is its copy; a second copy is issued, takes a fee and is cancelled through `void_invoice()` (-100.00 reversed); two later copies are issued; a fee is recorded, with governing date November 19 on both its rows;
- the random late-fee comparison, the consolidated case, the 65-step chain, the timing, and the script below on -36 and -35;
- a comparison of every public function, trigger, table grant and table comment between -36 and -35: only the six functions and the one table comment the patch changes, and its one new function, differ.

**Only read:** the two dry-run guards, the header, AC-70 and the DECISION-LOG entries.

**Not done:** `mutations-36.py`, `ci.sh`, the race scripts, and two-session tests of a fee decided while a bill of the family is being issued.

## Script

On -36: take `battery-36-frozen-r4.sql` up to (not including) the line `H the invariants`, append this, and run it as `tally`. On -35: do the same, but first remove the check statements (`SELECT pg_temp.undone(…)`, `refuses_at`, `admits`, `ok`) of parts A to D, since some fail there.

```sql
CREATE FUNCTION pg_temp.try(p text) RETURNS text LANGUAGE plpgsql AS $$ BEGIN BEGIN EXECUTE p; RAISE EXCEPTION 'undo' USING ERRCODE='P0098';
  EXCEPTION WHEN SQLSTATE 'P0098' THEN RETURN 'ACCEPTED'; WHEN OTHERS THEN RETURN left(SQLERRM,150); END; END $$;
CREATE FUNCTION pg_temp.go(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
CREATE FUNCTION pg_temp.send(p text, p_at timestamptz) RETURNS text LANGUAGE sql AS $$ SELECT format('SET CONSTRAINTS ALL DEFERRED; SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = ''pending'' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE; ', pg_temp.u(p))||pg_temp.issued(p,p_at) $$;
CREATE FUNCTION pg_temp.fees2(p text) RETURNS text LANGUAGE sql AS $$ SELECT p||': 5% '||pg_temp.try(pg_temp.latefee(p,'LF5'))||' | 10% '||pg_temp.try(pg_temp.latefee(p,'LF10')) $$;
SAVEPOINT s;
\echo B1 fee
SELECT pg_temp.go(pg_temp.feerows(now()-interval '60 days'));
SELECT pg_temp.go(pg_temp.unsent('29',pg_temp.today()-30,pg_temp.today()-15,false));
SELECT pg_temp.go(replace(pg_temp.dup('2a','29',pg_temp.today()-40,pg_temp.today()-25,now()-interval '40 days'),'''duplicate''','''credit_memo'''));
SELECT pg_temp.go(pg_temp.send('29',now()-interval '30 days'));
SELECT pg_temp.fees2('29');
ROLLBACK TO s;
\echo B1 delay
SELECT pg_temp.go(pg_temp.standing()||';'||pg_temp.unsent('29',pg_temp.today()-1,pg_temp.today()+14,false));
SELECT pg_temp.go(replace(pg_temp.dup('2a','29',pg_temp.today()-5,pg_temp.today()+10,now()-interval '5 days'),'''duplicate''','''credit_memo'''));
SELECT pg_temp.go(pg_temp.send('29',now()-interval '1 day')||';'||pg_temp.rev('QE','ended',pg_temp.today()-3,now()-interval '3 days'));
SELECT pg_temp.due_on('29');
ROLLBACK TO s;
\echo S1 fee
SELECT pg_temp.go(pg_temp.feerows(now()-interval '32 days'));
SELECT pg_temp.go(pg_temp.newbill('29','c5','d6',pg_temp.today()-40,pg_temp.today()-25)||';'||pg_temp.issued('29',NULL));
SELECT pg_temp.fees2('29');
SELECT pg_temp.go(pg_temp.dup('2a','29',pg_temp.today()-30,pg_temp.today()-15,now()-interval '30 days'));
SELECT pg_temp.fees2('29'), pg_temp.fees2('2a');
ROLLBACK TO s;
\echo S1 delay
SELECT pg_temp.go(pg_temp.standing()||';'||pg_temp.newbill('29','c5','d6',pg_temp.today()-6,pg_temp.today()+9)||';'||pg_temp.issued('29',NULL)||';'||pg_temp.rev('QE','ended',pg_temp.today()-3,now()-interval '3 days'));
SELECT pg_temp.due_on('29');
SELECT pg_temp.go(pg_temp.dup('2a','29',pg_temp.today()-1,pg_temp.today()+14,now()-interval '1 day'));
SELECT pg_temp.due_on('29'), pg_temp.due_on('2a');
ROLLBACK TO s;
\echo S2
SELECT pg_temp.go(pg_temp.standing()||';'||pg_temp.unsent('29',pg_temp.today()-8,pg_temp.today()+7,false)||';'||pg_temp.dup('2a','29',pg_temp.today()-3,pg_temp.today()+12,now()-interval '3 days')||';'||pg_temp.rev('QE','ended',pg_temp.today()-5,now()-interval '5 days')||';'||pg_temp.send('29',now()-interval '1 day'));
SELECT pg_temp.due_on('29'), pg_temp.due_on('2a');
ROLLBACK;
```
