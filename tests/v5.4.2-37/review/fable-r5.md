# Fable review: v5.4.2-37 r5 (when service may be cut off)

**Verdict: not yet, narrowly.** Nothing blocking. Three things to fix, all small. One of them (S1) is a sentence in text that is fixed for good at the mirror, so it should go in first; the other two can go with it or follow. No new design, and I see no need for another full round.

Date 2026-12-30. Reviewer worked alone; `opus-r5.md`, `codex-r5.md`, `codex-r5.log` and `codex-r5-probes/` were not read.

## What was done

- **Hashes (executed).** The brief matches its `.md5` (`6befbbcf…`). All 36 entries in its two tables matched at the start (12:33 CST).
- **One thing to know (executed).** At 12:39 CST the working tree changed under me, not by my hand: `law/disconnect/disconnect_rules.yaml` and `disconnect_rules.seed.sql` (reviewed in place) no longer match the brief, and `sql/v5.4.2-37-cutoffs.sql`, `battery-37.sql` and `mutations-37.py` show as modified. The frozen review copies are untouched, and the committed law files (`git show HEAD:`) still have the brief's md5s. Everything below is about the frozen r5 files and the law files as committed. The seed file as committed is embedded verbatim in the frozen patch (checked). The diff of the yaml, which I saw when checking, adds a sentence on the subject of S1; I had written S1 before seeing it.
- **Clones.** `rv37fable` and `rv37fabler`, made as the brief says (TEMP revoked, patch applied strictly, exit 0). Both dropped at the end, and my copy of the patch removed from the container. No role was changed; `ci.sh` and `mutations-37.py` were not run; `tally` and `ci_*` were not written.
- **Reproduced (executed).** `battery-37-frozen-r5.sql`: 355 PASS, and 355 again with `plan_cache_mode=force_generic_plan`. `disconnect-37-frozen-r5.sh` on `rv37fabler`: 12 legs pass. `terms-37.py` (live copy, byte-identical to the frozen one): 0 failures, run at 12:42 against the law files as they then stood.
- **Probes (executed).** Built on the battery's own fixtures: the frozen battery up to line 1091 (or 1329 for the close floor), then a helper that runs a statement in a subtransaction and prints ADMITTED or REFUSED with SQLSTATE and message, then ROLLBACK. Five faults were planted by hand on `rv37fable`, one at a time, the battery run each time, and the function restored (the two bodies' md5s again equal the manifest's: `40b5562f…`, `9e4fe888…`).
- Two leaked `crystaldba/postgres-mcp` containers were running throughout; I left them alone.

---

## Should fix

### S1. The new pledge sentences can still be read two ways for a short pledge nobody accepted (source reading; the law row's note is seeded once)

r5 says, in the Texas residential row's `source_note`, the comment on `disconnect_rules`, the comment on `agency_pledge_acceptances` and the example file:

> A pledge protects the amount pledged to the later of the billing period's end and the agency's pay-by date; what it does not cover, to the end of the billing period (Kyle, 2026-12-02).

This answers r4 (which money the named end belongs to). But the second half is said of every pledge, and the same row says `short_pledge: when_made_up_or_accepted`. Take a customer who owes $200, with a $120 pledge that the customer has not topped up and no operator has accepted:

- Reading A: the pledge protects nothing (that is what `short_pledge` says, and Kyle's third sentence: "a short pledge doesn't protect on its own"). The customer can be cut off this month.
- Reading B: the $80 the pledge does not cover "is protected to the end of the billing period" (the new sentence, word for word). The customer cannot be cut off until the period ends, pledge accepted or not.

The two differ on whether a household is cut off this month. Kyle's ruling supports A: his "a delinquent amount the pledge doesn't cover can ground a cut-off once the billing period ends" sits beside "a short pledge doesn't protect on its own", so the first must be about a pledge that protects (one made up, one accepted, or one that was enough when debt has since been added). The frozen text does not say so.

Fix: half a sentence wherever the new sentence stands, for example "a short pledge protects nothing, not even to the end of the billing period, until the customer pays the rest or the utility accepts it". The table comments can be reissued at any time; the law row's `source_note` cannot (`rule_row_seed` inserts, finds unchanged, or raises), which is why this belongs before the mirror. The uncommitted edit to the yaml that appeared at 12:39 seems to do exactly this; it is not part of the frozen r5.

Two smaller points on the same words (notes, not conditions):
- **A pledge with no agreement on file.** The new comment on `disconnect_rules` says of `pay_by_date`: "the agency agreement's; without one, the billing period's end". The comments mirrored with -24 say such a pledge is in state `no_agreement`, "unevaluable for -26", which blocks a cut-off. One says protection ends with the billing period, the other that the cut-off is blocked until someone files an agreement. The plan's contract list takes the first. A line in the contracts at the mirror saying that -37's reading replaces -24's would settle it; a comment can be reissued later.
- **The weekend.** Kyle's ruling moves a pay-by date that falls on a weekend to the next business day. The r4 plan leaves that to the core, which is right (the schema counts no working days); nothing in the patch's own text says it, so the contract line carries it alone.

The rename to `later_of_billing_period_and_pay_by_date` is complete (executed): the old value is refused by the schema ("is not one of billing_period, later_of_billing_period_and_pay_by_date, pay_by_date"), the new one admitted, and the comparison uses the new name.

### S2. Four clauses of the r5 rules that no behaviour check covers (executed)

Each fault was planted alone and the battery run: all 350 behaviour checks before H5 passed, and only the body-hash check (H5) noticed.

| Fault planted | What it would do | Weight |
|---|---|---|
| Bounced-payment rule: `AND l.created_at >= n.sent_at` removed from the ledger clause | A part of an agency's payment returned on the ledger **before** a notice went out would spend that notice and every later one. The mend Kyle ruled (send a fresh notice) would never work: the customer could not be cut off again while that payment stays posted | the heaviest: it refuses for good |
| Bounced-payment rule: `l.transaction_type = 'nsf' AND` removed | The utility's own correction under an agency's payment (an adjustment) would count as the bank returning it | refuses an honest cut-off |
| Days between steps: `v_begun := least(...)` made `greatest(...)` | A second step first sent too soon, then sent again later, would be counted from the later sending | lets a short wait through |
| Close floor: `AND NOT n.is_load` removed | A notice brought over from the old system would hold a rule open | harmless direction, but the plan's row 5 names it |

The first is real on the unfaulted r5, the right way round (executed, probe O12): half an agency's payment returned on the ledger 40 days ago, the payment still posted, the notice sent 10 days ago: ADMITTED. Control O13, the return 5 days ago: REFUSED [R2o]. The battery cannot reach it through the application in one transaction (a notice cannot be sent after it is recorded, [L1a]); it needs the ledger rows' time set by the owner, as `bounced()` already does for a payment's. The second, on the unfaulted r5 (O10: ledger adjustment, payment ended `reversed` with no bank code): ADMITTED, as it should be; the battery's D2p19 tests this with no ledger rows at all.

Two more faults I planted change nothing a caller can see, so they need no check (predicted for the first, executed for the second): the floor's `greatest(d.earliest, t.effective_from)` made `d.earliest` (it matters only for a close on the row's own first day), and the overlap test in place of "contains the UTC day" (a row already closed is not closed again).

### S3. Between two steps, a first notice in the daytime and a second in the evening still pass a day short (executed; old, not new in r5; the header's limit describes only the other side)

r5 fixed what r4 broke: two evening sendings are now moved together (D2n11, D2n12, and my K0: REFUSED). What remains is the mirror case, present since r1. The count is the larger of the UTC count and the count with both moved back. Where the first went out after 10:00 UTC and the second before it, the UTC count wins, and it is one more than the days that passed anywhere in the United States.

Rule: step n1 waits 3 calendar days before n2.

| Probe | n1 sent | n2 sent | Days in every US zone | r5 |
|---|---|---|---|---|
| K1 | day 0, 18:00 UTC (noon in Texas) | day 3, 01:00 UTC (7 p.m. in Texas, day 2) | 2 | **ADMITTED** |
| K2 | day 0, 23:55 UTC (5:55 p.m.) | day 3, 00:05 UTC (6:05 p.m., day 2) | 2 | **ADMITTED** |
| K3 | day 1, 04:30 UTC (11:30 p.m. Eastern, day 0) | day 3, 06:00 UTC (1 a.m. Eastern) | 3 in the East | REFUSED (the limit the header states) |
| K5 | day 1, 05:30 UTC (11:30 p.m. in Texas, day 0) | day 3, 07:00 UTC (1 a.m. in Texas) | 3 in Texas | REFUSED (the same limit; it is not only the East) |

K2 is an evening batch that starts ten minutes apart around 6 p.m. Central in winter (7 p.m. in summer): the hour 00:00 UTC is a likely one for a nightly job. The stakes are low: the Texas law row has one step, so this touches only a city's own two-step tariff, and the core counts local days in any case. But the limit as written (L1) says the allowance moves an early sending back; it does not say the UTC count can add a day that passed nowhere.

One formula closes both sides and drops the limit's last sentence: count the days in each US zone, and take the most.

```
(SELECT max(((v_first_at - make_interval(hours => h)) AT TIME ZONE 'UTC')::date
          - ((v_gone_at  - make_interval(hours => h)) AT TIME ZONE 'UTC')::date)
   FROM generate_series(4, 10) h)      -- Atlantic to Hawaii
```

with `v_gone_at` the earlier step's last `sent_at` and `v_first_at` this step's first (a shift by a constant keeps their order, so the two timestamps are enough and `v_begun`, `v_since` go). Computed for every case above and the battery's four (executed, as a query): K1 2, K2 2, K3 3, K5 3, D2n8 2, D2n9 3, D2n11 2, D2n12 3, and a batch five minutes later the second night 2. So every existing check keeps its result, K1 and K2 are refused, K3 and K5 admitted, and the plan's objection to my r4 condition (a batch that starts five minutes later) does not arise. If it is left as it is, say in L1 that a later sending before 10:00 UTC, after an earlier one past it, counts a day more than passed.

Also: the R2k message prints the two UTC days, which in K3 and K5 show "2 days" for a refusal made on another count. Harmless.

---

## Notes

- **N1. Every r4 finding is answered (executed).** Row by row of the plan: (1) a return on the ledger, in part or whole, with the payment still posted: REFUSED [R2o] (O0, and the battery's D2p22, D2p23); a return half undone still counts (O3); undone and returned again counts (O4); wholly undone does not (D2p35). (2) A refund to the agency that came back: D2p26. (3) A payment meant for the bill around the notice's, for a water bill, for other premises, for a water line: D2p27 to D2p32; one meant for a fee line of the notice's own bill counts (O11). (4) Two evenings: D2n11, D2n12, K0. (5) The floor after an evening's sending: the floor is the day before (F1b), a close on the day itself is admitted (F0) and a day earlier refused (F1); 09:59 UTC admitted, 10:00 refused (F2, F2b); a copy holds nothing (Q1d). (6) A draft beside a fee's bill: D2p21, N4k, G0. (7) A bill with no day of issue: D2p33, G4. (8) and (9): S1 and S2 above.
- **N2. The bounced-payment rule reads the ledger by a contract (executed, O1).** Half an agency's payment taken back and keyed as an `adjustment`, the payment still posted: ADMITTED. The plan says so (a bank's return is keyed as `nsf`; a `reversed` with no bank code is the utility's own). The ledger's own guard keys on the sign, not the type, so nothing in the database makes an operator choose `nsf`. The contract line at the mirror is what stands between a mis-keyed return and a cut-off on a spent notice; it should say that plainly.
- **N3. A payment meant for the bill beside the notice's (executed, O5, O6).** Notice about the consolidated bill, returned payment meant for a gas bill inside it at these premises: REFUSED. Notice about one bill inside it, returned payment meant for another gas bill inside it at the same premises: ADMITTED. This is inside the second reading the plan puts to Kyle (a payment meant for another bill does not spend this bill's notice); I still think that one is a question for him and not a rule to settle here, and the plan lists it, so nothing more is needed.
- **N4. Drafts, discarded drafts and bills with no day of issue: the two functions now agree (executed).** With a fee's bill here still owed, and beside it a gas bill that is:

  | The gas bill beside it | `disconnect_services` (the notice) | The cut-off on that notice |
  |---|---|---|
  | in draft | {gas,water} (G9) | ADMITTED (G0) |
  | void, never issued | {gas,water} (G7) | ADMITTED (G2) |
  | issued 100 days ago, now void | NULL: no notice (G8) | REFUSED [R2l] (G3) |
  | brought over with no day, still owed | {gas} | ADMITTED, on the gas bill (G4) |
  | brought over with no day, paid | {gas} | REFUSED [R2l] (G5) |
  | issued after the notice went out | (not there at the notice) | ADMITTED (G1); also once paid (G1b) |

  The last row is a change from r4, which refused it: a gas bill issued after the notice no longer spoils the notice the fee's bill stands on. That follows from "a draft has charged nothing" and I think it is right. One reading is shared by both functions and by -36: a void bill with no day of issue is taken as never issued. A bill brought over without its day and then voided is therefore read as a discarded draft, and a fee's bill beside it keeps the notice alive, where the same bill with a day would end it (G2 against G3). Rare (a consolidated bill, loaded, voided after a notice), and the convention is -36's, not this patch's.
- **N5. The close floor (executed and by source).** It counts only the customer's own disconnection notices, by the earliest day each may have been. The header's L10 still says a row "is not closed on or before a day a notice it governs went out"; after an evening's sending it now can be closed on that UTC day. A word in L10 would keep the two in step.
- **N6. The time compared on the ledger (source).** The ledger entry's time is its transaction's start (L7); a notice's is when it left. A return keyed in a transaction that began before a notice left, and committed after, reads as before the notice. Seconds wide, and the status clause has the same shape; the core serialises these, as the header says of the other races.
- **N7. No path around the changed rules found.** The return's time is stamped by the database for the application (both the status and the ledger entry); `nsf` and `reversed` are terminal; a line restriction requires a bill restriction and the line to be on that bill (`payments_restriction_agency_check`, `payments_restricted_line_fkey`), so a line cannot point elsewhere; an `nsf` ledger row must name the entry it reverses, so it is always in its payment's tree.

---

## The brief's five questions

1. **Is every r4 finding answered?** Yes (N1). The pledge wording is answered for "which money", and leaves one case open (S1).
2. **Did r5 break or loosen anything, or refuse an honest act?** No. The one behaviour that moved without a finding asking for it (a gas bill issued after the notice, N4) moved the right way.
3. **A path around a changed rule?** None found (N7). The ledger reading rests on how a return is keyed (N2).
4. **The tests.** Four clauses with no behaviour check, one of them the clause that keeps the bounced-payment rule mendable (S2). The checks I traced fail without their fix for the reason their label gives; I did not re-run the author's planted faults.
5. **Costly after the mirror.** The law row's `source_note` (S1). The pledge values and the acceptance table are as r4 left them and I have nothing new against them. Everything else here is a function body or a comment.
