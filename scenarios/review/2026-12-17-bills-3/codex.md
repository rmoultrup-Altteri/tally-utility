**Verdict: ready, with one non-blocking wording nit.**

Reviewed commit `c497af5`, limited to the changed text in `scenarios/bills.md` and `scenarios/cast.md`, against all three round-16 reports, the referenced scenarios and rulings, and the last applicable definitions in `sql/tu.sql`.

No report file was written: the task specifies no output path, and the workspace permits only reads. This response is the full report requested.

**1. Nit — The late-fee write-off caveat can now be resolved.**

**Location:** `scenarios/bills.md:13`.

The parenthesis leaves “whether it refuses one naming nothing” for the money stream to confirm. The answer is available in the current schema: an unlinked write-off that names no late-fee charge is not refused by this guard.

**Evidence:** `sql/tu.sql:57423`, `enforce_late_fee_ledger`, checks a negative row’s relationship to the late-fee posting when it names a late-fee charge. Its final branch returns without that check when no such charge is named. The general reversal guard also returns for an entry with no reversal link (`sql/tu.sql:43130`). The removed assertion that every late-fee write-off must name its charge was therefore correctly withdrawn.

**Fix:** Replace the parenthesis with: “For a late fee, a write-off that names its charge must sit beneath that charge’s posting; a write-off naming neither is still allowed.”

This does not block the worked scenarios: their write-offs explicitly name the appropriate postings.

**Disposition of every round-16 finding**

References are to each reviewer’s round-16 identifiers. Locations below are current `scenarios/bills.md` lines unless otherwise stated.

| Round-16 finding | Disposition | Location and confirmation |
|---|---|---|
| Opus B1; Fable 4 — Fee written off before reaching 180 days | **Fixed** | 158–163; `cast.md:89`. Fee reaches the threshold September 27; account closes then. |
| Opus S1; Fable 2; Codex 1 — Recovery payment not applied | **Fixed** | 31, 164. Payment is received and applied November 16; collectible is zero. |
| Opus S2; Fable 3; Codex 2, courtesy-reversal portion | **Fixed** | 31. Collectible includes everything beneath the charge. |
| Codex 2, reversed-recovery portion | **Fixed** | 31, 35. Reversing a recovery lowers collectible and restores the write-off. |
| Opus S3; Fable 1; Codex 3 — Bluebonnet deposit conditions | **Fixed** | 36, 71, 78, 95. Historical penalties and current past-due balance are distinguished from statutory delinquent occasions. |
| Opus S4 — Delinquent-occasion interpretation attributed to the wrong ruling | **Fixed** | 36. Explicitly a protective standing-rule interpretation; the penalty ruling supports the separate penalty condition. |
| Codex 4 — Timeliness based only on the final clearing payment | **Fixed** | 32. Sufficient qualifying payments, credits and deposits must cover the bill. |
| Opus S5; Fable 5; Codex 5 — Reopening the settled penalty calculation | **Fixed** | 165. $5.57 is settled; Kyle is asked whether the corrected principal and fee remain written off. |
| Opus S6; Fable 5 — Unclear provisional correction records | **Fixed** | 165, 176. No void; a non-delivery-blocking exception records the correction; core recovery caps and agency correction are stated. |
| Opus S7; Fable 6 — Protective deadline inconsistent across readings | **Fixed** | 34, 131. The later deadline controls past due; the worked case expressly extends on-time and delinquent-occasion protection through April 5. |
| Opus N1 — Overridden exceptions omitted from history | **Fixed** | 14. Added. |
| Opus N2; Fable 7 — Void wording and recovery netting | **Fixed** | 11. Clear net-of-tree description, independent of applications. |
| Opus N3 — Direct draft/held-to-sent proposal omission | **Fixed** | 38. Both moves expressly refused under the proposal. |
| Opus N4 — Alternative branch’s reading unspecified | **Fixed** | 125. Specifies 13.1 Mcf, $130.69, issue and due dates. |
| Opus N5; Fable 5 — Agency correction unnecessarily asked of Kyle | **Fixed** | 165. Settled by protection. |
| Opus N6 — Municipal policy versus statutory interpretation | **Fixed** | 131. Kyle’s question concerns §7.45; municipal interpretation becomes a utility setting. |
| Opus N7 — Closed account owing after correction | **Fixed** | 165. Explicitly identified as today’s lifecycle defect. |
| Opus N8 — Deposit settlement insufficiently specified | **Fixed** | 158. $0.00 refund recorded March 10. |
| Opus N9 — Recorded-instant timezone | **Fixed** | 27. Central local time specified. |
| Opus N10; Fable 2 — “Older” write-off and competing written-off figures | **Fixed** | 164. Older underlying debt identified; one net written-off figure, $86.40. |
| Opus N11; Fable 15 — Pre-service deposit/connection bill omitted | **Fixed** | 182. Added to deferred coverage. |
| Fable 8 — “No money moves” contradicts void | **Fixed** | 139. Void and application movement expressly excepted. |
| Fable 9 — Labor Day handling | **Fixed** | 158–160. Daily automated proposal, workday approval. |
| Fable 10 — Late-fee linking claim too strong | **Partly fixed** | 13, 156, 176. False unconditional requirement removed; remaining verification caveat is finding 1 above. |
| Fable 11 — Re-read date versus usage period | **Fixed** | 129. Corrected usage explicitly ends March 15. |
| Fable 12 — Credit-line example ambiguous | **Fixed** | 177. $60 of charges less $10 credit; missing worked coverage acknowledged. |
| Fable 13 — Threshold appears limited to final balances | **Fixed** | `cast.md:89`. Separate sentence applies it to any receivable. |
| Fable 14 — Cast citation consistency | **Fixed** | `cast.md:233–235`. File-qualified references added. |

The departures are sound. Separating the bill’s and fee’s write-off dates follows their individual ages. Applying recovery money to the recovered bill makes the proposed reading consistent without changing the account’s net money. Keeping the provisional correction as an exception avoids reviving debt while Kyle’s money question remains open.

**Changed figures and dates**

All changed figures recompute correctly:

- Original unpaid principal: $226.40 − $100.00 = **$126.40**; penalty: 5% = **$6.32**.
- Recovery: $126.40 − $40.00 = **$86.40** still written off.
- Correction: 2.0 × ($4.10 + $3.40) = **$15.00**; corrected bill **$211.40**; unpaid principal **$111.40**; corrected penalty **$5.57**.
- Credit-line example: $60.00 − $10.00 = **$50.00**.

The dates also check: March 10 + 180 days is **Monday September 6**; approval September 7 is Tuesday. March 31 + 180 days is **Monday September 27**. March 30 + 60 days is **Saturday May 29**. October 12 and November 16 are Tuesdays. March 19 + 15 days is Saturday April 3, moved to **Monday April 5**.

**Collectible definition and new database claims**

The new definition passes the requested cases:

| Case | Calculation and result |
|---|---|
| SCN-0198(a) | $226.40 − $126.40 − $100.00 applied = **$0 collectible**. The separate $6.32 fee keeps the account in collections until September 27. |
| SCN-0198(b) | $226.40 − $126.40 + $40.00 − $140.00 applied = **$0 collectible**, with **$86.40 written off**. |
| SCN-0198(c), today’s linked-write-off path | Void reverses **$100.00**. After moving the deposit application, the rebill has **$111.40 collectible**. The old write-off remains beneath the voided charge. |
| SCN-0198(c), unlinked-write-off alternative | Reversing the full original charge leaves **$15.00 account credit** after the corrected bill. |
| SCN-0004 | $65.83 − $10.00 courtesy reversal = **$55.83 collectible** before the void. |
| SCN-0026(c) | Under the new recovery-application rule: $120 − $120 + $50 − $50 − $50 applied = **−$50**, correctly a customer credit; **$120** is written off again. |

`ledger_entry_remaining` sums the charge and its entire reversal tree (`sql/tu.sql:42957`); `void_invoice` reverses that remainder (`:43560`). Applications are separate. The proposed historical reading must apply the two time coordinates specified at `bills.md:27`; the SQL helper itself is explicitly live, not historical.

The written-off fee’s full reversal is correctly described as refused: its $6.32 posting already has a −$6.32 write-off beneath it. Another −$6.32 exceeds the reversal-tree cap enforced at `sql/tu.sql:43245`.

The closed-account claim also holds. `enforce_customer_lifecycle` permits a closed account to reopen only to active (`sql/tu.sql:17802`), matching SCN-0182(c). This is correctly presented as a current defect, not the proposed lifecycle.

**Kyle questions and plain language**

SCN-0196(d) is now a self-contained statutory interpretation question. Its provisional deadline, payment-timeliness treatment and delinquency protection agree.

SCN-0198(c) asks one genuine money-disposition question, supplies both corrected amounts, and leaves the settled penalty calculation outside the question. Its provisional handling protects the customer through explicit records, recovery limits, refunds and corrected agency figures.

No new table or column names appear in the changed scenario prose. **Ready; finding 1 is editorial and non-blocking.**