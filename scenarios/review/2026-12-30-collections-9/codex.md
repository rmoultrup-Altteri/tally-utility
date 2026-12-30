Reviewed commit `29c6ddb` against its parent, limited to the round-46 brief and the three round-45 reports. Verification used source inspection and calendar/arithmetic checks; no database tests were run.

**Blocking: none.**

**Should-fix**

1. **SCN-0235(a4) allows payment one day beyond its stated grace.**

   [scenarios/collections.md:120](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:120) correctly gives May’s installment a grace of May 2–11, but then says it breaks the plan on May 12 “unless its $50.00 is paid by then.” That wording allows a May 12 payment to prevent the break.

   The ten-day grace ends on **Tue May 11**. A payment received on **Wed May 12** is late; the existing rule says payment after grace does not revive the plan ([scenarios/collections.md:129](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:129)).

   **Correction:** replace “unless its $50.00 is paid by then” with “unless its $50.00 is paid by Tue May 11.” Both dates are staffed weekdays, so no office-calendar qualification is needed.

**Nits: none.**

The round-45 findings are otherwise fixed or soundly handled:

| Area | Confirmation |
|---|---|
| Installment-payment derivation | [Line 103](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:103) counts only money allocated to the plan’s debt, net of returned payments. It excludes current-bill payments and signing payments outside the plan, while allowing SCN-0238’s signing installment to count. |
| Competing overdue obligations | [Lines 110 and 120](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:110) establish due-day ordering and supply the missing case. The $90 payment clears March’s bill; May’s $50 installment remains unpaid. The $4.50 penalty and both grace windows are correct. Paying the installment first would leave $50 of March’s bill and produce the stated May 6 break. Only the payment deadline above needs correction. |
| Paid-off plan’s blocked notice | [Line 123](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:123) correctly names Mon Jul 5 after five working days, Jun 28–Jul 2, under the cast’s stated calendar. |
| Local-midnight boundary | [Line 138](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:138) makes the Sunday payment hypothetical through another channel and conditions the post-midnight break on the installment remaining unpaid. |
| Dispute expiry after plan payoff | [Line 158](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:158) explicitly pays May’s and June’s installments and removes the erroneous June 5 break. Day 60, the $3 penalty, both grace windows, and the alternative May 14 break are correct. |
| Returned signing payment | [Line 168](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:168) states that current bills are paid on time. [Line 172](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:172) correctly distinguishes the Apr 11 grace endpoint from the Apr 9 office-payment deadline; the $54.75 catch-up amount remains correct. |
| Finding 19 citation | [Line 217](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/collections.md:217) now points to the opening explanation and SCN-0235(d), resolving the citation nit. |

**Verdict: not ready.** Correct SCN-0235(a4)’s payment deadline to May 11.