Reviewed commit `954255ba7779689003accf25048eee534292fad1` against all three round-27 reports, the relevant earlier scenarios, and the last SQL definitions. This was a static review with decimal arithmetic and calendar checks; no files changed.

**Blocking**

None remaining from round 27.

**Should-fix**

1. **SCN-0217’s new collections outcome omits the final bill’s late penalty.**  
   [account-lifecycle.md:312](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:312) sends **$41.18** to collections on August 15 after leaving the July 1 bill unpaid. Bluebonnet charges its once-only 10% penalty on the tariff-priced amount, with applicable taxes ([cast.md:66](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:66)).

   On July 2, the $40.67 taxable subtotal produces **$4.07**, plus **$0.04** city tax and **$0.01** district tax: **$4.12**. The balance sent on August 15 should therefore be **$45.30**. The referral date itself is correct. This contradiction is introduced by the new unpaid-final-bill branch.

2. **SCN-0215 still omits the separate returned-check $20 fee question.**  
   [account-lifecycle.md:273](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:273), lines 281–282, now makes the 10% penalty provisional and addresses the cut-off service charge. But [cash.md:100](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cash.md:100) distinguishes that service charge from the **insufficient-funds late fee**, and asks whether the latter becomes payable whenever the check remains unmade-good after the 10th.

   Opus S3 is therefore only partially fixed. Carry both questions into the status and July 31 outcome:

   - Current provisional reading: **$88.20**.
   - If the separate insufficient-funds fee becomes payable after July 10: **$108.20**.
   - If the 10% penalty also posts: **$93.82**, or **$113.82** with that fee.

   Waiving a cut-off visit charge does not answer the returned-check fee question.

3. **SCN-0216 fixes the evidence mechanics but still presents the exact due-day convention as settled.**  
   [account-lifecycle.md:288](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:288) requires the return to fall due exactly on the service-ending day. Line 299 correctly acknowledges that the database’s inclusive range would still accept a later due date; the proposed core test now owns the equality check.

   However, the cited [local rule text:418](/Users/ryanscomputer/code/tally-utility-scenarios/application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:418) says “promptly and automatically”; it does not establish that exact database-date convention. The added “This stream’s reading” qualifies whether a move-out is a disconnection, not the same-day due-date requirement.

   Mark same-day dating explicitly as the stream’s proposed, customer-protective recording convention. If intended as a legally required deadline, leave that interpretation with Kyle. Codex finding 4 is partially fixed.

**Nit**

- [account-lifecycle.md:282](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:282) says the monthly penalty runs “from Aug 1.” Its cited SCN-0183 pattern posts on the **2nd**, after nonpayment on the 1st ([account-lifecycle.md:89](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:89)). State August 2 explicitly to avoid an ambiguous expected posting date.

**Round-27 disposition**

Here, **AL** means `scenarios/account-lifecycle.md`; line numbers refer to the current file. Grouped rows cover each reviewer’s blocking and should-fix findings.

| Round-27 findings | Disposition | Evidence |
|---|---|---|
| Opus B1; Fable B1; Codex 1 — Bluebonnet dispute shelter and deposit treatment | **Fixed** | AL 254, 319–331 now uses Bluebonnet’s actual blocks, pays the disputed bill and penalty, and refunds a later correction. This matches `disputes.md` 195–199 and `dispute_shelter_as_of`, SQL 55136–55161, whose blocks come from the determination. |
| Codex 2 — keeping the deposit at nonpayment cut-off conflicts with SCN-0190 | **Fixed** | AL 304, 311–314 provisionally applies $161.55 and refunds $88.45 at cut-off; the alternative is worked separately. This follows SCN-0190’s provisional reading at AL 214. The new later collections amount has finding 1 above. |
| Opus S1; Fable S2; Codex 3 — void does not move payment | **Fixed** | AL 258–268 assigns the application undo and reapplication to the core, matching SQL 44616 and `cash.md` SCN-0089. |
| Opus S2 — turn-off reading link is not built | **Rightly declined** | SQL **60144** adds `service_order_field_visits.final_reading_id`. The last `enforce_visit_notice_and_read` definition begins at **60220**; lines **60269–60287** validate the final/turn-off reading or require the supervisor’s no-evidence approval. AL 254 also correctly qualifies the door-hanger setting. |
| Opus S3 — both returned-check fee questions must remain provisional | **Partial** | AL 273, 281 supplies the 10% alternative, but the separate $20 insufficient-funds fee remains omitted. Finding 2 above. |
| Opus S4; Fable S6; Codex 7 — customer’s unsupported departure date determines charges | **Fixed by narrowing the case** | AL 306 now has notice on June 15 for departure that day; AL 312 ends the holding June 15. The general backdating rule was removed. |
| Opus S5 — Bluebonnet collections setting missing | **Fixed** | `cast.md` 73 supplies **45 days**, marked invented. AL 312 exercises it on August 15. SCN-0218’s revised sustained branch has no unpaid balance to refer. |
| Opus S6 — disputed May bill’s penalty omitted | **Fixed** | AL 322, 327–328 supplies the taxable base, $9.62 penalty including tax, and revised deposit allocation. |
| Opus S7; Fable S4; Codex 5 — post-go-live closed creation contradicts proposal | **Fixed** | AL 337, 346 creates GP-31 active and then closes it with a reason; it no longer invokes a post-go-live load exception. |
| Opus S8 — cancellation with an applied/refunded deposit absent | **Fixed by explicit deferral** | AL 371 lists it under “Not yet written,” one of Opus’s requested remedies. It remains untested. |
| Fable S1 — next-day final billing still defeats return evidence | **Fixed** | AL 292, 298–299 adds the common next-day case and proposes evidence based on the holding’s end. The current UTC predicate remains at SQL 36141–36146. |
| Fable S3 — buyer, deposit and final-reading treatment omitted | **Partial; remaining coverage explicitly deferred** | AL 261 says the buyer has not applied; AL 259 addresses the released reading, withdrawn marking and completed order. AL 371 defers cancellation with an established buyer or settled deposit. |
| Fable S5; Codex 6 — deposit cannot ever be returned; proposal implies born-settled deposit | **Fixed** | AL 345 acknowledges later refund events and proposes settlement within the load, checked at its end. SQL 35426–35428 requires birth as held; the deposit-event guard does not require an open customer account. |
| Fable S7 — cut-off question lacks evidence and alternative figures | **Fixed** | AL 313–314 supplies both outcomes, tariff wording, Pecan Flat’s contrasting practice, the existing return reason, and the reconnection consequence. |
| Fable S8 — penalty, cut-off charge and collections amount omitted | **Fixed for the requested points** | AL 281–282 supplies $93.82 as the penalty alternative, provisionally omits the cut-off service charge, identifies the $88.20 referral and cites the continuing monthly penalty. The distinct returned-check fee omission remains finding 2. |
| Codex 4 — business date alone cannot reject a later due date | **Partial** | AL 299 now correctly separates the core equality test from the database’s range check. The authority for exact same-day dating still needs the qualification in finding 3. |
| Codex 8 — consequential cancellation and customer-winning dispute branches absent | **Partial** | AL 330 adds an adjusted dispute, penalty reassessment, refund and eventual closure. AL 371 explicitly defers the deposit/buyer cancellation branches. |

The other coverage suggestions are now principally recorded as deferred work at AL 371. The loaded account’s missing pre-load history is explicitly exercised at AL 347.

**Arithmetic and dates**

The revised figures check out:

- SCN-0215: **$88.20 + $5.62 = $93.82**.
- SCN-0217: **$250 − $161.55 = $88.45**; alternative application **$202.73**, refund **$47.27**.
- SCN-0218: May bill **$96.19**; taxed penalty **$9.62**; total applied **$151.96**; refund **$98.04**.
- July 1 plus 45 days is **Sunday, August 15, 2027**.
- August 3, 2026 is **Monday**.

The arithmetic defect is the omitted **$4.12** penalty in SCN-0217’s new collections outcome, rather than an error in its final-bill calculation.

**Verdict: not ready.** The round-27 blocking contradictions are resolved, but the three should-fix items above remain.