# Review brief: "a bill's life" (SCN-0193 – 0198), round 17 (confirmation)

Repo: ~/code/tally-utility-scenarios. Read-only: do not edit any repo file except your own report.

Round 16's reports: `scenarios/review/2026-12-17-bills-2/` (`opus.md`, `fable.md`, `codex.md`). Sources, tu.sql pointers and standing rules: round 15's `scenarios/review/2026-12-17-bills/brief.md`. The author applied round 16 in commit c497af5 (`scenarios/bills.md`, `scenarios/cast.md`; `git show c497af5` for the diff).

Check, briefly:
1. Each round-16 finding: fixed, partly, or not, with the line; is any departure sound?
2. Only the changed text: recompute its figures and weekdays (Jan 1, 2027 a Friday; Sep 27, 2027 is 180 days after Mar 31); check the new "collectible" definition against SCN-0198 (a), (b), (c), SCN-0004 and SCN-0026 (c) (a reversed recovery), and against how `void_invoice` and `ledger_entry_remaining` read the charge in tu.sql; check the new claims in SCN-0198 (c) ("SCN-0033's reversal of the written-off fee is refused"; the account stays closed while it owes).
3. The one Kyle question left in SCN-0198 (c) and the narrowed one in SCN-0196 (d): money or law only, answerable alone, provisional fail-toward-protection.
4. Anything new that breaks plain language (no table or column names in scenario text).

Report: numbered findings with severity (blocking, should-fix, nit), line, evidence and fix, and a verdict (ready / not ready). Write it to the path in your task (explicitly requested), then reply with a summary under 100 words.
