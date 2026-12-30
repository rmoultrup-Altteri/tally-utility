# Review: collections SCN-0231 – 0234, round 41 (Fable, 2026-12-29)

Reviewed at commit 8cc135b (fixes in 7899389, diffed against its parent): `scenarios/collections.md` (whole file), `scenarios/cast.md` §7 and row BB-63, `scenarios/account-lifecycle.md:306`, against round 40's three reports, the -37 design, its test files (`tests/v5.4.2-37/make-schemas.py`, `terms-37.py`, `battery-37.sql`), the last definitions in `sql/tu.sql`, the Texas text and the DECISION-LOG entry of 2026-12-29.

**Verdict: not ready.** 0 blocking, 3 should-fix, 8 nits. Round 40's findings are nearly all fixed soundly, and every new date and count is right. Three things remain, each a sentence or two: the one scenario that turns on the forecast still gives a 24-hour forecast; the hand-keyed short notice no longer says the proper notice was not sent; and the cities' new "senior's later due date" stop is said to bind, though the design's city row does not carry it. A check of the edits is enough, not another full round.

## What held up

- **The new dates.** Jul 12, 2027 is a Monday; Jul 12 + 10 = Thu Jul 22, a workday before a workday (Fri Jul 23), so the new notice names Jul 22 at the earliest (`collections.md:57`). The count matches the common section's (the mailing day counted, the named day not: Jul 2 + 10 = Jul 12, Jun 3 + 5 = Jun 8, `:12`). Jul 6 + 10 = Fri Jul 16; on Jul 12 six days have passed. Feb 3 is the fifth working day before Feb 10 (Feb 3, 4, 5, 8, 9).
- **The mailing day counted, settled** (`:12`). Sound. The ordinary legal count (leave out the day of mailing, count the last day: Feb 4, 5, 8, 9, 10) gives the same Feb 10, so the choice of convention changes no date. The design checks calendar days the same way (a notice sent 9 days ago against a 10-day rule is refused, `battery-37.sql:762`; design R2, line 54).
- **Gulf Plains' stricter terms** (`:64`, `cast.md:165`, `:170`, `:173`, `:177`). Each can be written in the -37 row: the earliest day as a count of 6 working days after the due date (`make-schemas.py:44`; 4 against 5 is refused as looser, so 6 is stricter, `battery-37.sql:619`); the medical window as 6 working days from the due date, which the tests admit (`battery-37.sql:641`); a plan and a medical hold among what stops a notice (both are conditions, `sql/tu.sql:56383`, `:56385`; a stop need only be a condition, `battery-37.sql:653`). Count 6 gives Jan 26 – Feb 2 and a first day of Wed Feb 3, as the scenario says. "No notice until the five days have run" is now said to have no term and to be applied by the core (`:64`, finding 6).
- **SCN-0231 (e)** (`:38`). A blocked cut-off decision naming the excluded-debt condition is recordable as built (`sql/tu.sql:56400`, "a carve-out"), and the design leaves "which debts are carved out" to the core (design line 79), so the core can block with no entry in the row. The seven-code list is as stated (`make-schemas.py:58`; `terms-37.py:123`). Finding 9 says it.
- **SCN-0232 (e)'s outcome** (`:57`). The protective answer (a notice short when mailed serves nothing) is consistent with (b) and (c), where the notice was right when mailed. The design would admit the Jul 6 notice from Jul 16 (it refuses only a named day before the sending, `battery-37.sql:712`, and a wait that has not run, `:762`). Finding 10 says it.
- **SCN-0233 (d)** (`:75`). The notice decision of Feb 3 is blocked naming the plan, on a stop Gulf Plains' row now has; the Texas row's notice stop is a bankruptcy only (`battery-37.sql:492`), as the scenario says. The "provisional count" qualifier and the nonpayment ground are in.
- **SCN-0233 line 71.** The database admits both the named day Feb 9 and a decision resting on a Feb 3 notice (six calendar days, at least 5); the core does not. Correct against design R2.
- **SCN-0234 (f), (g)** (`:93`, `:94`). "This case's fact" and finding 4's new sentence match the built check (the order must be open when the visit is written, `sql/tu.sql:57729`). (g) now matches the guard: the serial and service point are always captured (`sql/tu.sql:57772` – `57776`), the approval excuses missing evidence and the reading (`:57806` – `57811`; `:60284` – `60288`), the door notice is still required (`:60262` – `60266`).
- **Weather in the common section** (`:13`). A forecast row holds one span of hours with one high and one low (`battery-37.sql:26`), so "48 hours, the same low and high throughout" is how the record would hold it, and 48 covers a 24-hour rule (a 12-hour forecast is refused, `battery-37.sql:836`).
- **BB-63's deposit** now reads the same in `cast.md:282` and `collections.md:47`.

## Check 1: round 40's findings

Fixed soundly: Codex 1, 2, 4, 5, 6; Fable S1 – S6, N1, N2, N4, N5, N9; Opus S1 – S6, N1 – N7.

Not fully fixed:
- Codex 3 (the forecast's hours): fixed in the common section, not in SCN-0233 (should-fix 1).
- Codex 7 / Fable round-39 N9 (`account-lifecycle.md`'s pointer): fixed, but the range is wrong by one scenario (nit 1).
- Opus S3's last clause (a senior's later due date at a city): answered, but in a way the design does not back (should-fix 3).
- Fable N3 ("mailed" missing from Bluebonnet's notice cell), N6 (no example date for a broken plan), N7 (a visit with a photograph and no reading cannot be recorded at all): not done (nits 2 – 4). Fable N8 (Jan 16, 2027 is a Saturday) needs nothing: Bluebonnet bills at weekends (`cast.md:139`).

## Blocking

None.

## Should-fix

### S1. SCN-0233 still gives Gulf Plains a 24-hour forecast, against the common section's 48

- `collections.md:13` now says every forecast here covers the 48 hours from 6:00 a.m., so that it covers the 24 hours after any hour a crew acts.
- `collections.md:64` (SCN-0233's Given, unchanged): "forecasts are issued at 5:00 a.m. for the 24 hours from 6:00 a.m. (**invented**)". `:66` (b): "the forecast issued at 5:00 a.m. on Wed Feb 10 for the next 24 hours".
- SCN-0233 is the only scenario whose outcome turns on a forecast. With a forecast ending at 6:00 a.m. Thursday, a cut-off at any hour after 6:00 a.m. Wednesday in (a) and (b) is not covered for "the next 24 hours" on the cut-off's-hour reading, which is exactly the case round 40 (Codex 3) raised. A tester cannot tell which of the two statements to seed.

Fix: make `:64` and `:66` say 48 hours (or drop the hours there and point to the common section).

### S2. SCN-0232 (e): nothing now says the Jul 2 notice was not sent, and with it the outcome is wrong

- `:52` (common to every case): "A notice decision, eligible; the notice is mailed the same day", naming Jul 12. `:49` (e): "a clerk keys a notice by hand, mailed Tue Jul 6 and naming Mon Jul 12".
- Round 40's wording ("the notice decision is late, and the notice is mailed Tue Jul 6") replaced the Jul 2 notice. The new wording reads as a second notice beside it. If the Jul 2 notice exists, a cut-off decision on Jul 12 cites that one and is eligible; "a new notice is needed … Thu Jul 22" (`:57`) is then wrong.
- The hand-keyed sending must also cite a notice decision (built, `:8`); (e) does not say which.

Fix: say in (e) that no notice went out on Jul 2 (the decision of Jul 2 stands, and the clerk's sending of Jul 6 cites it), or that the Jul 6 sending is the only one.

### S3. `cast.md:177`: "a senior's later due date" stops a notice at a city and is said to bind; the design's city row carries no such stop

- `cast.md:177`, both cities: "a notice: a bankruptcy; a senior's later due date not yet passed (Util. Code ch. 182) … A bankruptcy and the senior's date bind; the rest are the city's own."
- The design's law row for a city lists a bankruptcy only, for all three acts (`battery-37.sql:505`; design line 34: "bankruptcy … is a rule; the rest delegated"). So a tester who seeds the city law row and a city tariff without the senior's stop is admitted, and nothing binds.
- The law itself does bind a city (`application/collections-rules-build-2026-12-23/source-inventory.md:23`: "Yes", Kyle 11-05, answer 18), so the gap is the design's, and it is not in "What this family found".
- Where the design does carry it (the investor-owned row), the senior's date stops the order and the cut-off, not the notice (`battery-37.sql:492`). A city may add it to the notice as its own stricter term, but then it is the city's own there, not binding.
- Smaller, same sentence: "the rest are the city's own" also covers "a debt that cannot ground it", which for a previous occupant's debt is binding (`cast.md:176`).

Fix: add a finding for money (the city law row omits the senior's later due date, which the source inventory says binds a city); in `cast.md:177` say it binds for the order and the cut-off, and that stopping the notice is the city's own (or move it out of the notice's list); except the previous occupant's debt from "the rest are the city's own".

## Nits

- **N1.** `account-lifecycle.md:306`: "`collections.md` SCN-0232 – 0234 show it at Bluebonnet". SCN-0233 is Gulf Plains. Say "SCN-0232 and 0234".
- **N2.** `cast.md:169`, Bluebonnet's notice cell still lacks "mailed" ("at least 10 calendar days before the day it names"), while `collections.md:12` says both cities' rows count from the mailing (round 40, my N3).
- **N3.** `collections.md:75`: "if the plan breaks before Feb 22" still has no installment date, so a test cannot assert the earliest cut-off after a break (round 40, my N6).
- **N4.** `collections.md:94`, `:113`: a visit with a photograph and no reading is listed as "not yet written", but as built it cannot be recorded at all (the approval is refused because evidence exists, `sql/tu.sql:57778` – `57783`; without the approval the missing reading refuses it, `:60284` – `60288`). That is a finding for money, not only a later scenario (round 40, my N7).
- **N5.** `cast.md:176`: the Debts cell still lists "a late penalty alone, its bill paid" as if the row held it. `collections.md:38` and finding 9 now say it has no place in the row; add "(no code in the row yet, finding 9)" to the cell.
- **N6.** `cast.md:177`, Gulf Plains: "a plan kept and a medical hold stopping the notice (provisional, Kyle)". No open question for Kyle asks this: it is not in SCN-0233's Open line (`collections.md:61`) nor in finding 8 (`:109`); it appears only in finding 6 as a point for money. Either add it to finding 8's list or label it this stream's reading of §7.45(4)(C).
- **N7.** `collections.md:13`: "which 24 hours the rule means … is not tested here". Sidestepping it with a 48-hour forecast is sound for these scenarios, but the question is now recorded nowhere (not in the findings, not in "Not yet written"). One clause in finding 8 or the last paragraph would keep it.
- **N8.** Finding 10 (`collections.md:111`) asks that a notice be measured "against the rule's wait at the mailing". Ryan's ruling of 2026-12-29 reads the rule on the cut-off day and did not choose the notice's day (`application/DECISION-LOG.md:22`). The two fit together (a second test beside the first), but the finding should say so, and say what happens when the rule is shortened after a short notice (10 days at mailing, the notice names a day 6 away, the rule then becomes 5): on (e)'s rule the notice still serves nothing.

## By the brief's four checks

1. **Round 40's findings.** Fixed or soundly handled, except Codex 3 (S1), the senior's-date clause of Opus S3 (S3), and my N3, N6, N7 (nits 2 – 4); the `account-lifecycle.md` pointer is fixed with a wrong range (N1).
2. **What the fixes broke.** S2 (the clerk's notice now reads as a second notice); S3 (a new "binds" claim); S1 is a fix made in one place and not the other.
3. **New or changed claims.** Against `sql/tu.sql`: all hold (the excluded-debt condition; the open-order check; the captured serial and service point; the door notice; what the no-evidence approval excuses). Against the -37 design and tests: all hold except the senior's date at a city (S3). Against the Texas text: the mailing-day count, the plan "entered into within five working days" and "deposit in the United States mail" are as quoted (`tac7-45.txt:258` – `264`).
4. **The new dates.** Jul 12 + 10 = Thu Jul 22: right.

**Verdict: not ready** (0 blocking, 3 should-fix, 8 nits).
