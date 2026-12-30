# Review brief: Kyle's rulings of 2026-12-02 folded into the scenarios, round 47 (2026-12-30)

**Scope:** commit af00fa9, `git diff af00fa9~1 af00fa9`: the changed lines in `scenarios/`, the 2026-12-30 entry on Kyle's rulings in `application/DECISION-LOG.md`, the two new board notes in `HANDOFF.md`, and `application/roadmap/decisions.json` (K-14, K-16, K-18 – K-23, K-31).
**Source of truth:** `../gas-billing-memory/application/kyle-decisions-2026-12-02-batches-3-to-8.md` and `...-batch-9-disputes-and-write-offs.md`.

**Check:**
1. Each ruling (WO-1, B9-1 to B9-10, every R-B3 to R-B8) is folded where it belongs and says what Kyle said: nothing added in his name, no accepted cost or condition dropped, nothing of his left out. List any ruling with no home.
2. No scenario still asserts the old answer, anywhere in `scenarios/` (also unchanged lines, tables, titles, rule lines, findings lists and `cast.md`), including those that lean on a changed one: SCN-0033, 0084, 0120, 0121, 0130, 0141, 0155, 0167, 0168, 0174 – 0177, 0180, 0183, 0185, 0186, 0215, 0220, 0224, 0225, 0228, 0231, 0237.
3. Every new or changed figure and date (2026/2027): recompute.
4. "Built otherwise" and "not built" claims against the last definitions in `sql/tu.sql` and `sql/v5.4.2-37-cutoffs.sql`. Read only; run no database.
5. Points settled by this stream rather than by Kyle are labelled so, and are bookkeeping, not money or law.

**Output:** findings ranked blocking / should-fix / nit, each with file:line evidence, then verdict ready / not ready.
