# Fable review — v5.4.2-36 r2 (2026-12-24)

Frozen files checked first and again at the end: `patch-36-frozen-r2.sql` md5 9dc9bd16ac49a40485f09d87fe2b0c43, `battery-36-frozen-r2.sql` md5 15069231a659f350657eac34058be806. Both match the brief.

## Verdict: not yet

The function does what its own comment says, and the main claim holds: in 105,145 random comparisons no bill reads worse than the same chain without its never-sent bills, on the day or on the due date. Nothing below is a regression against -35 that the patch does not intend.

It is "not yet" for two reasons, both of which change the frozen bytes whichever way they are settled:

- A second copy still loses the delay the first copy has, when the second copy names the never-sent original rather than the first copy (S1). That is the defect round 2 was written to remove, in the other way of linking the same two bills.
- The header says such a chain reads better than an ordinary one "in one way". There are three (S2). One of them gives a delay to a copy the customer already had when they asked, dated before the bill they named, which an ordinary bill sent the same instant does not get. Ryan's "go with no" was reasoned as "any other bill sent that day is already treated so"; here that does not hold. It is a question of where money ends up and was not put to him.

## Blocking

None.

## Should fix

All four reproductions use one prefix. Take `battery-36-frozen-r2.sql` from its `BEGIN;` up to (not including) the line `A the dry-run guards still refuse`, append the helpers below, then the case, then `ROLLBACK;`. Run as `tally` on a clone of `tally` with the frozen patch applied (and, for the -35 column, on a clone without it). T is today (UTC); my runs were on T = December 25.

```sql
CREATE FUNCTION pg_temp.show(p text) RETURNS SETOF text LANGUAGE sql AS $$
 SELECT format('%s: dated T%s, sent %s, printed due T%s | bill day %s | due as read T%s', x, to_char(i.invoice_date - pg_temp.today(),'SG99'),
        coalesce('T'||to_char((i.first_issued_at at time zone 'UTC')::date - pg_temp.today(),'SG99'),'never'), to_char(i.due_date - pg_temp.today(),'SG99'),
        coalesce('T'||to_char(public.due_date_delay_bill_day(pg_temp.id('QE'), i.id) - pg_temp.today(),'SG99'),'none'),
        to_char(public.invoice_due_date_as_of(i.id, now()) - pg_temp.today(),'SG99'))
   FROM unnest(string_to_array(p,',')) x JOIN public.invoices i ON i.id=pg_temp.u(x) $$;
CREATE FUNCTION pg_temp.run(p text) RETURNS void LANGUAGE plpgsql AS $$ BEGIN EXECUTE p; END $$;
-- a 'duplicate' bill naming p_orig, which already exists
CREATE FUNCTION pg_temp.dup(p_id text, p_orig text, p_date date, p_due date, p_sent timestamptz) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT 'SET CONSTRAINTS ALL DEFERRED; ' || format($q$INSERT INTO public.invoices (id, tenant_id, invoice_number, customer_id, location_id, invoice_type, replaces_invoice_id, invoice_date, billing_period, period_start, period_end, due_date, amount_due)
         SELECT %1$L, tenant_id, 'B36-copy-'||%6$L, customer_id, location_id, 'duplicate', id, %3$L, billing_period, period_start, period_end, %4$L, 100 FROM public.invoices WHERE id = %2$L;
       INSERT INTO public.invoice_line_items (tenant_id, invoice_id, line_order, service_type, charge_type, description, amount, rate, regulatory_class) VALUES (%5$L, %1$L, 0, 'gas', 'base_charge', 'gas service', 100, 100, 'regulated');
       SELECT pg_temp.snap(id, period_end, now()) FROM public.invoices WHERE id = %1$L; UPDATE public.invoices SET status = 'pending' WHERE id = %1$L; SET CONSTRAINTS ALL IMMEDIATE$q$,
       pg_temp.u(p_id), pg_temp.u(p_orig), p_date, p_due, pg_temp.u('a1'), p_id) || '; ' || pg_temp.issued(p_id, p_sent) $$;
```

### S1. A second copy that names the never-sent original, not the first copy, still loses the delay

**What happens.** The function looks for the first bill that went out along the path from the bill asked about up to its original. Two copies that both name the same never-sent original are not on each other's path, so the second is measured by its own sending day, as in round 1. If the delay ended between the two copies, the first has the delay and the second does not. The live guards admit this shape: two live bills of type `duplicate` may name the same voided, never-sent original (the one-live-correction rule exempts duplicates). The battery's own copy is a `duplicate` naming the original, so a second copy made the same way lands here.

**In plain dates.** A bill dated December 28 is cancelled before it goes out. A copy goes out December 22. The delay's end is recorded December 23. A second copy goes out December 24, printed due January 12.

| How the second copy is linked | first copy | second copy |
|---|---|---|
| names the never-sent original | January 22 (delayed) | **January 12 (no delay)** |
| names the first copy (the shape check C5 covers) | January 22 | January 22 (delayed) |
| -35, either way | January 12 | January 12 |

**Reproduce.**

```sql
SELECT pg_temp.run(pg_temp.standing()||'; '||pg_temp.copyof('2a','29',pg_temp.today()+3,pg_temp.today()+18,pg_temp.today()+3,pg_temp.today()+18,now()-interval '3 days')||'; '
  ||pg_temp.rev('QE','ended',pg_temp.today()-2,now()-interval '2 days')||'; '
  ||pg_temp.dup('2b','29',pg_temp.today()+3,pg_temp.today()+18,now()-interval '1 day'));
SELECT pg_temp.show('2a,2b');   -- -36: 2a due T+28, 2b due T+18. With dup('2b','2a',…): both T+28.
```

The named side has the same gap by construction (a request made on the second of two such copies counts from that copy's own sending); I did not run that half.

**Ask.** Either take the first bill that went out among all the bills that descend from the original, or state as a limit that a second copy must name the first one, and say which the application is to do (a line for the application contracts). Not a regression: -35 gives neither copy the delay.

### S2. Such a chain reads better than an ordinary one in three ways, not one; one of the three sits badly with "go with no"; no check pins either

The header says: "Better in one way, kept from -35: the date on that bill still counts where it is earlier than the day the first copy went out." In my runs every pair that read better than its ordinary twin fell into one of three causes (seed 11, 28,602 comparisons: about 1,790 by the stated way, 330 by way (a), 400 by way (b), some by two at once; none unexplained).

**(a) The never-sent date is later than the day the copy went out, and the copy is dated before the day it went out.** The function then tests "is this bill on or after the bill named" with the copy's sending day, where an ordinary bill is tested with its printed date. So a copy dated before the bill named, sent after it, and already in the customer's hands when they asked, gets the delay.

In plain dates: the bill named is dated and sent December 15. A copy dated December 13, printed due December 28, goes out December 16; it replaces a never-sent bill dated December 20. The customer asks on December 17.

| | due |
|---|---|
| the copy, -36 (and -35) | **January 7 (delayed)** |
| an ordinary bill dated December 13, sent the same instant | December 28 (as printed) |
| the same copy sent December 14, a day before the bill named: the case Ryan settled | December 28 (as printed) |

The reasons recorded for "go with no" were: any other bill sent that day is already treated so; the customer never saw the later date; they could have named the copy. All three apply here unchanged, yet the copy is reached. The only difference from the settled case is whether the copy went out a day before or a day after the bill named.

```sql
SELECT pg_temp.run(pg_temp.newbill('28','c5','d6',pg_temp.today()-10,pg_temp.today()+5)||'; '||pg_temp.issued('28',now()-interval '10 days')||'; '
  ||pg_temp.copyof('2a','29',pg_temp.today()-12,pg_temp.today()+3,pg_temp.today()-5,pg_temp.today()+10,now()-interval '9 days')||'; '
  ||pg_temp.req('QE','c5','d6','28','this_and_later',pg_temp.today()-8,now()-interval '8 days')||'; '||pg_temp.rev('QE','proof_accepted',pg_temp.today()-8,now()-interval '8 days'));
SELECT pg_temp.show('2a');      -- -36 and -35: due T+13. Control: replace the copyof(...) by
                                -- newbill('2a','c5','d6',today-12,today+3) and issued('2a', now()-interval '9 days'): due T+3.
                                -- With the copy sent now()-interval '11 days': -36 T+3, -35 T+13.
```

**(b) On the named side: the request names a copy, and the never-sent original is dated earlier than the copy.** The request then reaches bills dated between the two dates, which the customer had before the bill they named went out. The function's COMMENT says this ("for the bill named; the date on the original counts too"); the header's "one way" does not.

In plain dates: a copy dated and sent December 21 replaces a never-sent bill dated December 15. Another bill is dated and sent December 17, printed due January 1. The customer asks on December 22 on the copy, for it and every later bill.

| | the December 17 bill |
|---|---|
| -36 (and -35) | **January 11 (delayed)** |
| the request names an ordinary bill dated and sent December 21 | January 1 (as printed) |

```sql
SELECT pg_temp.run(pg_temp.copyof('2a','29',pg_temp.today()-4,pg_temp.today()+11,pg_temp.today()-10,pg_temp.today()+5,now()-interval '4 days')||'; '
  ||pg_temp.newbill('2c','c5','d6',pg_temp.today()-8,pg_temp.today()+7)||'; '||pg_temp.issued('2c',now()-interval '8 days')||'; '
  ||pg_temp.req('QE','c5','d6','2a','this_and_later',pg_temp.today()-3,now()-interval '3 days')||'; '||pg_temp.rev('QE','proof_accepted',pg_temp.today()-3,now()-interval '3 days'));
SELECT pg_temp.show('2c');      -- due T+17. Control: 2a an ordinary bill (newbill + issued, same dates): due T+7.
```

Both favour the customer and both are as -35 reads, so neither is a regression. They are exceptions of the kind the decision log says to settle rather than keep by accident ("going by the date on the cancelled bill … an exception to keep" was the option not chosen).

**Ask.** Put (a) and (b) to Ryan with these two examples, then either state all three ways in the header and decision log with a check each, or remove them. I tried one narrowing for (a): the first test becomes `ir.invoice_date < d.first_sent AND d.root >= d.named`. On 8,000 random scenarios it is still never worse than the twin, and the pairs that were better by (a) alone are gone. That shows it is workable; it is not a review of it. The frozen battery passes all its checks but the fingerprint with that change, so today nothing pins (a) either way; the same is true of (b) (`least(fq.day, …)` without `qr.invoice_date`).

### S3. "What it takes away" leaves out a third case, and no check pins it

The header lists two losses against -35: the copy the customer had before the bill named went out, and a second copy dated before the first. There is a third: a later copy that is itself dated after the bill named, in a chain whose first copy went out before the bill named. Under -35 it counted from the never-sent date; now it counts from its own day, so a delay that ended in between is lost. In my runs this was 25 of 456 due dates that moved earlier than -35 (seeds 11 and 12); the rest are the two listed cases.

In plain dates: the bill named is December 15, asked December 16. A copy goes out December 11 of a never-sent bill dated December 20. The end is recorded December 22. A correction of the copy is dated and sent December 23, printed due January 7.

| | the correction |
|---|---|
| -35 | January 17 (delayed) |
| -36 | **January 7 (no delay)** |
| control: the first bill an ordinary one of December 11 | January 7 |

```sql
SELECT pg_temp.run(pg_temp.standing()||'; '||pg_temp.copyof('2a','29',pg_temp.today()-14,pg_temp.today()+1,pg_temp.today()-5,pg_temp.today()+10,now()-interval '14 days')||'; '
  ||pg_temp.rev('QE','ended',pg_temp.today()-3,now()-interval '3 days')||'; '
  ||pg_temp.newbill('2b','c5','d6',pg_temp.today()-2,pg_temp.today()+13,'2a')||'; '||pg_temp.issued('2b',now()-interval '2 days'));
SELECT pg_temp.show('2b');      -- -35: due T+23; -36: due T+13
```

It follows from the settled rule and matches the ordinary chain, so I think the answer is right. **Ask:** one sentence in the header and one check.

## Notes

- **N1. chains-36.sql proves less than the header cites it for, though what it claims is true.** (i) Its separately named bill is always a single bill, so the named side is never compared across two chains; its line "original went out: differs from -35 (must be 0)" is 0 only for that reason. With a request that names a copy of a never-sent bill, about 14% of bills whose own original went out read otherwise than under -35 in my runs (2,556 of 18,148; every one a gain or an earlier day, as intended by checks C8 and C9). (ii) A chain in which nothing has gone out yet is dropped by its join, so a bill read before it is sent is compared only where an earlier bill went out. (iii) It compares the day, not the due date, and chains of at most three bills. My runs cover all four gaps and found nothing.
- **N2. Breaks that only the fingerprint catches.** Of eleven breaks of my own, the frozen battery catches three by a named check (the walk taking the nearest sent bill on either side; the first test returning the first copy's day). The other eight fail only the invariant's fingerprint. chains-36 catches three of those eight (the bill named counting only from the capped never-sent date; the walk stopping after one hop; the second test removed). Five are caught by neither: the bill named counting from the first copy's day only; either half of the named side's `least(...)` removed; the own date dropped for a chain with nothing sent; and the narrowing in S2. The battery has no chain longer than three bills and none with two never-sent bills in a row.
- **N3. The header's "a copy sent after the delay ended, of a bill dated before the end, has the delay"** holds for the bill named and its corrections, and for a standing request only where the never-sent date is also on or after the day of the bill named. Dated before it, the copy counts from its own day and has none (as an ordinary bill; -35's limit on corrections of older originals says so).
- **N4.** `opus-r2.md` did not exist when I listed the folder. I saw the names `codex-r2.log`, `codex-r2-probes/`, and at the end `codex-r2.md` and `codex-r2.final.md`, in listings and `git status`. I opened none.

## The five questions

**1. Does any bill whose original went out, or that has no original, read otherwise than under -35?** Not where the bill named is also ordinary: 72,159 such pairs, day and due date identical. Yes, as intended, where the request names a copy of a never-sent bill (N1): gains only.

**2. Is any bill worse off than the same chain without the bills that never went out?** No. 105,145 comparisons over 42,000 scenarios (182,312 bill and request pairs): chains of 1 to 6 bills, and 1 to 12 in one run; up to three never-sent bills in front, or the whole chain unsent (11,694 comparisons); the last bill not yet sent; a separate named chain of up to four bills with its own never-sent bills; several bills of one instant; sendings at 00:00:00, 00:00:30, 12:00, 23:59:30 and 23:59:59 UTC; both scopes; other premise and other service; a recorded end on any of ten days in 65%. The twin was read by -35's own body and due-date reader in the same transaction. None has a later day, none loses its day, none has an earlier due date. My own model of the rule, written from the brief and the decision log, agreed with the function on all 182,312 pairs. The author's comparison is sound for what it compares; its gaps are in N1.

**3. Is the never-sent date, where earlier than the first copy's sending, the only way such a chain reads better?** No: S2.

**4. Can a caller see a different first bill than the owner?** No. The function runs as its caller; both recursive reads touch only `invoices`, whose one policy is the tenant's; the chain cannot leave the tenant (the replaces foreign key carries the tenant), nor can the bill named. Executed: the owner and `tally_app` as the tenant's operator read the same ten days for two requests over a three-bill chain; `tally_app` as another tenant's operator reads none. A chain of 65 bills reads the right first bill at both ends; 66 raises the lineage error rather than reading a nearer bill.

**5. Do the comments, the COMMENT and the header say what it does?** The function's comments and COMMENT: yes. The header: no in two places (S2 "one way", S3 the list of losses) and loosely in one (N3). Its Ryan example (copy of December 10) and its L6 sentence are right.

## What I ran, and what I only read

Executed, on two clones (`rv36r2fable_a` as cloned = -35, `rv36r2fable_b` with the frozen patch; TEMP revoked; both dropped at the end): strict apply, and a second apply leaving the same four bodies; the frozen battery, 23 of 23; `build-invariant.py --check`, exit 0; `assert_lateness_guard_invariants()`; `chains-36.sql` with N=20000, every "must be 0" line 0 (23,595 pairs, 3,813 changed); my generator and model, four runs (seeds 1, 11, 12 and 21, plus seed 31 for the trial narrowing); the four end-to-end cases with their controls through the real guards, on both clones; question 4's reads; eleven breaks against the frozen battery and eight of them against chains-36.

Only read: part 1 (the two guards are byte-identical to round 1 apart from header text, by the diff; I did not repeat round 1's matrix); `mutations-36.py` (not run); battery-35 (not run); the header's counts of batteries that failed before.

Nothing was written to `tally`, tu.sql, the patch or the frozen files; no ci.sh; no commits. Scratch scripts: `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/gen.py` (generator; arguments N, seed, longest chain), `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/check.py` (model and comparisons), `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/losses.py`, `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/e2e.sql` (S1 to S3), `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/q4.sql`, `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/mut.py` and `/private/tmp/claude-501/s/955566237746/scratchpad/rv36r2fable/mut2.py`.
