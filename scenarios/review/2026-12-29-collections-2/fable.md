# Review: collections SCN-0231 – 0234, round 39 (Fable, 2026-12-29)

Reviewed at commit 790074c: `scenarios/collections.md` (whole file), `scenarios/cast.md` §7 and rows PF-26, BB-63, GP-35, against the round-38 reports, `sql/tu.sql` (last definitions), the -37 design, the Texas text (`tac7-45.txt`, `tac7-460.txt`), the collections source inventory and the earlier families.

**Verdict: ready**, on condition that should-fix 1 – 3 are edited first. No blocking finding; 0 blocking, 6 should-fix, 9 nits. None needs a redesign or another full round: each is a sentence or two in the scenario. Should-fix 1 and 2 change what a test of SCN-0234 (f) and SCN-0233 (d) would assert, so they should not be skipped.

## What held up

- **SCN-0233's calendar, redone from scratch.** Jan 1, 2027 is a Friday. Tue Jan 5; Mon Jan 25 (Jan 5 + 20, Gulf Plains' 20 days, `cast.md:87`); Tue Jan 26; Wed Feb 3; Tue Feb 9; Wed Feb 10; Thu Feb 11; Fri Feb 12; Mon Feb 15 (the third Monday of February, Presidents' Day); Tue Feb 16; Tue Feb 23: all right. No other holiday falls inside any counted range (Martin Luther King Day, Jan 18, is before the due date).
- **The working-day counts.** From delinquency on Jan 26, the five working days after are Jan 27, 28, 29, Feb 1, 2, first day Wed Feb 3 (`collections.md:69`). From the due date, Jan 26 – Feb 1, first day Tue Feb 2, which is what the design's "more than 5 working days after the due date" gives (`v5.4.2-37-design.md:28`). The notice mailed Wed Feb 3 plus five working days (Feb 4, 5, 8, 9, 10) names Wed Feb 10, a workday before a workday (`:70`). With overlap, a notice mailed Jan 26 reaches Feb 2 on its own count, so Feb 3 on the provisional start and Feb 2 on the design's (`:70`). The two start days now give different days, so a test can tell them apart; round 38's hidden coincidence is gone.
- **The freeze cases.** (b): Tuesday's high 31 °F is "did not exceed 32"; the 5:00 a.m. Wednesday forecast covers 6:00 a.m. Wed to 6:00 a.m. Thu, which is the crew's day; high 36 gives no emergency, low 24 gives one; the two readings are the rule's words and money's provisional call (`tac7-460.txt:28` – `32`; design line 46). (c): Wednesday's high 30 and Thursday's forecast high 28 are an emergency on Feb 11 under either reading.
- **The closed days.** Fri Feb 12 is barred (the day before a day with no staff), Mon Feb 15 is closed, Tue Feb 16 is a workday before a workday; 13 days from the Feb 3 notice (`:73`).
- **The medical hold.** Feb 2 is the last day of the provisional window and a day late on the design's; Feb 3 is late on both; 20 days from receipt on Feb 2 is Feb 3 – 22, first day Tue Feb 23, 20 days from the Feb 3 notice (`:74`, `:75`; `tac7-45.txt:327` – `332`).
- **Figures.** 15.00 + 32.80 + 27.20 = 75.00; 5% = 3.75; 78.75. January's gas cost $3.40 and the rates match `cast.md:147`, `:149`. SCN-0231's and SCN-0232's dates and sums are unchanged and right (Sep 13 a Monday; Jul 2 + 14 = Fri Jul 16, then Mon Jul 19, 17 days).
- **Built claims added by the fixes.** Only a late fee or penalty may cite a decision (`sql/tu.sql:57172` – `57190`). No condition in the fixed list means "paid" (`tu.sql:56381` – `56401`; `payment_pending` is a payment not yet cleared or applied). A visit to a cancelled order is refused (`tu.sql:57726` – `57730`). A cut-off visit cites a final or turn-off reading of that day, or a supervisor's no-evidence approval, else it is refused (`tu.sql:60270` – `60288`). The cross-references to findings 1 – 8 all point at the right finding.
- **`cast.md`.** §7's new rows (floor, debts, what stops each act, the notice lives) match the design's table (design lines 27 – 36: a previous occupant's debt and a bankruptcy are the two parts that bind a city; the seven debts of §7.45(4)(E) are seven). Rows BB-63 and GP-35 agree with the scenarios' Givens. The README row needs no change.

## Check 1: the round-38 findings

Fixed, and the handling is sound: Bluebonnet's deposit at the cut-off (BB-63 now holds none, the parenthesis at `:47` keeps SCN-0217's reading, and the question for Kyle at `:94` keeps the deposit clause); the $20.00 citing nothing (`:33`, finding 2); the $20.00's timing provisional with Kyle, with the Sep 10 – 13 case (`:36`, `:40`, `cast.md:178`); the start day and the overlap both Open with the protective outcome provisional (`:69`, `:70`, finding 6); the Spanish exemption marked as this stream's reading (`:56`, finding 5); forecast hours (`:63`); part payment (`:38`); the no-reading visit (`:93`); no condition for a paid-up customer (`:14`, finding 4); the wrong refusal reason in SCN-0231 (b) (`:35`); "no earlier than Jul 12" (`:54`); Gulf Plains' own row cited (`:10`, `:71`); notice life after a held cut-off (`:73`, `:74`); the notice of Jul 2 still counting (`:91`); the "Built" wording that overstated the core (`:8`); the default weather facts (`:13`); the smaller nits (the holiday never used, the inventory cites, D9-2, the tax line, the after-hours judgment, GP-35's dwelling and deposit, the top-up that cannot ground a cut-off).

Not fully fixed:
- The late-keyed payment case was added but mis-states what is built (should-fix 1).
- "Sent or delivered" is now named as Kyle's (`:12`), but every city count in the file still runs from the mailing day, the less protective of the two, with no "provisionally" on it (nit 1).
- The one-count rule for a notice's days was settled toward the shorter count, on a ground that holds for calendar days only (should-fix 4).
- "A notice mailed one day too late for the day it names" (my round-38 gap) is still not a case. Minor; the refusal is the design's and is exercised in SCN-0232 (b).
- "Each scenario stands alone" (`:15`) while SCN-0234's Given is "BB-63, as SCN-0232" (`:82`). Minor.

## Blocking

None.

## Should-fix

### S1. SCN-0234 (f): "the visit stands (built)" does not follow from the file's own mechanism, and the built check that does apply can refuse the visit

- `collections.md:92`: the payment is keyed at 10:05, the crew arrived at 10:00, and "the visit stands (built: it is judged by the decisions recorded by its arrival; a later decision is kept beside it, not refused)".
- `collections.md:14` says a payment produces **no** decision ("The core records no new decision") and instead "the open disconnect order is cancelled". So in (f) there is no later decision for the database to keep beside the visit; the reason given is the mechanism the common section says does not happen.
- What does happen at 10:05 under `:14` is the order's cancellation. That check is not judged as of the arrival: the visit's guard reads the order's status as it stands when the visit is recorded and refuses a cancelled order (`sql/tu.sql:57723` – `57730`, check F1b; contrast the decision checks just above it, which take `NEW.arrived_at`, `tu.sql:57688`, `:57708`). The field tool records the visit at its sync (`tu.sql:56867`, "at the sync").
- So (f) has two outcomes the scenario does not separate. If the visit is recorded before 10:05, it stands and completes the order, and the order can then not be cancelled. If it syncs after 10:05 and the order was cancelled by the payment, the record of a cut-off that physically happened is **refused**, and the gas is off with nothing in the database saying so.

Fix: state in (f) when the visit is recorded and whether the order was cancelled at 10:05; give both branches; drop "a later decision is kept beside it" or say it applies only where a blocking decision is recorded (it is not, for a payment). The second branch belongs in "What this family found" for money, beside finding 4: with no "paid" condition the only stop is the order's cancellation, and that stop is judged at the sync, not at the arrival, so it can refuse the record of a cut-off already made.

### S2. SCN-0233 (d): under the provisional readings the hold is asked before any notice exists, and the scenario does not say whether the Feb 3 notice is still mailed

- Provisionally the filing window is Jan 27 – Feb 2 (`:69`, `:74`) and the notice is mailed no earlier than Feb 3 (`:70`). So every in-time medical request now arrives **before** the notice. In round 38 the request (Mar 3) came after the notice (Feb 26).
- (d) says "no cut-off before Tue Feb 23; the notice is still good (20 of its 30 days)" (`:74`), which assumes the notice of Feb 3 went out the day after a hold was granted and a signed installment agreement was received. Nothing says so. `cast.md:177` gives what stops each act at Gulf Plains only as "the Texas row's list", and a kept plan means the ground for a cut-off never arose ("or a deferred payment plan ... has not been entered into within five working days", `tac7-45.txt:258` – `261`).
- If no notice is mailed while the hold and the plan stand, then after a broken plan the earliest cut-off is a new notice plus five working days, not Feb 23, and "20 of its 30 days" refers to a notice that was never sent.
- A consequence worth putting in the question for Kyle: on the chain reading the customer first learns the cut-off date, and reads the notice's sentence about health emergencies, after the window to file a physician's statement has closed. That bears on which reading he picks, and on whether the "protective" reading is protective here.

Fix: say in (d) whether a notice decision on Feb 3 is eligible with the hold and the plan in place, and date the broken-plan branch from that (give the day the plan breaks); add the window-closes-before-the-notice point to the Open item and to finding 6.

### S3. SCN-0233 (e): a signed installment agreement is received, and then ignored

- `:65`: in (e) "they" (the request, the statement **and the signed installment agreement**) are received on Wed Feb 3. `:75`: "too late on either count. The cut-off may go ahead under the rest of the rule."
- `:74` says of the same agreement in (d): "While the installment agreement is kept, it also stops a cut-off." `cast.md:177` lists "a plan kept" as a stop. So in (e) either Gulf Plains declines the agreement because the hold is refused (then say so, and say whether it may), or it accepts it and the kept plan stops the cut-off, which makes "may go ahead" wrong.
- The date matters under the text too: a plan entered on Feb 3 is outside "within five working days" on both counts, so whether a late plan stops a cut-off is itself a reading.

Fix: in (e) leave the agreement out of what is received, or say what becomes of it.

### S4. The count of a notice's days is "settled by rule, as the -37 design checks it", but the design does not check working days

- `:12`: a notice names a day no earlier than the mailing day plus its count, "mailed Tue Jan 26 with 5 working days, Tue Feb 2 or later ... *Settled by rule*, as the -37 design checks it".
- The design's check is in calendar days only, in either unit: "a wait that cannot have run (fewer calendar days passed than the count, in either unit). Counting working days exactly is the core's" (`v5.4.2-37-design.md:54`). Ryan's example at `:12` is in calendar days. Nothing in the design or the rulings fixes how working days are counted.
- Round 38's version counted the Texas notice the longer way (five full working days between) and called that the protective reading. The fix reversed it to the shorter count for a rule that binds Gulf Plains of its own force ("at least five working days prior to the stated date", `tac7-45.txt:262` – `263`), without marking the change. I read the text the same way as the scenario does now, and it is the ordinary reading; but it is a reading of law toward the earlier cut-off, and every Gulf Plains date after Feb 3 rests on it (Feb 10 rather than Feb 11).

Fix: keep the count, but say for Gulf Plains that it is this stream's reading of §7.45(4)(C), not something the design checks, and either add it to the Open items with the start day and the overlap or say why it needs no ruling.

### S5. SCN-0233 (c) only exists on the provisional forecast reading, and does not say so

- `:65`: (c) is "as (b)". In (b), on the rule's own words (the forecast's high, 36 °F) "the cut-off goes ahead on Feb 10" (`:72`). On that reading the gas is already off on Wednesday and nothing is left to bar on Thursday.
- `:73` then says "Feb 11 is an emergency on either reading", which is true of the weather but not of the scenario: on the high reading there is no Feb 11 decision.

Fix: open (c) with "on the provisional reading Feb 10 is blocked, as (b)"; or make Tuesday's forecast high 32 °F or lower in (c), so Feb 10 is an emergency on both readings and the closed-day chain (the brief's Presidents' Day case) does not depend on Kyle's answer about the forecast.

### S6. Only three of the four outcomes of SCN-0233's two open questions are given

- The start day and the overlap are two separate questions for Kyle (`:60`, `:69`, `:70`). The file gives: day-after start with a chain, Feb 10; day-after start with overlap, Feb 3; due-date start with overlap, Feb 2.
- Missing: due-date start with a chain (first five days Jan 26 – Feb 1, notice mailed Tue Feb 2, naming Tue Feb 9). If Kyle answers "from the due date" and "no overlap", the test has no expected date. The medical window pairs the same way and is given for both starts.

Fix: one clause at `:70`.

## Nits

- **N1.** `:12`: the mailing count for the two cities is the less protective of "sent or delivered" and is not labelled provisional; add the word, or a sentence that a delivery day cannot be known in these examples.
- **N2.** `:47`, `cast.md:282`: BB-63's deposit, posted Jan 15, 2026, falls due on its anniversary, Jan 15, 2027, and by `deposits.md` SCN-0007 (`deposits.md:24` – `26`) the next bill carries the credit: that is the bill of Jan 16, 2027, not "February 2027". Say January, or say why February (for example a bill past due on Jan 15).
- **N3.** `:91`: the Jul 2 notice "still counts in Bluebonnet's twelve-month refund route", but BB-63 now holds no deposit, so it counts toward nothing for this customer. Say "would count, were a deposit held".
- **N4.** `:38`: the three reasons after the provisional outcome (no floor, Texas's list does not name a penalty, the tariff's words) all argue for the other reading; label them as such. And "the tariff cuts off 'the amount due'" quotes words `cast.md:24` uses for the late penalty; the cut-off row says "unpaid at 1:00 p.m. on the 10th" (`cast.md:25`).
- **N5.** `:73`: the Presidents' Day case tests the holiday as a closed day, but not "the day before a holiday": Fri Feb 12 is barred by the Saturday whether or not Monday is a holiday, and the day before the holiday is a Sunday. A holiday in midweek would test that limb at Gulf Plains (Pecan Flat's Sep 10 tests it only for a weekend).
- **N6.** `:73`, `:74`: cutting off on Feb 16 or Feb 23 under a notice that named Feb 10 rests on Gulf Plains' invented 30-day notice life; the Texas text says only that the notice states "the date of termination" and is silent on a later day. Worth a word that this is the utility's own row, not the rule's.
- **N7.** `:72`: "with Wednesday's high above 32 °F and a mild forecast" on Feb 11 are facts the When of (b) does not give; put them there (Wednesday's forecast high of 36 is a prediction, not the stored high).
- **N8.** `cast.md:172`: Gulf Plains' weather cell says which forecast reading applies until Kyle answers; Pecan Flat's and Bluebonnet's ("the Texas freeze words as its own") do not, though both run the same words all year.
- **N9.** `scenarios/account-lifecycle.md:304` still calls the collections path "the collections family's, not yet written". Outside this round's files; a pointer to SCN-0232 – 0234 can go in with the next edit there.

## By the brief's four checks

1. **Round-38 findings.** All handled soundly except the late-keyed payment case (S1), and three partly (S4, N1, the two minor items listed above).
2. **SCN-0233 from scratch.** Every date, weekday, working-day count, notice life and figure is right. The readings of the start day and the overlap are fairly stated and the provisional ones protect the customer. Open: the medical hold now precedes the notice (S2); the installment agreement in (e) (S3); (c) depends on the provisional forecast reading (S5); one combination of the two questions is missing (S6); the working-day count of the notice itself (S4).
3. **What the fixes broke.** S1 (the common section's new "no decision on a payment" rule contradicts (f)'s reason); N2 and N3 (left over from removing BB-63's deposit). `cast.md` §7 and the three rows are consistent with the scenarios.
4. **Standing rules.** Built claims hold except S1. The "(-37)" claims hold except the "as the design checks it" at `:12` (S4). Law questions are Open with protective provisional outcomes, except the notice's working-day count (S4) and "sent or delivered" (N1). Invented facts are marked.

**Verdict: ready**, with should-fix 1 – 3 edited before the file is relied on (0 blocking, 6 should-fix, 9 nits).
