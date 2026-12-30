# Fable review: v5.4.2-37 r6 (when service may be cut off)

**Verdict: ready.** Nothing blocking, and nothing that is fixed at the mirror is still wrong. One should-fix item: two behaviour checks to add to the battery (S1). It changes no patch code and needs no further review round; it can go in with the mirror or after it.

Date 2026-12-30. Reviewer worked alone; `opus-r6.md`, `codex-r6.md`, `codex-r6.log` and `codex-r6-probes/` were not read.

## What was done

- **Hashes (executed).** The brief matches its `.md5` (`9f5a0772…`). All 36 entries in its two tables matched at the start and again at the end. The seed file is embedded verbatim in the frozen patch, and the sha256 the patch names for `disconnect_rules.yaml` (`b8982c2a…`) is the file's.
- **Clones.** `rv37fable` and `rv37fabler`, made as the brief says (TEMP revoked, patch applied strictly, exit 0). Both dropped at the end, and my copy of the patch removed from the container. No role was created, dropped or altered; `ci.sh` and `mutations-37.py` were not run; `tally` and `ci_*` were not written. Inside my probe transactions (all rolled back) I granted EXECUTE on my own temporary helper functions to `tally_app`; that is a privilege on a temp object, not a role change.
- **Reproduced (executed).** `battery-37-frozen-r6.sql`: 373 PASS, and 373 again with `plan_cache_mode=force_generic_plan`. `disconnect-37-frozen-r6.sh` on `rv37fabler`: all legs pass. `terms-37.py` (byte-identical to the frozen copy): 0 failures.
- **Probes (executed).** Built on the battery's own fixtures (the frozen battery up to line 1098, or 1366 for the close floor), then a helper that runs a statement in a subtransaction and prints ADMITTED or REFUSED with SQLSTATE and message, then ROLLBACK. Six faults were planted by hand on `rv37fable`, one at a time, the battery run each time, and the function restored (its body's md5 is again the manifest's, `5d173475…`).
- Scratch files: `/private/tmp/claude-501/s/442918085372/scratchpad/fable-r6/` (`run1.sql`/`.out` timing, returned payments, corrected bills; `run2` close floor; `run3`; `mut.py` the planted faults).

---

## Should fix

### S1. Two clauses of the new returned-payment rule have no behaviour check (executed)

Each fault was planted alone and the battery run. All 368 checks before H5 passed; only the body-hash check (H5) noticed.

| Fault planted | What it would do | A check that would catch it |
|---|---|---|
| `greatest(back.at, CASE` made `greatest(CASE WHEN p.status = 'posted' THEN back.at END, CASE` (the ledger's day is read only while the payment is still posted) | The ordinary bounce would stop spending the notice: the bank's return is on the ledger **and** the payment has ended as `nsf`, both after the notice. This is how the application records nearly every return | `refuses_at`: `pg_temp.cash(20, 'nsf') || '; ' || pg_temp.cut('N1')`, expecting [R2o] |
| `SELECT max(l.created_at)` made `min` | Half an agency's payment returned before the notice, the other half after it: the cut-off would go ahead on the spent notice | `refuses_at`: `cash(10)`, `aged('40 days')`, then a second `nsf` row of 10 under the payment's entry today, then `cut('N1')`, expecting [R2o] |

On the unfaulted r6 both come out right (probe O12: REFUSED [R2o]; probe O3: REFUSED [R2o]). The battery has the ledger alone (D2p22, payment still posted), the status alone (D2p13, no ledger rows) and the pair with the return before the notice (D2p38), but not the pair after the notice, which is the common one. The first row is the one worth having: it is the path Kyle's ruling is about.

Four other faults I planted were caught as they should be: the status's day read beside a ledger return (D2p38 fails), bills compared by id and not by family (D2p43), the zones cut to 5 to 9 hours (D2n15), and the days counted from the earlier step's first sending (D2n7).

---

## Notes

- **N1. Each r5 finding is answered (executed, by the plan's rows).**
  1. *The short pledge sentence.* The Texas residential row's note now reads: "A short pledge protects nothing, not even to the end of the billing period, until the customer pays the rest or the utility accepts it (Kyle, 2026-12-02)", after the sentence it qualifies. The yaml, the seed file and the embedded row agree. The comment on `disconnect_rules` says the same and limits the billing-period end for uncovered money to Texas. This is the wording I asked for; the customer who owes $200 with an unaccepted $120 pledge is now plainly unprotected, as Kyle's third point says.
  2. *A returned payment meant for a bill since corrected.* Notice about the correction, payment meant for the bill it replaced: REFUSED [R2o] (L1; the battery's D2p43 to D2p45). Meant for the correction itself: REFUSED (L2). Meant for an unrelated bill: ADMITTED (L3). The other direction cannot arise: a notice whose own bill has since been voided and corrected is refused before the payment is looked at ("has been paid or voided; what is owed now needs its own notice", [R2l]; L4, L5). So the family comparison needs to look only where it does.
  3. *The days between two steps.* The formula is the one I proposed. With a 3-day wait:

     | Probe | First notice | Second notice | r5 | r6 |
     |---|---|---|---|---|
     | K1 | noon in Texas, day 0 | 7 p.m. in Texas, day 2 | admitted (a day short) | **REFUSED** |
     | K2 | 23:55 UTC day 0 | 00:05 UTC day 3 | admitted | **REFUSED** |
     | K3 | 11:30 p.m. Eastern, day 0 | 1 a.m. Eastern, day 3 | refused (honest) | **ADMITTED** |
     | K5 | 11:30 p.m. in Texas, day 0 | 1 a.m. in Texas, day 3 | refused (honest) | **ADMITTED** |
     | K6 | 7 p.m., and 7:05 p.m. two evenings on | | refused | REFUSED |
     | K7 | noon, and noon three days on | | admitted | ADMITTED |

     The existing D2n8, D2n9, D2n11, D2n12 keep their results. The header's L1 no longer carries the sentence about two early sendings, rightly.
  4. *The ledger's day before the status's.* Returned on the ledger 40 days ago, payment still posted: ADMITTED (O1). The same with the status moved to `nsf` today: ADMITTED (O2; r5 refused it). Returned today: REFUSED (O7). Returned 40 days ago and half undone today: ADMITTED, by the day of the return (O6). A second return today, wholly undone, beside an old one that stands: ADMITTED (O4). Status alone, no ledger rows: 40 days ago ADMITTED, yesterday REFUSED (O8, O9).
  5. *Clauses without a check.* The ones r5 named now have one each; see S1 for the two the new code brought.
  6. *A return recorded while a cut-off is decided.* Stated as L13.
- **N2. The clause removed from the close floor did nothing (executed, F0).** A tariff row cannot be closed on its own first day at all (`disconnect_tariffs_rule_range_check`), with or without a notice, so "not before the row's first day" could never decide anything. After an evening's sending the row closes on that UTC day and not a day earlier (F1, F2); 09:59 UTC admits a close that day, 10:00 refuses it and admits the next (F3 to F5). L10 now says "the earliest day it may have been", which settles my r5 note.
- **N3. A payment reversed with the bank's code still goes by the status's day (executed, O10).** The plan says so. A reversed payment's ledger row is an adjustment, not an `nsf` row, so there is no ledger day to prefer; the status's day is the only one. Reversed without a code: ADMITTED (O11), as before.
- **N4. "Any US zone" is the fifty states and the Atlantic territories (executed, K8, K9).** The count runs from 4 to 10 hours behind UTC. American Samoa (11 behind) and Guam (10 ahead) are outside it: a pair that is 3 dates apart there and 2 everywhere else is refused. No gas utility is in reach of it, a later sending mends it, and the core counts local days. A word in the comment ("the states and Puerto Rico") would make the claim exact; not a condition.
- **N5. The refusal's message can read oddly (executed, K1).** It prints the two UTC dates: "step n2 went out 2026-12-17, and step n1 before it 2026-12-14; that one waits 3 calendar_days". The dates are 3 apart and the refusal is right (2 days passed in every US zone). An operator will wonder. The message could say "counted where it was sent". A function body; any time.
- **N6. Two comments still carry the old sentence alone (by reading).** The comment on `agency_pledge_acceptances` ("what the pledge does not cover is protected to the end of the billing period only") is about an accepted pledge, so it is not wrong, but it is not limited to Texas as the other now is. The header of `law/disconnect/examples/disconnect.tx_residential.yaml` (line 5) has the sentence without the new one after it. Both can be reissued at any time; neither is the seeded row.
- **N7. The row's note and the question still with Kyle (by reading).** The note says an uncovered amount is protected to the end of the billing period, and names two other readings as awaiting Kyle. What accepting a short pledge does for the uncovered amount is also with him (the r5 plan's first reading) and the note does not list it as open. The brief puts this among the known limits and says the mirror may wait for his answer; I agree it is the one sentence in the seeded row that his answer could still move, so waiting for it before the mirror is the cheap course.

---

## The brief's three questions

1. **Is each r5 finding answered?** Yes, all six rows (N1), each run.
2. **Did r6 break or loosen anything r5 had right, or refuse an honest act?** No. The battery's earlier checks all pass, the two honest pairs r5 refused are admitted, and the two short pairs r5 admitted are refused. The only honest act still refused is the far-territory pair in N4.
3. **Is anything that is fixed at the mirror still wrong?** No. The law row's note says what Kyle ruled; the pledge terms (`later_of_billing_period_and_pay_by_date`, `when_made_up_or_accepted`) and the acceptance table's key and columns are unchanged since r5, where I had nothing against them. See N7 for the one sentence Kyle's pending answer could touch.
