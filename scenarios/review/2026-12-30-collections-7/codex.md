**Verdict: not ready.** The figures and dated examples check out, but the report needs corrections to its approval routing, two enforcement claims, and the coverage of protection boundaries.

1. **Blocking — SCN-0238(c) changes a settled rule without putting the contractual conflict to Kyle.**

   [collections.md:164](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:164) instructs the core to honor the signed ten-day grace despite citing the newer five-day tariff, and routes the question only to Ryan. That conflicts with the rule recorded at [DECISION-LOG.md:140](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:140) and AC-70 at [APPLICATION-CONTRACTS.md:504](/Users/ryanscomputer/code/tally-utility-scenarios/application/APPLICATION-CONTRACTS.md:504).

   The SQL does require the later citation: `enforce_payment_plan_rules` uses the later date at [tu.sql:64246](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:64246), and activation rechecks it at [tu.sql:64310](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:64310). Its failure to calculate grace does not resolve which contractual terms govern.

   **Correction:** retain the ten-day outcome explicitly as provisional and customer-protective, mark the conflict **Open (Kyle)**, and include it in finding 18. Ryan can also decide the recording/implementation consequence.

2. **Should-fix — SCN-0239(d)’s supervisor gate needs an expiry-type assumption, not just end dates.**

   [collections.md:181](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:181) says the earlier-ending renewal requires a supervisor “where both plans carry an end date.” The actual condition additionally requires the successor’s `expiry_type = 'calendar'`: [tu.sql:58690](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58690). An event-expiring successor with an earlier end date bypasses that gate; activation then continues through the schedule checks and status transition.

   Conversely, a calendar-expiring successor replacing an event-expiring predecessor triggers the gate even without an earlier numerical end date.

   **Correction:** state that these examples use calendar-expiring enrollments with their last installment dates as end dates. Include ordinary-user refusal and supervisor-with-evidence acceptance in (d).

3. **Should-fix — Finding 10 overstates how completely -37 closes the short-notice defect.**

   [collections.md:198](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:198) calls the defect closed without qualification. The new guard obtains the original rule’s numeric wait, then compares it with **calendar-date subtraction**, without interpreting its unit: [v5.4.2-37-cutoffs.sql:3506](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3506).

   Thus Gulf Plains’ notice mailed Wednesday February 3 naming Tuesday February 9 still passes this particular guard: six calendar days satisfy the numeric five, although only four working days separate the dates under the scenario’s counting convention. Waiting longer does not make that original warning valid under the stated policy, but the database does not permanently reject it. SCN-0233 already acknowledges this division of responsibility at [collections.md:71](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:71).

   **Correction:** say the calendar-day case in SCN-0232(e) is closed; permanent rejection of a working-day-short notice remains a core obligation.

4. **Should-fix — The exemption’s scope must be a stated utility choice or an Open money question.**

   [collections.md:179](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:179) resolves the acknowledged ambiguity by charging a current unpaid bill while exempting only plan-covered debt. Finding 17 nevertheless says the scope is unsaid.

   The stored exemption contains program codes and a citation, not debt scope: [tu.sql:62239](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:62239). Choosing the narrower interpretation changes the customer’s penalty; it is not bookkeeping.

   Pecan Flat’s cast entry can support an **invented, explicitly limited policy for Pecan Flat**. It does not establish that interpretation for every program exemption.

   **Correction:** label the narrow scope as Pecan Flat’s stated policy, with no inferred default elsewhere. If the intent is a platform-wide interpretation, send it to Kyle as Open and provisionally avoid the disputed additional penalty.

5. **Should-fix — SCN-0237(c) needs the protection-expiry-before-resolution branch.**

   [collections.md:149](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:149) explains what happens when the dispute is decided against GP-38, but does not cover the sixty-day protection ending while the dispute remains open.

   The cited rule expressly uses the earlier of resolution and the sixty-day period: [tac7-45.txt:494](/Users/ryanscomputer/code/tally-utility-scenarios/application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:494). SCN-0170 distinguishes an open dispute from continuing protection and already routes the ensuing due-date question to Kyle: [disputes.md:49](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:49), [disputes.md:60](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:60).

   **Correction:** add a branch where the March 5 bill’s protection runs through May 4 under the existing scenarios’ convention, with the dispute unresolved. Carry forward SCN-0170’s provisional due-date treatment and start the plan’s arrears grace from the resulting delinquency boundary. An open dispute alone must not become indefinite plan protection.

6. **Should-fix — Add a local-midnight grace-boundary test.**

   SCN-0236 tests April 9 and April 13 around an April 11 grace end, but never tests the boundary itself: [collections.md:124](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:124).

   The event guard dates transitions using UTC and does not enforce tariff grace: [tu.sql:58585](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58585), [tu.sql:58610](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58610). AC-69 explicitly assigns local-day protection to the core: [APPLICATION-CONTRACTS.md:493](/Users/ryanscomputer/code/tally-utility-scenarios/application/APPLICATION-CONTRACTS.md:493).

   **Missing case:** run the breach evaluator at 7:30 p.m. Central on April 11, when UTC already says April 12. It must record no breach. A payment received before local midnight must preserve the plan; without payment, the next local-day evaluation may breach it. This catches an implementation that passes every existing daytime example but cuts the grace short.

7. **Nit — Narrow the municipal-law statement and correct the dispute citation.**

   “No law binds a city’s payment plan” at [collections.md:169](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:169) is broader than the cited jurisdictional exclusion supports. Say that **§7.45’s deferred-payment-plan requirements do not bind Pecan Flat under the stated municipal classification**. The [Texas Utilities Code definition](https://statutes.capitol.texas.gov/docs/UT/htm/UT.101.htm) does not establish general immunity from law or validate every possible municipal penalty arrangement.

   Also, the “not required to pay” language cited as §7.45(6)(D)(i) at [collections.md:139](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:139) is in **(ii)**.

8. **Nit — Make the build-status labels agree.**

   [collections.md:9](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:9) labels -37 “designed, not built” immediately before saying it is built and under second-round review. [cast.md:166](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:166) still says “not yet built.”

   **Correction:** consistently use “built in the standalone patch, under review, not mirrored.”

The principal implementation claims otherwise have the following support. These are source inspections, not executed database tests.

| Claim checked | Evidence and result |
|---|---|
| Plan terms and installments freeze after activation | [tu.sql:58476](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58476). Updates/deletes reach the enrollment-status refusal. |
| Activation requires a complete, ordered schedule totaling the covered amount | [tu.sql:58705](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58705). Missing terms/installments, numbering/date disorder and unequal sums are refused. |
| Completion requires a supervisor and evidence; terminal states cannot reopen | [tu.sql:58648](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58648), [tu.sql:58572](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58572). Supports SCN-0235 and finding 14. |
| A missed installment must fall on/after recorded activation; other breach causes use textual evidence | [tu.sql:58607](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58607). Supports SCN-0238(b)’s missed-installment refusal and finding 15. It does **not** prevent a wrongly labeled `new_arrears` breach. |
| Renewal supersedes the active predecessor atomically; a second active plan is refused | [tu.sql:58729](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58729). Supports SCN-0239(c), subject to the expiry-type correction above. |
| A break notice is a supported sending kind | [tu.sql:59202](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:59202). Its existence does not supply a tariff notification obligation. |
| The old notice in SCN-0236(e) can pass -37’s record checks | [v5.4.2-37-cutoffs.sql:3460](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3460), [v5.4.2-37-cutoffs.sql:3488](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:3488). The bill remains unpaid, no earlier cut-off consumed the notice, and its age is within thirty days. Whether it should serve remains correctly Open. |
| Findings 9 and 11’s second-round updates | The late-charge code exists at [v5.4.2-37-cutoffs.sql:1042](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:1042); municipal and district residential rows include the senior stop for orders/execution, not notices, at lines 2831 and 2834. |

I checked all **116 explicit weekday/date pairs** in `collections.md` against 2027; none mismatched. The stated bills, percentages, remaining balances, grace dates and five-working-day notice examples also check out under the cast’s calendar. Pecan Flat’s $18 total is consistent with SCN-0053’s prohibition on compounding penalties.

Kyle’s D8-1/D8-3 support terminal breach with grace and replacement agreements. D9-2’s conflict with the medical-hold design remains openly identified in SCN-0233(d). The payment-allocation example follows the two-tier ruling and SCN-0180’s approach. CPS’s cited clause does permit reuse of a notice for its specifically defined payment extensions; it does not settle Gulf Plains’ deferred-plan question. The new cast identifiers and README range agree.

**Final verdict: not ready until the rule conflict is correctly routed and the enforcement qualifications and boundary cases above are incorporated.**