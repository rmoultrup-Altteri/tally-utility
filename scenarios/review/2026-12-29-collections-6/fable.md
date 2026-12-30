# Review: collections SCN-0231 – 0234, round 43, confirmation (Fable, 2026-12-29)

Reviewed at commit 62b040c (fixes in 62b11e8, diffed against its parent 3660734): the six changed lines of `scenarios/collections.md` (`:13`, `:38`, `:49`, `:61`, `:75`, `:111`) and `scenarios/cast.md:177`, against round 42's three reports (`scenarios/review/2026-12-29-collections-5/`), the last definitions in `sql/tu.sql` (`enforce_communication` `:59563`, `collections_act_check` `:56583`, `enforce_collections_decision` `:56668`, `enforce_enrollment_event` `:58501`; each defined once), the -37 design (`application/collections-rules-build-2026-12-23/v5.4.2-37-design.md:57`, `:70`), `tests/v5.4.2-37/battery-37.sql` (`:489`, `:504` – `505`) and the source inventory (`:62`, `:116`). Source review only; no battery was run.

**Verdict: ready.** 0 blocking, 0 should-fix, 4 nits. Every round-42 finding is fixed or soundly handled, and the fixes broke nothing. The nits are wording; none changes an outcome or a date.

## Blocking

None.

## Should-fix

None.

## Nits

- **N1. `collections.md:13`, the new forecast sentence: "a later forecast replaces an earlier one".** Three small points, one sentence would cover them.
  - "Replaces" can be read as storage. In the design both forecasts stay stored, each under its own issue time, and only a correction supersedes (design `:57`); what is meant is that the core reads the later one. Say "the core reads the latest issued; the earlier stays stored".
  - The design also admits a forecast "issued that day or the day before" (design `:70`). With 48-hour forecasts, yesterday's now covers today, so a morning with no new forecast is no longer unevaluable: the core reads yesterday's. The sentence covers only "where two forecasts cover a cut-off day"; add "where only the day before's covers it, the core reads that".
  - The choice is marked *settled by rule*. It is the natural reading of "is predicted" (the current prediction), and round 42 (Opus S3) proposed it, so I accept it as handled. But it is the less protective of the two possible rules when the morning's forecast is milder than the day before's and the day before's high did not exceed 32 °F, and no case here exercises that side: in SCN-0233 (b) Wednesday's 45 °F high ends the emergency on Feb 11 whichever forecast is read (`:73`), and in (c) the morning's forecast is the colder one (`:74`). Nothing to change in the outcomes; if Ryan wants it visible, one clause in finding 8's "not asked yet" list (`:109`) would record it.
- **N2. `collections.md:75`: "the breach is recorded Mon Feb 22, the first day after them that the office is open".** The built claim beside it is right (a move out of active takes effect the day it is recorded, never earlier, `sql/tu.sql:58582` – `58590`). But `account-lifecycle.md:412` (SCN-0223 (b2)) has the core itself record a break on the first day after the grace, a Saturday ("on Sat Jul 17 or after"), so the reader may ask why the core waits for the office here. The dates do not depend on it: recorded Sun Feb 21, the provisional reading still gives Feb 23 / Mar 2 (the hold runs through Feb 22), and the other reading still gives a mailing on Mon Feb 22 naming Mar 1. Either say who records it ("a clerk records it on Mon Feb 22") or "on Sun Feb 21 or after; here Mon Feb 22".
- **N3. `cast.md:177` and `collections.md:112` describe the -37 city law row in two ways.** The cast: "carries only the bankruptcy and the previous occupant's debt: `collections.md` finding 11". Finding 11: "the -37 design's city law row carries only a bankruptcy". Both are true of what they mean (the row's stops name only a bankruptcy, `battery-37.sql:505`; its debts name the previous occupant's, `:504`), but the pointer lands on a sentence that seems to disagree. In finding 11 say "the city law row's stops carry only a bankruptcy", or in the cast say "does not carry the senior's date".
- **N4. `collections.md:12`: round 42's Opus N4 was not taken up** (a clause that for calendar days the counting convention and the ordinary reading always agree). The sentence is already scoped to Texas's working-day words, and Ryan's example and the design's calendar check are cited just before it, so it reads soundly as is. Optional.

## Check 1: round 42's findings

| Round-42 finding | Now |
|---|---|
| SCN-0232 (e): the hand-keyed notice had no decision to cite (Codex 1, Fable S1, Opus S1) | **Fixed** (`:49`). See Check 2 for the guard. |
| The plan's break day given two ways; "broke before Feb 22" (Codex 2, Fable N2, Opus S2) | **Fixed** (`:75`): one day, Mon Feb 22, with its reason and the built rule; "broke before Feb 22" is gone. N2 on who records it. |
| The other reading's dates not given (Fable N1, Opus S2) | **Fixed** (`:75`): the hold ends with the plan on Feb 22, the notice mailed that day names Mon Mar 1; beside the provisional Feb 23 / Tue Mar 2. |
| Two forecasts cover Feb 11 (Opus S3) | **Soundly handled** (`:13`): the core reads the one issued that morning. N1 on wording. |
| The cast's "the rest are the city's own" took in the previous occupant's debt; no pointer to finding 11 (Codex 3, Fable N4, Opus N1) | **Fixed** (`cast.md:177`). N3 on the pointer's wording. |
| SCN-0233's Open line lacked the plan-or-hold-stops-the-notice question (Fable N5, Opus N3) | **Fixed** (`:61`); it now matches finding 8 (`:109`). |
| SCN-0231 (e) did not say its test waits (Fable N6, Opus N2) | **Fixed** (`:38`: "a test of (e) waits on finding 9"). |
| Finding 10's "the rule in force when the cut-off comes" could be read as the named day meeting the later rule (Fable N3) | **Soundly handled** (`:111`): the example "(as SCN-0232 (b): 10 days when mailed, 14 by Jul 19)" fixes the meaning to the days run by the cut-off, which agrees with (b) at `:54`. |
| Calendar days always agree (Opus N4) | Not taken up; sound as is (N4). |

## Check 2: what the fixes touched

**SCN-0232 (e) against the built notice guard: admitted as written.** The premise is now: the Jul 2 notice decision is recorded, eligible, "in date through July", nothing mailed Jul 2; a clerk keys a notice on Tue Jul 6 citing it.
- A cut-off notice must name its bill, its service and a collections decision (`sql/tu.sql:59692` – `59697`): it does.
- The decision must decide a notice, be eligible, and not be replaced by a decision recorded by the mailing (`:56601` – `56617`): a Jul 2 eligible notice decision with no successor passes.
- The mailing day must fall inside the decision's window, from its evaluation day to its last day (`:56631` – `56635`). "In date through July" is exactly the fact this needs, and an eligible notice decision may carry a last day after its own day (only a cut-off decision is held to one day, `:56752`, `:56774`). Jul 6 passes.
- The decision must not be recorded after the mailing (`:59704` – `59709`): Jul 2 is before Jul 6. The scenario's "(built: a notice cites a decision recorded before its mailing)" matches.
- So the Jul 6 notice exists, and the Then at `:57` now tests the refusal it means to test (-37: fewer calendar days passed than the rule's 10). Jul 6 + 10 = Fri Jul 16, barred, so Mon Jul 19; a new notice mailed Mon Jul 12 names Thu Jul 22 (a workday before Fri Jul 23): all right. The Jul 2 decision, still in date, can serve that new notice too. Finding 10 (`:111`) stands.

**SCN-0233 (b): consistent.** Feb 10 is read with Tuesday's 31 °F high and Wednesday's 5:00 a.m. forecast (the only one issued that morning; `:66`, `:72` – `73`). On Thu Feb 11 the core reads Thursday's forecast under the new sentence, and "a mild forecast" at `:73` is now unambiguous; the outcome was already safe, since Wednesday's stored 45 °F high exceeds 32 °F and no emergency exists whatever is forecast. (c) is where the new sentence does its work: on the high reading Wednesday's forecast (high 36 °F) would show no freeze on Feb 11 and Thursday's (high 28 °F) does; reading the morning's makes "an emergency on either reading" true (`:74`). Feb 12 barred, Feb 15 closed, Tue Feb 16, 13 of the notice's 30 days: unchanged and right.

**SCN-0233 (d): all right.**
- Weekdays (2027): Wed Feb 10, Sat Feb 20, Mon Feb 22, Tue Feb 23, Mon Mar 1, Tue Mar 2.
- "Built: a plan's end takes effect on the day it is recorded" matches `sql/tu.sql:58582` – `58590` (a move out of active is dated today, never later, never earlier unless a load). The missed installment (due Feb 10) fell due after the plan was recorded (Feb 2) and before the breach (Feb 22), as the breach check asks (`:58604` – `58618`).
- Provisional reading: the hold runs Feb 3 – 22 whatever happens to the plan, which is the design's term (`battery-37.sql:489`, "hold_stands"; source inventory `:116`); notice Tue Feb 23, counting Feb 23, 24, 25, 26 and Mar 1, names Tue Mar 2, a staffed day before a staffed day.
- Other reading (Kyle's earlier answer that a hold lasts exactly as long as its agreement, source inventory `:62`): the plan ends on Feb 22, so neither it nor the hold stands that day; a notice mailed Feb 22 counts Feb 22 – 26 and names Mon Mar 1. Right. The two readings now give different dates in the example (Mar 2 against Mar 1), which is what round 42 asked for.
- The status line (`:61`) lists both of money's questions and the new one; finding 8 (`:109`) agrees.

**The common section's weather bullet (`:13`):** agrees with the design, which admits either forecast and leaves the choice to the core (design `:70`); no scenario contradicts it (SCN-0233 (a) cites "Wednesday's 5:00 a.m. forecast", `:72`; SCN-0234 has no conflicting forecasts, `:89` – `90`). N1 on wording.

**`cast.md:177`, the stops cell:** "A bankruptcy, the senior's date and the previous occupant's debt bind; the rest are the city's own" now agrees with the cell above (`cast.md:176`, the previous occupant's debt "binding") and with the -37 city law row (`battery-37.sql:504` – `505`: debts name the previous occupant's, stops name a bankruptcy only). The parenthesis is accurate. The Bluebonnet ("the same") and Gulf Plains cells are untouched and still consistent. N3 on the pointer.

**SCN-0231 (e) (`:38`) and finding 10 (`:111`):** the added clauses change no outcome and agree with findings 9 and 10 and with SCN-0232 (b).

## Verdict: ready

0 blocking, 0 should-fix, 4 nits (wording only; none needs another round).
