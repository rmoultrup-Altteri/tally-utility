# Review brief: "a reading's and a meter's life" (SCN-0199 – 0205), round 19

Repo: ~/code/tally-utility-scenarios. Read-only: do not edit any repo file except your report.

Round 18 (`scenarios/review/2026-12-29-meters-readings/`: brief.md, opus.md, fable.md, codex.md) found the family not ready. The author rewrote `scenarios/meters-and-readings.md` (commit e63cc4c; `git show e63cc4c` for the diff, which also re-words `disputes.md` SCN-0172 (a), `gas-cost-zones-and-reads.md` SCN-0139 (a), `bills.md` SCN-0196 (b), and adds `cast.md` settings and GP-27).

Use round 18's brief (`scenarios/review/2026-12-29-meters-readings/brief.md`) for the checks, conventions and pointers into `sql/tu.sql` (last definition wins; grep, never read it whole). In this round:

1. For each round-18 finding of yours (or all three reports, if you have none), say whether the fix is right, partial, or missing.
2. Check every NEW claim about today's schema (the common section was largely rewritten: the insert row, the three built readers of the second status at ~36724/36741, 17353 and the usage statistics ~4826; the two settings at 4612 – 4613; the meter's reactivation date and AC-1; the reading premise lookup at ~12901 – 12946; the read cycle's built guards, -21 at ~39358, uniqueness ~5615 – 5632; the meter test history, -12; the correction-window ruling at ~23736 – 23750).
3. Check the new design choices, all marked settled by rule: *replaced* kept stored but set and cleared by the database from one pointer (the stated reason: three built readers act on it; *disputed* precedent); *under review* read; a replaced or voided reading never billed; *released* → *pending review* as a new move; the unreviewed-reads setting's *proceed with a warning* (For the schema 8); "the correction window is read from the meter's first installation at the premise in a run of installations there with no other meter between" (is that faithful to Kyle's ruling, and is it money for Kyle rather than settled by rule?). Flag any that is really Ryan's (a utility's own policy) or Kyle's (where money ends up, law).
4. New dates and weekdays (Jan 1, 2027 is a Friday; Nov 15, 2027).
5. Anything still blocking a C# test.

Report: numbered findings with severity (blocking / should-fix / nit), location, evidence (file:line), fix; then a verdict: ready / not ready. Write the full report to the path given in your task (explicitly requested), then reply with a summary under 150 words.
