Round 31 review of commit `6f4b642`: **not ready**. The shared provisional deposit rule resolves the main round-30 conflict, but SCN-0223’s revised Given introduces an earlier plan breach and still does not establish a qualifying medical hold.

**Blocking**

1. **SCN-0223 now pays April’s and May’s installments too late for the plan to remain active.**

   The revised Given says GP-34 pays “the April, May and June installments and every current bill … on Thu Jun 10.” Under the newly invented tariff, one missed installment breaks the plan after ten days’ grace. April’s installment was due April 1, so the breach belongs well before June 10.

   Consequently, the July–September balance cannot still be a kept installment schedule at move-out as (a) and (b) assume. A late catch-up payment also cannot restore a breached enrollment: the last enrollment-event guard makes breached status terminal.

   **Fix:** state that April’s, May’s and June’s installments were each paid on time, and attach June 10 only to payment of May’s current bill.

   Evidence: [account-lifecycle.md:405](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:405), [cast.md:92](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:92), [tu.sql:58573](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:58573), [tu.sql:63129](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:63129).

**Should-fix**

2. **SCN-0223(c) adds an installment agreement, but its bill is not delinquent when the medical hold starts.**

   May’s bill is issued June 5 and due June 25. Branch (c) leaves that bill unpaid and starts the medical hold June 7. The supplied §7.45(4)(H) text describes a delinquent residential customer and receipt of both the written request and physician’s statement within the specified window after delinquency. An unpaid bill eighteen days before its due date does not establish that case.

   The branch now supplies an agreement and an end date, but still lacks the delinquent debt required by the prior finding. It also names only the physician’s statement, without expressly establishing receipt of the customer’s written request.

   **Fix:** give this alternative branch a genuinely delinquent bill and timely receipt dates for both documents, with a hold still in force at the June 15 move-out. State the agreement’s amount and schedule sufficiently to apply the referenced outcomes.

   Evidence: [account-lifecycle.md:405](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:405), [account-lifecycle.md:407](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:407), [account-lifecycle.md:414](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:414), [tac7-45.txt:321](/Users/ryanscomputer/code/tally-utility-scenarios/application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:321).

3. **The requested shortfall case for a plan remains missing.**

   Opus S8 asked which debt receives the deposit first when it cannot cover both the plan and final bill. SCN-0224 now answers allocation for Pecan Flat, but SCN-0223 still supplies only a sufficient deposit or no deposit. Neither determines what remains owing under a partially funded Gulf Plains settlement.

   **Fix:** add one shortfall example specifying application between the plan and final bill, the remaining installment schedule, and whether unpaid current-bill debt causes a later breach. This is the remaining substantive part of Opus S8, rather than a request to expand the review.

   Evidence: [account-lifecycle.md:407](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:407), [account-lifecycle.md:410](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:410), [account-lifecycle.md:412](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:412).

**Nits**

No new standalone nits.

The disposition of **every round-30 blocking and should-fix finding** follows. References below are current `account-lifecycle.md` line numbers unless another file is named.

| Prior finding | Status | Evidence / disposition |
|---|---|---|
| Opus B1 — contradictory deposit rules | **Fixed** | Lines 355–368 and 403–413 use one provisional net-balance rule and one Kyle question covering both cases. Cast line 28 no longer limits application to amounts already due. |
| Opus B2 — correcting the reading changes the final bill | **Fixed** | Lines 358–366 dispute a reconnection charge; correcting it moves no meter reading. |
| Opus S1 — roommate liability already open | **Fixed** | Lines 372 and 382 cite SCN-0191’s question and make service without payment provisional. |
| Opus S2 — buyer’s gas charged to seller as settled | **Fixed** | Lines 389 and 396 expressly inherit SCN-0186’s Open and provisional holder-of-record result. |
| Opus S3 — impossible retrospective reading | **Fixed** | Lines 393–398 give advance agreement on June 8 and a separate June 10 agreement branch; no past visit is scheduled. |
| Opus S4 — ending protection while keeping the plan | **Fixed** | Lines 403 and 412 retain one active plan and distinguish its payment schedule from protection of service that no longer exists. |
| Opus S5 — medical hold without agreement | **Partial** | Agreement added at 407 and 414; delinquency remains wrong. Finding 2 above. |
| Opus S6 — unexplained missing May cut-off/charge | **Fixed** | Line 421 supplies the delayed notices and explicitly applies the provisional no-cut-off/no-charge reading. |
| Opus S7 — unresolved dispute referred beyond recorded departure | **Fixed in the scenario** | Line 368 explicitly describes referral while the dispute remains open and identifies the additional departure to be added to Kyle’s question. It does not claim that notification has already happened. |
| Opus S8 — missing allocation and final-bill-dispute cases | **Partial** | Line 426 works Pecan Flat allocation. Gulf Plains shortfall remains missing. Line 468 tracks a dispute **after** deposit application, not the requested before-application variant. |
| Fable B1 — impossible reading date | **Fixed** | Lines 393–398, as above. |
| Fable B2 — missing -35 tariff and breach outcomes | **Partial** | Lines 402–412 and cast line 92 add the tariff, grace, acceleration and current-bill breach. The revised payment date now contradicts that tariff: finding 1. |
| Fable S1 — disputed-deposit outcome wrongly settled | **Fixed; suggested alternative rightly declined** | Lines 355–368 make it Open and provisional. Using Kyle’s existing net-balance answer, with the other reading retained, reasonably resolves the reviewers’ conflicting proposed defaults. |
| Fable S2 — no common deposit principle | **Partial** | Common principle fixed at 356 and 403. The requested sustained-before-move-out example is absent, although the new rule supplies its provisional answer: application is not conditional on the due date having arrived. |
| Fable S3 — future installments not marked provisional | **Fixed; suggested default rightly declined** | Lines 410–413 mark the outcome provisional, ask Kyle explicitly and calculate the alternative refund. |
| Fable S4 — medical-hold prerequisites | **Partial** | Agreement and dates added; delinquent bill and explicit receipt of both documents remain deficient. Finding 2. |
| Fable S5 — overstated disconnect acceptance | **Fixed** | Lines 418, 426–427 and finding 19 describe the eligible decision, blocking decision, visit evidence and remaining holding gap. Consistent with the last `enforce_field_visit` definition. |
| Fable S6 — newcomer’s gas allocation already open | **Fixed** | Lines 389 and 396. |
| Fable S7 — roommate Open and supervisor flag | **Fixed** | Lines 372 and 382 restore both. |
| Fable S8 — missing July penalty/referral total | **Fixed** | Lines 431 and 439–441 supply the provisional fee treatment, $6.43 penalty and $122.73 referral. |
| Fable S9 — payment closes unresolved dispute | **Fixed** | Lines 367–368 expressly keep the account final billed pending resolution, including the alternative paid branch. |
| Codex 1 — deposit-funded early payoff needs Kyle | **Fixed; suggested default rightly declined** | Lines 410–413 now make the branch provisional and include it in Kyle’s question, with $165.38 as the alternative refund. |
| Codex 2 — missing tariff and current-bill breach | **Partial** | Tariff and breach branch supplied; newly inconsistent historical payment date prevents confirmation. Finding 1. |
| Codex 3 — yesterday’s reading scheduled today | **Fixed** | Lines 393–398. |
| Codex 4 — missing July monthly penalty | **Fixed** | Line 441: $6.43 and $122.73. |
| Codex 5 — paid but unresolved dispute | **Fixed** | Lines 367–368. |
| Codex 6 — unspecified deposit allocation | **Fixed** | Line 426 allocates every dollar and derives the $75.50 penalty base, $7.55 penalty and $97.55 referral. |

The changed arithmetic checks out, conditional on correcting SCN-0223’s setup:

- **SCN-0220:** $125 − $80 = $45 disputed; $45 + $30 = $75 applied; $25 refunded. Alternative: $70 refunded, $4.50 penalty, $49.50 referred.
- **SCN-0223:** interest is $1.51 + $2.27 = **$3.78**, using 92 and 166 days. $203.78 − $188.40 = **$15.38**; alternative refund **$165.38**. $38.40 × 5% = **$1.92**; $100 + $38.40 + $1.92 = **$140.32**. That last amount excludes the expressly unworked question of a penalty on accelerated plan debt.
- **SCN-0224:** $100 − $85 − $8.50 = $6.50 toward May; $53.50 + $14.50 + $22 = **$90**; $75.50 × 10% = **$7.55**; referral **$97.55**.
- **SCN-0225:** $116.30 + $6.43 = **$122.73**.

All stated weekday labels in the revised cases are correct. May 20 counted as day 1 makes July 18 day 60; June 16 to July 6 is 20 days; July 6 to September 4 is 60 days; the July 31 and August 31 referrals are 30 days after their respective due dates. June 27 is twenty days after June 7, but correct interval arithmetic does not cure the medical-hold eligibility problem.

**Verdict: not ready.** Correct SCN-0223’s payment chronology and medical-hold setup, and complete the outstanding plan-shortfall allocation case.