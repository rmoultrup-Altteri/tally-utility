Reviewed commit `51a35cc` against its parent and all three round-44 reports, limited to the confirmation scope. This was source inspection and arithmetic/date verification; no database tests were run.

**Blocking: none.**

**Should-fix**

1. **The new installment-payment rule needs to distinguish money allocated to the plan from other payments.**

   [collections.md:103](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:103) says the core determines paid installments from “the payments since the plan’s first day, earliest installment first.” Taken literally, this includes payments outside the covered balance.

   The common example pays $54.75 before establishing the $150 plan on the same day ([collections.md:105](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:105)). GP-36 then pays February’s $135 bill on March 22 ([collections.md:112](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:112)). Both payments meet the stated date filter, but neither pays the plan’s installments. Counting them would contradict the April installment remaining unpaid in (a).

   **Correction:** say that installment satisfaction uses only amounts allocated to the plan-covered debt, after customer directions and the provisional allocation order have been applied, net of reversals. Exclude the payment made outside the plan when establishing its opening balance. Finding 20 correctly identifies the missing persisted linkage; the interim core rule must not imply that payment dates alone supply it.

2. **SCN-0235(a3) does not cover the requested short-payment case with both obligations overdue.**

   Round-44 Fable S7 explicitly requested a payment insufficient to cover an overdue installment and an overdue current bill ([fable.md:61](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/review/2026-12-30-collections-7/fable.md:61)). The added case pays $70 on April 8, while March’s bill is not due until April 25 ([collections.md:114](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:114), [collections.md:119](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:119)).

   Its arithmetic is correct, but it does not test competing arrears and their different grace deadlines.

   **Correction:** retain (a3), and add the requested branch with both obligations overdue but still within grace. State the allocation, remaining balances, and resulting breach deadline under the provisional rule. A May 3 payment, with April’s installment already paid but March’s bill and May’s installment unpaid, provides that overlap.

**Nit**

3. **SCN-0236(b2) makes the post-midnight break unconditional after describing a timely payment.**

   [collections.md:137](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:137) says a payment before midnight keeps the plan, then says “the first check after midnight records the break.”

   **Correction:** add “if the installment remains unpaid” to the latter sentence. This makes the two boundary outcomes unambiguous.

**Round-44 findings otherwise fixed or soundly handled**

| Area | Confirmation |
|---|---|
| Calendar expiry, completion, and shorter renewals | The opening now distinguishes the core’s no-expiry rule from the database’s admitted lapse path; (c), (d), and finding 19 expose the consequences. The ordinary-user/supervisor renewal outcomes match [tu.sql:58652](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58652), [tu.sql:58664](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58664), and [tu.sql:58690](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58690). A recorded lapse notice is additionally required after go-live by [tu.sql:60364](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60364). |
| Bounced down payment | SCN-0238(b) now distinguishes the refused missed-installment route, admitted evidence-based breach, and supervisor cancellation. These match [tu.sql:58610](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58610), [tu.sql:58621](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58621), and [tu.sql:58652](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58652). The $54.75 remaining catch-up amount is correct. The policy question is explicitly provisional and Open for Kyle. |
| Wrongful break and notice | The drop-box evidence and counting policy are now stated. The sending remains immutable ([tu.sql:59736](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:59736)); the core must reject its reuse despite the database admitting the specified May 12 example. April 12 to May 12 is exactly 30 days, and -37 rejects only ages greater than 30 ([v5.4.2-37-cutoffs.sql:3488](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3488)). Finding 14 captures this gap. |
| Two bills and their notices | SCN-0237(b) now names separate notices and explains the directed payment’s consequence. The paid-bill refusal matches [v5.4.2-37-cutoffs.sql:3462](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3462). |
| Dispute protection expiry | **May 3 is correct**, counting March 5 as day 1. The prior Codex report’s May 4 recommendation was incorrect. The revised case follows SCN-0170’s provisional due-date treatment ([disputes.md:60](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:60)); both June 5 and the alternative May 14 breach dates calculate correctly. |
| Signed terms and approval routing | SCN-0238(c) and findings 16/18 now make the signed-versus-filed terms question provisional and Open for Kyle, while retaining Ryan’s implementation question and the AC-70 conflict. The later-date citation check remains accurately described ([tu.sql:64242](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:64242)). |
| Pecan Flat exemption and renewal | The narrower exemption is now an explicit invented city policy; finding 17 identifies its mismatch with the customer-wide stored description ([tu.sql:62961](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:62961)). May 10, the September–December replacement schedule, the skipped August penalty, and the subsequent $6 penalty are consistent with the stated assumptions. |
| Finding 10 and remaining qualifications | Finding 10 now correctly limits the closure to calendar-day notices: -37 compares date subtraction with the numeric wait ([v5.4.2-37-cutoffs.sql:3506](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3506)). Findings 13 and 18 capture the missing prior-notice policy and open money questions. The municipal-law wording, dispute citation, build-status labels, and deferred returned-check cases are corrected or explicitly accounted for. |

The new monetary calculations and grace windows check out. Mechanical verification found no mismatches among the file’s 134 explicit weekday/date pairs. April 11 at 7:30 p.m. Central is April 12 at 00:30 UTC, so the new local-day boundary is correctly chosen.

**Verdict: not ready.** Clarify the installment-payment derivation and complete the requested competing-arrears case; also qualify the post-midnight sentence.