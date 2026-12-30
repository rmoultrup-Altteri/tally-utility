# Review brief: Kyle's answers of 2026-12-30 folded into the scenarios, round 50 (2026-12-30)

**Scope:** commit 4ab7d73, `git diff 4ab7d73~1 4ab7d73`: the changed lines in `scenarios/`, the newest entry in `application/DECISION-LOG.md`, the new board note in `HANDOFF.md`, `application/roadmap/decisions.json` (K-25 – K-29, K-31, K-32, C-04), and the second message in `application/kyle-brief-2026-12-30-scenario-batch-11.md` (a draft, not sent).
**Source of truth:** `../gas-billing-memory/application/kyle-decisions-2026-12-30-bills-fees-and-moving-out.md` (Kyle's words, twelve answers). Earlier rulings: the other `kyle-decisions-*` files there. The tariff source: `scenarios/cast-sources/texas-city-gas-tariffs-2026-11-02.md`.

**Check:**
1. Each of the twelve answers is folded where it belongs and says what Kyle said: nothing added in Kyle's name, no condition dropped. List any answer, or part of one, with no home.
2. No scenario still asserts the old answer anywhere in `scenarios/` (unchanged lines, tables, titles, rule lines, findings lists and `cast.md` included), among them SCN-0009, 0010, 0084, 0095, 0183, 0187, 0190, 0192, 0196, 0198, 0206 – 0213, 0214 – 0218, 0220, 0223 – 0231, 0234.
3. Recompute every new or changed figure and date (2027/2028), above all SCN-0196 (d), 0220, 0223 (d), 0226, 0228, 0230.
4. "Built", "not built" and "today" claims against the last definitions in `sql/tu.sql` (for example, SCN-0220 (a)'s partial return with the rest held, at a city). Read only; run no database.
5. Points settled by this stream rather than by Kyle are labelled so. Is any of them a money or law point that should be Open and is not? Are the readings sound: final bill before a plan's later installments (SCN-0223); Bluebonnet's disputed bill paid from the deposit (SCN-0218); Pecan Flat's deposit surviving a cut-off (SCN-0217, 0231); billed months at Bluebonnet (SCN-0230); the penalty left out of the deposit's reach (SCN-0228); the final bill voided rather than kept as "an ordinary bill" (SCN-0226)?
6. The draft message to Kyle: every question is accurate, needed, not already answered, and states the provisional answer the scenarios use.

**Output:** findings ranked blocking / should-fix / nit, each with file:line evidence, then verdict ready / not ready. Edit nothing except your own report file.
