# Review brief: "a reading's and a meter's life" (SCN-0199 – 0205), round 20 (narrow)

Repo: ~/code/tally-utility-scenarios. Read-only: do not edit any repo file except your report.

Round 19 (`scenarios/review/2026-12-29-meters-readings-2/`: opus.md, fable.md, codex.md) found the family not ready. The fixes are commit 94f027a (`git show 94f027a`; it also re-words `disputes.md` SCN-0172 (a) and `gas-cost-zones-and-reads.md` SCN-0139 (a)). Checks, conventions and `sql/tu.sql` pointers: round 18's brief, `scenarios/review/2026-12-29-meters-readings/brief.md` (last definition wins; grep, never read tu.sql whole).

In this round, narrowly:
1. For each round-19 finding (all three reports), is the fix right, partial or missing?
2. Is every claim the commit adds about today's schema true (the estimate count at entry vs the approval check, 17293, 17343 – 17363, 16895; the reading premise lookup, 12901 – 12946; *removed* → *inactive* → *active* under "a new record", 878 – 925; the readers at 36741 and 4826)?
3. The design now: *replaced* and *under review* read (as bills), *disputed* and *voided* stored; a chain counts; a voided replacement replaces nothing; a consumed replaced reading stays locked or void released; the unreviewed-reads setting's three values restated (skip = the bill waits, settled by fail toward protection); the correction window left to `application/a2-rules-for-the-core.md` §4.3. Coherent with each other, with SCN-0199 – 0205, and with SCN-0172 (a), 0139 (a)? Anything here really Ryan's or Kyle's?
4. Anything still blocking a C# test.

Report: numbered findings (blocking / should-fix / nit), location, evidence, fix; verdict ready / not ready. Write the full report to the path in your task (explicitly requested); reply with a summary under 120 words.
