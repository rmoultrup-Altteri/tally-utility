Round 32 review of commit `59470c8`: **not ready**. The installment chronology and shortfall case are fixed. The medical hold now has a valid delinquency timeline, but its settlement omits a $4.50 penalty. The edit also introduces an incorrect “later due date” statement.

| Round-31 finding | Status | Confirmation |
|---|---|---|
| **Codex 1 — blocking: installments paid too late** | **Fixed** | The Given now pays April–June installments “each on its day”; June 10 applies only to May’s current bill. No earlier breach is implied. |
| **Codex 2 — should-fix: medical-hold prerequisites and agreement** | **Partial** | April’s bill is delinquent before receipt of both documents on May 27. The hold remains effective at move-out, and the agreement has an amount and schedule. Its worked settlement misses the delinquency penalty; see below. |
| **Codex 3 — should-fix: missing plan-shortfall case** | **Fixed** | New (d) applies $150 to complete the plan, then $53.78 to the final bill. No installments remain, so subsequent final-bill delinquency cannot breach that completed plan. The remaining balance, penalty and referral are worked correctly. |
| **Opus S1 — should-fix: medical-hold eligibility and unworked agreement** | **Partial** | Eligibility, receipt dates and installment terms are corrected. The new settlement omits a penalty. The requested eligibility wording in the source summary at line 403 remains absent, although the branch itself now supplies those conditions. |
| **Fable S1 — should-fix: medical hold against a bill not yet late** | **Partial** | The date defect is fixed, but the newly worked amounts omit the April penalty that Fable explicitly identified as needing treatment. |

Evidence: [Given and alternatives](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:405), [medical settlement and shortfall](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:414).

**New should-fix: SCN-0223(c) refunds $4.50 too much.**

The new April bill is $90, due May 25 and unpaid. Gulf Plains’ stated tariff charges 5% once, on the following day. Therefore **$4.50 posts May 26**, before the May 27 medical hold. Neither the hold nor its $90 installment agreement disposes of that penalty.

Under the scenario’s deposit rule, the settlement should therefore be:

- Agreement: **$90.00**
- Existing late penalty: **$4.50**
- Final bill: **$38.40**
- Total paid from deposit and interest: **$132.90**
- Refund: **$203.78 − $132.90 = $70.88**, rather than $75.38.

The subtraction currently printed is correct for the amounts listed; the error is an omitted liability. Include the penalty and correct the refund, or expressly establish its payment or authorized waiver. Sources: [penalty rule](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:88), [new bill and agreement](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:407), [settlement](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:414).

**New contradiction: SCN-0223(b2) calls July 6 “the later due date.”**

The same paragraph makes the remaining $100 plan balance fall due **July 17 or later**. July 6 is therefore not the later due date.

**September 4 remains correct** under Gulf Plains’ own rule: referral is 60 days after the final bill’s due date. Delete “the later due date”; no referral-date change is needed. Sources: [(b2)](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:412), [Gulf Plains’ referral rule](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:94).

The inherited partial findings recorded in the round-31 reports resolve as follows:

| Carried finding | Current status |
|---|---|
| Opus round-30 S5 / Fable round-30 S4 — medical hold | **Partial**, for the settlement omission above; eligibility is fixed. |
| Fable round-30 B2 / Codex round-30 2 — tariff and breach outcomes | **Fixed**: the historical payment contradiction is removed. |
| Opus round-30 S8 — allocation and final-bill dispute | **Partial overall**: Gulf Plains shortfall allocation is now fixed; the requested dispute **before** deposit application remains missing. The deferred list still specifies **after** application. |
| Fable round-30 S2 — common principle and separating example | **Partial as previously recorded by Codex**: the common principle is fixed; the sustained-before-move-out example remains absent. |

Other previously fixed blocking and should-fix findings are unaffected by this edit. The two carried example gaps above are unchanged, not new regressions.

The remaining changed calculations and weekdays check out:

- (d): $248.40 − $203.78 = **$44.62**; 5% rounds to **$2.23**; referral **$46.85**.
- May 27 + 20 days = **June 16**; July 6 + 60 days = **September 4**.
- All newly stated weekday labels are correct, including May 27 Thursday, June 16 Wednesday, June 25 Friday, July 25 Sunday and August 25 Wednesday.

**Verdict: not ready.** Correct the medical settlement’s missing $4.50 penalty and remove the false “later due date” description.