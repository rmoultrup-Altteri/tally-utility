# Review brief: "the account's life" (SCN-0181 – 0192), round 14 (re-review)

Repo: ~/code/tally-utility-scenarios (TU). GBM: ~/code/gas-billing-memory. Read-only: do not edit any repo file.

Round 13 (`scenarios/review/2026-12-01-account-lifecycle/`: brief.md, opus.md, fable.md, codex.md) found the family not ready. Its findings were applied in commit 1948f15 (diff: `git show 1948f15`), and two scenarios were added: SCN-0191 (a new customer after a holder who left owing) and SCN-0192 (one premise of two given up). Read the round-13 brief for the sources and checks; they all still apply.

Check, in this order:
1. **Each round-13 finding** (blocking and should-fix, all three reports): fixed, partly fixed, or not; and whether a fix introduced a new error. Findings deliberately not taken: say if the reason given in the file holds.
2. **Every new or changed figure and date**, recomputed: SCN-0187's interest ($2.01, $1.01, $3.02) and $36.74; SCN-0189 ($30.65, $119.35); SCN-0190's bills ($68.41, $14.75, $64.75); SCN-0192 ($42.76); SCN-0183's dates (Jan 31 sent to collections); every weekday.
3. **The rewritten status table**: walk every scenario's status changes against it (including SCN-0155, 0167, 0168, `cash.md` SCN-0088, `periods-and-aging.md` SCN-0026 (c), now pointed at it). Anything still contradictory or missing.
4. **Every "Settled by rule"** in the file: is it truly not money, law or a rule conflict? Ryan's standing practice: a utility's own policy becomes a utility setting with a default, and **Ryan** rules such a setting; flag any setting this file settles by itself that should go to Ryan. Every Open for Kyle: truly money, law or a rule conflict, and answerable from the scenario alone?
5. **SCN-0191 and 0192**: law (§7.45(3)(C)(i), (vi), (4)(E)(i): `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`), built claims, the tax on SCN-0192's commercial workshop outside the city (`cast.md` §2, `tax.md`).
6. Plain language: no table or column names in scenario text.

Report: numbered findings, each with severity (blocking; should-fix; nit), SCN and line, evidence (file:line), fix. Write the report to the path given in your task (explicitly requested), then reply with a one-paragraph summary under 150 words.
