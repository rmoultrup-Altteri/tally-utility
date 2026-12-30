1. **Blocking — SCN-0226 changes the bill’s amount and due date without asking Kyle.**  
   [account-lifecycle.md:451](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:451) treats voiding the final bill and rebilling the whole period as a settled bookkeeping interpretation. Kyle said the final bill “becomes an ordinary bill” ([source:26](/Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-12-30-bills-fees-and-moving-out.md:26)).

   These are not financially equivalent. The existing **$46.15 due June 28** becomes part of **$57.94 due July 1** ([account-lifecycle.md:453](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:453), [458](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:458)). Keeping the original bill and separately billing June 11–15 produces **$46.15 + $11.80 = $57.95**, using the already-worked remaining-period calculation at [381](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:381). The interpretation therefore changes rounding, payment timing and potential delinquency.

   Mark this **Open**, disclose both consequences, and add it to K-32 and the draft message. Neither currently asks about it. SCN-0214’s inherited rule also needs the same qualification.

2. **Should-fix — The old calendar-month refund rule remains in SCN-0007.**  
   [deposits.md:23](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/deposits.md:23) explicitly interprets Bluebonnet’s twelve months as the deposit’s **anniversary**, contrasting it with Texas’s twelve bills. SCN-0230 now follows **billed months**, including at Bluebonnet until Kyle confirms otherwise ([account-lifecycle.md:515](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:515), [525](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:525)).

   These are conflicting instructions for the same tariff. Update SCN-0007 and the cast’s refund rule to use the current provisional interpretation consistently. If the January 5 refund date is retained, explain what makes that the eligibility date under billed-month counting; the calendar anniversary alone no longer establishes it.

3. **Should-fix — Bluebonnet’s blanket “no interest” setting contradicts the new unserved-applicant exception.**  
   Kyle expressly requires interest after more than 30 days for an applicant never connected, **including Bluebonnet** ([source:27](/Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-12-30-bills-fees-and-moving-out.md:27)). This is correctly incorporated at [account-lifecycle.md:451](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:451), but [cast.md:73](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:73) still says interest is “none,” without an exception. SCN-0226(d) repeats “Bluebonnet pays no interest” at [account-lifecycle.md:461](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:461).

   The worked refund remains correct because this deposit was held fewer than 30 days. Qualify the general setting, remove the blanket explanation, and identify the rate to use—or track that rate as unresolved—for an unserved applicant held longer.

4. **Should-fix — The cast still excludes the court-order route Kyle added.**  
   [cast.md:74](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:74) says a contested holding ends **only** on the holder’s word or after departure. SCN-0227(b) now also permits a court order such as an eviction to end it ([account-lifecycle.md:474](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:474)), following Kyle’s addition.

   Synchronize the cast with the scenario and C-04. Preserve the existing distinction: nonpayment or safety can stop service without necessarily ending the holding; a court order can govern its end.

5. **Should-fix — Draft question 8 omits the dates that make the proposed allocation debatable.**  
   [draft:48](/Users/ryanscomputer/code/tally-utility-scenarios/application/kyle-brief-2026-12-30-scenario-batch-11.md:48) asks whether the final bill should precede “later installments.” In the actual case, settlement is **June 16**, the first remaining installment is due **July 1**, and the final bill is due **July 6** ([account-lifecycle.md:406](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:406)). Neither is already due at settlement, and the installment falls due first.

   Kyle’s “after anything already due” does not establish this ordering. The scenario appropriately labels it an interpretation, but the confirmation question should expose the choice: pay the **$98.40 final bill due July 6** before the **$50 installment due July 1**, leaving **$44.62 due September 1**. Otherwise a yes could confirm a different fact pattern.

6. **Nit — Draft question 13 does not state the provisional behavior already implemented in the scenarios.**  
   [draft:56](/Users/ryanscomputer/code/tally-utility-scenarios/application/kyle-brief-2026-12-30-scenario-batch-11.md:56) asks whether to offer the original-due-date option, but omits that SCN-0174(d) already provisionally permits it ([disputes.md:136](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:136)). State that current choice and its consequence: the protected amount becomes overdue immediately when the dispute ends.

All twelve answers have an identifiable home; none is wholly missing. The gaps above concern inconsistent propagation and an unconfirmed departure from Kyle’s wording.

The other specifically requested interpretations are adequately identified and tracked as provisional: Bluebonnet paying a disputed bill from the deposit; Pecan Flat retaining its deposit through a cut-off; billed months at Bluebonnet; and collecting SCN-0228’s penalty separately. Pecan Flat’s additional-deposit wording supports a possible interpretation, not a conclusive refund rule—the tariff source expressly says refund rules were not found ([tariff source:189](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast-sources/texas-city-gas-tariffs-2026-11-02.md:189)). Keeping that confirmation open is appropriate.

The recomputed figures and dates check under the stated provisional policies:

- SCN-0196(d): March 19 + 15 days is Saturday April 3; Bluebonnet’s weekend adjustment gives **Monday April 5, 2027**.
- SCN-0220: **$30 applied + $45 held + $25 returned = $100**; July 18 is day 60 under the scenario’s counting convention.
- SCN-0223: interest **$3.78**; refunds **$15.38 / $70.88**; variant (d) leaves **$44.62**.
- SCN-0226: **$103.85** refund and **$150** restored deposit check; the billing-equivalence problem is finding 1.
- SCN-0228: **$4.30** refunded; **$38.43 / $58.43 / $129.16** owed in the respective branches; July 31 is 30 days after July 1.
- SCN-0230: five billed months, **$0.98** penalty, **$285.40** closing refund, and Saturday January 15, 2028 all check.

The changed “built/not built” claims checked against the last SQL definitions hold. In particular, SCN-0220’s city partial return **is supported**: `principal_returned` can leave a remainder held ([sql/tu.sql:36494](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:36494)) and requires no return-due row ([36655](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:36655)). A city’s inability to record mandatory-return evidence does not block that event.

Review was read-only. No database was run, no files were edited, and no other reviewers’ reports were opened.

**Verdict: not ready.**