Review completed read-only; no files edited. The explicit bill arithmetic and stated weekdays check out. The findings below concern incorrect built-behavior claims, incomplete financial fixtures, inconsistent status rules, and unresolved policy choices.

Paths below are relative to this repository; `GBM/` means `/Users/ryanscomputer/code/gas-billing-memory/`.

1. **Blocking — SCN-0184(b): the automatic refund-due check described here no longer exists.**  
   **Location:** `scenarios/account-lifecycle.md:103`, repeated at `:210`.  
   **Evidence:** `sql/tu.sql:36602` drops the refund-due view and `:36603` drops its evaluator. The surviving vocabulary permits inactive status as evidence (`:31557`), but the current guard validates evidence attached to a recorded return determination (`:36141`); it does not automatically declare every inactive account’s deposit due.  
   **Fix:** Describe the actual residual concern: the core can cite an inactive transition when recording a qualifying return determination. Remove “would list … as owed back on Mar 16” and update the family’s findings accordingly.

2. **Blocking — SCN-0183: the stated account closure is refused without a zero-dollar refund.**  
   **Location:** `scenarios/account-lifecycle.md:83–85`.  
   **Evidence:** Applying all $100 leaves the deposit in “applied” status (`sql/tu.sql:36586`). That status blocks closing (`:17807`). A fully applied deposit is settled by recording a zero refund (`:36524`; `scenarios/deposits.md:225`). Neither branch records it.  
   **Fix:** Add a dated $0.00 refund after application. Assert that closing fails before that event and succeeds after payment or write-off clears the remaining balance.

3. **Blocking — SCN-0185: the part-month minimum is incorrectly labelled built.**  
   **Location:** `scenarios/account-lifecycle.md:108`.  
   **Evidence:** The cited SCN-0164 explicitly says the minimum-specific setting is **not built** (`scenarios/gas-cost-zones-and-reads.md:714`). The existing setting covers fixed charges (`sql/tu.sql:4726`), not this minimum-floor calculation.  
   **Fix:** Retain the worked amounts, but label the minimum setting unbuilt and its calculation the core’s responsibility.

4. **Blocking — SCN-0182/0186: “no forwarding address can be recorded” overstates the schema gap.**  
   **Location:** `scenarios/account-lifecycle.md:70`, `:127`, `:213`.  
   **Evidence:** A customer already has a billing address separate from its premise, including street, city, state and ZIP (`sql/tu.sql:2486`).  
   **Fix:** Distinguish a missing dedicated, dated forwarding-address workflow from the existing ability to record a current correspondence address. Sending to the former house should follow an explicit fixture that no replacement address was obtained, not a claim that none can be stored.

5. **Blocking — SCN-0073(e): the corrected text still offers an unavailable deletion route.**  
   **Location:** `scenarios/date-tracking-and-immutability.md:104`.  
   **Evidence:** A locked reading can leave that state only through the privileged void operation (`sql/tu.sql:55279`, `:55290`). That operation changes the bill to void; a non-draft bill cannot subsequently be deleted (`:38582`). Directly clearing the consumed reading’s lock is also restricted (`:55389`).  
   **Fix:** Keep the executable route: draft → held, with the required hold information → void, releasing the reading without posting a reversal. Remove “or deleted once its read is released” for this run-created, locked-reading fixture.

6. **Blocking — SCN-0190(b): the provisional deposit-retention outcome extends the transfer exception beyond its text.**  
   **Location:** `scenarios/account-lifecycle.md:200`.  
   **Evidence:** The cited rule requires prompt refund after disconnection and expressly exempts a transfer **between premises** (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:417`). GP-21 remains at the same premise. The current [RRC text, §7.45(5)(F)(i)](https://www.rrc.texas.gov/media/tkfkdxtk/chapter7-all-effective-march-16-2026.pdf) contains that same distinction.  
   **Fix:** Do not make retention the provisional expected result by analogy to a transfer. Use the protective refund outcome unless an applicable tariff or legal interpretation establishes an exception; retain a narrowly framed legal question about seasonal disconnection and any later deposit requirement.

7. **Blocking — SCN-0182(b): an open order indefinitely holds back the deposit refund.**  
   **Location:** `scenarios/account-lifecycle.md:69`.  
   **Evidence:** Bluebonnet’s termination route applies the deposit to amounts owed and refunds the rest (`scenarios/cast.md:69`; Kyle’s answer 13 at `GBM/application/kyle-decisions-2026-11-03-scenario-batch-1.md:27`). Ryan’s standing triage rule says a missing rule never holds back a refund (`application/DECISION-LOG.md:53`). The scenario supplies no tariff provision authorizing this delay.  
   **Fix:** Separate a known pending charge from an open order that might produce a charge. Specify prompt settlement of known amounts and a later bill for a subsequently discovered fee, or explicitly raise the conflict between the final-bill gate and refund timing.

8. **Blocking — SCN-0186: the $219.02 refund assumes an unstated payment.**  
   **Location:** `scenarios/account-lifecycle.md:130`, `:136–137`.  
   **Evidence:** BB-33’s March 16 bill is introduced but never said to be paid. The deposit must pay amounts owed before its remainder is refunded (`scenarios/cast.md:69`; `scenarios/deposits.md:50`). The calculation subtracts only the $30.98 final bill.  
   **Fix:** State that the March 16 bill and all earlier balances are paid, with no other credit or charge outstanding. Otherwise include their amounts in the deposit application and revise the refund and closure outcome.

9. **Should-fix — SCN-0184(b): the inactive interval does not satisfy the proposed definition.**  
   **Location:** `scenarios/account-lifecycle.md:15`, `:100–103`.  
   **Evidence:** Inactive requires nothing owed either way. A’s $37.26 bill is issued March 16 and due April 5, but no payment date is given. Nevertheless, inactivity starts March 16. The active definition also already includes a requested move between premises (`:14`).  
   **Fix:** Specify when A’s bill is paid and whether a retained deposit is compatible with inactive. Then either keep the account active during the transfer or define a distinct, coherent inactive condition and its start date.

10. **Should-fix — SCN-0182: the proposed table has no state for a completed departure awaiting its final bill.**  
    **Location:** `scenarios/account-lifecycle.md:14–18`, `:69`.  
    **Evidence:** In branch (b), BB-32 has left its only premise but the final bill has not issued. It fits neither active, inactive, final billed, collections nor closed under the proposed meanings. Even branch (a) has an interval between departure and issuance.  
    **Fix:** Define the account’s state during finalization and add an assertion for it. For example, explicitly let active include an account completing its move-out until the final bill is issued, subject to the proposed matrix’s review.

11. **Should-fix — SCN-0185/0189: the day-boundary convention has contradictory applications.**  
    **Location:** `scenarios/account-lifecycle.md:7`, `:121`, `:179–184`.  
    **Evidence:** The common rule says a reading closes its day and the next holder starts the following day. The no-move switch asks for the incoming holder to start on the reading day. The fire case ends responsibility June 13 using a June 14 final reading.  
    **Fix:** Give the no-move switch concrete dates and an explicit boundary. For the fire, distinguish service-end date from reading-observation date and state how the later reading establishes usage through June 13. Document these exceptions instead of leaving the common rule absolute.

12. **Blocking — SCN-0185: sharing consumption without a reading is not already settled by SCN-0155.**  
    **Location:** `scenarios/account-lifecycle.md:121`.  
    **Evidence:** SCN-0155 leaves the allocation method open with Kyle (`scenarios/gas-cost-zones-and-reads.md:549`). Its alternatives change which customer pays for the gas. The responsibility-transition workflow likewise identifies the split and authority to change the obligor as substantive issues (`GBM/application/configurable-rules/workflows/landlord-tenant-responsibility-transition.md:24`, `:80`).  
    **Fix:** Mark the no-reading allocation provisional and dependent on the existing Kyle question. Specify the consenting parties and effective date. Do not classify a choice of who pays as bookkeeping already settled by rule.

13. **Blocking — SCN-0190(a): June’s bill both contains usage and contains no usage.**  
    **Location:** `scenarios/account-lifecycle.md:199`.  
    **Evidence:** The May 16–June 15 period includes usage through May 17. Under Bluebonnet’s read-and-issue schedule, its bill issues June 16 (`scenarios/cast.md:127`). It therefore cannot also be one of the “June–September bills” carrying no usage.  
    **Fix:** State periods and issue dates explicitly. The June-issued bill contains the final two days’ usage plus its customer charge; July-issued and later fully shut-off periods have zero usage. Specify which bills carry the two service fees.

14. **Should-fix — SCN-0187: “with its interest” leaves the final financial outcome untestable.**  
    **Location:** `scenarios/account-lifecycle.md:146`, `:153`.  
    **Evidence:** GP-19’s deposit starts January 15, **2026**. The referenced SCN-0168 starts its deposit in **2027** and calculates only that year’s interest (`scenarios/gas-cost-zones-and-reads.md:791`, `:796`). Interest periods must split at rate changes (`scenarios/deposits.md:197`).  
    **Fix:** Supply the applicable 2026 and 2027 rates, any prior interest credits, the accrual periods, the interest disposition and the balance remaining after application. A reference to SCN-0168’s method does not supply those inputs.

15. **Should-fix — SCN-0184: “one deposit balance per account” cites the wrong Kyle answer.**  
    **Location:** `scenarios/account-lifecycle.md:93`, `:104`.  
    **Evidence:** November 3 answer **4** concerns city sales tax (`GBM/application/kyle-decisions-2026-11-03-scenario-batch-1.md:18`). Answer **15** establishes the one-balance/top-up treatment (`:29`, reiterated at `:47`).  
    **Fix:** Correct both citations. Also avoid using the one-balance rule alone to decide whether a transfer triggers a refund; the account can have one deposit balance under either outcome.

16. **Should-fix — SCN-0187: the death state is not reconciled with the five-state lifecycle.**  
    **Location:** `scenarios/account-lifecycle.md:9–18`, `:143–153`.  
    **Evidence:** The common section proposes exactly five account statuses; SCN-0187 records the account “deceased” but never states its lifecycle status during continued billing or after the final bill. The built status constraint contains only the five listed values (`sql/tu.sql:2538`). R-08 requires a dated death status and hold (`GBM/application/kyle-decisions-2026-10-15-waves-1-to-7-and-texas-first.md:35`).  
    **Fix:** Explicitly propose whether deceased is an independent condition or a lifecycle state. Walk GP-19’s lifecycle through notice, survivor takeover, final billing and residual debt, while separately asserting the hold’s start and end.

17. **Should-fix — SCN-0187 Open (4): reminder recurrence is operational policy, not a Kyle money/law question.**  
    **Location:** `scenarios/account-lifecycle.md:155`.  
    **Evidence:** R-08 already specifies the one-month, medium-priority review reminder (`GBM/application/kyle-decisions-2026-10-15-waves-1-to-7-and-texas-first.md:35`). Ryan’s triage rule leaves bookkeeping and operational record choices with the stream (`application/DECISION-LOG.md:53`).  
    **Fix:** Choose and document a reminder/review setting and default, including deduplication. Keep the hold intact until its release condition is satisfied. Remove reminder recurrence from Kyle’s batch unless it changes protection or financial treatment.

18. **Should-fix — SCN-0189: the final-bill test lacks the inputs needed to detect a one-day billing error.**  
    **Location:** `scenarios/account-lifecycle.md:179–184`.  
    **Evidence:** No usage, final-bill issue date, June gas-cost figure, worked charge or refund is provided. Referring to SCN-0181 does not supply these values, especially where the service ends a day before the reading.  
    **Fix:** Add a concrete reading/usage, June factor, issue date, prorated customer charge, taxes, deposit application and refund. Assert the chosen June 13 billing cutoff explicitly.

19. **Should-fix — SCN-0181–0190: important account-life branches remain uncovered.**  
    **Location:** `scenarios/account-lifecycle.md:14–18`, `:119`, `:157–172`, `:204–214`.  
    **Evidence:** The requested scope includes unpaid predecessors, multiple premises, nonpayment disconnection and landlord deposits (`scenarios/review/2026-12-01-account-lifecycle/brief.md`, check 7). The existing examples do not exercise those combinations. In particular, owning other houses does not establish that PF-16 currently holds their service, and the proposed collections state can leave only for closed.  
    **Fix:** Add executable variants covering:
    - An unrelated incoming customer where the previous holder owes money, including protection from refusal or disconnection over that debt; the supplied law addresses both (`tac7-45.txt:230`, `:292`).
    - One account already holding two premises and ending only one, with explicit deposit treatment.
    - A nonpayment disconnection followed by move-out, distinguishing physical shutoff, occupancy end and final settlement.
    - A landlord-held deposit during tenant turnover, and a returning customer still in collections. Resolve the latter’s missing transition in the proposed table.

20. **Nit — SCN-0182: one intermediate calculation violates the four-decimal convention.**  
    **Location:** `scenarios/account-lifecycle.md:68`.  
    **Evidence:** The district-tax working is printed as `0.16235`; `scenarios/README.md:29` requires four-decimal working. The resulting $0.16 tax is correct.  
    **Fix:** Display `0.1624 → $0.16`.