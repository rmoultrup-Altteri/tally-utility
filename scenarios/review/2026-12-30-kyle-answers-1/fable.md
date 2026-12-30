# Review: Kyle's answers of 2026-12-30 folded into the scenarios (round 50) — Fable

**Scope read:** `git diff 4ab7d73~1 4ab7d73` (all ten files), Kyle's file in GBM, the unchanged text of the scenarios the brief lists, `cast.md`, the tariff source, and the last definitions in `sql/tu.sql` (grep only; no database run). Nothing edited but this file.

**Verdict: ready, no blocking finding.** All twelve answers have a home and say what Kyle said; every figure and date I recomputed is right. Six should-fix points remain, all small edits: two stale "open" markers and incomplete older scenarios, two money points that are settled silently and should be labelled or asked, and two gaps missing from the lists for the money stream.

---

## Blocking

None.

## Should-fix

### S1. One unchanged line still says the late-sent-bill question is open
`scenarios/bills.md:40` (the "A bill's due date" bullet, untouched by the commit) ends: "Whether 'issue' means the day the bill is posted or the day it is sent matters only when the two differ (SCN-0196 (d), **Open (Kyle)**)". Lines 35 and 132 of the same file now say Kyle ruled it. Same kind, smaller:
- `scenarios/account-lifecycle.md:288` (SCN-0216's rule): "what else the word covers is with Kyle, SCN-0190, 0217". SCN-0217 is ruled; only SCN-0190 is still with him.
- `scenarios/bills.md:37` (the "delinquent occasion" row): "A check that paid on time and bounced after the due date: **Open (Kyle)** in `cash.md` SCN-0084". SCN-0084 carries no open point, and Kyle's answer 5 of 12-30 ("a bounced check is not a payment … as if the check had never come in") settles it. This one predates the commit, but the 12-30 answer is what closes it.
- `scenarios/cast.md:74` (Bluebonnet's two-applicants row): still "provisionally (law, with Kyle or counsel)" and lacks Kyle's addition (service can also end for non-payment, safety or a court order). SCN-0227 has both.

### S2. How far the "sent late" due date moves is stated two ways, and one of them goes beyond Kyle
Kyle's answer is about §7.45's minimum: the 15 days count from the day the bill was sent. The scenarios state the measure as "the end of **the utility's period** counted from the day it was first sent" (`bills.md:35`), while the board note says "15 days from the day a bill was sent" (`HANDOFF.md`, the new scenarios → money note, item 1). They agree at Bluebonnet (its own period is 15 days) and differ at Gulf Plains, whose tariff gives 20 days (`bills.md:40`). Example: posted Mar 5, printed due Mar 25, sent Mar 8. By Kyle's words the customer still has 17 days from sending, the legal 15 are met, and nothing moves. By the status table's words the due date becomes Mar 28. That changes the day a late penalty posts, so it is a money point. Pick one, and if it is the wider one, label it as this stream's reading (or add it to the message to Kyle). The worked case, SCN-0196 (d), is unaffected: Mon Apr 5 is right either way.

### S3. Older deposit scenarios now read incompletely beside the cut-off ruling
- `scenarios/deposits.md:73 – 90` (SCN-0010, unchanged): "Where §7.45 binds instead, a disconnection cannot trigger an additional deposit at all" and "The same two cut-offs at Gulf Plains … no additional deposit may be demanded for them." Under the 12-30 ruling each non-payment cut-off at Gulf Plains applies the deposit and a full new one may be asked before reconnection. SCN-0217 reconciles this ("it replaces one used up, so it is not the additional deposit"), but SCN-0010 itself still tells a reader no deposit money can be asked at Gulf Plains after a cut-off. It needs a pointer to SCN-0217.
- `scenarios/deposits.md:51, 69` (SCN-0009, unchanged): "the refund draws on the customer's net position"; "the deposit would cover it too before any refund". Kyle's 12-30 answers make two exceptions (a disputed charge's share is held, not applied; returned-check fees are collected apart while a refund goes out). SCN-0228 (a) and (b) now refund $4.30 to a customer who owes $38.43 or $58.43, which is the opposite of "never refundable while the customer owes" (Kyle 10-30, still quoted as the rule in SCN-0223, `account-lifecycle.md:404`). The earlier draft of SCN-0228 said "the two meet here"; the new text drops that. Say once, in SCN-0009 or SCN-0228, that the 12-30 answer is an exception to the net-position rule.

### S4. Two gaps the rulings open are missing from the lists for the money stream
Checked against the last definitions in `sql/tu.sql`:
- **The Texas deposit law row has no return for a non-payment cut-off.** Its return rules are twelve clean bills and an account closing only (`sql/tu.sql:34521 – 34526`); the reason "days after a disconnection for nonpayment" exists in the vocabulary (`sql/tu.sql:31560`) but the row does not use it. SCN-0217's rule line says the ruling "holds for Gulf Plains under §7.45(5)(F)(i) too" (`account-lifecycle.md:304`), so at Gulf Plains the core could not record why that return fell due. Neither the family's findings (`account-lifecycle.md:532 – 556`; item 11 covers only a turn-off the customer asked for) nor the board note (item 5) says so. Also, "which holds for Gulf Plains … too" sits inside the "(Kyle 12-30 …)" bracket; Kyle did not name Gulf Plains or (5)(F)(i). It is a fair reading (he added "a city's own tariff controls if it says otherwise"), but it is this stream's and should be labelled.
- **Nothing ties a held share of a deposit to its dispute.** SCN-0220 (a)'s "built: a partial return, the rest staying held" is correct: a partial return of principal needs no due row, must leave something held, and later applications and a final refund are accepted (`sql/tu.sql:36495 – 36504`, `36655 – 36657`), so the $30.00 / $25.00 / $45.00 sequence and both endings can be recorded today at a city. But nothing records that the $45.00 is held for the dispute or refuses refunding or applying it while the dispute is open; the return rule's "hold while a dispute is pending" term exists in the schema (`sql/tu.sql:33360 – 33366`) and the Texas row leaves it empty (`34522`, `34526`). The board note says only that the holding "fits today's partial return". Add it to the findings.
- Small, same scenario: "(proposed; **today** nothing stops it closing once the deposit is settled)" (`account-lifecycle.md:365`). Today the built guard already refuses a close while a deposit is held, so during the dispute the account cannot close; the gap only opens after (b) or (c).

### S5. A courtesy credit is the same money as a waiver, and the new rule's reach over it is not said
Kyle 12-30: no forgiving of a fee the tariff fixes unless the tariff or ordinance allows it. Two unchanged scenarios rest on his earlier rulings that an approved courtesy credit is the way to make a one-customer concession: `scenarios/cancel-rebill.md:78 – 84` (SCN-0004, a $10.00 courtesy reversal against a bill's charge, Kyle 11-03 answer 9) and `scenarios/cancel-rebill.md:160` ("A concession to one customer is a visible, approved courtesy credit", Kyle 11-05 answer 17). A courtesy credit against a tariff charge lets the forgiven fee out by another door. The draft message asks about the 12-02 returned-payment-fee waiver (question 11) but not this. Either state, as this stream's reading, that the new rule does or does not reach courtesy credits, or add it to question 11.

### S6. Interest on a never-served applicant's deposit at a city that pays none is settled silently
Kyle: "Add interest if we held it over 30 days … That goes for Bluebonnet too." The rule line repeats it ("with interest if the deposit was held over 30 days … at Bluebonnet too", `account-lifecycle.md:451`), while (d) says "Bluebonnet pays no interest, and it was held under 30 days" (`account-lifecycle.md:461`). Bluebonnet's no-interest term is invented (`cast.md:73`) and no rate exists for it. The worked cases never reach 30 days (six days, one day), so no figure is wrong, but whether "that goes for Bluebonnet too" covers the interest, and at what rate, is where money ends up and is neither marked open nor asked. One line in the message, or an explicit "not reached here; to ask".

## Nits

- **N1. "Plus any interest due" dropped** from SCN-0228's rule (`account-lifecycle.md:482`). Moot at Pecan Flat (no interest, invented), but the rule line is written generally.
- **N2. SCN-0218's status line** (`account-lifecycle.md:319`) has no "To confirm (Kyle)" marker, though its last bullets say the reading is asked of him; SCN-0230's status line has one.
- **N3. SCN-0230's rule** still calls the agreement's end a disconnection "by *this stream's reading*" (`account-lifecycle.md:515`); Kyle's 4 (a) now says directly "when the agreement ends, refund it less unpaid bills".
- **N4. SCN-0217, "These are the most a utility may ask; which of them it does ask is its own setting"** (`account-lifecycle.md:313`) is this stream's gloss on Kyle's "may ask", unlabelled. Harmless.
- **N5. Fee waivers: Gulf Plains is not mentioned.** `service-orders.md:36` says what Bluebonnet's and Pecan Flat's tariffs allow; Gulf Plains (investor-owned, tariff not drafted) is the case Kyle's first sentence is about.
- **N6. Draft message, question 13** (a city choosing the original due date) does not say what the scenarios do now (the setting is allowed, Ryan 2026-11-28; Pecan Flat uses it in SCN-0174 (d)). Every other question states its provisional answer.
- **N7. Draft message, question 3** (a plan's bounced down payment) could cite his own 12-30 words, "a bounced check is not a payment", which lean against the provisional "no".
- **N8. The brief's `blocks:` line** (`kyle-brief-2026-12-30-scenario-batch-11.md:6`) omits SCN-0217, 0218, 0223 and 0230, which the roadmap entry for the points to confirm (K-32) names.
- **N9. DECISION-LOG entry**: the list of readings to confirm omits the penalty left out of the deposit's reach (SCN-0228), which the message and roadmap do carry; and it does not record the two readings that are not being asked (final bill voided, not kept; the Gulf Plains extension of the cut-off ruling).
- **N10. Roadmap K-29** says "seven questions" and lists four plus the money stream's riders. Accurate in sum, awkward to check.

---

## The six checks

### 1. Each of the twelve answers has a home
| Answer | Home | Faithful? |
|---|---|---|
| 1-1 late-sent bill | `bills.md:35, 132, 176` | Yes: from the sending day, Apr 5 for everything, customer told. See S2 on the measure. |
| 1-2 corrected write-off | `bills.md:166, 177` | Yes: stays written off at $111.40 / $5.57, agency sent new amounts, credit reporting corrected, overpayment refunded. |
| 1-3 fee waivers | `service-orders.md:21, 36, 61, 69, 89, 184`; `cash.md:104` | Yes: investor-owned and city halves, authority on file with who and why, error reversal always allowed. See S5. |
| 1-4 cut-off and deposit | `account-lifecycle.md:303 – 314`; `cast.md:72`; `collections.md:39, 48, 96, 202` | Yes: owed amount or signed plan, tariff fee, full new deposit to the cap, exemptions and guarantees, city tariff controls. See S3, S4. |
| 1-5 bounced final check | `account-lifecycle.md:273` | Yes. |
| 1-6 deposit and not-yet-due amounts | `account-lifecycle.md:356 – 369` (dispute), `403 – 414` (plan) | Yes: installments paid after anything already due; disputed share neither applied nor refunded. |
| 1-7 plan keeps its dates | `account-lifecycle.md:404, 411` | Yes, with the signed-agreement exception. |
| 2-1 refund stopped | `account-lifecycle.md:481 – 494`; item 20 | Yes: $4.30, fee apart unless a city's tariff covers it, sent refund stands, no holding back. N1. |
| 2-2 sale falls through | `account-lifecycle.md:450 – 461` | Yes on all three branches. Final bill voided rather than kept: check 5. |
| 2-3 never-served applicant | `account-lifecycle.md:451, 461, 466, 473` | Yes. See S6 on interest. |
| 2-4 landlord's deposit | `account-lifecycle.md:514 – 525` | Yes: (a) kept, no fresh deposit, refunded less unpaid bills at the end; (b) billed months, gaps neither count nor reset, city tariff governs. |
| 2-5 two leases | `account-lifecycle.md:465 – 476`; roadmap C-04 | Yes, with the non-payment / safety / court-order addition and the reason and full refund. `cast.md:74` not updated (S1). |
| Kyle's two questions | `account-lifecycle.md:216, 525`; the draft message's opening | Answered. |

Nothing is put in Kyle's name that he did not say, apart from the Gulf Plains bracket in S4.

### 2. Old answers still asserted
Found: S1 (four lines), S3 (SCN-0009, 0010). Checked and clean: SCN-0084 (updated), 0095, 0183, 0187, 0190 (correctly still open, batch 10), 0192 (still open, batch 10), 0196, 0198, 0206 – 0213 (no "if forgiving is allowed" left), 0214 – 0216 (bar line 288), 0217, 0218, 0220, 0223 – 0225, 0226 – 0231, 0234.

### 3. Figures and dates recomputed (all correct)
- **SCN-0196 (d):** Mar 16 Tue, Mar 19 Fri, +15 = Sat Apr 3, next workday Mon Apr 5.
- **SCN-0198 (c):** 2.0 × $7.50 = $15.00; $211.40; $111.40; 5% = $5.57.
- **SCN-0217:** $88.40 + $73.15 = $161.55; $250.00 − $161.55 = $88.45; final bill $40.67 + $0.41 + $0.10 = $41.18; penalty $4.07 + $0.04 + $0.01 = $4.12; $45.30; Jul 1 + 45 = Sun Aug 15.
- **SCN-0218:** $96.19 + $9.62 + $46.15 = $151.96; $98.04.
- **SCN-0220:** $100.00 − $30.00 − $45.00 = $25.00; Jun 14 Mon, Jun 17 Thu, Jul 6 Tue; day 60 counted from the May 20 issue = Sun Jul 18 (as `disputes.md` SCN-0176 counts).
- **SCN-0223:** interest 92 days at 3% = 1.5123 and 166 days at 2.5% = 2.2740, $3.78; (a) $203.78 − $188.40 = $15.38; (b2) $1.92, break Sat Jul 17, $38.40 + $1.92 + $100.00 = $140.32, Jul 6 + 60 = Sat Sep 4; (c) $132.90, $70.88; (d) $248.40 owed, $98.40 then $105.38 of installments ($50 + $50 + $5.38), $44.62 due Wed Sep 1, grace to Sat Sep 11, break Sun Sep 12.
- **SCN-0226:** $150.00 − $46.15 = $103.85; $57.94 − $46.15 = $11.79; Jun 11 Fri, Jun 14 Mon, Jun 15 Tue, Jun 16 Wed, Jul 1 Thu.
- **SCN-0228:** $100.00 − $31.40 = $68.60; − $64.30 = $4.30; (a) $6.43 + $25.00 + $7.00 = $38.43; (b) + $20.00 = $58.43; (c) $122.73, + $6.43 = $129.16; alternative in the open question, $34.13; Sat Jul 31 is 30 days after Jul 1.
- **SCN-0230:** five bills (Mar 16, Apr 16, Jul 16, Oct 16, Dec 16) from the four spells on a 15th read; $9.82, penalty $0.98, due Mon Aug 2, posted Tue Aug 3; Sat Jan 15, 2028; (b) $300.00 − $14.60 = $285.40, Dec 1 Wed, Dec 16 Thu, Dec 3 Fri.

### 4. "Built", "not built", "today"
- SCN-0220 (a) partial return with the rest held, at a city: **built, correct** (S4 for what is not).
- A pending refund cannot be withdrawn; no application reverses; no application or partial return while a refund is pending: **correct** (`sql/tu.sql:36415 – 36418, 36495 – 36498`; the event types at `36250 – 36252` have no withdrawal or reversal).
- The due date that counts knows only the printed date and a senior's delay: **correct** (`sql/tu.sql:63772 – 63822`).
- A waiver needs only a reason: **correct** (`sql/tu.sql:45261`).
- The Texas row counts twelve **bills**, which agrees with Kyle's "billed months" (`sql/tu.sql:34523`); worth citing in SCN-0230 as already built where §7.45 binds.

### 5. Points settled by this stream
All six the brief names are labelled as this stream's, and five are in the draft message.
- **Final bill before a plan's later installments (SCN-0223):** sound. It is the protective reading (no penalty on the final bill, plan intact), and in (d) it gives the same result as paying strictly by due date. Asked (question 8).
- **Bluebonnet's disputed bill paid from the deposit (SCN-0218):** defensible, and consistent with Ryan's 2026-11-22 decision that Bluebonnet's own dispute rule governs. Note that it is the one provisional that goes against the customer (the deposit pays a contested $96.19 and its $9.62 penalty before any decision) and against Kyle's unqualified words. Asked (question 9); N2.
- **Pecan Flat's deposit surviving a cut-off (SCN-0217, 0231):** sound. The source says "**Additional** deposit after a second disconnection for nonpayment" (tariff source line 189), and `deposits.md` SCN-0010, whose figures Kyle checked on 11-03, already tops a held $100.00 up to $225.00 after two cut-offs. Asked (question 10).
- **Billed months at Bluebonnet (SCN-0230):** sound as a provisional. Kyle answered this very scenario, though his reasoning leaned on §7.45 and he then asked which utility it was. Asked (question 5).
- **The penalty left out of the deposit's reach (SCN-0228):** sound; it follows his figure, the net position is the same, and it is asked (question 6). See S3 on the net-position rule.
- **The final bill voided rather than kept (SCN-0226):** acceptable as bookkeeping, labelled, not asked. The money differs only in timing: the customer owes $57.94 due Jul 1 instead of $46.15 due Jun 28 with the remaining gas on the next bill. No need to ask.
- **Should be open and is not:** S2 (the measure at a utility whose period is longer than 15 days) and S6 (interest for a never-served applicant at a no-interest city). S5 is a rule conflict of the kind normally put to Kyle.

### 6. The draft message
Every question is accurate against the scenarios and none is already answered. The opening answers both of Kyle's questions correctly (the $300 is Bluebonnet's; the summer turn-off was in the 12-17 batch, still open, with the provisional stated). The closing line about the $20 cut-off charge is right (answered 12-02). Missing provisional: question 13 (N6). Candidates to add: S2, S5, S6.
