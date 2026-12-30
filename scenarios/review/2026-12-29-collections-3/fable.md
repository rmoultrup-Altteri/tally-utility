# Review: collections SCN-0231 – 0234, round 40 (Fable, 2026-12-29)

Reviewed at commit c4dc768 (fixes in 7f0d6e4, diffed against its parent): `scenarios/collections.md` (whole file), `scenarios/cast.md` §7 and rows PF-26, BB-63, GP-35, against round 39's three reports, the -37 design and its tests' term format (`tests/v5.4.2-37/make-schemas.py`, `terms-37.py`, `battery-37.sql`), the last definitions in `sql/tu.sql`, the Texas text and the DECISION-LOG.

**Verdict: not ready.** 0 blocking, 6 should-fix, 9 nits. Every date, weekday, count and sum is right, and nearly all of round 39 is fixed soundly. What remains is that three of the fixes state something as a term of a utility's cut-off row that the -37 row format cannot hold (should-fix 1 – 3), and three smaller slips (4 – 6). Each is a sentence or two; a check of the edits is enough, not another full round.

## What held up

- **Calendar (2027), recomputed.** Jan 5 Tue; Jan 25 Mon; Jan 26 Tue; Feb 2 Tue; Feb 3 Wed; Feb 9 Tue; Feb 10 Wed; Feb 11 Thu; Feb 12 Fri; Feb 15 Mon; Feb 16 Tue; Feb 22 Mon; Feb 23 Tue; May 20 Thu; Jun 1 Tue; Jun 2 – 10 as written; Jun 16 Wed; Jul 1 Thu; Jul 2 Fri; Jul 6 Tue; Jul 9 Fri; Jul 12 Mon; Jul 13 Tue; Jul 16 Fri; Jul 19 Mon; Sep 1 Wed; Sep 2 Thu; Sep 10 Fri; Sep 13 Mon.
- **The common section's notice-day count** (`collections.md:12`). Feb 3 + 5 working days (Feb 4, 5, 8, 9, 10) = Wed Feb 10. Ryan's example is as quoted (DECISION-LOG line 22: June 8, 10 days, June 18). The design does check calendar days only and leaves working days to the core (design R2). "Deposit in the United States mail" is the text's (`tac7-45.txt:261` – `262`).
- **Weather** (`:13`, `:64`). A 5:00 a.m. forecast for the 24 hours from 6:00 a.m. fits the design's "issued that day or the day before that covers the rule's hours".
- **SCN-0232 (e)** (`:57`). Jul 6 + 10 = Fri Jul 16, barred, so Mon Jul 19; on Jul 12 six calendar days have passed, fewer than 10, so an order or cut-off decision citing it is refused (design R2). This is round 38's missing "notice too late for the day it names" case.
- **SCN-0233 (a) – (e).** The fourth combination is right: the design's start with no overlap gives a notice mailed Tue Feb 2 naming Tue Feb 9 (`:71`). A Feb 3 notice naming Feb 9 has four working days and six calendar days, so the core refuses it and the database would not (`:71`). (a) now writes the order on Feb 10. (b) now gives Wednesday's stored high and Thursday's forecast. (c) is tied to (b)'s provisional reading; Feb 11 is an emergency on both readings (30 °F, forecast high 28); Feb 12 barred, Feb 15 closed, Feb 16 the first day, 13 days. (d): Feb 2 is inside the provisional window and a day late on the design's; the hold is Feb 3 – 22; no notice goes out while the plan is kept; a broken plan needs its own notice. (e) no longer carries an agreement; the cut-off on Feb 10 follows. The cost of keeping the notice apart (it arrives after the medical window closes) is stated in the scenario and in finding 6.
- **SCN-0234 (f)** (`:93`). The built check is as now stated: the order must be open when the visit is written (`sql/tu.sql:57726` – `57730`), so a completed order cannot be cancelled and a visit written after a cancellation is refused. The "later decision" clause is gone.
- **SCN-0231 (e).** Moved from a question for Kyle to the city's own setting, as round 39 asked; the Open item, the status line and finding 8 agree.
- **`cast.md` §7.** "What stops each act" is now by act and matches the platform dispute default (`disputes.md:7`: the late fee, the order and the cut-off, not notices) and Bluebonnet's own rule; weather for the cut-off only matches the design. Gulf Plains' two provisional readings are in the header and the Earliest-day cell.

## Check 1: round 39's findings

Fixed soundly: Opus S1, S2, S4 (but see should-fix 1), S5, N1 – N9; Fable S2, S3, S5, S6, N1, N3 – N8; Codex 1, 2, 3, 5, 6.

Not fully fixed:
- Opus S3 (Gulf Plains' row holding the two readings): the words are in, but the row format has no term for one of them (should-fix 2).
- Fable S1 (the late-keyed payment): both branches are given, but which one the core produces is asserted, and the race is not in the findings (should-fix 6).
- Fable S4 (the working-day count is a reading of law): now labelled as part of an open question, but not marked provisional or listed (nit 1).
- Fable N2 (when BB-63's deposit was credited): fixed in the scenario, not in the cast (should-fix 5).
- Codex 4 (the no-reading approval): "nothing captured" over-corrects (should-fix 4).
- Fable N9 (`account-lifecycle.md:304` pointing at "not yet written"): outside this round's files, still open.

## Blocking

None.

## Should-fix

### S1. Pecan Flat's new setting, "a late penalty alone grounds no cut-off", cannot be written in the cut-off row as designed, and (e) does not say what is recorded

- `cast.md:176` puts it in the row's "Debts that cannot ground it"; `collections.md:38` calls it Pecan Flat's rule, stated before go-live.
- In the -37 format that part is a list of codes from a fixed set of seven: a previous occupant's debt, merchandise, another service, a guarantor's, a rate error over six months, a faulty meter, an estimated bill (`tests/v5.4.2-37/make-schemas.py:58`). A code outside the list is refused (`terms-37.py:123`, "a debt that is not in the list"). There is no code for a late penalty, so a tester seeding Pecan Flat's or Bluebonnet's row as the cast states it is refused.
- (e) then says only "the order is cancelled" (`:38`). But this is not the paid-up customer of the common section (`:14`): $6.43 is still owed, and a fixed condition does fit it, "the debt the act rests on cannot drive it … a carve-out" (`sql/tu.sql:56400`, `non_disconnectable_debt`). So the natural record is a cut-off decision on Jun 10 that is **blocked** naming that condition, with the order left open or cancelled; the scenario gives neither the decision nor who cancels the order and why.
- The cities' "What stops each act" cell (`cast.md:177`) does not list an excluded debt among what stops an order or a cut-off, though the Texas row does (`battery-37.sql:492`).

Fix: say in (e) what is recorded on Jun 10 (a blocked decision naming the excluded-debt condition, or no decision and a cancelled order, and which); add the excluded debt to the cities' stops in `cast.md:177`; and add a finding for money that a utility's own excluded debt has no code in the row (or state the setting somewhere the design can hold it, and say where).

### S2. Gulf Plains' row is said to "state" both provisional readings, but the row format has a term for neither as worded, and none at all for "no notice until the five days have run"

- `cast.md:165`, `:170`, `collections.md:64` and finding 6 (`:107`) say Gulf Plains' own row states that the five working days start the day after the due date and that no notice is mailed until they have run.
- The row's earliest-day term is a count of days after the due date and a unit, nothing else (`make-schemas.py:44`; the Texas row is `{"kind": "after_due", "count": 5, "unit": "working_days"}`, `battery-37.sql:486`). A later start can only be written as a count of 6 from the due date. Whether the notice may run beside those days is not a term anywhere: a notice step has a wait, channels, languages, contents and a life (`make-schemas.py:36` – `40`). The medical window has the same limit ("from" is the due date or the cut-off date, `make-schemas.py:56`), so the provisional window is 6 working days from the due date.
- So a tester cannot seed "no overlap" in Gulf Plains' row; only the core can apply it, and the row the Feb 10 decision cites (`:72`) would not show why the notice waited until Feb 3.

Fix: say how each reading is held: the start day as a count of 6 in Gulf Plains' row (earliest day and medical window), the no-overlap reading by the core, with no term in the row; add to finding 6 that the row has no term for it, so that if Kyle answers "no overlap" money has a term to add.

### S3. SCN-0233 (d): "no notice is mailed on Feb 3" has no stop behind it in the row Gulf Plains cites

- `:75` rests the missing notice on the text (a plan entered within the five working days, so the ground never arose). `cast.md:177` gives Gulf Plains' stops as "the Texas row's list".
- In that list a notice is stopped only by a bankruptcy; a payment arrangement and a medical hold stop the order and the cut-off, not the notice (`battery-37.sql:492`). On the row as cited, a notice decision on Feb 3 is eligible; the scenario says none is mailed and does not say what is recorded (no decision at all, or a blocked one naming the plan, which the row does not list for a notice).
- It also holds only on the provisional count. On the design's count (Jan 26 – Feb 1) the plan of Feb 2 was entered a day late, and whether a notice may then go out is not said (the kept plan still stops the order and the cut-off).

Fix: in (d) say what the record shows on Feb 3 and on which count; and either add "a plan kept" to what stops a notice in Gulf Plains' own row (stricter, so allowed) in `cast.md:177`, or say the core makes no notice decision because the ground is absent.

### S4. SCN-0234 (g): "with that approval and nothing captured, it is admitted" is refused as built

- `:94`. An executed visit must record the meter serial and service point captured on site, whatever approvals it has (`sql/tu.sql:57772` – `57776`, check F2e). "Nothing captured" reads as none of these.
- What the supervisor's approval excuses is the absence of evidence references (photographs) and of the reading (`tu.sql:57806` – `57811`; `:60284` – `60288`). Codex's round-39 finding asked for exactly this distinction.

Fix: "with that approval, no photograph or other evidence attached, and the serial and service point still captured, it is admitted".

### S5. BB-63's deposit: the scenario and the cast now give different months

- `collections.md:47`: credited "from Jan 16, 2027 … used up by its March bill". `cast.md:282`: "credited to its bills in February 2027 by route (a)". The fix changed one and not the other.

Fix: make `cast.md:282` say what the scenario says.

### S6. SCN-0234 (f): "the crew's record goes first" is asserted, not explained, and the race is still not in the findings

- `:93` gives both branches correctly, then picks one with "the crew's record goes first". Nothing says what makes that so. The common section says a clearing payment cancels the open order (`:14`), with no exception for an order a crew is already working; a field tool that syncs after 10:05 would then have its visit refused, and the gas is off with no record.
- Round 39 (my S1, Opus S5) asked for this to go to money. Finding 3 (`:104`) covers a cut-off made in error; finding 4 (`:105`) says only the order's cancellation stops a cut-off. Neither says that the cancellation is judged when the visit is written, not at the crew's arrival, so it can refuse the record of a cut-off already made.

Fix: say whether "goes first" is this example's fact or a rule for the core (for instance: an order is not cancelled while a crew is out on it, or a refused visit is recorded another way), and add the sentence to finding 4.

## Nits

- **N1.** `:12`: "Whether the mailing day is itself one of the five working days is part of that same question; the count here makes it one." The sentence before says the Texas text settles sending against delivery for Gulf Plains, so "that same question" has no owner; the count chosen is the earlier cut-off (Feb 10, not Feb 11) and carries no "provisionally"; and it is not in SCN-0233's Open line (`:61`) or finding 8 (`:109`). I read the text as the scenario does; mark it as this stream's reading and list it, or say it needs no ruling.
- **N2.** `:10` still says "Gulf Plains' own row restates the Texas row" with no word on the two stricter points that `:64`, `cast.md:165` and finding 6 now carry.
- **N3.** `:12` says both cities' rows count from the mailing; `cast.md:169` says "mailed" for Pecan Flat only. Add the word to Bluebonnet's cell.
- **N4.** `cast.md:177` lists "a late fee" under what stops each act of the cut-off rule. The row's acts are the notice, the order and the cut-off (`make-schemas.py:21`); what stops a late fee belongs to the late-fee and dispute rules. Keep it, but say it is not a term of this row.
- **N5.** `:49`, `:57`, SCN-0232 (e): "the notice decision is late, and the notice is mailed Tue Jul 6 naming Mon Jul 12" reads as something the core would do. The core names a day the rule allows (`:36`), so say this is a wrongly named day, written to test that the database refuses the decision.
- **N6.** `:75`, SCN-0233 (d): "if the plan breaks before Feb 22" gives no installment date. With 10 days' grace an installment would have to fall due by Feb 12, and the earliest cut-off after a break (the new notice plus five working days, and not inside the hold) is not worked out. One example date would let a test assert it.
- **N7.** `:94`, SCN-0234 (g): a visit with a photograph and no reading is not merely "not yet written": as built it cannot be recorded at all (the approval is refused because evidence exists, `tu.sql:57779` – `57783`; without the approval the missing reading refuses it, `tu.sql:60284` – `60288`). That is a finding for money, not only a later scenario.
- **N8.** `:47`: Jan 16, 2027 is a Saturday. If Bluebonnet issues no bills on a Saturday, say the bill of Mon Jan 18; otherwise leave it.
- **N9.** `:15` "Each scenario stands alone", while SCN-0234's Given is "BB-63, as SCN-0232" (`:83`). Unchanged from round 39.

## By the brief's three checks

1. **Round 39's findings.** Fixed or soundly handled, except: Opus S3 (S2 here), Fable S1 (S6), Fable S4 (N1), Fable N2 (S5), Codex 4 (S4); Fable N9 is outside these files.
2. **What the fixes broke.** S1 (the penalty-alone setting has no code, and (e) lost its recorded outcome when it stopped being provisional); S3 (the new "no notice" in (d) against the Texas row's stops); S4; S5. `cast.md` §7 is otherwise consistent with the scenarios.
3. **New or changed dates, counts and claims.** All dates, weekdays, working-day and calendar-day counts and sums are right in SCN-0232 (e), SCN-0233 (a) – (e), SCN-0234 (f), (g), the notice-day count and the weather reading. The claims that fail are the ones in S1 – S4 and S6.

**Verdict: not ready** (0 blocking, 6 should-fix, 9 nits).
