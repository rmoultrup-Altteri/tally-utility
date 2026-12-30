# Review: Kyle's rulings of 2026-12-02 folded into the scenarios (round 47) — Fable

Scope: commit af00fa9 (`git diff af00fa9~1 af00fa9`), read against GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md` and `...-batch-9-disputes-and-write-offs.md`. Read only: no database, no Docker. Built claims checked against the last definitions in `sql/tu.sql` and `sql/v5.4.2-37-cutoffs.sql` (and one look at `sql/v5.4.2-35-lateness.sql`).

**Verdict: not ready.** One blocking finding (a scenario pair that still shows the old escalation and now contradicts itself), eleven should-fix. The arithmetic and the dates are clean: I recomputed every new or changed figure and weekday and found no error.

---

## Blocking

### B1. The no-access escalation still runs the old way in SCN-0142, and SCN-0148 now contradicts its own Given

Kyle (batch 7 question 7): escalating access starts at the **third** month in a row without it; "the supervisor resolving the third estimate's exception issues the escalation field order".

- `gas-cost-zones-and-reads.md:298` SCN-0142 (c), unchanged: at the third estimate "the supervisor records an override ('dog; customer contacted; appointment set for Jun 8')". No field order. The field order comes only at the fourth, `:299` (d), which also says "the bill waits for its result", beside Kyle's rejection of holding a bill.
- `gas-cost-zones-and-reads.md:412` SCN-0148 Given, unchanged: "Each estimate past the cap was approved by a supervisor's override", and (a) has the field order first appear at the September estimate. The new ruled line at `:419` says "here, the supervisor who resolves June's exception issues the field order on Jun 1". The Given and the ruled line cannot both be true, so no test can be written from the scenario. ("On Jun 1" is also a new date with no basis in the Given and no **invented** mark.)

Fix: rewrite SCN-0142 (c) so the third estimate's exception is resolved with the escalation field order (the appointment is its first step), decide what (d) then shows, and change SCN-0148's Given and (a) to match.

---

## Should-fix

### S1. A returned-payment fee is charged in SCN-0095 (f) in Kyle's name; he did not rule on that case

`cash.md:331`: "Where a tariff has a returned-payment fee (Kyle 12-02, batch 4 question 4): charged in (a), and in (f), where the account number was wrong and the utility had no reasonable time to act".

Kyle's ruling gives the code table (R03/R04 charged by default) and names only (g) as the utility's own failure. In (f) the customer did nothing: the bank changed the account number, told the utility, and the draft went to the old account inside the utility's six banking days. The same scenario already charges no late penalty in (f) for that reason (`cash.md` (f), CI-057). Charging the customer a fee there is this stream's extension, it is money, and it points the less protective way. Label it as this stream's reading, or ask Kyle; the protective default would be no fee.

### S2. "Made good" is settled by this stream, and it decides $20.00

`account-lifecycle.md:492` SCN-0228 (a): the deposit pays the reopened bill on Jun 9, "That makes the check good before the 10th, so no $20.00 (*this stream's reading*)"; the same in "The same day". DECISION-LOG lists it under "Settled by rule in folding".

It is labelled, but it is not bookkeeping: it decides whether the customer owes $20.00, and it carries a second unstated choice, that "made good" means the bill alone is paid while $34.13 of fees and penalty is still owed. Brief item 5 asks that stream-settled points be bookkeeping, not money. Mark it provisional and add it to K-28 (which already asks about SCN-0228), with what "made good" covers: the bill, or the bill and the returned-check charges.

### S3. K-14 is closed, but its figures check was not answered

`application/roadmap/decisions.json` K-14 → "answered"; `application/kyle-brief-2026-11-22-scenario-batch-3.md` → "ANSWERED".

The batch 3 brief asked four things; the fourth was a figures check: batch 2's figures (Kyle's own flag 6), SCN-0069, 0070, 0078, and SCN-0033's $1.31 + $0.01. Kyle's file has R-B3-2 and R-B3-3 only. R-B4-8 covers part of SCN-0033 (b) and SCN-0024's $144.21; nothing covers SCN-0069, 0070, 0078 or batch 2's figures. The item's "needed by" is "before the batch 2 scenarios are marked checked", so closing it hides exactly that. Either keep K-14 open for the figures, or move them to K-31.

Related, same place: Kyle's "Still open" says **four** Nov 22 questions dropped out of the re-send and that he will point to them. K-31 records the two his batch 9 flags name (notices, a senior's age) plus the "original due date" setting, and does not say two are still unidentified.

### S4. Unchanged lines that still say a ruled point is open

- `account-lifecycle.md:525` (SCN-0230): the house is vacant, "and who pays for gas used there then is SCN-0167's question (SCN-0185 (c))". Ruled: recorded as used with no customer, as SCN-0185 (c) itself now says.
- `periods-and-aging.md:196`: BB-01's $65.83 leaves the district's tax out, "`tax.md` SCN-0108's open question … revisit this figure when Kyle answers batch 5's question on it". He answered (the utility states the method, no default). The figure now needs Bluebonnet's stated method for the Jan 1, 2027 start, which the cast does not give.
- `gas-cost-zones-and-reads.md:85` (SCN-0132 (c)): "`cash.md` SCN-0089, whose Open asks what happens to the excess". Ruled (the hold-or-refund setting).
- `gas-cost-zones-and-reads.md:493` (SCN-0153 status): "how the correction reaches the customer is unruled (SCN-0138's Open)". Ruled (void and rebill, batch 7 question 2).
- `unmatched-cash-and-pledges.md:202` (SCN-0124 status): "Neither is written yet, so the protection below is the stream's reading of the rule, to be confirmed". The protection's length is now Kyle's, and the Texas row is written in -37 (see S6).
- `backbilling.md:288` (SCN-0039 status): "not yet sent to Kyle", on a scenario whose rule line now cites his ruling. `cancel-rebill.md:263` (SCN-0033 status): "the figures are not yet checked by Kyle", though R-B4-8 checks (b)'s split, payment rows and aging.
- `account-lifecycle.md:17` (the status table): a correction on an estimated final reading cites "SCN-0155 (b), 0167 (b), 0168 (b)". SCN-0167 (b) now has no correction (the bill stands); the correction is (b″).
- `cash.md:332`: "any fee follows the tariff (Kyle 11-03; the question above, for a return the bank caused)": no longer a question.

### S5. A dispute's postmark is said to be stored; nothing stores it, and the scenario does not say so

`disputes.md:47` SCN-0169 (g): "Both dates are stored." The built dispute holds one received day, written once (`disputes.md:8`; `sql/tu.sql` has no postmark on a dispute, only an unrelated payment-date method at `:37090`). The board note tells money (item 3), but the scenario's status line lists no "Not built" for the postmark day or for the utility's postmark-or-receipt setting, and the database checks the cited rule by the received day. Add the "Not built".

### S6. SCN-0124: the pledge's protection is "built otherwise" in -37 and the scenario does not say it

`unmatched-cash-and-pledges.md:217`: protection to the later of the billing period's end and the pay-by date moved to a business day. `sql/v5.4.2-37-cutoffs.sql:960-…` gives a pledge rule one value, `"protects": "billing_period"`, and the Texas rows carry `"part_award_counts": false` (`:2828`). So the later-of rule cannot be written in -37, and the operator's acceptance of a short pledge has no place. The board says "check -37"; the scenario should carry the "Built otherwise (-37)" itself, as SCN-0120 does for held money. (SCN-0120's own claim checks out: `aged_suspense`, "Money in suspense past its service level", `sql/tu.sql:56394`.)

### S7. SCN-0039's "Built otherwise" names the wrong layer

`backbilling.md:299`: "**Built otherwise:** the hold closes only when the bills are loaded (board, rates)." The database does not hold that rule. `meter_correction_holds` lets any hold close once as completed or unrecoverable, and its header says whether it may close as unrecoverable "are the core's" (`sql/tu.sql:25504-25514`, `:25656`). The rule being replaced is a core contract, `application/a2-rules-for-the-core.md:579` ("closes only by completion, when the records are loaded or the billed units entered"), which already allows entering the billed units. What is new is a supervisor's estimate from a recorded basis, and release month by month against a hold that closes once for its whole stretch. Reword to "contracted otherwise (a2-rules §10)" and say what the built hold cannot do (close part of its stretch).

### S8. SCN-0093: "not built" overstates; a dated per-utility payment rule exists

`cash.md:288` and board note item 11 call the payment-application setting "one dated rule on the utility … (**not built**, board)". `payment_allocation_tariffs` (-23, `sql/tu.sql:46575`) is already a dated, per-utility, never-edited rule holding the within-bill order, regulated first, cited by every application chosen by rule; `cash.md:18-19` describes it. Kyle's "For Ryan: the setting as one dated, versioned rule on the tenant" is largely that table. What is missing is narrower: a term for the order across bills and tiers, a platform default row (today "no default row", K-07), and a basis for a customer's direction (only `operator_override`). Say that, so money does not design a second setting.

### S9. The board note to money leaves out the rulings that touch late fees and notices

`HANDOFF.md:106` lists eleven points. Not among them, though each differs from or adds to what -35 and -37 hold:
- a late penalty that posts on the day a return is recorded, naming the original due date, and a utility setting for whether a returned-check late fee replaces the percentage penalty (R-B4-3 (4)); -35's late-fee tariff attaches only by days after due or day of month (`sql/v5.4.2-35-lateness.sql`, `attaches`);
- the penalty on the unpaid part of the priced lines, with "the whole bill once any part is late" as a stated tariff option (R-B4-5); -35's base is `current_bill` or `full_amount_owed` only;
- the returned-payment fee by bank code, an onboarding table (R-B4-4);
- a fresh termination notice after an agency's payment bounces, the old notice's day spent (R-B6-3), against -37's notice good for 30 days;
- installments offered on a large correction, with no late penalty while they are paid (R-B7-2), which lands on payment plans;
- the proportional split of a part payment across tax lines is in the note to **rates**, but applying a payment is money's.

### S10. Rulings and flags with no home

- **R-B3-2's fixture gap:** Gulf Plains' rule for a due date on a holiday (SCN-0027's next bill falls due on Memorial Day, May 25, 2026). `cast.md` §3 states only "a due date on a weekend does not move". Nothing in scenarios, the log or K-31 records it.
- **Batch 9 flag 1, first half:** Kyle flags December's due date on New Year's Day ("standard practice moves a holiday due date to the next business day"). The fold fixed only the Sunday cut-off. `disputes.md:136` still runs the penalty on Sat Jan 2 from a Fri Jan 1 due date, under `cast.md` §1's invented "a due date on a holiday does not move". If that is kept on purpose, say so and why; otherwise it is the same fixture question as above. `disputes.md:259` (SCN-0180 (c)) also still speaks of "a possible cut-off on the 10th", the Sunday Kyle flagged.
- **WO-1:** the exception for a change of identity made to evade payment (an operator's call, §7.45(3)(C)(vi)) is not in SCN-0188 (g), though it part-answers the open question at `account-lifecycle.md:232`. The Account 144 note for investor-owned utilities is dropped. (g) also says nothing of what is built: a line on a new account that reverses a write-off on an old one, and the four-year flag.
- **R-B6-6:** each agency agreement records its term for leftovers. SCN-0127 invents Coastal Prairie's as silent, but `cast.md` §5's agency table has no such column.
- **R-B7-2:** Bluebonnet's $200 installment threshold is invented inside SCN-0138 and is not in `cast.md`.
- Smaller: R-B7-6's "a one-line switch if a customer reading counts"; R-B5-5's predominant use per period as the mechanism for mixed cases is in `tax.md` but not tied to the ruling.

### S11. The decision log's list of changed decisions is short

`application/DECISION-LOG.md`, 2026-12-30 entry: "Those that change an earlier decision or a built rule" lists five. Three more change a built rule or an earlier ruling and are only on the board: a credit without the customer's approval (narrows Kyle's R-06; -23 requires the approval); protection for a candidate of held money from the day it arrives (-26's condition is aged money); a pre-go-live hold closing by an estimate (a2-rules). The log is the defensible record; the board is not.

---

## Nits

- Titles that still state the old rule: SCN-0120 "Held money past the service level bars disconnecting…" (`unmatched-cash-and-pledges.md:103`); SCN-0155 "…the estimated final bill is put right at the next occupant's first actual"; SCN-0168 "…corrected at the next actual"; SCN-0082 "…or is held with the customer's approval".
- `gas-cost-zones-and-reads.md:7`: "'December's figure' is the one on bills issued in December" beside the new run-month rule; `cancel-rebill.md:5` and `cast.md:148` likewise speak of "bills issued in".
- `disputes.md:7`: "the whole bill when no amount is recorded" stands beside "The operator must record the disputed amount". Both can hold, but say which wins when an operator records none.
- SCN-0033's new $0.81 penalty omits its tax ($0.01), which the paragraph above gives for the $1.31 case.
- SCN-0126 (a): "From Oct 26 the pledge reads *overdue*" on the day the agency may still pay in time. The lapse date itself (Oct 27) is right and follows the 2026-11-25 rule; the database check holds (`sql/tu.sql:51147`, a lapse dated after pay-by).
- SCN-0039 and SCN-0169 gained cases (d) and (g) that their When lines do not list.
- `account-lifecycle.md:484` still quotes the cast as "a $20 late fee if after the 10th"; the cast row changed.
- `decisions.json` K-24 still lists "Pecan Flat's $20 cut-off charge after a move-out" among its open questions; the scenarios now treat it as ruled by batch 6 question 5.
- SCN-0188 (g): a $3.00 late fee on a $57.00 Bluebonnet bill does not follow Bluebonnet's 10% gross rate (marked invented).

---

## What checked out

**Rulings folded faithfully (check 1).** WO-1 (SCN-0188 (g), `bills.md` SCN-0198); B9-1 to B9-10 (SCN-0169 – 0177, 0180, 0165, 0167, common section, `cast.md`); R-B8-1, R-B8-2 (SCN-0155, 0167, 0168, and the switch cases in `account-lifecycle.md`); R-B3-2 (SCN-0027, 0028, 0033, 0069, `periods-and-aging.md`); R-B3-3 (SCN-0039); R-B4-1 to R-B4-7 (SCN-0082, 0084, 0089, 0093, 0095, 0099, 0033, and SCN-0215, 0225, 0228, 0122); R-B5-1 to R-B5-5 (`tax.md`); R-B6-1 to R-B6-6 (SCN-0120, 0124 – 0127, 0183, 0224, 0231); R-B7-1 to R-B7-7 (SCN-0130, 0132, 0138, 0141, 0142, 0148, 0158). Accepted costs are kept where Kyle stated them ($8.19 in SCN-0155 (b′); "collects later, not less" in SCN-0169). The "original due date" bar where §7.45 binds, and the standalone-notice variant, are both in SCN-0170. Exceptions are S1, S2 and B1 above.

**Figures and dates recomputed (check 3), all correct:**
- SCN-0084: $115.05, $135.05 in (a) and (b); Dec 4, 10, 11, 14 weekdays.
- SCN-0215 $93.82 / $113.82 / $5.62 a month; SCN-0225 $122.73 / $129.16; SCN-0228 $34.13, $122.73, $129.16, $54.13, $102.73; all 2027 weekdays.
- SCN-0033: $8.10 left, $0.81; SCN-0093 (b): $65.80, $34.20, $5.40.
- SCN-0130 (c) $65.83; SCN-0138 $266.14 + $266.14 + $266.13 = $798.41; SCN-0141 (b′) −$3.93, $57.72, $72.47 both ways.
- SCN-0155 (b′) $90.75, $8.19, $82.56; (b″) $39.19, $8.08, Tue Jan 19, 2027. SCN-0167 (b) 3.1 Mcf, (b′) 9.6 Mcf, (b″) $22.13, $3.58, $227.87. SCN-0168 (b′) $44.50, $40.00, Mon Jul 26.
- SCN-0171 (b) $45.00 / $75.00; SCN-0170 $5.63, Wed May 5 / Tue May 25 / Wed May 26; SCN-0176 day 60 = Mon Jan 18, Sat Mar 20, Thu Apr 1, Fri Apr 2, $6.04; SCN-0174 (d) Mon Jan 11; SCN-0177 day 60 = Tue Apr 20; SCN-0220 day 60 = Sun Jul 18; SCN-0237 day 60 = Mon May 3.
- SCN-0108 by days $29.44 → $0.29 + $0.07 → $65.54; $65.99; $65.18. SCN-0109 $0.16, $0.47. SCN-0114 $6.13 + $0.49 + $0.98 = $7.60.
- SCN-0124 Mon Oct 26, $17.80, hold Sep 9 → Sep 16; SCN-0126 Tue Oct 27; SCN-0122 $7.55.

**Built claims confirmed (check 4):** the default's rows end the shelter at "earlier of resolution and 60 days from issue" and a determination carries `shelter_ends_on` (`sql/tu.sql:53917-53918`, `:54030`); an overpayment credit must name an approval (`:43914`); held money bars a cut-off only once aged (`:56394`); a lapse is dated after pay-by and only once it has passed everywhere (`:49999`, `:51147`); no collections condition exists for an agency's review (`:56381-56400`). Exceptions are S5 – S8.

**Stream-settled points (check 5):** the pledge's lapse date is labelled in the log and is bookkeeping. The "made good" reading is labelled but is money (S2). SCN-0095 (f)'s fee is not labelled (S1).
