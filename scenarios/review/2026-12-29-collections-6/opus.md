# Review, round 43 (confirmation): collections SCN-0231 – 0234 (Opus, 2026-12-29)

Reviewed commit 62b11e8 against its parent 3660734: `scenarios/collections.md` (`:13`, `:38`, `:49`, `:61`, `:75`, `:111`) and `scenarios/cast.md:177`. Checked against round 42's three reports (`scenarios/review/2026-12-29-collections-5/`), the last definitions in `sql/tu.sql` (`enforce_communication` `:59563`, its disconnection-notice check `:59691–59716`; `collections_act_check` `:56583`, its window check A6 `:56629–56633`; `enforce_enrollment_event` `:58501`, S5a `:58582–58590`), the -37 design (`application/collections-rules-build-2026-12-23/v5.4.2-37-design.md` lines 33, 34, 70), `tests/v5.4.2-37/battery-37.sql:495–507` (the city law row), and `account-lifecycle.md` SCN-0223 (b2) (`:412`). Source review only; nothing was run.

---

## 1. Round 42's findings: how each was handled

| Round-42 finding | Now |
|---|---|
| SCN-0232 (e): the hand-keyed notice had no decision to cite (Opus S1, Fable S1, Codex 1) | **Fixed.** `:49`: the Jul 2 notice decision is recorded, eligible and in date through July; nothing is mailed; on Jul 6 the clerk's notice cites it. As built this is admissible: a disconnection notice must name its decision (`tu.sql:59693–59697`), the decision must be eligible, live and dated to cover the mailing day (`collections_act_check`, A3/A4/A6, `:56606–56633`), and recorded no later than the mailing (`:59705–59709`). "In date through July" is A6's window (`valid_until`), stated plainly. The Then (`:57`) now tests a notice that can exist. |
| SCN-0233 (d): the plan's break day given two ways; the D9-2 reading had no dates (Opus S2, Fable N1/N2, Codex 2) | **Fixed.** `:75`: recorded Mon Feb 22, "the first day after them that the office is open", with the built reason that a move out of active takes effect the day it is recorded (`tu.sql:58582–58590`, S5a: never earlier unless a load). "Broke before Feb 22" is gone. The other reading is worked: the hold ends with the plan on Feb 22, a notice mailed that day names Mon Mar 1 (Feb 22, 23, 24, 25, 26 counted; Mar 1 is a Monday before a staffed Tuesday). Provisional Feb 23 / Mar 2 unchanged and right. See nit N2 on two small wording points. |
| Two forecasts covering Feb 11 (Opus S3) | **Fixed.** `:13`: where two forecasts cover a cut-off day the core reads the one issued that morning, the latest. Within the design (line 70: "a forecast issued that day or the day before that covers the rule's hours"), and a reasonable bookkeeping rule (the prediction in force at the cut-off is the newest). SCN-0233 (a) (`:72`, Wednesday's 5:00 a.m. forecast for Feb 10), (b) (`:73`, Thursday's mild forecast for Feb 11) and (c) (`:74`) all agree with it; SCN-0234 has no day with two disagreeing forecasts. See nit N3. |
| `cast.md:177`: "the rest are the city's own" took in the previous occupant's debt (Opus N1, Fable N4, Codex 3) | **Fixed.** Now "a bankruptcy, the senior's date and the previous occupant's debt bind", with a pointer to finding 11. The parenthetical "the -37 city law row carries only the bankruptcy and the previous occupant's debt" matches `battery-37.sql:504–505` (`debts: previous_occupant`, `stops: bankruptcy_stay` for each act) and design lines 33–34. See nit N4. |
| SCN-0231 (e) did not say its test waits on finding 9 (Opus N2, Fable N6) | **Fixed** (`:38`: "a test of (e) waits on finding 9"). |
| SCN-0233's Open line lacked the plan-or-hold-stops-the-notice question (Opus N3, Fable N5) | **Fixed** (`:61`), and it now matches finding 8 (`:109`). |
| Finding 10's "the rule in force when the cut-off comes" loose (Fable N3) | **Soundly handled.** `:111` adds "(as SCN-0232 (b): 10 days when mailed, 14 by Jul 19)", which shows the later rule is met by days passed, not by the named day; consistent with SCN-0232 (b) (`:54`). |
| Counting paragraph: for calendar days the two readings always agree (Opus N4) | Not taken. Still only a nit (N5); optional. |

## 2. What the fixes touched: nothing broken

- **SCN-0232 (e) against the built notice guard:** admissible as described (above). The (e) outcome (`:57`: Jul 6 + 10 = Jul 16, so an order or cut-off decision on Jul 12 is refused under -37; the stream's settled rule refuses the short notice for good; a new notice mailed Mon Jul 12 names Thu Jul 22) is unchanged and still right.
- **SCN-0233 (b) and (d):** dates rechecked. 2027: Wed Feb 10, Sat Feb 20, Mon Feb 22, Tue Feb 23, Mon Mar 1, Tue Mar 2. The installment due Feb 10 falls on or after the plan's recording (Feb 2) and before the Feb 22 breach (`tu.sql:58610–58618`). The hold Feb 3 – 22 includes Feb 22, so on the provisional reading Feb 23 is the first mailing day.
- **The weather bullet:** consistent with every scenario that reads a forecast (above).
- **`cast.md` §7's stops cell:** consistent with `cast.md:176` and with finding 11 in substance (N4 on wording).

---

## Blocking

None.

## Should-fix

None.

## Nits

- **N1. `collections.md:49`, SCN-0232 (e): the clerk's notice does not say it is in both languages.** Bluebonnet's rule asks English and Spanish (`:47`), and (d) refuses a notice with no Spanish sending (`:56`). If the hand-keyed notice is one sending, a test of (e) is refused for (d)'s reason, not the short wait, and the -37 comparison at `:57` ("would let the Jul 6 notice serve from Jul 16 on") is not true of it. Add "in both languages (two sendings)".
- **N2. `collections.md:75`, SCN-0233 (d): two small wording points.** (i) "the first day after them that the office is open" reads as a rule that a breach is recorded only on an open day; SCN-0223 (b2), also Gulf Plains, has the core record a break "on Sat Jul 17 or after" (`account-lifecycle.md:412`). Saying "keyed here on Mon Feb 22, the first staffed day" keeps it a fact of the example. (The dates would not change: a breach recorded Sun Feb 21 still gives a Mon Feb 22 mailing and Mon Mar 1 on D9-2's reading, and Feb 23 / Mar 2 provisionally.) (ii) "the hold ends with the plan on Feb 22, and a notice mailed that day" relies on the hold no longer standing on Feb 22 once the breach is recorded, whereas the provisional hold "Feb 3 – 22" includes that day. A clause such as "so, once the breach is recorded that morning, nothing stops a notice decision later the same day" makes the one-day difference unmistakable.
- **N3. `collections.md:13`, weather bullet: "the one issued that morning, the latest".** The two coincide only for a decision recorded after 5:00 a.m.; a decision recorded earlier (an overnight run) would have only the day before's forecast. "The latest issued before the decision" says the rule without depending on when the core runs. No scenario here is affected.
- **N4. `collections.md:112`, finding 11, against `cast.md:177`.** Finding 11 says "the -37 design's city law row carries only a bankruptcy"; the cast's new parenthetical says the row "carries only the bankruptcy and the previous occupant's debt". Both are right (one speaks of stops, the other of stops and debts), but side by side they read as a contradiction. Say in finding 11 "lets only a bankruptcy stop an act".
- **N5. `collections.md:12` (carried from round 42, optional).** "(for calendar days the two readings always agree)" would stop a reader wondering whether SCN-0231 and 0232 depend on the counting choice.

---

## Verdict: **ready**

Every round-42 finding is fixed or soundly handled, and the fixes break nothing: SCN-0232 (e)'s hand-keyed notice is now one the built guard admits, SCN-0233 (d) gives the break day once with both readings' dates, the weather bullet settles which forecast is read and agrees with (a) – (c), and the cast's stops cell matches the -37 city row. The five nits are wording and can ride with the next edit.

Counts: blocking 0, should-fix 0, nits 5.
