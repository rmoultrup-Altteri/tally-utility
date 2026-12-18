# Review (Fable): "a bill's life", SCN-0193 – 0198, round 15

Read-only review of `scenarios/bills.md` (commit 50055e2), the new cast rows and the README row, against `sql/tu.sql` (58,223 lines, last definitions), the rulings and the law text. Line numbers for `bills.md` are the file's; `tu.sql:N` is the schema.

**Verdict: not ready.** Three wrong figures (one cause), and three wrong claims about what is built or what follows from another scenario. The proposed status table itself is sound and the 2026-10-21 rule is rightly extended; what needs work is the definition of the readings, which is not yet tight enough to build a test from.

What checked out is listed at the end, so the findings below are only what needs changing.

---

## Blocking

### 1. Every Bluebonnet March 2027 bill here omits the $1.00 pipeline safety fee (SCN-0193, 0194, 0196)

Bluebonnet bills the fee once a year, $1.00 per service line, on the March bill (`cast.md:78`), outside every tax base (`tax.md:143`). Three earlier scenarios already put it on the same run's bills: `account-lifecycle.md:137` (BB-33's bill of Tue Mar 16, 2027 "carried the year's $1.00 pipeline safety fee"), `gas-cost-zones-and-reads.md:178, 192` (BB-08, issued Mar 16), `billing-pipeline-and-charge-composition.md:87 – 100` (SCN-0054). BB-39, BB-40 and BB-42 are ordinary residential customers, not state agencies.

Fix (the tax lines do not change; the fee is outside the base):

| Scenario | Line | Written | Should be |
|---|---|---|---|
| SCN-0193, BB-39 | 63 | $78.89 | **$79.89** (and every later $78.89: lines 66, 67) |
| SCN-0194, BB-40 | 84 | $102.06 | **$103.06**; the second payment $52.06 becomes $53.06 (lines 86, 89 – 92); after the bounce $50.00 is still what is left |
| SCN-0196 (b), BB-42 | 124 | $129.69 | **$130.69** |

The rest of the arithmetic is right (recomputed: 7.4, 10.0 and 13.1 Mcf, each line, both taxes on $77.92, $100.80 and $128.09). The common section (line 39) should name the fee with the other March facts.

### 2. SCN-0198 (c), line 160: "the void reverses what is left of its charge, which is nothing: the deposit and the write-off took it" is wrong

The void reverses the bill's charge less only the ledger entries filed beneath that charge by the reversal link (`void_invoice`, `tu.sql:43548 – 43568`; `ledger_entry_remaining`, `tu.sql:42957`). A deposit applied to a bill is not such an entry: money is applied to a bill by an application, which "moves no money and posts no ledger entry" (`cash.md:6`), and a payment-type row naming a charge is refused precisely because "a payment row naming a charge would zero it for the void" (`tu.sql:42883 – 42897`). `cash.md` SCN-0089 says the same thing in scenario form: voiding a paid bill reverses its whole charge, and the applications stay on the voided bill until the core moves them (also the position's comment, `tu.sql:44615`).

So today, on GP-22's final bill:

- If the write-off names the bill's charge by the reversal link, the void reverses the charge less $126.40, that is, the part the deposit paid. The ledger then nets to $111.40 owed on the rebill while the $126.40 write-off still stands under the voided charge: the debt is live again and also still written off.
- If the write-off names nothing (the database allows that, finding 3), the void reverses the whole charge and the account ends $15.00 in credit, with $126.40 still written off.

Either way it is not "nothing". Fix: state which of the two the core writes (see finding 3), rework the "today" sentence, and keep the outcome as the reason the question is asked. "This stream's reading of the void, SCN-0004" does not support the sentence: SCN-0004's courtesy is a reversal naming the charge; a deposit application is not.

### 3. "Built: a write-off is a ledger entry naming the bill" (line 13, line 150, the readings table line 33) is not enforced

Nothing requires a write-off to name anything. The must-name check covers only a void's reversal, a returned payment and a recovery (`tu.sql:42880 – 42882`); a write-off is merely *allowed* to carry the link (`tu.sql:42895 – 42897`). Only a late fee's write-off is tied to its charge (-26, `tu.sql:57259`). The "written off" reading is defined as "a ledger entry naming the bill", so the reading rests on a link the core must remember to write, and a write-off entered without it makes a bill that is written off in the ledger and reads "open, past due" for ever.

Fix: mark the naming **Core** (or "built: allowed; not required"), and add to "For the schema": a write-off names the charge it gives up (a bill's charge or a late fee's posting), refused otherwise. Without that, the proposal replaces one unbacked label with one unbacked link.

### 4. SCN-0198 (a), line 158: "GP-22's account ... stays [in collections] (`account-lifecycle.md`, the status table)" contradicts the table it cites

The table says an account is closed when there is "no balance (or it is written off)" (`account-lifecycle.md:19`), and SCN-0183 says "Once one is written off, the account closes" (`account-lifecycle.md:81, 91`). The only thing that could keep GP-22 in collections after Sep 7 is the $6.32 late fee, which the scenario leaves undecided ("written off by its own entry if Gulf Plains writes it off").

Fix: decide the fee's state in the Given. Either it is written off the same day and the account closes on Sep 7 (the recovery in (b) then posts to a closed account, as SCN-0183 (c)), or it is not and the account stays in collections owing $6.32. This also decides finding 8.

### 5. Line 13: "the one function that reads them (the void's 'had a payment' note)" — there are three readers

- the void's note (`tu.sql:43496`), as said;
- the void's list of statuses it will act on: *pending, sent, overdue, partial, paid, held* (`tu.sql:43476`);
- the guard on raising a delivery-blocking exception, which treats *sent, paid, partial, overdue, write off* as "already delivered" (`tu.sql:17522 – 17523`).

"For the schema" item 1 also says the note "is always false today"; it is false unless someone hand-set *paid* or *partial*, which today is allowed. Fix both sentences; the patch has to trim all three places.

### 6. Line 14 and "For the schema" item 4: "the history has a type for each" — there is no type for *issued*

The history's types are created, sent, held, released from hold, voided, void attempt blocked, correction initiated, correction posted, payment applied, written off, status changed, chain depth exceeded, and the three exception types (`tu.sql:17591 – 17594`). Sending, hold and release have types; **issue does not** (only the generic "status changed"). SCN-0193 (a) line 65 expects an *issued* entry. Also, the history records one more thing today than "a void and its exceptions": a correction chain deeper than three (`tu.sql:12082`).

Fix: say issue needs a new type; and say what the proposal does with the two types that would duplicate a reading, *payment applied* and *written off* (never written, by the same rule: the application and the ledger entry are the record).

---

## Should fix

### 7. The readings table (lines 26 – 33) does not yet define "something left", so three of the five readings cannot be asserted

The built position is: the bill's positive lines, less the applications dated on or before the date, as recorded by an instant (`invoice_position_as_of`, `tu.sql:44597 – 44615`). It knows nothing of a write-off, of a courtesy reversal against the charge, or of a void. Against that:

- **Written off vs open.** After the Sep 7 write-off the position still says $126.40 open, so by the table GP-22's bill is *open*, *past due* and *written off* at once. Say whether "left" is net of what is written off and not recovered. It matters outside this file: Bluebonnet's deposit refund asks for "no bill past due", and aging must not count a written-off bill.
- **A recovery.** SCN-0198 (b) does not say whether the $40.00 is also applied to the bill's lines. SCN-0026 (a) suggests not (the payment and the recovery net on the ledger). Then "part paid" never becomes true for a recovered bill; say so.
- **A reversal against the charge** (SCN-0004's $10.00 courtesy): the charge has $55.83 left, the position says $65.83 open. Which is "left"?
- **A bill with a credit line.** A credit or adjustment line takes no application and "is never open"; open is counted on positive lines only (`tu.sql:44585 – 44592`). Bluebonnet's gas cost adjustment can be a credit (`cast.md:62`; `tax.md:357` has one on a March 2027 bill). A bill of $60.00 in positive lines and a −$10.00 line totals $50.00; paying $50.00 leaves $10.00 "open" by the position. Define "paid in full" for it, or the reading fails on any month with a gas cost credit.
- **Two time axes.** Every reading is "as of a date", but the position takes a date and a recorded instant. SCN-0194 (d)'s "a reading for Apr 8 still says paid in full" is true on both axes only because the undo is dated Apr 12; say that the readings take both coordinates, as SCN-0071 does.

### 8. "Past due" and "on time" disagree when a payment's customer date is on time and its posting is not; the family never shows the case

SCN-0193 posts the check on the due date itself, so the two dates never pull apart. Move the posting to Fri Apr 2 (postmark still Mar 29): by the table the bill is *past due* on Apr 1 (something left after the due date) and then *paid in full, on time*. SCN-0034 and Kyle 11-05 answer 5 already rule the consequence (a penalty posted in between is reversed and never counts). The table needs the matching sentence: a past-due spell erased by a payment whose customer date was on time is not a delinquency for any rule that counts them (Bluebonnet's two-penalty limit and "no bill past due"; §7.45(5)(F)(ii)'s "occasions in which a bill was delinquent"). Add it as a leg of SCN-0193; it is the case the two dates exist for.

Related: "on time if the last payment that cleared it counts as made by the due date" says nothing for a bill cleared by a credit or a deposit (no customer date). State it: the day applied.

### 9. SCN-0194 (d) silently takes a side on a question already open with Kyle

After a bounce the built position makes the bill past due from the undo's date (Apr 12), not back to the due date. Whether a bill "paid" by a check that never paid counts as unpaid from its due date, and takes the penalty then, is asked in `cash.md` SCN-0084 (the second Open). The scenario avoids the money by bouncing the part payment, but its Rule line says the readings "move both ways" without pointing there. Add the pointer, and note that a returned check is itself a strike under Bluebonnet's refund route (a) ("no returned checks", `cast.md:70`), which line 90 cites only for past-due.

### 10. SCN-0194 (c), line 91: an online payment "from Apr 5" needs its arrival day

Money that has not arrived pays nothing; an application dated before settlement is refused (`cash.md` SCN-0102, built). "Pays $52.06 online on Mon Apr 5 ... from Apr 5: paid in full" holds only if it settled that day. State the method and settlement (a card settled the same day, or a bank draft settled Apr 7, in which case paid in full is from Apr 7 and "late" is still judged by Apr 5).

### 11. SCN-0198 (b), line 159: where the $40.00 goes is a money question the scenario answers without saying so

On Nov 16 GP-22 has a written-off bill and, unless finding 4 is settled the other way, a live $6.32 late fee. Whether a payment from a customer in that state pays the live fee first or recovers the older written-off bill first is where money ends up. Either remove the fork (write the fee off in the Given) or ask it beside the pending question on written-off late fees.

### 12. SCN-0198 (c): the question to Kyle is mostly bookkeeping as framed, and the provisional handling does not fail toward protection

- Options (1) and (2) end with the same money: GP-22's debt is $111.40, uncollected. By Ryan's rule, and by the precedent in `cash.md` SCN-0089 ("how the records are shaped ... is bookkeeping, the stream's to settle, and the amounts are the same either way", settled 2026-11-25), the choice between "void, rebill, move the write-off" and "credit against the write-off" is the stream's. Note also that option (2) as worded cannot be entered: only a recovery may name a write-off (`tu.sql:43148`), and a recovery raises the balance.
- What Kyle should be asked is where the money differs: after the correction, is the remaining $111.40 still written off or a live receivable again (and at what age; SCN-0024 says a corrected old bill keeps its age); and is the collection agency's placed amount corrected. If recoveries already exceed the corrected debt, the excess goes back: settled by rule (a refund is never held back), no question needed.
- The scenario omits the late fee: $6.32 was 5% of $126.40. By SCN-0033 a penalty on a corrected bill is re-assessed on the lower amount: 5% × $111.40 = 5.5700, **$5.57**. Give Kyle that figure too.
- Provisional: "a written-off bill is not voided; the correction is recorded as an exception" leaves a customer in collections at a debt known to be $15.00 too high. Fail toward protection is the other way: no collection step and no recovery is taken past the corrected $111.40 (and $5.57) while the answer is pending.

### 13. SCN-0196 (a), line 123: the status after the run posts, and "built" for what is the core's

- The pre-delivery check refuses the move with an error (`tu.sql:17633 – 17649`); it does not skip the bill. That "the run posts without it" is the core's doing. The schema's own description is that the hold is the required step: "Holding is the workflow's write ... this gate makes the hold non-optional" (`tu.sql:17653`), with a system hold allowed (`tu.sql:189 – 190`). Say which the core does: leaves a draft behind a posted run, or holds it with the exception as the reason. A test must assert the status on Mar 16; (b) only holds it on Mar 17.
- Same point for line 9 and SCN-0195's header: "a held bill does not post when its run posts" is the column's comment (`tu.sql:1715`), not a guard. Runs have no posting guard at all (the 12-01 inventory's finding on runs). What is built: the reason, that a held bill is not issued and carries no first-issue stamp, and that its void posts nothing. Mark the rest **Core**.

### 14. SCN-0196 (d): the question is rightly Kyle's; three additions

- It is law (what "issuance" means in §7.45(4)(A), text confirmed at `tac7-45.txt:249 – 252`) and money (the penalty), and no ruling answers it: Ryan's "the line is posting, not mailing" (DECISION-LOG line 535; SCN-0073) settles when the customer owes the bill, not when the due-date count starts. Say that in the question so Kyle is not asked what is already ruled.
- The common case is not an exception raised between posting and mailing but a print or mail vendor that sends the whole run days late. Put that case in the question.
- The provisional rule counts from "the day it was sent". That day is a stamp any later write may change or clear: it is not in the frozen set (`tu.sql:38655 – 38683`), and a bill can be *sent* with no stamp or stamped while *pending*. If a customer protection counts from it, the first sending must be write-once. Add to "For the schema". The provisional date itself is right: Mar 19 + 15 = Sat Apr 3, moved to Mon Apr 5.

### 15. The status table: three small incoherences with what is built

- *held → draft* (line 20) is allowed today but contradicts the description SCN-0195 cites as its source: a held bill "stays held until released to pending or voided" (`tu.sql:1715`). Keep it or drop it, with a reason.
- "May be reached from" omits the history load: a bill is born issued, or born void, only in a superuser's load (`tu.sql:38609 – 38612`, `45335`). The table should carry that row even though the scenario is "later".
- Line 7: "issued in any status but draft and held" counts *void*, including a held bill voided without ever being issued. Say "void aside", as the first-issue stamp does (`tu.sql:20627 – 20634`).
- The collections stage also has a *written off* and a *resolved*, moved by recorded steps that need no act behind them (`tu.sql:56972, 56999`). One sentence on which is the truth (the ledger) will save the collections family a disagreement; SCN-0198 (a) should say whether that step is recorded.
- "For the schema" should list the bill's own write-off reason and approver, which are as unbacked as the label (`tu.sql:1664 – 1666`).

### 16. SCN-0195: no bill is worked, and one sentence states an unsourced money rule

- "The bill is unchanged in amount" with no amount. 11.8 Mcf: $12.80; 34.9280, $34.93; $63.13; 5.7820, $5.78; tax on $116.64: 1.1664, $1.17 and 0.2916, $0.29; fee $1.00: **$119.10**.
- "A leak on the customer's side is the customer's gas" (line 111) is where money ends up, with no tariff row, ruling or cast entry behind it (no other scenario mentions a leak). Mark it invented as Bluebonnet's policy, or drop the sentence; a leak adjustment is the kind of thing that becomes a utility setting.
- A hold that crosses a month end changes the bill: the billing month is the month of issue (`cast.md:135`), so a bill held Mar 30 and released Apr 2 takes April's gas cost figure. Worth a leg, or a line under "later".

---

## Nits

17. SCN-0198 Given (line 154): the final bill is "issued Thu Mar 11"; SCN-0191 (c) has the partner applying "the day after GP-22's final bill" on Mar 11 and the holding ending "Mar 10 with its final bill" (`account-lifecycle.md:233`). Reconcile to one day.
18. SCN-0198 Given lists Gulf Plains' settings without the supervisor's approval, which `cast.md:89` includes; SCN-0052's status line says whether a write-off needs a supervisor is not in the rulings. Mark it invented in the scenario.
19. Fri Mar 26, 2027 (BB-40 pays at the counter) is Good Friday. The cast has no holiday list, and a due date depends on one; pick another day or say the office is open.
20. The billing period is written "Feb 15 to Mar 15" here, "Feb 16 – Mar 15" in SCN-0186 and "Feb 15 – Mar 14" in SCN-0155. Use one.
21. `cast.md` GP-22's row cites SCN-0191 only; add SCN-0198.
22. SCN-0197 Given: "the void's role" is database vocabulary; "only the void may set it" says it.
23. Plain language otherwise holds: no table or column names in the scenario text.

---

## Gaps (item 7), beyond the file's own "later" list

- A bill never delivered by design (a credit memo, portal-only): under the table it sits at *pending*, "not yet sent", for ever. Say what its last stored status is.
- A bill with nothing to pay (zero or negative total): is it "paid in full" from issue?
- Voiding a bill that still has open exceptions or an open dispute (the 12-01 inventory's fourth gap): nothing closes them.
- A void of a part-paid bill, as a reading: the voided bill keeps its applications until the core moves them, so what does it read in between?
- A bill sent, then delivery fails: listed as later, but finding 14 depends on it (which sending starts the count).

---

## What checked out

- **Dates.** Every weekday is right (Jan 1, 2027 a Friday): Mar 10 Wed through Nov 16 Tue; Mar 16 + 15 = Wed Mar 31; Mar 17 + 15 = Thu Apr 1; Mar 18 + 15 = Fri Apr 2; Mar 11 + 20 = Wed Mar 31; Mar 31 + 60 = Sun May 30; Mar 11 + 180 = Tue Sep 7 (counted as SCN-0052 counts). Gulf Plains: 5% × $126.40 = $6.32; 2.0 × $7.50 = $15.00; $111.40; $86.40.
- **Built claims confirmed in `tu.sql`.** Nine statuses (1692). Issued = not draft or held (13300). A hold needs a reason and leaving clears it (177 – 200). Content and due date frozen once issued; no move back to draft or held; void final; only the void sets void (38574 – 38690). The void refuses a draft and a hand-set *write off*, needs a reason code, reverses what is left, posts nothing for a never-issued bill (43476 – 43570). The first issue stamped once (20610). The pre-delivery check guards only entering *pending* and *sent* and the two delivery stamps, so SCN-0196 (c) is right; a blocking exception can be raised on a bill issued but not sent, so (d) is right (17522, 17633). Issued statuses are unordered, so SCN-0197 (e) and (f) are right. Nothing sets *paid*, *partial* or *overdue*. No stored amount paid or balance (44655).
- **The rule.** Ryan's 2026-10-21 ruling says what the file says (DECISION-LOG line 405), including the test the table passes: *sent* and *void* stay stored because nothing undoes them, as "escheated" stayed. No earlier scenario relies on a stored *paid*, *partial*, *overdue* or *write off* on a bill; pledges already read *paid* and *overdue* the same way (`unmatched-cash-and-pledges.md:214 – 260`). No ruling keys on a stored label: Kyle 11-03 answers 13 and 14 are conditions on past-due bills and penalties in a rolling twelve months, both readable; the old function that read the labels for the deposit refund is already dropped (36603).
- **Citations.** §7.45(4)(A), Kyle 11-03 answers 13 and 14, SCN-0026, 0052, 0073 (e), 0098, 0169 (f) and 0191 say what they are cited for, except as noted in findings 2, 4 and 17.
