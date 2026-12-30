# v5.4.2-37 r6: review by Opus

**Verdict: ready.** Nothing blocking. Two should-fix items, neither a fault in what the patch does: one sentence in the Texas law row's note (worth doing before the mirror, because the row cannot be edited after it), and three checks for new clauses. Neither needs another review round.

The brief's md5 and all 36 in its tables match. I worked on `rv37opus` and `rv37opusr`, both dropped. I opened no r6 file of another reviewer. This file is my only write in the repo.

## B: blocking

None.

## S: should fix

### S1. The Texas residential row's note says "Two readings await Kyle"; more than two do (by reading; that the row cannot be edited: executed)

The note names two: the freeze forecast read as the low, and a hold that outlives a broken plan. Two more readings this row rests on are open, by the brief, the r5 plan and `scenarios/collections.md`:

- whether the five working days after the due date and the notice's five may overlap (the row's `earliest` and its notice step let them; the example file says so, the row does not);
- what accepting a short pledge does for the amount it does not cover (the note gives this as Kyle's ruling; the r5 plan says his ruling "does not mention acceptance").

`rule_row_seed` inserts, finds unchanged, or raises, and an UPDATE of `source_note` is refused ("disconnect_rules rows are never edited"). After the mirror the row would keep saying that two readings wait, whatever Kyle answers.

I do not call it blocking: no term is wrong, and nothing reads the note. If Kyle answers before the mirror, write his answers in and drop the sentence. If the mirror goes first, name all four, or say "open readings: see the decision log" and count none. The small commercial row rests on the same overlap reading and says nothing of it.

### S2. Three clauses written in r6 have no behavior check (executed)

I planted eleven faults by hand, each inside the battery's own rolled-back transaction. Four were caught by a behavior check. Seven were caught only by H5, which compares the function's text. Three of those seven are worth a check:

| Fault planted | What it would do |
|---|---|
| [R2o] `max(l.created_at)` made `min` | an agency's payment returned in two parts, one before the notice and one after, no longer spends it: a cut-off on a spent notice |
| [R2o] `invoice_lineage_root` made "the bill directly replaced" | a bill corrected twice misses a payment meant for the first |
| [R2o] the status's day for a payment reversed with the bank's code, only where the ledger has none | A3 below is accepted; the plan's row 4 says it is refused |

The code is right in the first (A1 below) and the third (A3). For the second I ran a sibling case (F1: two corrections of one bill), which is right too. Checks to add: A1, F1 or a two-step chain, and A3.

The other four need nothing: the floor's old clause put back, and its overlap test narrowed, change nothing I could reach; `p.created_at` as a fallback matters only for a payment with no status time; hours 4 and 10 alone differ only for zones in between.

## N: notes

- **N1. The days between two steps, against real calendars (executed).** I compared the formula with the true count in nine US zones, Puerto Rico to Hawaii, for 34,945 pairs of times in each of four periods. In winter and in summer it agrees on every pair. Across the spring clock change it is one day low for 204 pairs, so an honest pair at exactly the least wait can be refused (first at 11 p.m. Eastern on March 6, second at midnight starting March 9). Across the autumn change it is one day high for 112. An hour's window twice a year; a new second notice mends the refusal. A few words in L1 would do.
- **N2 (executed, A3).** A payment partly returned before the notice, then ended as `reversed` with the bank's code after it, spends the notice. The plan says so and it protects the customer. The function's comment does not: "on the day it says; failing that, the day the payment's end was recorded" leaves this exception out.
- **N3 (by reading).** The new table comment ends "short_pledge says when a pledge smaller than what is owed protects at all; until then it protects nothing." For the value `protects` (the CPS example) there is no "until then". Table comments can be reissued.
- **N4 (executed).** The new lookup reads the ledger for every agency payment the customer ever made. With 300 of them a cut-off took 23 ms.

## The brief's questions

1. **Is each r5 finding answered?** Yes.

| r5 finding | Result on r6 |
|---|---|
| A short pledge nobody made up or accepted | Said in the row's note, plainly and one way only; the seeded row on the clone carries it. The table comment agrees and limits the uncovered amount's end to Texas |
| A returned payment that names a bill since corrected | Refused for the notice's bill (F3, written by `tally_app` through the ledger), the one around it and those inside it (D2p43 to D2p45). Still accepted for an unrelated bill, other premises and water (F2, F4, F5) |
| Noon then evening passed a day short; just after midnight refused | Both right (D2n14 to D2n16, and N1) |
| Returned on the ledger before the notice, status moved after | Accepted (D2p37, D2p38, A8); one returned a day after the notice is refused (A9) |
| Clauses with no check | Those named in r5 have one. I replanted two of my r5 faults (the voided bill, the gas bill issued since); D2p46 and D2p47 catch them |
| A return being recorded while a cut-off is decided | Stated, L13 |

2. **Did r6 break or loosen anything, or refuse an honest act?** I found nothing. One case r5 refused is now accepted, rightly: part returned before the notice, the rest taken back by the utility's own correction after it (A2). The close floor without its old clause gives the same closes: a row cannot close on its own first day in any case.
3. **Anything fixed at the mirror still wrong?** No term, key or column. The note's sentence in S1 is incomplete.

## Reproduced (executed)

| Run | Result |
|---|---|
| Strict apply on two clones | clean |
| battery-37, default and generic plans | 373 checks pass, both |
| races disconnect-37 | every leg passes |
| terms-37.py | 0 failures |
| batteries 19, 24, 26, 33, 34 as ported | 172, 355, 428, 249, 273 pass |
| Schemas and seed embedded in the patch; the yaml's sha256 | match |
| Frozen files other than the patch, battery-37 and mutations-37 | identical to r5 |
| ported races of -24, -26, -34; mutations-37.py; ci.sh | not run |

## Probe results

Each ran inside battery-37's own transaction, before its Q section, ending in ROLLBACK. `lg()` writes a ledger row under another, `st()` moves the payment's status; the rest are the battery's helpers. The notice N1 went out before today by about 12 days.

```
A1 10 returned 40 days ago, 10 more today                                    23514 [R2o]
A2 5 returned 40 days ago; 15 taken back today as adjustment; status nsf     ACCEPTED
A3 the same, status reversed with code R01                                   23514 [R2o]
A4 the same, reversed with no code                                           ACCEPTED
A5 returned 40 days ago, undone, returned again today                        23514 [R2o]
A8 returned 13 days ago                                                      ACCEPTED
A9 returned 11 days ago                                                      23514 [R2o]
F1 notice on 7b, payment meant for 7c; both correct 7a                       23514 [R2o]
F2 payment meant for an unrelated bill                                       ACCEPTED
F3 payment meant for 7a, written by tally_app                                23514 [R2o]
F4 a corrected bill inside, at other premises                                ACCEPTED
F5 a corrected water bill inside                                             ACCEPTED
```

Short reproduction of A1 and A3 (`undone`, `cash`, `aged` and `cut` are the battery's):

```sql
-- A1: cash(10); aged('40 days'); then a second nsf row of 10 under the payment's entry; cut('N1')
INSERT INTO public.account_ledger (id, tenant_id, customer_id, transaction_date, transaction_type, description, amount, reference_type, reference_id, reverses_ledger_entry_id, reversal_reason)
VALUES (pg_temp.id('U2'), pg_temp.u('a1'), pg_temp.u('c1'), pg_temp.today(), 'nsf', 'opus', 10, 'payment', pg_temp.id('PC'), pg_temp.id('PCL'), 'opus');
-- A3: cash(5); aged('40 days'); the same row as 'adjustment' of 15; then
UPDATE public.payments SET status = 'reversed', return_code = 'R01', status_cause_id = pg_temp.id('U2') WHERE id = pg_temp.id('PC');
-- then cut('N1')
```

The planted faults of S2, in `enforce_disconnect_rules_cited`:

```
SELECT max(l.created_at) AS at   ->  SELECT min(l.created_at) AS at
public.invoice_lineage_root(x.id) = public.invoice_lineage_root(p.restricted_to_invoice_id)
  ->  p.restricted_to_invoice_id IN (x.id, (SELECT i.replaces_invoice_id FROM public.invoices i WHERE i.id = x.id))
(p.status = 'reversed' AND p.return_code IS NOT NULL)  ->  (p.status = 'reversed' AND p.return_code IS NOT NULL AND back.at IS NULL)
```
