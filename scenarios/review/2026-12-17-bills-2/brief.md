# Review brief: "a bill's life" (SCN-0193 – 0198), round 16 (confirmation)

Repo: ~/code/tally-utility-scenarios. Read-only: do not edit any repo file except your own report.

Round 15's three reports are in `scenarios/review/2026-12-17-bills/` (`opus.md`, `fable.md`, `codex.md`; brief `brief.md` there gives the sources, pointers into `sql/tu.sql` and the standing rules). The author rewrote `scenarios/bills.md` (commit ddde37d) and touched `scenarios/cast.md` (§3 Gulf Plains' final-balance settings, §6 a new "High usage (Bluebonnet)" paragraph, the GP-22 row).

Check:
1. **Each round-15 finding**: fixed, partly fixed, or not, with the line. Where the author departed from a reviewer's fix, is the departure sound?
2. **New text**: recompute every figure and weekday (Jan 1, 2027 is a Friday; Good Friday 2027 is Mar 26; Labor Day is Mon Sep 6, 2027). Verify each new "built", "today", "core" claim in tu.sql (last definition wins), especially: the void reverses the charge less entries filed beneath it by the reversal link, and applications never are (SCN-0198 (c) and the common section); a system hold with no person is allowed; the issue checks run only when a bill first becomes issued; the three readers of the labels and the due-date index; the history's types.
3. **The readings table**: can a C# test assert each reading from the text alone (collectible with a write-off and a credit line, paid in full on time, past due, written off, delinquent occasion)? Is any new reading in conflict with a ruling or an earlier scenario (SCN-0024, 0026, 0033, 0034, 0052, 0084, 0089, 0098, 0102, 0183)?
4. **The two Kyle questions** (SCN-0196 (d), SCN-0198 (c)): truly money or law, answerable alone, provisional handling fail-toward-protection; anything "settled by rule" that is really Kyle's.
5. **Plain language**: no table or column names in scenario text.

Report: numbered findings with severity (blocking, should-fix, nit), line, evidence (file:line) and fix; a verdict (ready / not ready). Write the full report to the path in your task (explicitly requested), then reply with a summary under 120 words.
