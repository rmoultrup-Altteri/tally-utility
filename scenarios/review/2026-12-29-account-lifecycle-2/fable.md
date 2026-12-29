# Fable review, round 27: account's life, SCN-0214 – 0219 (2026-12-29)

**Verdict: not ready.** One blocking finding (SCN-0218 contradicts Bluebonnet's own dispute rule and the deposit rule already written), eight should-fix, seven nits.

Line numbers: `AL` = `scenarios/account-lifecycle.md`; `tu` = `sql/tu.sql` (last definitions).

## What was checked and holds

**Built claims (check 1), confirmed against `tu.sql`:**
- The account-status guard has one definition, -06's (`enforce_customer_lifecycle`, tu 17783 – 17828): a reason on every change (17797), closed reopens only to active (17802), no close while a deposit is held / partly applied / applied / refund pending (17807), nothing else checked, nothing checked on INSERT (17788 – 17795). The first history entry is written at creation with the server's clock and the fixed reason "account created" (`log_customer_state_event`, tu 17834 – 17847). No later patch (to -35, tu 61736) adds a status check: no statement after tu 42841 tests a customer status of closed, final billed or collections.
- A deposit's posting reads the customer row only to see that it exists; it never reads its status (`enforce_deposit`, tu 35384 – 35650; the lookup at 35408).
- The return evidence: a state change counts only if `(effective_at AT TIME ZONE 'UTC')::date BETWEEN posted_on AND due_on` (tu 36141 – 36145); the account-closing reason accepts closed, final billed and inactive (tu 31557). So SCN-0216 (a) refused, (b) accepted, (c) accepted are all right as built.
- Disconnect visits carry a final reading and the notice left (tu 60143 – 60144, -34); nothing in -26 or -34 updates a customer's status.
- The platform holds each utility's go-live date (`tenants.cutover_date`, tu 22086).

**Arithmetic (check 2):** every figure in SCN-0214, 0217 and 0218 recomputed and correct: $46.15 (10.7355 → $10.74; base $45.58; tax $0.46 and $0.11), $57.94 (base $57.23; $0.57, $0.14), $11.79, $41.18 (base $40.67; $0.41, $0.10), $202.73, $47.27, $161.55, $203.85, $142.35, $107.65; SCN-0215's $88.20. Time zone conversions in SCN-0216 are right (CDT is UTC−5).

**Dates:** every weekday checked; all right except one (N1). Due dates: Jun 11 + 15 = Sat Jun 26 → Mon Jun 28 ✓; Jun 16 + 15 = Thu Jul 1 ✓; Jul 1 + 30 = Sat Jul 31 ✓.

---

## Blocking

### B1. SCN-0218 gives Bluebonnet a dispute shelter it does not have, and its provisional outcome contradicts the tariff, SCN-0178 and SCN-0009 (AL 315 – 328; preamble AL 254; item 16, AL 364)

The scenario is set at Bluebonnet and says the disputed $96.20 "stays owed and sheltered" from "notices, disconnection, late fees and referral to collections", and that the deposit does not pay it.

- **Bluebonnet's rule is the opposite on every point.** `disputes.md` SCN-0178 (lines 186 – 196; Ryan 2026-11-07): "the disputed bill should still be paid"; the determination protects the amount "from ordering a disconnection, carrying one out and credit reporting, **and nothing else**; the whole $65.83 still to pay"; "the late fee is not among the acts stopped, so the penalty posts". The modelled row says the same: `law/dispute/examples/dispute_tariff.brenham.yaml`, `must_pay: {strategy: full_bill}`, `blocks: [disconnect_order, disconnect_execute, credit_reporting]`. `cast.md` line 66: "A dispute follows Bluebonnet's own rule … not Kyle's answer 1 (Ryan 2026-11-22)".
- **So the Given is wrong in money.** BB-54's May bill (issued May 16, due Tue Jun 1 after Memorial Day) is unpaid and disputed May 25. Under SCN-0178 the 10% penalty and its tax post on Jun 2, eight days before the move-out. $96.20 is "invented as given" with no word on the penalty (SCN-0217 says "penalties included"; this one does not), and no penalty appears in (a) or (b). Then (b) says the $96.20 "is due, no longer sheltered": at Bluebonnet it was due all along.
- **The provisional outcome is not the customer-protective reading of an open point; it runs against words already on file.** The tariff's deposit route (b) applies the deposit "to what is owed" (`cast.md` line 70) and the dispute rule says the disputed bill is owed. `deposits.md` SCN-0009 (line 51, figures checked by Kyle): "the refund draws on the customer's net position"; SCN-0187 (AL 161) cites Kyle 10-30, answer 1 as "never refundable while the customer owes". Refunding $203.85 while $96.20 (plus penalty) is owed contradicts all three. "A refund is never held back" is a rule about delay, not about refunding past a debt.
- **The "built" sentence is over-general** (AL 254, 317): -25 does not shelter an amount from a fixed list. It holds a vocabulary of six blocks, credit reporting included (tu 52053 – 52059), and each rule row names its own; a determination's blocks come from the row.

**Fix:** either (i) move the scenario to a regime with a real shelter (Pecan Flat's platform default, SCN-0174: the disputed part protected; or Gulf Plains, where §7.45(6)(D) shelters only the part above average usage and §7.45(5)(F)(i) refunds "in excess of the unpaid bills"), or (ii) keep Bluebonnet and make its provisional follow the tariff (the deposit pays the disputed bill and its penalty; if the customer wins, the credit is refunded, "credits anything shown to have been paid in error"), with the penalty stated. Best: one worked example run through the three regimes, since they diverge. Rewrite the Open (Kyle) so it names, per regime, the words that already speak (Bluebonnet "should still be paid"; §7.45(5)(F)(i) "unpaid bills"; Kyle 10-30 answer 1) and asks only what they leave open. Correct the preamble's sentence and item 16.

---

## Should-fix

### S1. SCN-0216's rule cannot be met by the family's own normal move-out, with or without the time zone (AL 288, 298; item 14, AL 362)

The rule: the return "falls due on the business day the account's service ended". The evidence must be a status change dated on or before the due date (tu 36145). In SCN-0216 the clerk issues the final bill on the move-out day, so only UTC stands in the way. But the family's norm is the final bill, and the move to final billed, the **next** day: SCN-0181 (move-out Feb 11, final billed Feb 12, AL 56), 0182, 0184, 0186 (Mar 23 / Mar 24), 0214 and 0218 (Jun 10 / Jun 11). In each, a return due on the day service ended is refused today, and would still be refused under the proposal if the change's business date is the day of the final bill, which is what SCN-0181 says ("final billed on Feb 12 (reason: the final bill)"). A move-out learned late (SCN-0186, 0217) is the same case with a longer gap.

State which it is: the business date of *final billed* is the move-out day (then SCN-0181 (d)'s "end of Feb 12" answers change), or the return falls due on the day the final bill is issued, or the evidence should rest on the end of the holding (not built) rather than on the status change. Add the next-day variant as a (d): it is the common case, and the evening keying the rare one. Item 14 should carry it.

### S2. SCN-0214 (b): "unapplied by the void" is not what is built (AL 268)

`bills.md` line 12: money applied to a bill "is never filed beneath the charge, so the void reverses the charge whatever was applied, and the applications stay on the voided bill until the core moves them (SCN-0089)"; `cash.md` SCN-0089 (line 185): "a void does not move the payment, the core does". Say: the core releases the $46.15 from the voided bill and applies it to the regular bill (SCN-0089's path), and that today it would sit on the voided bill. The *Status* line's "Core:" list should include it.

### S3. SCN-0214 leaves out the buyer, and avoids the deposit (AL 261 – 269)

- "The gas stays on for the buyer", and in SCN-0181 the buyer takes service from the day after at the same reading. By Jun 14 the buyer has normally applied, perhaps paid a deposit, and today the premise names the buyer (common section, AL 6: a move-in overwrites the last one). The scenario never says whether the buyer applied. If it did: its holding from Jun 11 is withdrawn, its account closes from active, its deposit is refunded, and the boundary reading's mark is withdrawn. If it did not, say so in the Given.
- "The deposit question does not arise (none held)" removes the hard case. With a deposit applied to the final bill on Jun 11 (and in (c), refunded and recorded paid): a deposit application sits on a voided bill; a refunded deposit is final (item 9); and whether Bluebonnet may ask for the deposit again is a money question (its tariff states deposits "for new service only", AL 216). That needs a variant with a provisional outcome and an Open (Kyle); at Gulf Plains, whether the cancelled move-out was a "disconnection" at all.
- Smaller: the final reading "stays a reading of record, not billed" (AL 259). Built: a reading a bill consumed is locked and the void releases it (`service-orders.md`, round 25). Say that the void releases it, that its mark as a final or boundary reading is withdrawn, and what becomes of the completed final-reading order.

### S4. SCN-0219 (c) contradicts the proposal it rests on, and the built precedent (AL 332 – 333, 342; AL 21)

The proposal (common section, and this scenario's own *Status* line) allows a non-active creation "only in a load before the utility's go-live". (c) then sends GP-31, on Mar 2, 2026, six weeks after go-live, "through the history load". Both cannot hold. The one built load window closes for good once go-live has passed: "loads from the old system close when go-live has passed, and stay closed though it is later moved or cleared; record the move the ordinary way, through its gates" (-33, tu 58632 – 58640); `bills.md` line 26 also says "loaded before go-live". Decide: either a late-found past customer is created active and closed the ordinary way with a reason (and its old dates are the business-date gap, item 4), or a post-go-live history entry exists as a supervised act of its own, which is a new proposal for the board, not the load.

### S5. SCN-0219 (b) and item 15: "nothing will ever move it" is wrong, and the proposed refusal cannot work as worded (AL 341, 363)

- A held deposit on a closed account can still be applied, refunded or released by its events; no deposit trigger reads the account's status. What is true: nothing ever checks it again, because the guard fires only on a move to closed. Item 15's "which then can never close it out" has the same fault.
- "A deposit posted to a closed account must arrive settled": built, "a deposit is born held; status / refunded_on / released_on are projected from deposit_events" (tu 35426 – 35428). A loaded, refunded deposit is necessarily posted held and then given its refund events. The proposal must be a check at commit (no deposit of a closed account left held, applied or refund-pending at the end of the transaction), or the account is loaded final billed. Say which.

### S6. SCN-0217: the holding ends on the customer's word, stated as a rule, against SCN-0186's provisional (AL 303, 311)

"A move-out the utility learns of a day late, at a meter already off, ends on the day the customer gives" is not marked as this stream's reading, and has no source but SCN-0186, whose provisional is the other way: the holding ends at a reading because that "needs no one's word", and the say-so alternative is with Kyle (AL 147). It moves money, a little: the customer charge is shared by days, so Jun 15 versus the day of notice, Jun 16, is one day of the next period (about $0.43); told a month late, a month's $12.80. Mark it provisional, say what bounds a date given late (the common section also says a move-out cannot be dated back, AL 10), and tie it to SCN-0186's Open rather than settling it here.

### S7. SCN-0217's Open (Kyle) leaves out what would let him answer, and the other outcome is not worked (AL 302, 312)

- Evidence that bears on the answer and is on file: `cast.md` line 70 words route (b) as "applied to what is owed", not "to the final bill" (the "final bill" wording the provisional leans on is SCN-0009's paraphrase, `deposits.md` line 51; quote the tariff once, the same way in both places); Pecan Flat's tariff tops the deposit up "after a second disconnection for nonpayment" (`cast.md` line 27), which presumes the deposit survives a cut-off; the platform's vocabulary already has a reason "the rule's number of days after a disconnection for nonpayment" (tu 31560), so the other reading is recordable.
- Ask the consequence too: if the deposit is applied at the cut-off, what is asked before reconnection (a new deposit, the shortfall)?
- Work (b)'s figures so a test can flip: $250.00 − $161.55 leaves $88.45 on Jun 14 (refunded, or kept against the final bill?), then the final bill $41.18 on Jun 16.

### S8. SCN-0215: the penalty and the cut-off charge are silently left out (AL 273, 281 – 282)

$88.20 assumes the 10% penalty does not post (10% × $56.20 = $5.62, on SCN-0183's pattern posting Jul 2, the very day the check returns). The *Status* line names the question but the Then never says the figure is provisional or which way it leans. State: provisional, no penalty, $88.20; if Kyle says yes, $93.82. (b) passes Jul 10 and Aug 1 without a word: the $20 cut-off charge is provisionally not charged to a customer who has moved out (SCN-0183, AL 90, 93), and whether the monthly penalty then runs in collections as SCN-0183 (c) has it. Also say what is sent to collections on Jul 31: the $56.20 or the $88.20.

---

## Nits

- **N1.** SCN-0216, AL 290: "Mon Aug 2, 2026" is a Sunday (Mon is Aug 3). The cast row for GP-29 (`cast.md` 258) gives no posting date, unlike GP-18, 19 and 21.
- **N2.** SCN-0219 (b), AL 337: GP-30's deposit is $150.00; every other Gulf Plains deposit in the cast is $200.00 cash. Harmless (old-system figure) but say so or use $200.00. The cast rows for GP-30 and GP-31 (`cast.md` 259 – 260) omit "(invented)", as do the others; fine if the cast's convention is that all are.
- **N3.** AL 297 and item 14 (AL 362): "after 7:00 p.m." should be "at or after": 7:00 p.m. CDT is exactly 00:00 UTC.
- **N4.** SCN-0216 (a), AL 295: "SCN-0184's pattern" for the deposit's figures; SCN-0184 neither applies nor refunds a deposit. The Gulf Plains move-out with interest is SCN-0168 (GP-12) or SCN-0187.
- **N5.** SCN-0216's rule line treats "a move-out is such a disconnection" under §7.45(5)(F)(i) as given, citing SCN-0182; SCN-0182 only asserts it. Mark it this stream's reading (SCN-0190 and 0217 ask Kyle what "disconnection" covers).
- **N6.** SCN-0218 (b), AL 326: "collections on Bluebonnet's stated day: not yet stated in the cast". Add the setting to `cast.md` §2 as invented, as Pecan Flat's 30 days is, or the test has no date.
- **N7.** Outside the object of review, noted only: older scenarios in the file still say the collections patch is "in review" (AL 18, 80, 151) and that "no late-fee rule is built" (AL 80). -26 mirrored 2026-12-16 (tu 56309) and -35, the lateness rules, 2026-12-24 (tu 61736). The new preamble (AL 254) is right; the old lines now disagree with it.

---

## Coverage: cases these six miss (check 5)

1. **A check that paid an ordinary bill comes back after the deposit's refund was paid out.** SCN-0215's check paid only the shortfall, so the deposit was already used up. The costly case: the May bill paid by check, the move-out, the deposit refunded in full on "nothing owed", then the May check returns. The refund cannot be recalled (item 9); the account owes with no deposit.
2. **A cancelled move-out with a deposit applied or refunded, and with the buyer already set up** (S3).
3. **A dispute decided for the customer after the move-out** (a credit owed to a final-billed or closed account), **and a dispute decided against it where the regime puts the amount "on the next regular bill"** (`disputes.md` line 131): a departed customer has no next bill.
4. **A move-out notice that arrives while a disconnect order is open and not yet executed:** the order must be cancelled or blocked, since the cut-off would fall on a vacant house or the next holder. SCN-0217 covers only the order already executed.
5. **A move-out keyed days late** (not hours): the evidence check of S1 with the due date well before the keying date; the main real-world class behind item 4.
6. **The go-live load of accounts that are final billed or in collections with a balance**, which the proposal allows (AL 21) and SCN-0219 does not exercise; and a loaded closed account that later returns: its status before the load reads as nothing (`customer_status_as_of` returns NULL before recorded history, tu 17781), so "closed since Sep 30, 2025" cannot be answered.

## Check 4, in one place

No law is misquoted. Rules stated as settled without authority: SCN-0216's due date (S1, N5), SCN-0217's holding ending on the customer's word (S6), SCN-0218's provisional (B1). Open (Kyle) framing: SCN-0215 adequate once the provisional figure is stated (S8); SCN-0217 answerable but missing evidence and the reconnection consequence (S7); SCN-0218 must be re-asked (B1); SCN-0214 asks nothing and should, on the deposit (S3).
