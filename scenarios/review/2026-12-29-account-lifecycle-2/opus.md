# Review: account's life, SCN-0214 – 0219, round 27 — Opus (2026-12-29)

Scope: `scenarios/account-lifecycle.md` lines 252 – 323 (the section "Moves that come undone, and records that arrive late"), items 12 – 16 of "What this family found" (lines 361 – 365), and the cast rows BB-52 – BB-54, PF-21, GP-29 – GP-31 (`scenarios/cast.md` 249 – 260). Built claims checked against the last definitions in `sql/tu.sql`. Line numbers for the scenario file are from the file as committed at `f392264`.

**What I checked and found right** (so the authors need not re-check):
- **The account-status guard** (`enforce_customer_lifecycle`, tu.sql 17783 – 17828, the only definition): a reason on every change; closed reopens only to active; no close while a deposit is `held`, `partial_applied`, `applied` or `refund_pending`; nothing else checked. Account creation writes a first history entry, source `initial`, at the server's clock (`log_customer_state_event`, 17834 – 17847). So SCN-0214 (a), (c), SCN-0215's "closed → final billed refused", SCN-0218 (c) and SCN-0219 (a), (c) state what's built correctly.
- **Deposits:** `enforce_deposit` (last definition 35384) never reads the account's status, so a deposit can be posted to a closed account (SCN-0219 (b)). Deposit events (`enforce_deposit_event`, 36305) read neither the account's status nor any dispute (SCN-0218's "nothing stops it").
- **The return evidence** (`enforce_deposit_return_due_evidence`, 36081 – 36153, the only definition) compares `(s.effective_at AT TIME ZONE 'UTC')::date BETWEEN posted_on AND due_on` (36142 – 36146); `account_closed` qualifies on closed, final billed or inactive (31557). SCN-0216 (a) – (c) are right: 7:30 p.m. CDT is 00:30 UTC the next day, and 4:30 p.m. is 21:30 UTC.
- **Disconnection:** nothing in -26 or -34 updates `customers` (the only `UPDATE public.customers` after line 40000 is a billing-delivery fix at 60620). A completed disconnect order stays completed (57622 – 57626).
- **Arithmetic** (Bluebonnet R-U, $0.40 for June bills, tax on the sum of the lines, half-up to the cent per line). SCN-0214: final bill $10.74 + $11.84 + $21.40 + $1.60 = $45.58, then $0.46 and $0.11, so **$46.15** ✓; the regular bill $12.80 + $15.10 + $27.29 + $2.04 = $57.23, then $0.57 and $0.14, so **$57.94** ✓; $57.94 − $46.15 = **$11.79** ✓. SCN-0217: $12.80 + $9.47 + $17.12 + $1.28 = $40.67, then $0.41 and $0.10, so **$41.18** ✓; $88.40 + $73.15 + $41.18 = **$202.73**, refund **$47.27** ✓. SCN-0218: $250 − $46.15 = **$203.85**; $46.15 + $96.20 = **$142.35**, refund **$107.65** ✓. SCN-0215: $56.20 + $25 + $7 = **$88.20** ✓.
- **Dates:** Thu Jun 10, Fri Jun 11, Mon Jun 14, Tue Jun 15, Wed Jun 16, 2027 ✓. The due date Sat Jun 26 moves to Mon Jun 28 ✓. Thu Jul 1, Fri Jul 2 and Sat Jul 31 ✓. 26 of 31 days ✓. Tue Sep 30, 2025, Sat Jan 10, Thu Jan 15 and Mon Mar 2, 2026 ✓. Mon Jul 12, 2027 ✓. One date is wrong (N1).

---

## Blocking

### B1. SCN-0218: the provisional rule contradicts Bluebonnet's own dispute rule, and so SCN-0178, on what a dispute shelters

**Where:** account-lifecycle.md 298 (the section's built facts: "disputes shelter an amount from notices, disconnection, late fees and referral to collections (v5.4.2-25)"), 317 (Rule), 325 (a), 326 (b), 328 (the Kyle question), and item 16 (365).

**What it says:** the disputed $96.20 "stays owed and sheltered" and is not taken from the deposit. The deposit pays only the final bill and $203.85 is refunded. Once the dispute is resolved, the $96.20 is "no longer sheltered" and only then follows the path to collections. "Today the core may apply the deposit to both bills … and nothing stops it" is offered as a gap.

**Evidence:**
- Bluebonnet's own rule says "the disputed bill should still be paid" and "credits anything shown to have been paid in error" (`cast.md` §2, "Bill disputes"). That is Kyle's standing rule (follow the tariff), and Ryan applied it on 2026-11-22.
- `disputes.md` SCN-0178 (189, 197 – 198) works this out for Bluebonnet. The shelter covers ordering a disconnection, carrying one out and credit reporting, "and nothing else". The whole bill is still to pay, the late penalty posts, and notices may be sent.
- The modelled row `law/dispute/examples/dispute_tariff.brenham.yaml` agrees: `must_pay: {strategy: full_bill}`, `blocks: {codes: [disconnect_order, disconnect_execute, credit_reporting]}`.
- In the schema, the shelter is not a fixed list. It is the cited document's `blocks` and must-pay amount, recorded on the dispute's determination (`dispute_shelter_as_of`, 55136 – 55161; determination COMMENT 54066). The referral to collections is its own gated act, `collections_referral` (56940), and Bluebonnet's row does not block it.

**Why it matters:**
- Under Bluebonnet's tariff, nothing of the $96.20 is sheltered from payment. Applying the deposit to both bills (refund $107.65) is the tariff's outcome, option (2), not a gap. The scenario's provisional outcome (1) refunds $96.20 of security the tariff says the customer should pay.
- The section's generic list of what a dispute shelters is wrong for Bluebonnet in three of its four items (notices, late fees, referral to collections).
- Item 16 would send the board a gap that, at Bluebonnet, is correct behaviour.
- The "fail toward protecting the customer" rule applies only where no rule speaks, and here the utility's tariff speaks.

**Fix:**
1. Settle by rule: at a move-out the deposit pays what the dispute's live determination says must be paid, and never the sheltered amount. At Bluebonnet that is the whole bill, so (a) applies $142.35 and refunds $107.65. If the dispute is later decided for BB-54, the credit is refunded under the rule's "credits anything shown to have been paid in error", with no refund held back.
2. Either move the provisional "pay only the undisputed amount" case to Gulf Plains, where §7.45 shelters an amount above the average bill (`disputes.md` SCN-0169) and Kyle's question really bites, or add a Gulf Plains variant.
3. Reframe the Kyle question accordingly: where the law or tariff shelters an amount, is applying a deposit to it a collection act the shelter forbids?
4. Correct the section's list of what a dispute shelters at line 298 ("the acts the cited rule lists; at Bluebonnet, disconnection and credit reporting only").
5. Correct (b): at Bluebonnet the $96.20 was never sheltered from the referral.
6. Restate item 16 as a question about a sheltered amount, not a Bluebonnet gap.

---

## Should-fix

### S1. SCN-0214 (b): "unapplied by the void" is not what the built void does

**Where:** 270 ((b): "The $46.15 paid on the voided bill is unapplied by the void and pays the regular bill").

**Evidence:**
- `bills.md` 12: "Money applied to the bill (a payment, a credit, a deposit) is never filed beneath the charge, so the void reverses the charge whatever was applied, and the applications stay on the voided bill until the core moves them (SCN-0089)."
- `cash.md` SCN-0089: "a void does not move the payment, the core does (-23's residual R4)".

**Fix:**
- **Today:** the void reverses the $46.15 charge, the payment stays applied to the voided bill, and nothing moves it.
- **Core:** releases the application and applies the $46.15 to the regular bill (SCN-0089's pattern), leaving $11.79 owed. Add "moving the payment" to the status line's **Core** list.

### S2. SCN-0217 and the section's built facts: a "turn-off reading" is not part of the built disconnection

**Where:** 298 ("an executed field visit with its turn-off reading (v5.4.2-26, -34)"), 302 (Status: "an executed field visit with its door hanger and turn-off reading, -26 and -34").

**Evidence:**
- `service_order_field_visits` (56827 – 56849) records arrival, the captured meter and location, outcome, decision, approvals and evidence references. It has no reading.
- The table's COMMENT (56867) lists none.
- `service-orders.md` 25, 132 – 133 lists linking a reading to the order that brought it, and a turn-off reading being required, as **proposed**.
- The door hanger is built (-34: the notice left at a disconnection, required by default).

**Fix:** "a turn-off reading taken at the visit (a reading of record; its link to the order is proposed, `service-orders.md`)". The 3.2 Mcf can stand as a reading.

### S3. SCN-0215 (a): the $20 late fee and the 10% penalty are open questions in SCN-0084, but $88.20 is stated as the settled total

**Where:** 281 ("before the 10th, so no $20.00 late fee: **$88.20** owed"), 273 (the open question names only the 10%).

**Evidence:** `cash.md` SCN-0084 leaves both open with Kyle.
- One question is whether the $20 fee is owed when the check comes back after the 10th (this stream's reading) or whenever it is not made good by the 10th, "so that (a) owes it too once the 10th passes".
- The other is whether the ordinary 10% penalty also posts.

Under the other reading of the first, PF-21 owes $20 more from Jul 10. Under a yes to the second, a 10% penalty of $5.62 also posts. The status line records only the second question.

**Fix:**
- Mark $88.20 as the total under SCN-0084's provisional readings.
- Name both open questions in the status line.
- Show the alternative: $108.20 from Jul 10 if the fee means "not made good by the 10th"; $5.62 more if the 10% penalty posts.

### S4. SCN-0217 Rule: "ends on the day the customer gives" settles a money rule on the customer's word, against SCN-0186's stance

**Where:** 303 ("A move-out the utility learns of a day late, at a meter already off, ends on the day the customer gives, since no gas can have passed").

**Evidence:**
- The end of a holding sets the days of the customer charge, which is money. Bluebonnet charges it "every month, even while service is off" (`cast.md` §2).
- SCN-0186 (134 – 135, 147) declined to rest a split of days on a party's say-so and sent the question to Kyle, using the reading the record shows until he answers.
- Here the given day (Jun 15) coincides with the route reading, so no figure depends on it. But the rule as written reaches any day after the cut-off, for example Jun 14 against a Jun 15 period end.
- "At a meter already off" also leaves open a day given before the cut-off.

**Fix:** narrow the rule to this case ("the holding ends at the period's reading on Jun 15, which is also the day BB-53 gives"). Alternatively, mark the general rule provisional and tie it to SCN-0186's open question, since it is the same question with the meter off.

### S5. SCN-0218 (b) needs Bluebonnet's collections day, and the cast does not have it

**Where:** 326 ("collections on Bluebonnet's stated day: not yet stated in the cast; each utility states it before go-live").

**Evidence:**
- Ryan's 2026-12-17 ruling has no platform default: each utility states its number of days before go-live.
- Bluebonnet has been live since Jan 1, 2026 (`cast.md` §2), so in the cast's world it has stated its day.
- `cast.md`'s own rule: "If a scenario needs a fact the cast doesn't have, add it here first."
- Pecan Flat (§1: 30 days) and Gulf Plains (§3: 60 days) both have theirs.

**Fix:** add Bluebonnet's day to `cast.md` §2 (**invented**), and give (b) its date.

### S6. SCN-0218: the late penalty on the unpaid disputed May bill is not accounted for

**Where:** 320 (Given: "$96.20 (**invented** as given) … has not paid it").

**Evidence:**
- At Bluebonnet the penalty posts on an unpaid disputed bill (Ryan 2026-11-07; SCN-0178 Dec 2 line).
- The May bill, issued Sun May 16, was due Mon May 31, which is Memorial Day, so the due date moves to Tue Jun 1. The penalty posts Jun 2, before the Jun 10 move-out.
- The deposit's figures in (a) depend on whether $96.20 includes it. The penalty itself is with Kyle (batch 3, K-14 item 1).

**Fix:** say whether $96.20 includes the penalty, or add the penalty line and its tax and carry it through (a) and its "today" alternative.

### S7. SCN-0219 (c) contradicts the status proposal it cites

**Where:** 333 (Rule: "a past customer found later is loaded through the history load with its dates"), 342 ((c): "GP-31 is entered through the history load, with its old dates", on Mar 2, 2026, after the Jan 15 go-live), against the proposal at 21 ("creating an account in any status but active, except an account loaded from the utility's old system **before its go-live**").

**Why it matters:** under the proposal as written, a history load on Mar 2 that creates GP-31 closed is refused too. Either the proposal needs an exception for a dated history load after go-live, or GP-31 is created active and moved to closed with reasons, carrying the old dates as business dates once those exist (item 4).

**Fix:** pick one and state it in both places. The board's item 3 and item 15 should say the same.

### S8. Coverage: the cancelled move-out is tested only with no deposit held

**Where:** SCN-0214 (BB-52: "no deposit held"; (c): "The deposit question does not arise").

**Why it matters:** the common case is a renter whose deposit was applied to the final bill, the remainder refunded, perhaps already paid, and then the move-out is cancelled. Two questions follow.
- What happens to the $X applied to a now-voided bill? The deposit's applied event is add-only, and its "refunded" state is final (item 9).
- May the utility ask for the deposit again? That is money and possibly law: §7.45(5)(F)(i) forbids an extra deposit on a transfer. And with the refund already paid out, the account cannot be reopened unless the deposit is re-posted.

Choosing the one case where this cannot arise leaves the hardest part of "a move that comes undone" unwritten.

**Fix:** add a variant (e.g. SCN-0214 (d), a renter with a $250 deposit applied and its remainder refunded and paid), or list it under "Not yet written".

---

## Nits

- **N1.** SCN-0216 Given (290) and the GP-29 cast row: "a $200.00 cash deposit posted **Mon** Aug 2, 2026". Aug 2, 2026 is a **Sunday**. Use Mon Aug 3, or say Sun. The count of fewer than twelve Gulf Plains bills holds either way: September 2026 – June 2027 is ten.
- **N2.** SCN-0219 (b) (341): "nothing will ever move it, since the account will not close again" overstates. Deposit events check no account status (`enforce_deposit_event`, 36305), so the core can still refund or release it. What is lost is the close guard's backstop, which would have caught it. Say that.
- **N3.** SCN-0219 (b) Proposed: "a deposit posted to a closed account must arrive settled". The schema bears every deposit `held` (`enforce_deposit`: "a deposit is born held"), so "settled" can only mean "held, and settled in the same transaction, checked at commit". Word it so it does not read as a deposit born refunded.
- **N4.** SCN-0216 Rule (288) quotes §7.45(5)(F)(i) "… refund the customer's deposit" and stops there. The sentence continues "plus accrued interest on the balance, if any, in excess of the unpaid bills for service furnished" (law text, `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` 418 – 421). Mark the cut with an ellipsis, or quote the whole sentence, since "in excess of the unpaid bills" is what the deposit's figures follow.
- **N5.** SCN-0217 (b), the Kyle question (312). Two facts would help Kyle answer.
  - The schema already has a return reason `days_after_disconnection` ("The rule's number of days after a disconnection for nonpayment", tu.sql 31560), so some jurisdictions return a deposit after a cut-off for non-payment.
  - §7.45(5)(F)(ii) treats "service disconnected for nonpayment" as something a continuing customer can have, which suggests that in (F)(i) "disconnection of service" means the end of service.
- **N6.** Cast rows (249 – 260). Earlier rows put "deposit $X posted <date>" in Notes; BB-53, BB-54 and GP-29 put the amount in "Who" and omit the posting dates the scenarios state (Sep 15, 2026; Oct 15, 2026; Aug 2, 2026). The cast also lacks:
  - BB-52's start of service and its deposit refunded after twelve good months;
  - GP-30's $150 deposit in (b).
- **N7.** Board items. SCN-0219 (a)'s loss of the old system's close date (Sep 30, 2025 becomes Jan 10, 2026) is not in items 12 – 16. Item 4 speaks of "a move" only. Extend item 4 or item 15 to "an account loaded with its old dates".
- **N8.** Outside this round's scope, noticed in passing: the common status table (line 18) still calls the collections patch "in review". v5.4.2-26 is mirrored (tu.sql 56309).
- **N9.** SCN-0214 Rule (259): "The final reading stays a reading of record, not billed". After the void releases it, the reading may still carry its move-out marking (`meter_readings.is_service_transition`, 3593) for a transition that never happened, if it was keyed as one. Say whether the marking is withdrawn with the holding's end, or that none was set because no next holder was named.

---

## Counts and verdict

- Blocking: **1** (B1)
- Should-fix: **8** (S1 – S8)
- Nit: **9** (N1 – N9)

**Verdict: not ready.** B1 must be resolved: SCN-0218's provisional outcome and the section's description of a dispute's shelter contradict Bluebonnet's own rule as SCN-0178 and its modelled row already apply it. The should-fix items are wording or local, except S7 (a contradiction with the status proposal) and S8 (the missing deposit case of a cancelled move-out), which need a decision on how to write them.
