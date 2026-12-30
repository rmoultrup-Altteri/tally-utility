# Review, round 42 (confirmation): collections SCN-0231 – 0234 (Opus, 2026-12-29)

Reviewed at commit 3660734. The fixes are in 7938ab0, diffed against its parent 8cc135b: `scenarios/collections.md`, `scenarios/cast.md` §7 (`:165`, `:169`, `:176`), `scenarios/account-lifecycle.md:306`. Checked against round 41's three reports (`scenarios/review/2026-12-29-collections-4/`), the last definitions in `sql/tu.sql` (`enforce_communication` `:59563`, its disconnection-notice check `:59691–59705`), the -37 design (`application/collections-rules-build-2026-12-23/v5.4.2-37-design.md` lines 30, 33, 57, 70, 79), `tests/v5.4.2-37/battery-37.sql` (`:711–715`), the source inventory (`source-inventory.md:22`), `cast.md` §3 (`:93`) and `tac7-45.txt` (§7.45(4)(D)(i), `:272–276`; the 20 days, `:330`).

**Dates checked (SCN-0233 (d)).** 2027: Mon Feb 1, so Wed Feb 10, Sat Feb 20, Mon Feb 22, Tue Feb 23; February has 28 days, so Mon Mar 1, Tue Mar 2. The installment is due Wed Feb 10; 10 days' grace are Feb 11 – 20 (`cast.md:93`: the plan breaks "once 10 days' grace have run"). The hold, 20 days from receipt on Feb 2, is Feb 3 – 22 (`tac7-45.txt:330`). A notice mailed Tue Feb 23 counts Feb 23, 24, 25, 26 and Mar 1 (five working days; Presidents' Day, Feb 15, is outside the span) and names Tue Mar 2, a workday before a workday (Wed Mar 3). §7.45(4)(D)(i) allows a cut-off for "failure to comply with the terms of a deferred payment plan". All right, but see should-fix S2 on the day the plan breaks.

---

## 1. Round 41's findings: how each was handled

**Opus.** S1 (24-hour forecasts in SCN-0233): fixed (`:64` points to the common section; `:66` no longer gives hours). S2 (a broken plan's notice cannot be mailed inside the hold) and Fable N3 / round-40 N6 (no installment date): fixed with worked dates (`:66`, `:75`); see should-fix S2. S3 (a senior's later due date): handled by finding 11 (`:112`), which states the gap and the reason the cities stop the notice (a bill is not past due before the later date); see nit N1. S4 (SCN-0231 (e) against records that cannot hold the rule): `cast.md:176` fixed; (e) itself unchanged (nit N2). S5 (the hand-keyed notice): rewritten, but the new premise is one the built record refuses (should-fix S1). N1 (`cast.md:169` "mailed"): fixed. N2 (both conditions on Feb 3): fixed (`:75`). N3 (Jul 19): fixed (`:57`). N4 (the ordinary reading): fixed (`:12`). N5 (finding for the visit with evidence and no reading): finding 12 (`:113`). N6 (`cast.md:165`): fixed.

**Fable.** S1: fixed (as Opus S1). S2: rewritten (as Opus S5; should-fix S1). S3: finding 11 added; the clause about "the rest are the city's own" also covering a previous occupant's debt is not done (nit N1). N1 (`account-lifecycle.md:306`): fixed ("SCN-0232 and 0234"). N2: fixed. N3: fixed. N4: fixed (finding 12). N5: fixed (`cast.md:176`). N6 (a plan or hold stopping the notice not asked of Kyle): added to finding 8 (`:109`), though not to SCN-0233's Open line (nit N3). N7 (which 24 hours recorded nowhere): fixed (finding 8, last sentence). N8 (finding 10 beside Ryan's ruling): fixed (`:111`, including the rule shortened after a short notice).

**Codex.** Should-fix 1 (forecast hours): fixed, and the common section now says "any hour from 6:00 a.m. that day" (`:13`), as Codex asked; but the 48 hours bring a new ambiguity (should-fix S3). Nit 2 (finding for money on the visit with evidence and no reading): fixed (finding 12).

---

## Blocking

None.

---

## Should-fix

### S1. SCN-0232 (e): with no notice decision ever made, the clerk's hand-keyed notice cannot be recorded at all
- `:49` now reads: "instead of the Jul 2 notice (**the core's notice decision was never made**, and nothing went out on Jul 2), a clerk keys a notice by hand, mailed Tue Jul 6 and naming Mon Jul 12."
- As built, a disconnection notice must cite its collections decision, and is refused otherwise: `tu.sql:59693–59696` ("a disconnection notice names its bill, the service it threatens and its collections decision [N1a]"); the decision must be a live eligible notice decision recorded no later than the mailing (`:59704–59709`). The common section says the same (`:8`: "A notice is a recorded sending … citing its decision").
- So (e)'s Jul 6 notice is refused when keyed, and the Then (`:57`: "an order or cut-off decision on Jul 12 citing a notice of Jul 6 is refused") describes a notice that does not exist. The test it would make asserts the wrong refusal.
- Round 41 (Fable S2, Opus S5) asked for the Jul 2 notice not to have gone out *and* for the clerk's sending to cite a decision. The fix took the first half and contradicted the second.
- Fix: "(e) instead of the Jul 2 mailing (the Jul 2 notice decision stands, eligible, but nothing went out that day), a clerk keys the notice by hand, citing that decision, mailed Tue Jul 6 and naming Mon Jul 12." (Or: a notice decision is recorded Jul 6 and the sending cites it.) The database admits such a sending: -37 refuses only a missing named day or one before the sending (`battery-37.sql:711–712`), which is why finding 10 exists.

### S2. SCN-0233 (d): the plan breaks on Sun Feb 21 or Mon Feb 22, and the text says both; the live conflict it names then has no worked outcome
- `:75`: "Gulf Plains' 10 days' grace run Feb 11 – 20 (`cast.md` §3), and the breach is **recorded Mon Feb 22**." Then: "Because the plan **broke before Feb 22**, *provisionally* the hold still runs its 20 days (money's design); Kyle's earlier answer D9-2 … points the other way, so it is a live conflict."
- The plan breaks "once 10 days' grace have run" (`cast.md:93`), i.e. on Sun Feb 21; the scenario says it is recorded Mon Feb 22 without saying why (Gulf Plains is staffed Monday to Friday, `:64`, which would explain it). If the break is the day recorded, Feb 22 is the hold's last day, the two readings agree, and there is no conflict in this example. If the break is Feb 21, the readings differ by a day: on D9-2's reading (the hold lasts exactly as long as the agreement) the hold ends Feb 21, the notice can be mailed **Mon Feb 22** and names **Mon Mar 1** (Feb 22, 23, 24, 25, 26); on the provisional reading, Feb 23 and Mar 2 as written.
- A test of the provisional outcome is unaffected (Feb 23 / Mar 2 either way), but a tester cannot tell which day the plan broke, and the conflict the paragraph flags is the one place where the two Kyle answers would give different dates (the "one worked example through each option" practice).
- Fix: "the plan breaks on Sun Feb 21, the grace having run, and the breach is recorded on Mon Feb 22, the first staffed day"; then "on D9-2's reading the hold ends with the agreement on Feb 21, and the notice is mailed Mon Feb 22, naming Mon Mar 1." (Also say whether a breach counts from the day it happens or the day it is recorded; that is bookkeeping, settleable by rule.)

### S3. The 48-hour forecasts make two forecasts cover Thursday Feb 11 in SCN-0233 (b), and they disagree; the scenario does not say which the core reads
- The common section (`:13`) now makes every forecast cover 48 hours from 6:00 a.m. "with the same low and high throughout". So the forecast issued at 5:00 a.m. on Wed Feb 10 (low 24 °F, high 36 °F, `:66`) covers all of Thursday Feb 11 until 6:00 a.m. Friday, at a low of 24 °F.
- (b) also gives "Thursday's forecast a low of 38 °F and a high of 52 °F" (issued 5:00 a.m. Thu), and the Then says "On **Thu Feb 11**, with Wednesday's high at 45 °F and a mild forecast, the cut-off goes ahead" (`:73`).
- The design accepts "a forecast issued that day or the day before that covers the rule's hours" (design line 70). On Feb 11 both qualify (the Wednesday one fully on the day's-start reading of the 24 hours). Read with Wednesday's, Feb 11 is an emergency on the provisional low reading (24 °F) and the cut-off is blocked; with Thursday's, it goes ahead. The outcome in (b) therefore depends on an unstated choice. Before round 41 each forecast covered only 24 hours, so the question did not arise: the fix introduced it.
- (c) is unaffected (both forecasts freeze on Feb 11), and SCN-0234 has no conflicting forecasts.
- Fix: settle by rule in the common section that a decision reads the latest forecast issued before it (bookkeeping: the newest prediction is the best evidence, and a stored forecast is never overwritten, R5), or say that each scenario's forecasts cover the 48 hours only until the next is issued. If Ryan prefers the protective reading (any qualifying forecast that shows a freeze blocks), (b)'s Feb 11 outcome changes to blocked and the first day moves to Mon Feb 15 (closed), so Tue Feb 16; either way say which.

---

## Nits

- **N1.** `cast.md:177`, both cities: "A bankruptcy and the senior's date bind; the rest are the city's own." The list it closes includes "a debt that cannot ground it", and a previous occupant's debt is binding (`cast.md:176`, Local Gov't Code §552.0025(a); design line 33, "rule"). Round 41 Fable S3's last clause, not done. Say "a bankruptcy, the senior's date and a previous occupant's debt bind; the rest are the city's own."
- **N2.** `:38`, SCN-0231 (e): the blocked outcome still rests on a policy the -37 row cannot hold, and the scenario does not say where the core reads it in the meantime (round 41 Opus S4's first half). The design leaves "which debts are carved out" to the core (design line 79), so the blocked decision is recordable, but the core has to read Pecan Flat's "a late penalty alone" from somewhere for the test to run. Add "(the test waits on finding 9)" or name where the core reads it.
- **N3.** `:61`, SCN-0233's Open line lists four questions but not "whether a plan or a medical hold entered within the five working days stops the notice itself", which finding 8 now lists as this family's question for Kyle (`:109`) and (d) depends on (`:75`).
- **N4.** `:12`, the counting paragraph says the convention "agrees with the ordinary reading … when the mailing day is a working day" and is later otherwise. That is right for working days; for calendar days (Pecan Flat, Bluebonnet) the two readings always agree. A clause "(for calendar days they always agree)" would stop a reader wondering whether SCN-0231 and 0232 depend on the choice.

---

## Checks that passed

- **Finding 11** (`:112`) matches the sources: chapter 182 binds a city-owned system (`source-inventory.md:22`, Kyle 11-05, answer 18); the -37 city law row stops only a bankruptcy (design line 33 and round 41's reading of `battery-37.sql:505`); the investor-owned row lists the senior's date for the order and cut-off only. The reason given for the cities stopping the notice (a bill not yet past due grounds no act; SCN-0048) is sound and consistent with `cast.md:177`. "A senior's later due date reaching a notice" is added to "Not yet written" (`:115`).
- **Finding 12** (`:113`) matches the built guards as round 41 cited them (the no-evidence approval refused where evidence exists, the missing reading refused without it), and (g) (`:94`) still agrees.
- **Finding 10** (`:111`) now sits beside Ryan's 2026-12-29 ruling as a second test, and covers a rule shortened after a short notice.
- **Finding 8** (`:109`) now lists every question this family sends to Kyle, money's three, and the 24-hours question, with the 48-hour forecasts named as how it is avoided.
- **SCN-0233 (d) on Feb 3** (`:75`): the decision records both conditions and names the plan as governing, consistent with the common section (`:8`); both are active that day (hold Feb 3 – 22).
- **SCN-0233 (d) after the break**: the notice decision of Feb 23 is not stopped by the plan (broken) or the hold (ended Feb 22); the first five working days have long run; the cut-off rests on §7.45(4)(D)(i).
- **The common section's forecast sentence** (`:13`) now covers 24 hours after any hour from 6:00 a.m. that day, as Codex asked, and SCN-0233 no longer overrides it.
- **`cast.md`**: `:165` gives the core's wait as "6 from the due date, 5 after delinquency"; `:169` has "mailed"; `:176` notes the missing code. `account-lifecycle.md:306` now points to SCN-0232 and 0234.

---

## Verdict: **not ready**

No blocking findings. Three should-fix items, each a sentence or two: S1, the hand-keyed notice of SCN-0232 (e) now has no decision to cite and would be refused as built, so the scenario's outcome describes a notice that cannot exist; S2, the plan's break day is given two ways, and the conflict with Kyle's D9-2 is named without the date it would give; S3, the 48-hour forecasts let two forecasts cover Feb 11 with different lows, and SCN-0233 (b)'s Feb 11 outcome depends on which the core reads. Four nits. A check of the edits should suffice.

Counts: blocking 0, should-fix 3, nits 4.
