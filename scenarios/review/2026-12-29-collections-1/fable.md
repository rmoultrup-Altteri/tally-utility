# Review: collections SCN-0231 – 0234, round 38 (Fable, 2026-12-29)

Reviewed: `scenarios/collections.md` (whole file), `scenarios/cast.md` §7 and rows PF-26, BB-63, GP-35, `scenarios/README.md`'s row, at commit bae0eb8. Checked against `sql/tu.sql` (last definitions), the -37 design and its test battery header, the Texas rule text, the DECISION-LOG entry of 2026-12-29 (money, -37), and the earlier families the brief names.

**Verdict: not ready.** 1 blocking, 8 should-fix, 9 nits. The blocking one is a contradiction with an earlier scenario's stated outcome and is an edit, not a redesign.

What held up (not repeated below): every weekday in 2027 is right (all 38 dates checked by calendar, including Jul 5 as Independence Day observed and Sep 10 as a Friday); every sum and rounding is right (SCN-0231: 6.43, 90.73, 120.73, 70.73; SCN-0232: 56.35, 0.56, 0.14, 57.05, 5.64, 0.06, 0.01, 5.71, 62.76, Jul 16 → Jul 19, 17 of 30 days; SCN-0233: 75.00, 3.75, 78.75, Mar 4 – 23); Bluebonnet's penalty follows SCN-0217's method and Pecan Flat's follows SCN-0053; the built claims about decisions (one live decision per act and subject, a successor naming it; a cut-off decision good for its own day; an unevaluable decision blocking; the visit citing a live eligible decision, the door hanger and the turn-off reading; the late fee's rule dated by the bill's first issue; the disconnection notice citing its decision; a reconnection order naming only customer and premise) match the last definitions in `sql/tu.sql`; the README row and next free ID are right; the three new cast IDs are unused elsewhere; finding 6's claim that the two open questions are in no item of `application/roadmap/decisions.json` is true (no match for "forecast" or "medical hold").

---

## Blocking

### B1. Bluebonnet's deposit at the cut-off: SCN-0234 contradicts SCN-0217's provisional outcome, and (e) cannot be tested without it

- `scenarios/account-lifecycle.md:304` and `:311` (SCN-0217): provisionally, by the tariff's words, Bluebonnet's deposit "pays what is owed on the cut-off day and the rest is refunded", open with Kyle. There BB-53's $250 pays $161.55 on the day of the cut-off and $88.45 is refunded.
- `scenarios/collections.md:43` gives BB-63 "a $250 deposit posted Oct 15, 2026" (also `scenarios/cast.md:279`), and BB-63 is cut off on Jul 12 owing $62.76 (`collections.md:49`, `:76`, `:81`).
- SCN-0234 (a) (`collections.md:81`) says only "No charge posts" and nothing about the deposit. By SCN-0217 the same day's outcome is: the deposit pays $62.76, $187.24 is refunded, nothing is owed.
- SCN-0234 (e) (`collections.md:85`) then has a $62.76 check arrive on Jul 13 for a bill the deposit already paid on Jul 12. As written, (e) says the bill "was paid three days before the cut-off" and the gas comes back free, but not what happens to the deposit's application and the $187.24 refund already recorded as paid (SCN-0217 records it paid the same day; a refund recorded as paid is final in the earlier families), whether the check becomes a $62.76 credit, or whether a deposit must be put back before or after the gas returns. SCN-0217's own open question ends "what may be asked before reconnection: a new deposit, the shortfall?", which (e) answers silently with "no fee of any kind".
- The file's header (`collections.md:5`) says the deposit at a cut-off is SCN-0217's and "not repeated here", and the common section (`collections.md:8`) cites SCN-0217 for "a cut-off changes nothing on the account". That is fine for the account's status, but the money outcome of (a) and (e) depends on it.

Why blocking: two scenarios state different money outcomes for the same event at the same utility, Kyle checks the dollar figures, and the question (e) sends to Kyle cannot be answered without knowing where the deposit stands. Fix: state in SCN-0234 (a) the provisional settlement of Jul 12 (deposit pays $62.76, $187.24 refunded, per SCN-0217, open with Kyle) and the other reading (nothing happens to the deposit); in (e) say what a cut-off made in error does to that settlement under each reading, and add it to the question for Kyle and to finding 3 (a cut-off marked in error must also be able to undo a deposit applied because of it).

---

## Should-fix

### S1. The $20.00 "citing the cut-off decision" is refused as built, and is not in the -37 design

- `collections.md:31`: "The **$20.00** posts, citing the cut-off decision."
- `sql/tu.sql:57158` – `57181` (`enforce_adhoc_charge_decision`, the only definition): a charge cites a collections decision if and only if it is a late fee or penalty ("only a late fee or penalty cites a collections decision [A1]"), and the decision cited must be a late-fee decision (`collections_act_check(..., 'late_fee', ...)`, `tu.sql:57190`). A $20 service charge citing a cut-off decision is refused; typed as a penalty it would need a late-fee decision and would be treated as a late penalty.
- The -37 design gives the charge at the cut-off an amount in the rule (`v5.4.2-37-design.md:36`) but no link from the charge to the decision or the visit.

The line is unlabelled, so it reads as fact. Either drop the citation and say the charge follows the executed visit with nothing in the database tying them, or keep the intent and add it to "What this family found" for money (a cut-off's charge cannot cite the cut-off it was charged for, so nothing stops a $20 with no cut-off, or two for one). The brief lists "adhoc_charges citing decisions" under the built claims; for this charge the claim fails.

### S2. When Pecan Flat's $20.00 is owed is already open with Kyle, and SCN-0231 does not say so

- `scenarios/account-lifecycle.md:80`, `:90`, `:93` (SCN-0183): "**Open (Kyle, batch 10):** the $20 cut-off charge", is it "a charge for being unpaid" on the 10th or a charge that goes with a cut-off; this stream's provisional reading is the second. SCN-0224 (`account-lifecycle.md:422`, `:427`) cites it as "SCN-0183's provisional reading".
- SCN-0231 posts the $20 with the cut-off (`collections.md:31`) and none in (b) (`collections.md:33`), with no "provisional" and no pointer to that open question; its status line (`collections.md:21`) lists nothing open.
- The two readings differ inside this scenario in two places that are not written: PF-26 pays between 1:00 p.m. (the tariff's hour, `cast.md:24`) and the crew's 2:15 p.m. arrival; and in (c) (`collections.md:34`), where the bill is unpaid at 1:00 p.m. on Fri Sep 10 but the cut-off is Mon Sep 13. Is $20 owed on Sep 10? If PF-26 pays on Sep 11 – 13 before the crew?

Fix: mark the $20's timing provisional (Kyle, batch 10) and add the Sep 10 – 13 case to the question, since (c) is the first scenario where "unpaid on the 10th" and "cut off" fall on different days for a customer still served.

### S3. Texas's first five days are counted from a different day than the -37 design counts them, and the dates chosen hide the difference

- `collections.md:64` – `65`: "Fri Feb 26. The bill is delinquent ... five working days after it are Mar 1 – 5, so no cut-off before Mon Mar 8." `cast.md:170`: "more than 5 working days after the bill became delinquent".
- `v5.4.2-37-design.md:28`: "more than 5 working days after the due date"; the battery seeds it as `"earliest": {"kind": "after_due", "count": 5, "unit": "working_days"}` (`tests/v5.4.2-37/battery-37.sql:486`, `:525`). Counted from the due date, Thu Feb 25, the five working days are Feb 26 and Mar 1 – 4, and the first day is Fri Mar 5.
- The scenario still lands on Mar 8 under the design, but only because Mar 5 is a Friday and the closed-day rule bars it. A test of SCN-0233 passes under either count.
- The rule text supports either: "delinquent if unpaid by the due date" (`tac7-45.txt:251` – `252`), "within five working days after the bill has become delinquent" (`:258` – `261`). The scenario's count is the protective one and follows its own "Days" rule (`collections.md:12`); the design's is a day shorter.

Fix: say which day the count starts from, flag the difference to money as a finding (the design's term counts from the due date; the scenarios read the delinquency day as the day after), and move the dates so the two counts give different cut-off days (for example a due date on a Wednesday or earlier in the week).

The same day matters to the medical hold's window: "not more than five working days after the date of delinquency" (`tac7-45.txt:328` – `329`). Cases (c) Mar 3 and (d) Mar 8 (`collections.md:68` – `69`) are in time and too late under both counts. Fri Mar 5, the last day under the scenario's count and a day late under the design's, is the case a test needs.

### S4. The overlap of the two five-day periods is this project's own reading of law in the less protective direction, and is not marked open

- `collections.md:65`: the earlier source's chain (15, then 5, then 5) "would have given Mar 15; it is stricter than the rule, and is not the Texas row (inventory §3.1)". The cut-off is a week earlier on the new reading.
- `source-inventory.md:70`: "the text does not say the notice waits for the first five days to end: **as we read it**, the two five-day periods may overlap". It sits under "Where our own sources are wrong", not in the questions for Kyle (`source-inventory.md:115` – `118`), and no DECISION-LOG entry among the brief's rulings settles it.
- I read the text the same way (`tac7-45.txt:258` – `264` joins the two conditions with "and" and orders them nowhere). But it reverses an invariant sourced from Kyle (CI-068) toward an earlier cut-off, on a regulated utility where the rule binds of its own force. By the brief's standing rule a law question goes to Kyle as open with a provisional customer-protective outcome; here the provisional outcome is the less protective one.

Fix: either mark it open (Kyle), keep Mar 15 as the provisional outcome and show Mar 8 as the other reading, or cite where it was ruled. At the least add it to finding 6 beside the forecast and the broken plan, so all three law readings in SCN-0233 ride together. This is as much a note for money's design as for the scenario.

### S5. Calendar-day waits and working-day waits are counted by two different rules, and only one is stated

- `collections.md:12`: "A wait in working days counts the days the utility is staffed, after the day the notice is mailed" and each reading that could shorten a wait "is the other one". In SCN-0233 that gives five full working days between mailing (Feb 26) and the named day (Mar 8): `collections.md:65`.
- Calendar-day waits are counted the short way: mailed Jun 3, "Tue Jun 8, the 5 days having run" (`collections.md:31`); mailed Fri Jul 2, names Mon Jul 12, "10 days ahead" (`collections.md:48`); Jul 2 + 14 = Jul 16 (`collections.md:50`). Counted as SCN-0233 counts (full days after mailing, before the named day), these would be Jun 9, Jul 13 and Jul 17.
- The short count matches what the database will check ("fewer calendar days passed than the count", `v5.4.2-37-design.md:54`) and the design's own example (`:99`), so it is probably the intended one. But the common section's "settled by rule: fail toward protection" then does not describe what the calendar scenarios do, and a tester cannot tell which count is the rule for a calendar wait.

Fix: state the calendar-day count in the "Days" bullet (the named day is no earlier than the mailing day plus the count) and say why the working-day count differs, or count both the same way.

### S6. SCN-0232 (d): "a Spanish exemption does not help" is not in the design

- `collections.md:52`: an exemption "excuses only the law's Spanish duty (§7.45, which does not bind a city), not Bluebonnet's own rule."
- `v5.4.2-37-design.md:60`, `:67` and `tests/v5.4.2-37/battery-37.sql:45` – `46`: "an exemption does not loosen a tariff, which stays at the law's languages; it excuses the missing sending on the days it covers, by the day sent." The exemption record is utility, language, dates and the regulator's reference (`battery-37.sql:31`); the only tests are for the investor-owned utility (`:791` – `817`). Nothing says an exemption row is refused for a city or ignored where the Spanish step is the city's own. As designed, the check may well excuse a missing Spanish sending for any utility holding an exemption row.

The scenario's outcome is the right one for the customer, but it is the scenario's inference, not a "(-37)" fact. Mark it so and raise it with money (an exemption should excuse only a language the law row requires, never one the utility's own rule adds), or drop the sentence.

### S7. The freeze forecast in SCN-0233 (b) does not say which hours it covers

- `collections.md:61`: "on Sun Mar 7 ... the forecast issued that day for the next 24 hours is a low of 24 °F and a high of 36 °F".
- The rule tests "the next 24 hours" from the day of the cut-off (`tac7-460.txt:28` – `32`); the design accepts "a forecast issued that day or the day before that covers the rule's hours" (`v5.4.2-37-design.md:70`). A forecast issued on Sunday for the next 24 hours ends some time on Monday, at an hour the scenario does not give; issued Sunday morning it ends before a crew would set out on Monday.
- The outcome under both readings (high 36: goes ahead; low 24: blocked) depends on that forecast being the one that counts for Mar 8.

Fix: give the forecast an issue time and say it covers Monday (or issue it Monday morning). Otherwise a test can pass or fail on which forecast the core picks.

### S8. Gaps a test of these four would need

1. **Part payment.** Every payment here clears the whole balance (`collections.md:32`, `:33`, `:84`, `:85`). Missing: PF-26 pays the $64.30 bill on Jun 9 but not the $6.43 penalty. Is a cut-off decided for a penalty alone? The rule's "floor" is named in the common section (`collections.md:9`) but `cast.md` §7 (`cast.md:167` – `176`) has no row for a floor, the debts that cannot ground a cut-off, or what stops each act, though "every utility states its cut-off rule" (`collections.md:10`). What must be paid to stop a cut-off is the utility's policy, or a question for Kyle; it is neither here.
2. **A payment the crew does not know about.** SCN-0234 (d) (`collections.md:84`) assumes the 9:00 payment is recorded before the 10:00 visit. As built, an execution is judged by the decisions recorded by its arrival, and a block recorded afterwards is kept beside it, not refused (`sql/tu.sql:56576` – `56582`; `later_blocks`, `tu.sql:57831`). The case "paid at 9:55, keyed at 10:05, crew arrived at 10:00" is built, differs from (d), and is the same wrongful-cut-off question as (e).
3. **The boundary days**: the medical request on Fri Mar 5 (S3); a notice mailed one day too late for the day it names.
4. **The Texas closed-day rule** is never exercised at Gulf Plains: Mar 8, 9 and 24 are all workdays before workdays (`collections.md:66` – `68`). It is tested only at Pecan Flat (c), under a city's own rule. With S3's dates moved, a Friday would do it.
5. **SCN-0233 (c)** does not say when GP-35 signs the installment agreement, or what happens to the hold if it never does (`collections.md:68`; the rule says the customer "shall sign", `tac7-45.txt:332` – `334`).

---

## Nits

- **N1.** `collections.md:33`: "A cut-off on Jun 10 would cite a decision no longer live, and is refused (built)". The visit cites a cut-off decision made on Jun 10, which would not exist; what the database refuses on is the order's own decision having turned blocked and the order being cancelled (`enforce_field_visit`, [F2h] and [F1b], `sql/tu.sql:57652` ff.). The outcome is right; the reason given is SCN-0234 (d)'s, not this case's.
- **N2.** `collections.md:50`: "the customer was told no later than Jul 12" should read "no earlier than Jul 12".
- **N3.** `collections.md:85`: "the error counts against no deposit or refund record (a 'disconnect notice' or cut-off ...)". The notice of Jul 2 was right when sent (nothing was paid until Jul 9); only the cut-off was in error. Say whether the notice still counts in the twelve-month route.
- **N4.** `collections.md:8`: the visit "cites the turn-off reading"; as built it cites a final or turn-off reading or a supervisor's no-evidence approval (`sql/tu.sql:60273` – `60291`; SCN-0224's status line says so, `account-lifecycle.md:419`).
- **N5.** `collections.md:13` says "Each scenario stands alone", but SCN-0234's Given is "SCN-0232 (a)" (`collections.md:76`).
- **N6.** `collections.md:43`: "Mon Jul 5 is a city holiday" is never used; every wait in SCN-0232 is in calendar days and no day near it is a cut-off day. Use it or drop it.
- **N7.** `collections.md:24`, `:32`: Pecan Flat's $30 or $45 turns on "the gas is back at 4:40 p.m., in office hours", but whether "after hours" is judged by the request or the work is each utility's stated setting (`service-orders.md:178`; Bluebonnet's is in `cast.md` §2). Pecan Flat's is not stated in `cast.md` §1 or §7.
- **N8.** `collections.md:59`: §7.45(4)(H) protects a customer "permanently residing in an individually metered dwelling unit" (`tac7-45.txt:321` – `323`); GP-35's Given does not say so.
- **N9.** `collections.md:35`, (d): the -37 design leaves "deposit not made" with no law row, so no cut-off can be decided on an unpaid top-up (`v5.4.2-37-design.md:21` – `23`). One clause would close the obvious next question.

---

## By the brief's six checks

1. **Built and (-37) claims.** Hold, except S1 (the $20 citing a decision), S6 (the exemption sentence), N1 and N4.
2. **Texas readings.** The closed-day rule, the freeze test's two readings, the hold's 20 days and the notice's content match the text. The first five days' starting day differs from the design (S3); the overlap is an unruled reading (S4); the forecast's hours are unstated (S7).
3. **Figures and dates.** All correct.
4. **Earlier families.** Consistent with `cast.md` §1 – §3, `deposits.md` SCN-0008 and 0010, `account-lifecycle.md` SCN-0224, `disputes.md` SCN-0178 and `unmatched-cash-and-pledges.md` SCN-0124. Not consistent with SCN-0217 (B1) or with SCN-0183's open question (S2).
5. **Settled by rule, setting, or open.** The provisional outcomes that are marked (the forecast's low, the hold kept after a broken plan, the cut-off in error) protect the customer. Not marked and should be: the overlap (S4), the $20's timing (S2), what must be paid to stop a cut-off (S8.1).
6. **Gaps.** S8.

**Verdict: not ready** (1 blocking, 8 should-fix, 9 nits).
