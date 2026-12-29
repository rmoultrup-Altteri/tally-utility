# Review: account's life SCN-0226 – 0230 (round 35), Opus

Reviewed: commit d3d0cff against round 34's three reports (`scenarios/review/2026-12-29-account-lifecycle-6/`: opus.md, fable.md, codex.md). Current text: `scenarios/account-lifecycle.md` lines 10, 17, 444 – 527 and 553 – 559; `scenarios/cast.md` lines 69 – 73 and 256 – 270.

How I checked:
- **`sql/tu.sql`** (66,121 lines), by grep, reading the last definition of each function involved:
  - `enforce_deposit_event` at 36305 (the -15 reissue, which supersedes 18404). It refuses an application, a receipt and a partial return while a refund is pending (36415, 36406, 36496). Interest accrual and crediting carry no pending check (36425, 36487). An instalment is capped at the principal less what was already received (36409 – 36414). The function never reads the account's status.
  - `enforce_deposit_return_due_record` at 35946. It refuses a "fell due" record when the law row has no return rule: "nothing makes its return mandatory" (35966 – 35971).
  - The `deposits` table comment (35795): "rule_id: always — a city's delegation row for a city".
  - The event-table comment (36569): `return_due_id` is optional.
  - `enforce_dispute_insert` at 54207. A dispute names a bill, a reading or both. It is refused if received before the bill's date or before the reading. No uniqueness rule stops two disputes on one reading.
  - `enforce_customer_lifecycle` at 17783, the only definition.
- **Every weekday** in the section, recomputed in Python: 49 dates, all correct.
- **Every new or changed figure**, recomputed with Decimal, rounding half-up.
- **The texts the edits now cite:**
  - `cast.md` §1 and §2;
  - SCN-0182, 0185, 0190, 0192 and 0225;
  - `cash.md` SCN-0083 and 0088;
  - `gas-cost-zones-and-reads.md:261 – 263` (SCN-0140);
  - `cancel-rebill.md:214` (Kyle 11-03, answer 8);
  - the §7.45(5)(F)(i) text (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:418 – 424`).

---

## Round-34 findings: what became of each

### My own (opus.md, round 34)

| # | Finding | Now | Evidence |
|---|---|---|---|
| 1 | "Recorded paid" meant *cashed* in SCN-0226 and 0228, but *issued* elsewhere | **Fixed** | `:447` settles it by rule: started when approved, paid when the check is issued or the transfer sent. The common section agrees (`:10`). SCN-0226 (a) now pays on Tue Jun 15, the day the check is issued (`:456`, `:459`). SCN-0228 starts the refund Thu Jun 10 and issues the check Mon Jun 14 (`:486`). The reading matches SCN-0186, item 9 and `cash.md` SCN-0088, where the refund is recorded first and the uncashed check comes back after it (cash.md:166 – 180). |
| 2 | Whether a started refund may be stopped was treated as a utility setting | **Fixed** | Now Open (Kyle), provisionally "goes out" (`:484`, `:495`). The cast rows "A refund once started" are removed. Finding 20 is reworded (`:553`). The §7.45 point is stated, and Kyle 10-30 answer 1 is named as the rule the question collides with. |
| 3 | Wrong weekday: "Wed Sep 15, 2026" | **Fixed** | `:454` now reads Tue. |
| 4 | SCN-0226 settled "no new deposit" though SCN-0190 holds that question open | **Fixed** | Provisional, with Open (1) beside SCN-0190's question (2) (`:452`, `:463`). The §7.45 sentence is cited "by analogy only". The quoted words ("If service is not connected ..., the utility shall promptly and automatically refund the customer's deposit") match the text at 418 – 420. |
| 5 | A city deposit cannot have a "return fell due" record at all | **Fixed** | Stated in the preamble (`:446`), SCN-0226 (d) (`:462`), SCN-0230's status line and (a) and (c) (`:515`, `:523`, `:525`), and the new finding 24 (`:557`), which also scopes item 5 to where the Texas rule binds. Verified at 35795 and 35966 – 35971. |
| 6 | SCN-0228 (a)'s fees are paid from the deposit though not yet due; this was labelled settled | **Fixed** | Now provisional, on the question with Kyle (`:484`, `:492`). The route the fees take is named: a bill of their own, issued the day the fees post, due on the 1st (`:484`). |
| 7 | Pecan Flat's collections day depends on the bill that carries the fees, which was never named | **Fixed** | (a): the fee bill is issued Jun 9 and due Thu Jul 1, so Jul 31 is 30 days after both due dates (`:492`). (b): issued Jun 11, due Jul 1 (`:493`). (c): Jun 11 (`:494`). |
| 8 | The Friday-mailing practice contradicted SCN-0225 | **Fixed** | Removed. The issue date is now invented for this case alone (`:486`). |
| 9 | SCN-0230 (b) went to final billed with no final bill | **Fixed** | (b) now has a Nov 20 – 30 final bill, issued Wed Dec 1 (`:524`). But see should-fix S1 below: the new rule sentence that supports it introduces a conflict about when a spell's bill is issued. |
| 10 | A dispute after the close was missing from the status table | **Fixed** | `:17`: "a dispute of its final bill received, SCN-0229". |
| 11 | Gap: an agreement that ends while the landlord holds a house | **Fixed** | SCN-0230 (b) (`:520`, `:524`). |
| 12 | Nit: "recorded ahead of its start, that never began" | **Fixed** | Now "for a start whose day has come but that never took effect" (`:452`, `:554`). |
| 13 | Nit: SCN-0140 cited for Bluebonnet's re-read fee | **Fixed** | Now cites `service-orders.md`, which shows Bluebonnet has no re-read fee (`:500`; service-orders.md:94). "Either way" covers the sustained branch too. |
| 14 | Nit: SCN-0088 cited where SCN-0083 was meant | **Fixed** | `:500` |
| 15 | Nit: the Feb 5 dispute has no bill to name | **Fixed** | `:509`. It names the reading; a dispute of the bill is recorded Feb 6; the two are resolved together. This is consistent with 54207, which refuses a bill dispute received before the bill's date. |
| 16 | Nit: the Jun 25 start | **Moot** | Case (b) has been rewritten. |
| 17 | Nit: the first keyed move-in is also an error | **Moot** | Under the new provisional rule the first to show a right is served (`:468`). (c) proposes refusing any holding the utility has not accepted (`:477`). |
| 18 | Nit: how BB-60's card payment is returned | **Fixed** | "refunded to its card" (`:475`). |
| 19 | Nit: the bare code "K-27" | **Fixed** | No longer appears in the section (grep). |
| 20 | Nit: settings stated for only some of the three utilities | **Fixed** | `cast.md:72` says Pecan Flat and Gulf Plains state theirs when their scenarios reach it. The refund-stop rows are gone. |
| 21 | Nit: the Jun 2 penalty was left implicit | **Fixed** | `:491` |
| 22 | Nit: "holds no deposit from Jun 17" | **Fixed** | `:459`: "from Jun 11 the deposit can pay nothing". |
| Gap | A correction upward (SCN-0229) | **Fixed** | Case (d) (`:504`, `:510`). |
| Gap | SCN-0228: the check comes back after the 10th, before the refund is started | **Fixed** | One sentence in (c) (`:494`). |

### Fable (round 34)

| # | Finding | Now |
|---|---|---|
| B1 | SCN-0230 (c)'s "Today" claim was false at a city | **Fixed**, as my 5 above. |
| B2 | The refund standing and "no new deposit" were settled against the tariff and against SCN-0190 | **Fixed**: Open (1), with the other reading's figures for (a) and (c) (`:463`). |
| B3 | "Recorded paid" had two meanings | **Fixed**, as my 1 above. |
| S1 | Weekday | **Fixed**. |
| S2 | The refund-stop setting against Kyle 10-30 answer 1 | **Fixed**: the Open names the collision (`:495`). |
| S3 | Spell end and the twelve-month count were settled by rule | **Fixed**: Open (1) and (2) (`:516`, `:526`). The provisional answer (the deposit stays) points the opposite way from SCN-0190's (it returns). The scenario gives the difference: here the gas never stops, and returning the deposit would mean asking a new $300 on each spell. That is a reasoned, customer-protective distinction, so I raise no finding. |
| S4 | Who decides between two applicants is a law question | **Fixed**: Open (law: Kyle or counsel), provisionally the first to show a right is served (`:468`, `:478`). The argument for why this protects the customer is given (`:476`). |
| S5 | (c) contradicted the setting, and a supervisor appeared from nowhere | **Fixed**: the supervisor is gone (grep), and (c) is restated (`:477`). |
| S6 | The return reason in (c) and finding 21 | **Fixed**: `:462`, findings 21 and 24. |
| S7 | The fee bill was unnamed, and "no bill is unpaid" was the wrong reason | **Fixed** (`:492`). |
| S8 | Gaps | **Fixed or covered**: deposit partly applied (SCN-0226 (c)), agreement ending mid-spell (SCN-0230 (b)), upward correction (SCN-0229 (d)), the owner's letter after the holding has begun (SCN-0227 (b)). The owner who never answers is moot under the new rule. The same-day order of check-return and refund start is partly covered by (c)'s last sentence. |
| S9 | Missing dates | **Fixed**: BB-60 is refused Jun 21 and refunded Jun 22 (`:475`); BB-58 is refunded Jun 15 (`:462`). One residue remains (nit N2). |
| N1 – N10 | | **All fixed**. Checks on the ones with figures: N4, the $0.00 refund is now recorded Jun 9 (`:492`). N5, (c) is now carried to Jul 31. N10, the $9.70 base is given; 0.97 + 0.01 + 0.00 = $0.98, and 9.70 + 0.10 + 0.02 = $9.82. |

### Codex (round 34)

| # | Finding | Now |
|---|---|---|
| 1 | Refund stop | **Fixed**. |
| 2 | Spell end called "no disconnection" | **Fixed** (Open (1)). |
| 3 | The unserved applicant's refund | **Fixed** (Open (2), carried into SCN-0227 and finding 21). |
| 4 | The acceptance gate in SCN-0227 | **Fixed** by the new rule and (c)'s proposal. |
| 5 | The Jun 25 day | **Moot**. |
| 6 | A dispute before the bill exists | **Fixed**. |
| 7 | The status table | **Fixed**. |
| 8 | Re-read fee | **Fixed**. |
| 9 | Weekday | **Fixed**. |

---

## New figures and dates checked

**Weekdays.** All 49 dates in the section are right. They include:
- Tue Sep 15, 2026; Wed Jun 9, Thu Jun 10, Fri Jun 11, Mon Jun 14, Tue Jun 15, Tue Jun 22, Thu Jun 24;
- Thu Feb 25, Fri Feb 26, Fri Mar 12; Mon Mar 22;
- Mon Nov 15, Tue Nov 30, Wed Dec 1, Fri Dec 3, Thu Dec 16, Tue Dec 28, Fri Dec 31, 2027; Sat Jan 15, 2028.

**Bluebonnet due dates** (15 days after issue): Feb 25 → Mar 12; Dec 1 → Dec 16; Jun 16 → Jul 1.

**SCN-0228:**
- (a): 68.60 − 64.30 = 4.30; 25.00 − 4.30 = 20.70; 20.70 + 7.00 = **27.70**.
- (b): 64.30 + 25 + 7 + 20 = 116.30; 10% × 64.30 = 6.43; 116.30 + 6.43 = **122.73**.
- (c): **47.70**.
- Pecan Flat's due dates fall on the 1st (`cast.md` §1), so a fee bill issued Jun 9 or Jun 11 is due Thu Jul 1.

**SCN-0229 (d)**, rebilled on 7.3 Mcf:

| Line | Working | Billed |
|---|---|---|
| Customer charge | | $8.67 |
| Distribution | 21.6080 | $21.61 |
| Commodity | 39.0550, rounded half-up | $39.06 |
| Gas cost | 4.5260 | $4.53 |
| Taxable base | | $73.87 |
| City tax | 0.7387 | $0.74 |
| District tax | 0.184675 | $0.18 |
| Gas-off charge | | $50.00 |
| Total | | **$124.79** |

124.79 − 115.75 = **9.04**. It equals (a)'s credit to the cent: 1.0 Mcf × ($2.96 + $5.35 + $0.62) = 8.93, plus 0.09 and 0.02 of tax, either way.

**SCN-0230:**
- (b): 300.00 − 14.60 = **285.40**.
- The Given's penalty: 10% × 9.70 = 0.97; city 0.0097 → 0.01; district 0.002425 → 0.00; total **0.98**.
- The bill it sits on: 9.70 + 0.10 + 0.02 = **9.82**.

**SCN-0226:**
- 150.00 − 46.15 = 103.85; 57.94 − 46.15 = 11.79 (unchanged).
- The final bill issued Jun 11 is due Sat Jun 26, which moves to Mon Jun 28.

---

## Blocking

None.

## Should-fix

### S1. SCN-0230: "the bill for each spell is that house's final bill" conflicts with the dates this scenario uses and with SCN-0185

**What the new sentence says.** The rule (`:516`, added in d3d0cff) reads: "Each spell's end is a holding's end at that house, and the bill for it is that house's final bill (as SCN-0184, 0192)."

**When the family issues a final bill.** The day after the holding ends:
- SCN-0192: the workshop closes Thu Feb 11 and its final bill is issued Fri Feb 12 (`:240 – 242`);
- SCN-0226: closing Jun 10, final bill Jun 11;
- SCN-0229: move-out Feb 5, final bill Feb 6;
- SCN-0230 (b) itself: holding ends Nov 30, final bill Dec 1 (`:524`).

**When this scenario issues each spell's bill.** On the regular route cycle instead:
- The Given and (a) count five bills, issued on the 16th: Mar 16, Apr 16, Jul 16, Oct 16 and Dec 16 (`:518`, `:523`).
- The Mar 6 – 19 spell's last days are billed Apr 16, not Mar 20.
- The Jul 1 – 9 spell is billed Jul 16, not Jul 10. Its penalty, posting Tue Aug 3, hangs on that date.
- The Nov 20 – 30 spell in (a) is billed Dec 16, not Dec 1.

**SCN-0185, the family's precedent for a landlord's spell, also bills it on the cycle.** PF-16's Nov 21 – Dec 8 spell is on the regular Dec 20 bill (`:124`), not on a final bill issued Dec 9.

**Why it matters.** A test of (a), or of the Given's late-penalty month, cannot tell which date to assert. The twelve-month count in (a) ("only five bills fell in the twelve months", with those dates) and the Aug 3 penalty both depend on it.

**Fix (bookkeeping, settled by rule).** Say which applies:
- either a spell ended by the next tenant taking the gas is billed on the regular cycle, as SCN-0185 (b), and only the end of the agreement (or an account's last holding) issues a final bill the next day, as in (b);
- or every spell's end issues a final bill the next day, and the Given's bill dates, the $9.82 bill's issue and due dates, the penalty day and (a)'s count are re-dated.

The first matches SCN-0185 and leaves every figure as it is. Also cite SCN-0185 (b) beside SCN-0184 and 0192.

## Nits

- **N1. SCN-0228's Given states the refund as fact, but (a) never reaches it** (`:486`). The Given says "PF-25's refund of $68.60 is started Thu Jun 10". In (a), the check comes back Jun 9 and the refund is $0.00, recorded Jun 9 (`:492`). Write "is to be started Thu Jun 10", as the issue date already says "is to be issued".
- **N2. SCN-0227 (b) gives no day for BB-60's emailed lease** (`:472`), yet refuses BB-60 "on Jun 21" (`:476`). Say it was emailed on Jun 21, or move the refusal to the day the email arrives.
- **N3. SCN-0229 (d): the reading was keyed too *low*, and the scenario picks a void and rebill without saying it is a choice** (`:500`, `:510`). The rule cites SCN-0140, "a read keyed too high is never left to catch up". For a read keyed too low, Kyle 11-03 answer 7 leaves the operator a choice: catch the gas up on the next bill (for a departed customer, a post-closure bill, as SCN-0182 (c)) or rebill. The $9.04 is the same either way. Say that (d) takes the rebill as the operator's choice, or that a disputed final bill is always rebilled. Kyle 11-03 answer 8 limits how far back an undercharge can be billed at a city to six months by default (`cancel-rebill.md:214`). It is satisfied here, and could be cited.
- **N4. SCN-0229 (d): which due date starts Bluebonnet's collections clock** (`:510`). Bluebonnet's setting counts 45 days "after the final bill's due date" (`cast.md` §2). After a void and rebill there are two candidates: the voided bill's Mon Feb 22 or the rebill's Fri Mar 12. Pecan Flat's row has a "bill carrying the amount" clause that settles this; Bluebonnet's does not. Name the date (Mar 12 + 45 = Mon Apr 26), or say it is not under test.
- **N5. SCN-0230 (b): the gas at the vacant fourth house from Dec 1** (`:524`). SCN-0185 (c), cited there, sends the gas used after the agreement ends to SCN-0167's question. Say so here too, or say the gas is turned off on Nov 30.
- **N6. SCN-0226 (c): "a top-up is refused once the principal was received in full; a new deposit would be needed"** (`:461`). In the cast, a "top-up" is Kyle's word (answer 15) for an additional deposit added to the one balance, and that is itself a new deposit row (as SCN-0192). Two readings of the same word sit side by side. Write "further receipt against this deposit is refused (it was received in full); making it up would be an additional deposit, as answer 15's top-up".
- **N7. Item 24's scope is not carried back to finding 11 and SCN-0190's "Not built"** (`:544`, `:201`). Both speak of a missing *reason* for a return at a turn-off at Bluebonnet. Under item 24, a Bluebonnet deposit can record no "fell due" record at all. A cross-reference ("at a city, see item 24") would keep the two from being read as different gaps. These are settled parts, so this is a pointer only.

---

## Verdict

**Ready**, once S1 is fixed. It is one sentence in SCN-0230's rule saying when a spell's bill is issued. The fix that matches SCN-0185 leaves every figure unchanged, and I don't need another round to check it. Every blocking and should-fix finding from round 34, from all three reviewers, is fixed or rightly made moot. The built claims hold against the last definitions in `sql/tu.sql`. Every new figure and weekday is right. The nits can be taken or left.
