# Review: `scenarios/bills.md` (SCN-0193 – 0198), cast rows, README row — Opus

Read-only review against `sql/tu.sql` (58,223 lines; last definitions used), `scenarios/cast.md`, `cancel-rebill.md`, `date-tracking-and-immutability.md`, `cash.md`, `periods-and-aging.md`, `disputes.md`, `account-lifecycle.md`, `unmatched-cash-and-pledges.md`, the §7.45 text, and GBM's Kyle 11-03 answers.

## Summary

All dollar figures and weekdays are correct. The status-table proposal is coherent and rightly extends the rule of 2026-10-21. The agency-pledge readings in `unmatched-cash-and-pledges.md` are a precedent for it: they read *open*, *paid* and *overdue* from a position. No earlier scenario relies on a stored *paid*, *partial*, *overdue* or *write off*.

Blocking findings:

- The "today" account of voiding a written-off bill (SCN-0198 (c)) is wrong.
- The claim that only one function reads the four labels is wrong.
- Two "built" claims are not guards: "the run posts without it" and "a held bill does not post with its run".

The readings also need sharper definitions before a C# test can assert them as of a date. Three cases are not covered: a write-off, which the bill's position does not count; a payment that counts as on time but arrives after the due date; and a check that bounces after the due date.

## Check 1: arithmetic and dates (all correct)

- SCN-0193: 12.80 + 21.90 + 39.59 + 3.63 = 77.92. Tax 0.78 + 0.19. **$78.89** ✓
- SCN-0194: 12.80 + 29.60 + 53.50 + 4.90 = 100.80. Tax 1.01 + 0.25. **$102.06** ✓ After the bounce, $50.00 is left ✓
- SCN-0196 (b): 38.776 → 38.78; 70.085 → 70.09 (half-up); 6.419 → 6.42; base 128.09; tax 1.2809 → 1.28 and 0.320225 → 0.32. **$129.69** ✓
- SCN-0198: 5% × 126.40 = **$6.32** ✓; 2.0 × 7.50 = **$15.00** ✓; 126.40 − 15.00 = **$111.40** ✓
- Weekdays, with Jan 1, 2027 a Friday, are all correct:
  - Mar 15 Mon, Mar 16 Tue, Mar 31 Wed, Mar 29 Mon, Mar 30 Tue, Apr 1 Thu.
  - Mar 26 Fri, Apr 5 Mon, Apr 12 Mon.
  - Mar 18 Thu → Apr 2 Fri. Mar 17 Wed → Apr 1 Thu.
  - Mar 19 Fri + 15 = Apr 3 Sat → Mon Apr 5.
  - Mar 11 Thu + 20 = Mar 31 Wed. The penalty posts Apr 1 Thu.
  - Mar 31 + 60 = May 30 Sun. Mar 11 + 180 = Sep 7 Tue. Oct 12 Tue, Nov 16 Tue.
- Customer charge in the tax base: matches the reference bill ($65.18 base, `billing-pipeline-and-charge-composition.md`:38) ✓

## Findings

### Blocking

**1. SCN-0198 (c) (line 160): the "today" account of the void is wrong.**

- **Claim:** the void "reverses what is left of its charge, which is nothing: the deposit and the write-off took it".
- **What the void actually reverses:** `ledger_entry_remaining()` of the bill's charge entry (tu.sql 43537-43540, 42957-42970). That is the charge plus the net of the rows filed beneath it by the reversal link.
- **The deposit's share is not beneath the charge.** A deposit applied to a bill is an application (`invoice_applications`, source payment or credit, tu.sql 3230). It is not a reversal beneath the charge.
- **No deposit row can be.** Only void_reversal, nsf, write_off_recovery, adjustment and write_off rows may name an entry (`account_ledger_reversal_types_only_check`, tu.sql 42895-42897).
- **The write-off may or may not be beneath it.** Where the write-off is filed beneath the charge (as -26 files a late fee's write-off beneath its posting, -26 file 1319-1333), the void reverses the charge less $126.40. That is the part the deposit paid, not nothing. Where the write-off names nothing (allowed, see finding 5), the void reverses the whole charge.
- **A later recovery changes it again.** A recovery is filed beneath the write-off, so it falls inside the charge's tree and raises what the void reverses.
- **The deposit's application stays on the voided bill.** It stays until the core moves it ("A voided bill keeps its applications until the core undoes them (R4)", tu.sql 44615).
- **Net today:** the deposit's share is credited a second time by the void. The corrected bill is charged, and the $126.40 write-off still stands beneath a fully reversed charge. A debt already written off is billed again.
- **Fix:** rewrite "today" in those terms. The figures need the final bill's total and the deposit, which SCN-0191 leaves "not worked". Invent and state both (for example, a bill of $226.40 and a $100 deposit), so the void's amount and the resulting balance can be asserted.

**2. Common section, line 13 and "For the schema" item 1 (line 166): "the one function that reads them" is wrong.**

- **Other code reads the labels.** The exception guard also reads the four labels. `enforce_invoice_exception` refuses a delivery-blocking exception on a bill whose status is in ('sent','paid','partial','overdue','write_off') (tu.sql 17522-17523).
- **An index keys on one of them.** The due-date index includes 'overdue' (`idx_invoices_due`, tu.sql 6943).
- **Why it matters:** dropping the values has to change both, or the exception guard loses part of its reach. Today a hand-set *paid* or *overdue* bill refuses a pre-mail block, which is the one place the labels do any work.
- **"Always false today" (line 166) is also loose.** The "had a payment" note is true whenever an operator has hand-set *paid* or *partial*. It is unbacked, not always false.
- **Fix:** list all three readers, and say the patch must re-key the exception guard on the delivery facts (sent stamp, delivery confirmed) and the stored *sent*.

**3. SCN-0196 (a) (line 123) and the common section (line 9): "the run posts without it" is not built.**

- **What the gate does:** it raises an error when a bill would enter *pending* (tu.sql 17624-17650).
- **What happens to the run:** if the run posts its bills in one transaction, the whole posting fails. Nothing skips the bill.
- **The design says the hold comes first.** The gate's own comment says: "Holding is the workflow's write (A-4 forbids pending → held, so hold before release); this gate makes the hold non-optional" (tu.sql 17652-17653).
- **Fix:** "the core holds BB-42's draft (with a reason) before the run posts; the database refuses *pending* while the exception is open, so a run that tried to post it would fail, not skip it". Label the hold as **Core**.

**4. SCN-0195 status line (line 100) and common section (line 9): "a held bill … does not post with its run" is labelled Built.**

- **Only a description says it.** The statement is in the status column's comment (tu.sql 1715). No guard or posting function enforces it.
- **Nothing in the database stops it.** held → pending is allowed, both by the gate (tu.sql 17634) and by the immutability guard (held is not issued: tu.sql 38619-38621). A run's posting that moves held bills along with drafts would succeed.
- **Fix:** label it **Core** ("the schema's description of the hold"). Optionally add it to "For the schema" if the database should refuse a run's bulk move of a held bill. Today that cannot be told apart from a release.

### Should-fix

**5. Line 13, SCN-0198 status line (line 150) and Rule (line 151): "a write-off is a ledger entry naming the bill" is labelled Built, but naming is optional.**

- **Nothing requires the link.** `account_ledger_reversal_types_name_check` requires a link only for void_reversal, nsf and write_off_recovery (tu.sql 42880-42882). A write_off may name nothing.
- **What "naming the bill" means in the schema:** the write-off is filed beneath the bill's charge entry, as SCN-0004's courtesy reversal is (aging nets "each original entry … with its customer's reversals that name it", -22 file 171-177).
- **Why it matters:** a write-off filed beneath nothing is invisible to the "written off" reading.
- **Fix:** say "filed beneath the bill's charge (not required today)". Add to "For the schema": a write-off of a bill's debt names that bill's charge.

**6. The readings table (lines 27-33): "open", "past due" and "written off" overlap, because the position ignores write-offs.**

- **What the position counts:** `invoice_position_as_of` reads applications only (tu.sql 44597-44613). A write-off is a ledger row, not an application.
- **What that gives today:** from Sep 7 GP-22's bill is "open, $126.40, past due" and "written off, $126.40" at the same time.
- **After the $40 recovery** the readings agree only if the $40 payment is applied to the bill. SCN-0198 (b) does not say whether it is.
- **Fix:** define "left on it" as the position's open amount less what is written off and not recovered (as -26's `collections_late_fee_written_off` does for late fees). Say "past due" excludes the written-off part, and say what the $40 payment is applied to (see 13).

**7. "Past due" vs a payment that counts as on time but arrives later (SCN-0193 (c), line 67; readings table, line 32).**

- **How the reading works:** past due is read from applications dated by when the money arrived. SCN-0102 confirms the rule: "Money that has not arrived pays nothing, though it is on time".
- **The gap:** a check postmarked Mar 31 and received Apr 2 leaves the bill "past due" as of Apr 1, though it was paid on time by Bluebonnet's rule (postmark).
- **Who that harms:** the deposit-refund route (a) ("no bill past due"), §7.45(5)(F)(ii)'s count of "occasions in which a bill was delinquent", and any collections step would see a delinquency that did not happen.
- **SCN-0193 doesn't test it.** The payment posts Mar 31, the due date itself, so it is on time by the posting date too.
- **Fix:**
  - Move SCN-0193 (b)'s arrival to Fri Apr 2.
  - Define "past due as of D" as something left after the due date, not counting a payment received later whose customer date is on or before the due date.
  - Assert that as of Apr 1 the bill reads "open, awaiting a payment counted on time", or whatever the reading is to be called, and is not delinquent.
  - Note that SCN-0102 already reverses a penalty posted in this window.

**8. A bounce after the due date: "was this bill ever delinquent" is not readable as of a date (SCN-0194 (d), line 92; readings).**

- **How undos are dated:** a bounce's undo of an application is dated at the return (SCN-0097 (b): "the undo is dated in December too").
- **The gap:** take a bill paid in full by check before its due date, with the check bouncing after it. It reads paid in full on the day after the due date at every recorded instant, yet it was unpaid by the due date ("A bill … is delinquent if unpaid by the due date", tac7-45.txt 248-251).
- **What needs it:** §7.45(5)(F)(ii)'s occasions and Bluebonnet's route (a) count delinquency history. Route (a) also requires "no returned checks" (`cast.md` §2, line 67). SCN-0194 omits that condition, though its bounce triggers it.
- **Fix:** add a reading "delinquent occasion". A bill is one if something was left after its due date counting only payments that were not later returned. Or state that the dropped *overdue* label is replaced by this reading for the deposit rules. Add the returned-check condition to SCN-0194's Rule.
- **Related history:** the -06 `deposit_refund_trigger_state` that read *paid*/*overdue* was dropped by -15 (tu.sql 36603), so nothing in the schema needs the labels for deposits now.

**9. SCN-0194 (c) (line 86, 91): an online payment on Apr 5 is "paid in full from Apr 5".**

- **The gap:** under SCN-0102 an application is refused before the money arrives. An ACH or bank draft sent Apr 5 settles later, so the bill reads paid from the settlement day, not Apr 5. Its customer date (Apr 5, sent date) still makes it late.
- **Fix:** name the method and its settlement (for example, a card payment settled the same day), or move the "paid in full" reading to the settlement date.

**10. SCN-0196 (d) Open (line 126): half of the question is not Kyle's, and a ruling bears on it.**

- **What is a law question:** what "issued" means for the due-date count in §7.45(4)(A) and Bluebonnet's tariff. That is a law and tariff reading, and properly Kyle's.
- **What is not:** "should the core not post a bill until it can be sent that day" is a build choice. Settle it by rule (fail toward protection).
- **A ruling the scenario doesn't cite:** Ryan 10-14, quoted in SCN-0073's Rule ("The line is posting, not mailing: once posted, the customer owes it, whether or not it was delivered"). It is a ruling on what issuing means.
- **Fix:**
  - Cite it, and say why it does not settle the due-date count: it rules when the bill is owed and frozen, not when the law's 15 days start.
  - Ask Kyle only: does "after issuance" count from posting or from sending?
  - The provisional (no penalty or collections step before 15 days from sending, through Mon Apr 5) is correctly protective.

**11. SCN-0198 (c) provisional (line 160) is not fully protective, and the proposal removes the only guard it relies on.**

- **Recoveries can exceed the corrected debt.** "Until he answers, a written-off bill is not voided" leaves the write-off at $126.40 while GP-22 owes $111.40. A collection agency may then recover up to $126.40, the cap of SCN-0026, $15.00 more than is owed.
- **The late fee is also overstated.** The $6.32 was computed on $126.40. Corrected, 5% × 111.40 = 5.5700, **$5.57**. The question does not mention the late fee.
- **Nothing would enforce "not voided".** Under the proposal the bill's status stays *sent*, so the void accepts it. Today only a hand-set *write off* blocks the void.
- **Fix:**
  - Provisionally, record the correction and cap recoveries at the corrected amount ($111.40), or enter the $15.00 at once as a reduction (fail toward protection).
  - Fold the late fee into the Kyle question.
  - Add to "For the schema" item 6: until Kyle answers, the void is refused while an unrecovered write-off sits beneath the bill's charge.

**12. A second stored "written off" exists: the bill's collections stage (line 3, SCN-0198 (a)).**

- **Where it is:** the collections-stage values include 'written_off' and 'collections' (tu.sql 1690).
- **What moves it:** a *written off* collections step, which -26 leaves ungated, so it cites no decision (-26 file 1047, 1074). Nothing requires a write-off entry behind it, which is the same defect as the status label.
- **Fix:** in SCN-0198 (a), say what stage the bill reaches on Sep 7 and that today nothing ties it to the write-off entry. Hand the point to the collections family with a board note: the same rule (read, not stored) may apply there.

**13. SCN-0198 (b) (line 159): the $40.00 is written as one entry, and where it goes is not said.**

- **Two entries, not one:** SCN-0026 (a) records a payment of −$50.00 and a recovery of +$50.00 naming the write-off. Follow it: a −$40.00 payment and a +$40.00 recovery.
- **Where the money goes is open, and it is a money question:** if the $6.32 late fee was not written off, it is still owed. Oldest first (K-05) and regulated-before-unregulated (SCN-0093) may send the $40.00 to the open late fee first. That changes how much is recovered.
- **Fix:** state whether the late fee was written off. If it was not, say where the $40.00 goes, citing the application order. If that order does not decide it, it is a where-money-ends-up question for Kyle.

**14. SCN-0198 (a) (line 158): "stays there" in collections conflicts with `account-lifecycle.md`.**

- **The table** (account-lifecycle.md:18) moves collections → closed "(paid, or written off)".
- **Fix:** say the account stays in collections only because the $6.32 late fee is still owed. Or, if Gulf Plains writes the fee off too, the account closes Sep 7 once the deposit is settled.

**15. SCN-0196 and SCN-0195: no high-usage threshold is stated, so a C# test cannot decide when the exception is raised.**

- **The cases:** 31.0 against 8.0 raises it (SCN-0196). 13.1 against 8.0 (164%) is silently accepted in (b). 11.8 against about 8 (SCN-0195) raises nothing, and the operator holds the bill by hand.
- **Where it should be:** `cast.md` §6 has no high-usage rule; only estimates (line 23).
- **Fix:** state an invented threshold (for example, more than twice the three-month average), and assert that 13.1 and 11.8 pass it.

**16. Gaps a C# test would need (check 7), beyond the "later" list.**

- **The recorded instant.** Readings are "as of a date", but the position functions take a money date and a recorded instant (tu.sql 44597). Say which instant each reading uses (for example, now, or the end of the reading day).
- **A credit memo or zero bill.** The credit memo type is "not delivered to customers by default" (tu.sql 1708), so it stays *pending* for good. Say what such a bill reads: never "open", never "past due".
- **A disputed bill.** Its protected amount is not "past due" for the penalty or a cut-off where the rule protects it (`disputes.md` SCN-0169 – 0175). The readings should name the dispute's protection or defer to it.
- **A bill under a payment plan.** Is it "past due" while the plan is kept?
- **A deposit bill (prebill) and its readings.**

### Nits

**17. Line 14 and "For the schema" item 4: "the history has a type for each" is not quite right.**

- **No *issued* type.** The history's types are created, sent, held, released_from_hold, status_changed and others (tu.sql 17591-17594). Issue would be logged as status_changed or created.
- **A third thing is recorded.** Besides voids and exceptions, the history records a correction-chain depth warning (tu.sql 12070-12091).
- **Today the hold reason is lost.** On release the database clears the reason, who held the bill and when (tu.sql 194-198), and nothing records them. SCN-0195 (d)'s "kept in its history, proposed" should say that today it is lost.

**18. SCN-0196 (c) (line 125) has one more path.** A blocking exception raised on a *pending* bill (allowed) does not stop a move to *paid*, *overdue* or *write off*. Only *sent* and the sent stamps are gated. The path is closed by the same proposal.

**19. Holidays.** Bluebonnet's due date moves for "a holiday", but `cast.md` defines no holiday calendar. Fri Mar 26, 2027, SCN-0194 (a)'s counter payment, is Good Friday, a day many Texas city offices close. State the calendar (invented), or move the payment to Thu Mar 25.

**20. Bluebonnet's own delinquency wording.** Its tariff says "an unpaid bill on the due date makes all the customer's city services delinquent" (`cast.md` §2, line 66). That could be read as delinquent on the due date itself. Say the reading takes the day after (fail toward protection, as `disputes.md` SCN-0175 does).

**21. SCN-0198 (a) (line 158): "(the collections family's; K-22)".** Give the plain meaning per Ryan's rule: "Kyle has not yet said whether a written-off late fee may be charged again".

**22. Cast §3's new row (cast.md:89).** The 180-day write-off age is the utility's threshold for any receivable, not only final balances (`write_off_threshold_days` is per utility, -22 file 183). Put it on its own line, or say "any receivable, here a final balance".

**23. SCN-0193 (a): first-issue day.** It is stamped from the database clock (tu.sql 20633), so the test must run the posting on Mar 16 or set the clock. Say so, or assert only that the stamp equals the posting day.

## Check 2: built claims verified

| Claim | Verdict | Evidence |
|---|---|---|
| Nine status values | ✓ | tu.sql 1692 |
| Issued = not draft or held | ✓ | `is_invoice_issued` 13300-13302 |
| Content and due date frozen once issued; no move back to draft or held | ✓ | 38574-38720 (due date at 38668; no backward move at 38641-38645) |
| Hold needs a reason; release clears it | ✓ | 177-198, trigger 8518 |
| Pending from draft or held, sent from anything, refused under an open blocking exception | ✓ | 17633-17634 |
| A blocking exception may be raised on a pending bill | ✓ | refused only if sent or delivered, or in sent/paid/partial/overdue/write_off: 17521-17527 |
| Issue checks on every issued status | ✓ | snapshot 16592-16640; line arithmetic 39672-39715; line class 45307-45338 (all gated on `is_invoice_issued`) |
| First issue stamped once | ✓ | 20610-20645 |
| Void only through the void | ✓ | 38604-38617 |
| Void needs a reason code | ✓ | 43477-43490 |
| Void refuses draft and write off | ✓ | 43476 |
| Void reverses what is left; held bill voids with nothing posted | ✓ | 43519-43542 |
| Void is final | ✓ | 38623-38632 |
| Sent → pending and sent → write off allowed; write off → paid allowed | ✓ | nothing orders issued statuses |
| A write-off is a ledger entry naming the bill | ✗ partly | naming optional (finding 5) |
| The run posts without a bill with an open exception | ✗ | finding 3 |
| A held bill does not post with its run | ✗ (description only) | finding 4 |
| "The one function that reads them" | ✗ | finding 2 |
| No stored amount paid or balance since -23 | ✓ | 44654-44656 |
| A late fee is a charge of its own (-26) | ✓ | -26 header; tu.sql 57557 |
| Write-off recovery capped; closed-period write-off refused | ✓ | SCN-0026, 0052; 40972-41126, 43009-43398 |

## Check 3: the proposed table

- **Coherent with every move here and in SCN-0002 – 0005, 0073 (e), 0089, 0097:**
  - Held → void with nothing posted (SCN-0003).
  - Draft held, then voided (SCN-0073 (e), as corrected 2026-12-01).
  - Credit and rebill = void (SCN-0089).
  - No scenario moves a bill to *paid*, *partial*, *overdue* or *write off*.
- **Extending 2026-10-21 is right.** Every one of the four can be undone: by a bounce, a recovery, a recovery taken back, or a correction.
- **What would be lost by dropping them:**
  - (a) the "was delinquent" history the deposit rules count. Restore it as a reading (finding 8).
  - (b) the only guard that today stops a written-off bill being voided. Replace it (finding 11).
  - (c) the exception guard's reach (finding 2).
- **No law keys on a stored "paid" or "write off".**

## Check 5: rulings and law cited

- **§7.45(4)(A):** quoted correctly (tac7-45.txt 248-251). "Delinquent if unpaid by the due date" supports "past due from the day after".
- **Kyle 11-03, answers 13 and 14:** as stated. Route (a) requires "no bill is past due", and the late-penalty window is rolling 12 months. `cast.md` adds "no returned checks" and "no disconnect notice" (finding 8).
- **SCN-0026 and 0052:** as cited.
- **SCN-0191:** consistent (GP-22 left Mar 10, owing $126.40 after the deposit). The final bill's total is not worked (finding 1).

## Check 8: plain language

No table or column names appear in the scenario text. The only shorthand is "K-22" (finding 21).
