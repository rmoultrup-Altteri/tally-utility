# Closing check, round 48 (Opus): commit 480fd4b

Only what is left, ranked. No blocking finding. Both of my round 47 blocking findings (the third-month field order; a bill held for it) are resolved, and so are my should-fix findings, except for the leftovers below.

## Should fix (wording and one date; no amount changes)

1. **SCN-0142 (d) dates the July bill a day early** (`gas-cost-zones-and-reads.md:299`, new in this commit). It says "the Jul 5 bill". Mon Jul 5, 2027 is the observed Independence Day holiday, and Gulf Plains bills on the next workday when the 5th is a holiday (`cast.md:141`); SCN-0168 (`:794`) issues all of Gulf Plains' July bills on Tue Jul 6. Write "the Jul 6 bill". The $38.25 is right: 3.1 Mcf × $4.10 = $12.71, × $3.40 = $10.54, plus $15.00.
2. **SCN-0175's rule line still states the fallback the commit removed elsewhere** (`disputes.md`, SCN-0175 *Rule*): "With no amount recorded, the whole bill is treated as disputed (Ryan 2026-11-07)". `disputes.md:7` now says the core refuses a dispute logged without an amount, after Kyle's 12-02 ruling (batch 9 question 10). Reword: when the customer names no amount, the operator records the whole bill as the disputed amount. Part (a) already does this and its $105.70 stands.

## Nits

3. **Wrong section cited for how a pre-go-live hold closes** (`backbilling.md:299`; `HANDOFF.md`, the 2026-12-30 note to rates, item 6). Both cite `a2-rules-for-the-core.md` §11.3, which is the uncovered-days check. The closing rule ("only by completion, when the records are loaded or the billed units entered") is §10.2, line 579.
4. **SCN-0120's When does not list (d)** (`unmatched-cash-and-pledges.md:112`), though the Then answers it.
5. **Stale built status:** the status lines of SCN-0142 and SCN-0151 say the collections patch (-26) is "not mirrored"; it was mirrored 2026-12-16. `periods-and-aging.md:47` says the late-penalty rules are "not yet built"; they are (-35).
6. **`periods-and-aging.md:196`** calls SCN-0108's straddling-bill point an "open question" and gives Kyle's answer to it in the same sentence. Drop "open question".
7. **"Bills issued in" survives** at `bills.md:41`, `cast.md:149` and `billing-pipeline-and-charge-composition.md:14`, where the billing month is now the run's. No figure changes: each of those bills is issued in its run's month.

## Checked

Read the whole diff outside the review folder against Kyle's two decision files; checked schema claims against `sql/tu.sql` and `-37` by search and reading only (nothing was run). Recomputed $38.25, and the weekdays of the new June and July 2027 dates.

## Verdict

**READY**, with items 1 and 2 applied as written; they need no further review round.
