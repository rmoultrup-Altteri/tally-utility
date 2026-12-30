# Review, round 38: collections part 1 (SCN-0231 – 0234), Opus

Reviewed at commit bae0eb8: `scenarios/collections.md` (all 100 lines), `scenarios/cast.md` §7 (lines 163–178) and rows PF-26, BB-63, GP-35, the `scenarios/README.md` row. Checked against `sql/tu.sql` (last definitions of `enforce_collections_decision` at 56668, `collections_act_check` at 56583, `enforce_adhoc_charge_decision` at 57158, `enforce_field_visit` at 57652, the -34 door-hanger guard at 60146–60293, the conditions vocabulary at 56381), the -37 design, the source inventory, DECISION-LOG top entries, the Texas text (`tac7-45.txt` lines 248–335, `tac7-460.txt`), and the earlier scenarios the brief names.

Every weekday in the four scenarios was checked against a 2027 calendar (`date -j`): all are right. Every sum and rounding was redone: all are right (details at the end).

---

## Blocking

### B1. Bluebonnet's deposit at the cut-off is ignored, against SCN-0217's provisional reading
`collections.md:43` gives BB-63 a $250 deposit; `collections.md:49` and `:81` cut BB-63 off on Jul 12 owing $62.76, and nothing happens to the deposit. But `account-lifecycle.md` SCN-0217 (its *Rule* and Then (a)) reads Bluebonnet's refund route "at disconnection" (`cast.md:70`, route (b)) as covering a cut-off for non-payment, **provisionally**, until Kyle answers: the deposit pays what is owed on the cut-off day and the rest is refunded. The collections intro itself points to SCN-0217 for "the deposit at a cut-off" (`collections.md:5`). Under that standing provisional reading, on Jul 12 the $250 pays the $62.76 and $187.24 is refunded, and BB-63 owes nothing at the moment its gas is off.

That changes three things:
- SCN-0234 (a), `:81`: the deposit settlement belongs in the Then (or the scenario says why it does not apply).
- SCN-0234 (e), `:85`: the postmarked check arriving Jul 13 then pays a debt the deposit already cleared: an overpayment, and the "cut-off in error" remedy must also say whether the deposit is restored and the refund undone. Today it says only that the error "counts against no deposit or refund record".
- SCN-0232 (b), `:50`: if the deposit settles at the cut-off, it is Jul 19's event, not Jul 12's.

Fix: run SCN-0217's provisional reading through SCN-0234 (a) and (e) (and name it in (b)), or state that this family assumes the other reading and say why that is consistent with SCN-0217's provisional outcome. A test written from these scenarios and one from SCN-0217 would now contradict each other.

### B2. The $20.00 cut-off charge "citing the cut-off decision" is refused by the built schema
`collections.md:31`: "The **$20.00** posts, citing the cut-off decision." The built guard on one-off charges (`enforce_adhoc_charge_decision`, `tu.sql:57172–57178`, check A1 of -26) refuses any charge that cites a collections decision unless it is a late fee or penalty: "only a late fee or penalty cites a collections decision". The -37 design adds a *rule term* for the charge at the cut-off (design line 36) but no link from the charge to the decision. So a test following this line fails against what is built, and the line is not marked as a gap. (The same applies by implication to the $30.00 reconnection fee at `:32`, which is fine as written: it cites only the reconnection order.)

Fix: say the $20.00 posts without any link to the cut-off decision (nothing links it today), and add it to "What this family found" for the money stream: a charge triggered by a cut-off cannot show which cut-off it came from, so nothing stops it posting without one or twice for one.

---

## Should-fix

### S1. A full payment cannot produce a "blocked" decision: no condition in the vocabulary fits
`collections.md:33` (SCN-0231 (b)) and `:84` (SCN-0234 (d)) have the core record a **blocked** decision when the customer pays in full. The built check (C3f, `tu.sql:56743–56752`) requires a blocked decision to name a governing condition from `collections_conditions` (`tu.sql:56381–56401`). None means "nothing is owed any more": `payment_pending` is a payment not yet cleared or applied; `arrears_below_floor` needs a floor, and Pecan Flat and Bluebonnet have none. The same gap sits under `account-lifecycle.md` SCN-0224 (a). Fix: name the condition the core records, or add a finding for the money stream that the vocabulary has no "debt cured" condition, so a paid-up customer's live eligible decision can only be superseded by mislabelling it.

### S2. SCN-0231 (b)'s mechanism for refusing the Jun 10 cut-off is mis-stated
`collections.md:33`: "A cut-off on Jun 10 would cite a decision no longer live, and is refused (built)." A cut-off visit cites a *cut-off* (execute) decision for that day, never the order decision. What actually refuses it after the payment is (1) the order is cancelled, so no visit may be recorded on it (F1b, `tu.sql:~57735`), and (2) the order's live decision is now blocked (F2h, `tu.sql:57711–57718`). No eligible cut-off decision for Jun 10 would exist at all. Reword to the real checks, so the test asserts the right refusal.

### S3. When a wait has "run" is counted two ways
- SCN-0231 (a), `:31`: notice mailed Thu Jun 3, 5 calendar days; the order is written **Tue Jun 8**, "the 5 days having run" — i.e. on the fifth day after mailing.
- SCN-0233, `:65`: notice mailed Fri Feb 26, 5 working days; the five are Mar 1 – 5 and the cut-off is **Mon Mar 8** — i.e. the day *after* the fifth day.

The common "Days" rule (`:12`) says waits count "after the day the notice is mailed" but not whether the act may fall on the last counted day. The two scenarios answer it differently. The -37 database check (design R2: "fewer calendar days passed than the count") lets Jun 8 through, but the core's counting is what the test checks. Fix: state in the common section which it is; fail toward protection points to "the day after the last counted day", which moves PF-26's order to Wed Jun 9 (still before Jun 10, so nothing else in (a) changes; (b)'s payment on Jun 9 then races the order, worth a word).

### S4. The "chain" comparison date looks one day early
`:65`: the old 15 + 5 + 5 chain "would have given Mar 15". Under this scenario's own counting, a notice may go only after the first five working days (Mar 1 – 5), so it is mailed Mon Mar 8 at the earliest; its five working days are Mar 9, 10, 11, 12, 15, giving **Tue Mar 16**. Mar 15 needs the notice mailed on Mar 5, which is inside the first five days. Fix the date or say how the chain was counted.

### S5. The -37 design counts the Texas earliest day from the due date; the scenario and cast count from delinquency
Design line 28 (Texas row, earliest day): "more than 5 working days after the **due date**". `cast.md:170` and `collections.md:57, :65` say "after the bill became delinquent", which is the rule's text (§7.45(4)(C), `tac7-45.txt` ~259) and one day more protective (delinquency is the day after the due date). The "(-37)" claim at `:66` ("cites the Texas row") therefore rests on a row whose words differ. In this example the two readings never diverge (counted from Feb 25 the earliest day would be Fri Mar 5, but the notice's own five working days still force Mar 8), so no test here would catch it. Fix: flag the wording to the money stream as a finding, and add a variant where the two readings give different days (e.g. the notice mailed earlier, on the due date) so the test pins the protective one. The medical hold's five-day filing window has the same "counted from what" question (design line 31 does not say).

### S6. Counting a notice's wait from the day it is mailed is not purely bookkeeping
`:12` settles by rule that working-day waits count "after the day the notice is mailed", calling it the protective reading. But the source inventory (§6, "Already with him") lists for Kyle "whether a step completes when sent or delivered". Counting from mailing is the *less* protective of those two readings for a city's own notice. (For Gulf Plains the Texas text settles it: "deposit in the United States mail" is the notice, so mailing is right there.) Fix: for the two cities, mark it provisional pending Kyle's open answer, or say why the city rule follows the Texas text; as written, the rule contradicts its own "fail toward protection" justification.

### S7. Cast §7 does not state every part the -37 design makes each utility state
The common section says every utility states its cut-off rule before go-live and "must state" each part (`:10`); the design's rule has parts for debts that cannot ground a cut-off, what stops each act, a floor, and how long each notice stays good (design lines 27, 33–35). `cast.md` §7 (lines 169–176) has no row for debts, stops or floor at any utility, and no notice life for Pecan Flat or Gulf Plains (Bluebonnet's is 30 days). A test seeding these tariff rows has nothing to seed. Add the rows (invented where the tariff is silent; `none` is a valid statement).

### S8. Gulf Plains has no tariff row, but a -37 decision needs one
Design R1 (line 53): an eligible notice, order or cut-off decision cites **one law row and one tariff row**; with no tariff row the decision records "no rule in force" and nothing is cut off (line 44). SCN-0233 (a), `:66`, has the cut-off decision cite only "the Texas row", and `cast.md` §3 says Gulf Plains' tariff "is not yet drafted". Fix: state that Gulf Plains' cut-off tariff row restates the Texas row (stated before go-live, **invented**), with its notice life, and have the decision cite both.

### S9. A notice's life after a held cut-off is never checked
SCN-0233 (c), `:68`: the medical hold moves the cut-off to Wed Mar 24, 26 days after the Feb 26 notice that named Mar 8; (b), `:67`, moves it to Mar 9. Whether the old notice still serves depends on the notice's life, which Gulf Plains' rule does not state (S7). Fix: state Gulf Plains' notice life and say in (c) whether Mar 24 needs a new notice. (Bluebonnet's 30 days is handled well in SCN-0232 (b), `:50`.)

### S10. The "cut-off in error" remedy also excuses the notice, which was rightly sent
SCN-0234 (e), `:85`: provisionally "the error counts against no deposit or refund record (a 'disconnect notice' or cut-off in Bluebonnet's twelve-month route…)". The Jul 2 notice was correct on any reading: the check was postmarked Jul 9, a week after it. Only the cut-off is in doubt. Excusing the notice gives BB-63 a deposit refund it would not earn under route (a) (`cast.md:70`, "no disconnect notice"). That is a money question in itself; either confine the provisional remedy to the cut-off or put the notice into the Open question for Kyle.

### S11. A partial payment before the cut-off is missing (gap)
None of the four tests a customer who pays the bill but not the penalty, or part of the bill, before the named day. At Pecan Flat (`:24`, no floor) is the $6.43 penalty alone enough to cut off on the 10th? At Bluebonnet, $57.05 paid and $5.71 left? Every built and designed check allows it, and Texas §7.45(4)(E) does not carve a late penalty out. Whether a cut-off may rest on a penalty alone is a money/law question, and a test of these four needs to know which way it goes. Add a variant (e.g. SCN-0231 (e)) and, if no rule decides it, an Open item for Kyle with a provisional protective outcome.

---

## Nits

- **N1.** `:76` "Given SCN-0232 (a)" against the common section's "Each scenario stands alone" (`:13`). Either restate the givens in SCN-0234 or soften the common line.
- **N2.** `:43` "Mon Jul 5 is a city holiday" is never used by any outcome (no step falls on Jul 2 – 6 that it affects). Drop it, or use it (e.g. in (b), a decision on Fri Jul 2 for a cut-off is barred as the day before a closed day).
- **N3.** `:57` cites "inventory §3.1 … §3.2"; the inventory's section 3 is a numbered list (items 1 and 2), not subsections. Write "§3, item 1 / item 2".
- **N4.** `:33` cites `service-orders.md` for the cancelled disconnect order, but that file says its order table "does not govern disconnect orders" (`service-orders.md:10`); a disconnect order's moves before a cut-off are free under -26. Cite -26, or say the reason and who cancelled are not yet recorded for a disconnect order.
- **N5.** `:68` the provisional "a broken plan does not end the medical hold" does not mention that Kyle's earlier answer D9-2 (2026-07-10, inventory §2 "Payment plans") points the other way ("a medical hold lasts exactly as long as its installment agreement"). The reader should see it is a live conflict, not a blank.
- **N6.** `:67` the Mar 9 cut-off decision also needs a stored forecast under design line 70 (it reads both parts), even though Monday's 45 °F settles the test; worth a clause, since a missing forecast would make Mar 9 unevaluable.
- **N7.** `:8` the late fee follows the rule in force when the bill was first issued (Ryan 2026-12-23); -36 refined "first issued" to the first bill that actually went out (Ryan 2026-12-29, DECISION-LOG line 20). Cite both.
- **N8.** `:31 – 32` Pecan Flat's $20.00 and $30.00 carry no tax line; say why (residential customer; the city's 1987 tax cannot reach residential gas, and whether a fee is taxable is with the tax advisor, SCN-0182), since a tester will ask.
- **N9.** `:24` Pecan Flat's $45.00 after-hours reconnection: when the utility, not the customer, runs past 5:00 p.m., which fee applies? Bluebonnet has a stated answer (`cast.md`, its turn-on row); Pecan Flat does not. Worth a row in §7.
- **N10.** `:82` SCN-0234 (b): the crew that does not go on Jul 12 leaves no visit record; say whether nothing is recorded or an unexecuted visit is (service-orders lists "a disconnect order's aborted visit" as this family's, `service-orders.md:187`).
- **N11.** GP-35 (`cast.md:297`) has no deposit stated; SCN-0217 notes §7.45(5)(F)(i) refunds a Gulf Plains deposit "after disconnection of service". State "no deposit" or give one, so SCN-0233's cut-off is complete on the deposit side.

---

## What checked out

- **Built claims.** A cut-off decision holds for its own day only (C3h, `tu.sql:56774`); one live decision per act and subject, a successor naming the one it replaces (C4a/C4b, `:56788–56799`); an unevaluable decision blocks (C3f and A3); a visit cites a live eligible cut-off decision, judged as of its arrival (A4, `:56610`), and the order's decision must not have turned (F2h); the visit cites the door hanger and the turn-off reading unless the utility's setting is off (-34, `tu.sql:60146`, `:60293`); a late fee cites the rule in force on the bill's first issue day (-35/-36, `tu.sql:63862`, `:64109`). The visit's day is its UTC day; every crew time here (10:00 a.m., 2:15 p.m. Central) falls on the same UTC day, so nothing shifts.
- **(-37) claims.** One sending per language (design line 66); an order before the named day once the wait has run (line 69); weather needed for the cut-off, not the order, with the day-before high and a forecast issued that day or the day before (line 70); the forecast low and the 20-day hold as money's provisional calls (lines 46–47); the medical hold's terms fixed at activation (R6); an exemption does not loosen the tariff (line 67); Florida's "noon Friday" shown refused (line 91); the changed-rule example (Q, lines 95–104) matches SCN-0232 (b) and (c), including "nothing before the named day".
- **Texas readings.** The five working days after delinquency and the notice's five overlapping (`tac7-45.txt` (4)(C)), the closed-day rule as "that day or the day before" ((4)(F)), the freeze test's two limbs and the nearest station (`tac7-460.txt` (b)(1)), the medical hold's five-working-day filing window, 20 days from receipt and installment agreement ((4)(H)), the notice's content list: all read correctly. Mar 8 as the sixth working day after Feb 26 is right. Taking Feb 26 (not Feb 25) as the delinquency day is the protective reading.
- **Figures.** PF-26: 10% × 64.30 = 6.43; 64.30 + 6.43 + 20.00 = 90.73; + 30.00 = 120.73; 64.30 + 6.43 = 70.73. BB-63: 12.80 + 14.80 + 26.75 + 2.00 = 56.35; city 0.5635 → 0.56; district 0.140875 → 0.14; 57.05; penalty 5.635 → 5.64, city 0.0564 → 0.06, district 0.0141 → 0.01, 5.71 (SCN-0217's method: the rounded penalty taxed); 62.76; Jul 2 + 14 = Jul 16; Jul 2 → Jul 19 = 17 days. GP-35: 15.00 + 32.80 + 27.20 = 75.00; Feb 5 + 20 = Feb 25; 5% = 3.75; 78.75; Mar 4 – 23 is 20 days. Rates and gas costs match `cast.md` §2, §3, §6 (June 2027 adjustment $0.40; Gulf Plains $3.40).
- **Earlier families.** Pecan Flat's full-amount penalty matches SCN-0053; the $125 top-up without holding reconnection matches SCN-0010; the pledge and five-working-day reading match SCN-0124; Bluebonnet's dispute rule stopping orders but not notices matches SCN-0178; the reconnection order naming only customer and premise matches `service-orders.md:8`. The intro's scenario pointers all resolve to the files named.
- **Settled vs open.** The day-named choice in SCN-0231 (c) is bookkeeping; Pecan Flat's reconnection condition and "on or after the 10th" are its own policy, stated and invented; SCN-0234 (e) is correctly Open for Kyle with a protective provisional outcome; finding 6 is right that neither of money's two Kyle questions is in `application/roadmap/decisions.json`.

---

## Verdict: **not ready**

Two blocking findings: the Bluebonnet deposit at the cut-off contradicts SCN-0217's standing provisional reading (B1), and the $20.00 charge's citation of the cut-off decision would be refused by the built schema (B2). Both are small text fixes. Of the should-fix items, S1 (no condition for a paid-up customer), S3 (when a wait has run) and S8 (Gulf Plains has no tariff row) most affect whether tests written from these scenarios would pass.

Counts: blocking 2, should-fix 11, nits 11.
