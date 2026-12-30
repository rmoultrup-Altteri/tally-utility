Review of `af00fa9`, against the two Kyle decision records and the latest definitions in `sql/tu.sql` and `sql/v5.4.2-37-cutoffs.sql`. Read-only review; no database was run.

**Blocking**

1. **The silent-city default still permits an omitted disputed amount.**  
   [disputes.md:7](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:7) both requires an amount and retains “the whole bill when no amount is recorded.” [cancel-rebill.md:345](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cancel-rebill.md:345) repeats that fallback as the expected rule. B9-10 expressly requires operators to record the amount as a condition of open-ended protection. Remove the fallback from expected behavior; if describing legacy records, label and handle them separately.

2. **Issue month remains an authoritative gas-cost rule in several places.**  
   SCN-0130 correctly keeps the held bill at **$65.83**, but [cast.md:63](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:63) still assigns figures to bills *issued* in the next month. [gas-cost-zones-and-reads.md:363](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:363) says every bill issued in a month uses that month’s figure, and line 382 selects January’s figure because the bill is issued in January. The common section at line 7 also retains the old definition in parentheses. These contradict R-B7-4 and would reproduce the held-bill error. State the run month explicitly in dependent fixtures.

3. **SCN-0141 simultaneously requires rebilling and says the billed estimate stands.**  
   [gas-cost-zones-and-reads.md:279](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:279) correctly offers a rebill while December is unpaid and catch-up once paid. However, its rule at line 270 says the billed estimate stays as billed; line 280 says it is never replaced; line 281 still declares catch-up the platform default. R-B7-3 adopts SCN-0166’s operator choice and paid/unpaid default. Reconcile the rule and assertions with the new branch so they cannot specify opposite test outcomes.

4. **A dependent case still delays the required escalation until month four.**  
   [gas-cost-zones-and-reads.md:298](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:298) resolves the third failed-access month with an override and appointment, then first dispatches a field order in month four at line 299. R-B7-7 requires the supervisor resolving the **third** month’s exception to issue the escalation field order. SCN-0148 now states that correctly at line 419; SCN-0142 must follow it.

5. **SCN-0228 settles a $20 money question as bookkeeping.**  
   [account-lifecycle.md:492](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:492) decides that applying a deposit makes a returned check good and therefore eliminates the $20 fee. Line 495 additionally settles same-day processing order, although that order can determine whether the customer owes **$34.13 or $54.13**. [DECISION-LOG.md:17](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:17) records the first interpretation as “settled by rule.” R-B4-3 establishes the made-good deadline, but does not decide these deposit/refund questions. They are labelled as stream interpretations, but they change money and need an explicit ruling or provisional status.

6. **The immediate held-money protection was not propagated to intake rules.**  
   [unmatched-cash-and-pledges.md:316](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/unmatched-cash-and-pledges.md:316) still says the wider candidate list “only protects customers once the handling limit passes.” The common section at line 7 likewise directs collections to the aged list. R-B6-2 protects listed candidates from receipt, irrespective of age. Update the shared rule and SCN-0129; otherwise an implementation following intake guidance can disconnect a newly listed candidate despite SCN-0120’s corrected expectation.

**Should-fix**

7. **The decision log drops the permitted two-way correction setting.**  
   [DECISION-LOG.md:14](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:14) says an estimated final bill is “only ever corrected downward.” R-B8-1 explicitly permits both-way correction as a utility setting, correctly exercised by [gas-cost-zones-and-reads.md:550](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:550). Qualify the log entry as the default for a known successor, preserving the setting and the distinct no-successor rule.

8. **The cash family still treats the returned-check penalty as unanswered.**  
   [cash.md:11](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cash.md:11) excludes penalties from bounce balances because whether one posts is supposedly open. R-B4-3 now answers that question. For example, SCN-0097 still presents **$65.83 owed** after the return at [cash.md:364](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cash.md:364), although SCN-0084 now specifies Bluebonnet’s additional **$6.59**, making the full balance **$72.42**. Either update dependent totals or explicitly identify them as transaction-only subtotals under the settled penalty rule.

9. **The pledge build-status statements overlook -37, while its remaining limitation is not stated precisely.**  
   [unmatched-cash-and-pledges.md:202](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/unmatched-cash-and-pledges.md:202) says the collections condition and law row are unwritten; lines 203 and 225 say the received date is not built. But -37 adds `received_on` at [sql/v5.4.2-37-cutoffs.sql:2611](/Users/ryanscomputer/code/tally-utility-scenarios/sql/v5.4.2-37-cutoffs.sql:2611) and enforces it at line 3738. Its pledge schema still permits only `protects: billing_period` at line 975, rather than Kyle’s later-of-period-and-adjusted-pay-by rule. Replace “neither is written” and the handoff’s “check -37” with this concrete distinction.

10. **The claimed database restriction on closing a legacy-record hold does not exist.**  
    [backbilling.md:299](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/backbilling.md:299) says “Built otherwise: the hold closes only when the bills are loaded.” The actual guard at [sql/tu.sql:25607](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:25607) checks closure and immutability, not loaded bills. Its comment at line 25619 explicitly delegates whether closure is allowed to the core. Describe the old core contract separately from database enforcement; the new refund rule should not be presented as requiring removal of a nonexistent SQL guard.

11. **“No late-fee rule is built” is stale against the latest SQL.**  
    [disputes.md:12](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:12) denies the existence of late-fee law and tariff rows. Similar claims remain in [cash.md:76](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cash.md:76) and [account-lifecycle.md:80](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:80). The tables exist at `sql/tu.sql:63023` and `63053`; the latest citation guard at [sql/tu.sql:65579](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:65579) requires applicable law and tariff citations. Distinguish a built mechanism from missing or incompatible scenario fixtures. Likewise, the disputes introduction still calls -26 unmirrored although its definitions are in `tu.sql`.

12. **WO-1 loses its explicit accounting destination.**  
    [account-lifecycle.md:181](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:181) preserves recovery rather than new income, the transfer, cap, identity principle and four-year flag. It does not carry WO-1’s requirement that recovery for investor-owned utilities using FERC USoA credits **Account 144**. That clause has no scenario home. Add a regulated-utility assertion or an explicit accounting-contract reference.

13. **The Sunday cut-off correction stops short of SCN-0180.**  
    SCN-0174(d) now moves the possible cut-off to Monday January 11, but [disputes.md:259](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:259) still describes a possible cut-off on January 10. That is Sunday in 2027 and conflicts with [cast.md:172](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:172). Carry the correction through the dependent payment-order example.

**Nit**

14. **Several closed questions still appear as open cross-references.**  
    Examples: [cash.md:304](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cash.md:304) points to SCN-0082’s “Open”; line 347 calls the partial-payment penalty base open; [gas-cost-zones-and-reads.md:85](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:85) calls the corrected-bill excess open; line 493 calls SCN-0138’s correction path unruled; and [unmatched-cash-and-pledges.md:315](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/unmatched-cash-and-pledges.md:315) references SCN-0120’s removed “first Open.” Update these to the applicable rulings.

Ruling coverage: **no ruling ID is wholly without a home**, but coverage is incomplete or contradictory as identified above.

| Rulings | Principal homes |
|---|---|
| WO-1 | SCN-0188(g), SCN-0198(c); Account 144 clause missing |
| B9-1–3 | SCN-0169 |
| B9-4–6 | SCN-0170–0172 |
| B9-7, B9-10 | SCN-0175–0177 and common dispute rules |
| B9-8–9 | SCN-0165, SCN-0167 |
| R-B3-2–3 | SCN-0027, 0028, 0033, 0039, 0069 |
| R-B4-1–7 | SCN-0082, 0084, 0089, 0091, 0093, 0095, 0099, 0033 |
| R-B5-1–5 | SCN-0107–0109, 0111, 0114 |
| R-B6-1–6 | SCN-0120, 0124–0127 |
| R-B7-1–7 | SCN-0130, 0132, 0138, 0141, 0142, 0148, 0158 |
| R-B8-1–2 | SCN-0155, 0162, 0168 |
| Figure-check rulings | Corresponding batch status annotations |

The new worked arithmetic checks, including **$135.05**, **−$3.93**, **$72.47**, **$90.75**, **$22.13**, **$44.50**, **$113.82**, **$122.73**, the **$798.41** installment split, and proportional tax allocation. The revised day-60 dates and October 27 lapse date also check. The monetary problems above concern omitted charges or unauthorized choices, rather than addition or rounding errors. K-31 correctly preserves the three unresolved questions.

**Verdict: not ready.**