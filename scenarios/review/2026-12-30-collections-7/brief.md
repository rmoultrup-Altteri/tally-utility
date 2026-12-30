# Review brief: collections SCN-0235 – 0239, round 44 (2026-12-30)

**What to review:** commit abab52f: `scenarios/collections.md` "A payment plan's life" (its two opening paragraphs, SCN-0235 – 0239), findings 13 – 18, and the edits to findings 9 – 11, SCN-0231 (e), SCN-0232 (e) and the common section that bring part 1 up to v5.4.2-37's second round; `scenarios/cast.md` rows GP-36 – GP-39 and PF-27, Pecan Flat's "Payment plans" row, §3 and §7 edits; `scenarios/README.md`.

**Context:** plain-language Given/When/Then scenarios that specify behaviour ahead of the C# core; this stream writes no schema. Built and mirrored in `sql/tu.sql` (66k lines: grep, never read whole; the LAST definition wins): -33 (enrollments and plans: enforce_enrollment_event, enforce_enrollment_lifecycle, enforce_payment_plan_row), -35 (plan law and tariff rows: enforce_payment_plan_rules, require_payment_plan_rules; late-fee exempt programs), -26 (decisions), -34 (sendings). NOT mirrored: `sql/v5.4.2-37-cutoffs.sql` (r2 plan: `application/collections-rules-build-2026-12-23/v5.4.2-37-r2-plan.md`). Texas text: `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` ((2)(D), (4)(C), (6)(D)); CPS's terms: `cps-tc.txt` beside it. Kyle's D8-1, D8-3, D9-2: `../gas-billing-memory/application/wu5-wu6-kyle-decisions-2026-07-10.md`. CI-060: `../gas-billing-memory/application/canonical-invariants.md`. AC-69, AC-70: `application/APPLICATION-CONTRACTS.md`.

Standing rules: bookkeeping is settled by rule; money, law or rule conflicts go to Kyle as Open, with a provisional customer-protective outcome; a utility's own policy is a setting stated before go-live, no default; invented facts are marked **invented**; "Built" claims must match `sql/tu.sql`; "(-37)" claims must match the -37 file.

**Check:**
1. Each "Built" and "(-37)" claim, with the guard's file:line. Follow each refusal path to its end.
2. The Texas readings and Kyle's rulings as cited.
3. Every figure, weekday in 2027, grace window and working-day count.
4. Consistency with `account-lifecycle.md` SCN-0223, `disputes.md` SCN-0169 and SCN-0180, `collections.md` SCN-0233 (d), `billing-pipeline-and-charge-composition.md` SCN-0053, `cash.md`, `cast.md`.
5. Whether each "settled by rule" is really bookkeeping, or a money, law or policy question that should be Open.
6. A case a test of these five would need that is missing.

**Output:** findings ranked blocking / should-fix / nit, each with evidence (file:line), then verdict ready / not ready.
