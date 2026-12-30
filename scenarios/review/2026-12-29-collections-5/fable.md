# Review: collections SCN-0231 – 0234, round 42, confirmation (Fable, 2026-12-29)

Reviewed at commit 3660734 (fixes in 7938ab0, diffed against its parent 8cc135b): the changed lines of `scenarios/collections.md`, `scenarios/cast.md` §7 and `scenarios/account-lifecycle.md:306`, against round 41's three reports, the last definitions in `sql/tu.sql` (`enforce_communication` `:59563`, `enforce_enrollment_event` `:58501`, `enforce_field_visit` `:57652`, `enforce_visit_notice_and_read` `:60220`; each is defined once), the -37 design, `tests/v5.4.2-37/battery-37.sql`, the Texas text and the DECISION-LOG entry of 2026-12-29. Source review only; no battery was run.

**Verdict: not ready**, by one clause. 0 blocking, 1 should-fix, 6 nits. Every round-41 finding but one is fixed soundly, the new dates in SCN-0233 (d) are all right, and findings 10 – 12 match the schema, the design and the tests. The one thing left is that the fix to SCN-0232 (e) went the wrong way: it now says the hand-keyed notice has no notice decision behind it, and the database as built refuses such a notice. Checking that one edit is enough; no further full round is needed.

## Blocking

None.

## Should-fix

### S1. SCN-0232 (e): a hand-keyed notice with no notice decision cannot be recorded as built, so the case no longer has a notice to judge

- `collections.md:49` (new this round): "(e) instead of the Jul 2 notice (the core's notice decision was never made, and nothing went out on Jul 2), a clerk keys a notice by hand, mailed Tue Jul 6 and naming Mon Jul 12."
- As built, every cut-off notice that is not a load from the old system must name its bill, its service and a collections decision (`sql/tu.sql:59692` – `59697`, "a disconnection notice names its bill, the service it threatens and its collections decision"), and that decision must be an eligible notice decision recorded no later than the mailing (`:59704` – `59709`, "the notice was mailed …, before its decision … was recorded"). The file's own common section says the same (`collections.md:8`: "A notice is a recorded sending … citing its decision").
- So with no notice decision made, the clerk's Jul 6 notice is refused when keyed, and nothing exists for a Jul 12 decision to cite. The outcome at `:57` ("an order or cut-off decision on Jul 12 citing a notice of Jul 6 is refused (-37: fewer calendar days have passed than the rule's 10)") tests a record that cannot be there; a test would fail one step earlier, on a different refusal.
- Round 41 asked for the opposite (Fable S2, Opus S5: say the Jul 2 mailing did not happen and that the clerk's sending cites Jul 2's notice decision). The fix removed the second notice, which was the point, but removed the decision with it.

Fix: keep the notice decision. For example: "(e) the notice decision of Jul 2 is made, but nothing is mailed that day; on Tue Jul 6 a clerk keys the notice by hand, citing that decision, mailed Jul 6 and naming Mon Jul 12." (A decision made on Jul 6 itself works equally.) The rest of (e) and finding 10 then stand as written.

## Nits

- **N1. `collections.md:75`: the other reading of the broken plan now differs by one day only, and the text does not give it.** The breach is recorded Mon Feb 22, which is also the hold's last day. On Kyle's earlier answer (the hold lasts as long as its agreement) the hold ends with the breach on Feb 22, the notice goes out that day and names **Mon Mar 1** (Feb 22, 23, 24, 25, 26 counted); on the provisional reading, Feb 23 and Mar 2. Say the other reading's two dates, so the open question shows in the example. (An installment due a few days earlier would separate the readings further, but the dates given are sound.)
- **N2. `collections.md:75`: "the breach is recorded Mon Feb 22" and "Because the plan broke before Feb 22".** The grace ends Sat Feb 20, so the plan is broken from Sun Feb 21. `account-lifecycle.md` SCN-0223 (b2) has the core record a break on the first day after the grace, a Saturday ("on Sat Jul 17 or after"). Either say why it is recorded on the Monday here (or "Sun Feb 21 or after; here Mon Feb 22"), and make "broke before Feb 22" read "broke inside the hold". The database admits either day (the missed installment fell due before the breach and after the plan was recorded, `sql/tu.sql:58610` – `58618`; nothing checks the grace).
- **N3. `collections.md:111`, finding 10's new sentence: "a notice must meet its rule when mailed and the rule in force when the cut-off comes".** The second half can be read as "the day it names must satisfy the later rule", which SCN-0232 (b) contradicts (the notice named Jul 12, 10 days ahead; the rule becomes 14; no new notice is needed, `:54`). Ryan's ruling tests the days passed by the cut-off, not the named day (`application/DECISION-LOG.md:22`). Say: "its named day must meet the rule in force when it is mailed, and by the cut-off the wait of the rule then in force must have run since the mailing".
- **N4. `cast.md:177` was not changed for round 41's Fable S3 / Opus S3.** Finding 11 (`collections.md:112`) now carries the point soundly, with its reason for stopping the notice too (before the later due date the bill is not past due). But the cell still says "A bankruptcy and the senior's date bind; the rest are the city's own" with no pointer to finding 11, and "the rest" still takes in "a debt that cannot ground it", of which a previous occupant's is binding by the cell above (`cast.md:176`). Add "(the city law row does not carry the senior's date yet, `collections.md` finding 11)" and except the previous occupant's debt.
- **N5. `collections.md:61`: SCN-0233's Open (Kyle) line does not list the question finding 8 now asks** (whether a plan or a medical hold entered within the five working days stops the notice itself, `:109`), though (d)'s Feb 3 outcome and the new Feb 23 mailing both rest on it. Add it to the status line.
- **N6. `collections.md:38`: round 41's Opus S4 was answered in the cast only** (`cast.md:176` now says the penalty-alone debt has no code in the -37 row). SCN-0231 (e) still asserts the blocked decision without saying a test of it waits on finding 9. The design leaves "which debts are carved out" to the core (design, "Left to the core"), so the outcome is defensible as written; one clause ("until finding 9 is answered the core has no record to read this from") would close it.

## Check 1: round 41's findings

| Round-41 finding | Now |
|---|---|
| Forecast still 24 hours in SCN-0233 (Fable S1, Opus S1, Codex 1) | Fixed: `:64` points to the common section's 48 hours; `:66` no longer says "for the next 24 hours". Codex's qualifier is in (`:13`: "any hour from 6:00 a.m. that day, when a crew may act"). The design accepts a forecast "issued that day or the day before that covers the rule's hours", so 48 hours serve. |
| Jul 2 notice not said to be unsent (Fable S2, Opus S5) | Second notice removed, but the decision went with it: **S1 above**. |
| Senior's later due date said to bind a city (Fable S3, Opus S3) | Soundly handled by finding 11; the cast cell unchanged (N4). |
| Broken plan's notice "mailed then" inside the hold (Opus S2; Fable N3) | Fixed and dated (`:66`, `:75`). |
| SCN-0231 (e) rests on a rule the row cannot hold (Opus S4) | Cast noted; scenario unchanged (N6). |
| `account-lifecycle.md:306` range (Fable N1) | Fixed ("SCN-0232 and 0234"). |
| "mailed" in Bluebonnet's notice cell (Fable N2, Opus N1) | Fixed (`cast.md:169`, both cities). |
| Visit with evidence but no reading is a built gap (Fable N4, Opus N5, Codex 2) | Fixed: finding 12. |
| Penalty-alone debt has no code (Fable N5) | Fixed (`cast.md:176`). |
| Plan/hold stopping the notice not asked of Kyle (Fable N6) | Fixed in finding 8; not in the status line (N5). |
| Which 24 hours recorded nowhere (Fable N7) | Fixed: finding 8's last sentence. |
| Finding 10 beside Ryan's ruling (Fable N8) | Fixed, wording loose (N3). |
| Both conditions on Feb 3 (Opus N2) | Fixed: both recorded, the plan governing (`:75`). |
| Jul 16 barred, so Jul 19 (Opus N3) | Fixed (`:57`). |
| Counting convention overstated (Opus N4) | Fixed (`:12`: agrees when the mailing day is a working day; later, more protective, otherwise). |
| "five working days" in the cast's lead (Opus N6) | Fixed (`cast.md:165`). |

## Check 2: what the fixes broke

Only S1. The other edits are consistent with the rest of the file: the 48-hour forecasts leave (b) and (c) unchanged (Thursday's decision reads Thursday's own forecast, and in (b) Wednesday's stored high of 45 °F ends the emergency whatever the forecast says); the cast and the scenario agree on Gulf Plains' three stricter terms; finding 8's list now matches what the scenarios provisionally decide.

## Check 3: the new dates and findings 10 – 12

**SCN-0233 (d)'s dates: all right.**
- Wed Feb 10, 2027 is a Wednesday. The plan is recorded Feb 2, so an installment due Feb 10 can be the one a breach names (built: it must fall due on or after the day the plan was recorded and before the breach, `sql/tu.sql:58604` – `58618`).
- Grace Feb 11 – 20 is ten days counted from the day after the due date, the same count as `account-lifecycle.md` SCN-0223 (b2) (due Jul 6, broken Jul 17) and `cast.md:93`.
- Mon Feb 22 is after the grace and is the 20th day of the hold (Feb 3 – 22, counted as SCN-0223 (c) counts: received May 27, through Jun 16). A breach is dated the day it is keyed, so a Monday is recordable (see N2 for why not Sunday).
- The hold stops the notice in Gulf Plains' row through Feb 22, so the first mailing day is Tue Feb 23; Feb 23, 24, 25, 26 and Mon Mar 1 are the five working days counted (Presidents' Day, Feb 15, is behind), and the notice names **Tue Mar 2**, a staffed day before a staffed day. This is the date round 41's Opus S2 computed.
- "The hold still runs its 20 days (money's design)" matches the Texas row's term `"on_plan_breach": "hold_stands"` (`battery-37.sql:489`). "Rests on nonpayment" matches the design's R2 (a nonpayment order or execution cites a notice for every step).

**Finding 10** (`:111`): matches the design (R2 refuses "a wait that cannot have run (fewer calendar days passed than the count)" and checks nothing at the mailing) and sits beside Ryan's ruling without contradicting it (N3 on the wording).

**Finding 11** (`:112`): right on all three points. The city law row stops each act for a bankruptcy only (`battery-37.sql:505`); the investor-owned row lists the senior's date for the order and the cut-off, not the notice (`:492`); chapter 182 binds a city-owned system (`application/collections-rules-build-2026-12-23/source-inventory.md:23`, Kyle 11-05). The condition exists as built (`sql/tu.sql:56399`), so a city's row can name it.

**Finding 12** (`:113`): right as built. A visit with any evidence may not name the no-evidence approval (`sql/tu.sql:57777` – `57782`), and an executed disconnect with no reading and no such approval is refused (`:60284` – `60288`); so evidence without a reading has no admissible form.

## Verdict: not ready

0 blocking, 1 should-fix, 6 nits. Fix S1 (one clause in SCN-0232 (e): keep a notice decision for the clerk's sending to cite) and the file is ready; the nits are wording.
