# Review brief: SCN-0180 (a payment on a disputed bill), round 12

Repo: ~/code/tally-utility-scenarios (TU). Kyle's knowledge repo: ~/code/gas-billing-memory (GBM). Read-only review: do not edit any repo file except your own report at the path you are given.

What to review: one new scenario, `scenarios/disputes.md` SCN-0180 (the section "Payments on a disputed bill", at the end of the file), and its pointer edits (the disputes intro, `scenarios/cash.md`'s intro, `scenarios/README.md`). It builds on SCN-0174 in the same file (PF-11's November bill and dispute; read it first), `scenarios/backbilling.md` SCN-0058 (Kyle's two-tier payment order, answer 16), `scenarios/cash.md` SCN-0081 (oldest first, the within-bill order; its common section), SCN-0091 (a customer's direction), SCN-0002 in `cancel-rebill.md` (credit and rebill). Conventions: `scenarios/README.md`. Cast: `scenarios/cast.md` §1 (Pecan Flat: 10% penalty on the full amount owed, never on an earlier penalty, every month; bills on the 20th, due the 1st; cut-off on the 10th).

Built record: payment applications and their recorded basis are v5.4.2-23 (`sql/v5.4.2-23-cash-reversals-positions-application.sql`; grep `invoice_applications_basis_check`: oldest_first, operator_override, restriction, floor_over_restriction, undo). The dispute and its determination's protected amount are v5.4.2-25 (`sql/v5.4.2-25-disputes.sql`, header lines 1–195). The collections gates are v5.4.2-26, in review, not mirrored. Ryan's rulings: `application/DECISION-LOG.md`, the three 2026-11-28 entries and the 2026-11-22 dispute entries (grep `^## `; never read it whole). Kyle's answer 16 (2026-11-05): in GBM, grep `answer 16` or "two tiers".

Ryan's standing rule: ask Kyle only about where money ends up, law, or rule conflicts; settle the rest by standing rules. SCN-0180 is written as "settled by rule" from answer 16, by analogy (a protected amount, like a backbill, cannot ground a disconnection). Check whether that analogy truly settles it, or whether it is a where-money-ends-up question that belongs to Kyle or Ryan (for example: at Pecan Flat a protected amount is also shielded from the penalty, which a backbill may not be; at Bluebonnet the dispute stops disconnection but not the penalty).

Check:
1. **Arithmetic and dates**: every figure in (a) – (d), four-decimal working, half-up per line; weekdays (2026 – 2027).
2. **The rule**: is "the protected amount is the last money owed on the bill" (it stays whole until the open balance falls below it) a fair reading of the protection under Pecan Flat's default, Bluebonnet's rule and §7.45 (16 TAC §7.45(6)(D), `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`)? Is any alternative more protective or more faithful?
3. **Built / not built**: every claim about what is recorded or refused. Is the basis gap in "What is recorded" real (does any basis value fit (c))? Does the reading of (d) match SCN-0091?
4. **Consistency** with SCN-0174 (its (a) – (d), the Nov 30 payment, the setting of 2026-11-28), SCN-0058, SCN-0081, SCN-0178, SCN-0169, and the cast.
5. **Gaps**: cases a C# test could not be built from (ambiguous Given/When/Then); important omissions (a credit, a payment after the protection ends but before it falls due, Gulf Plains' figures).
6. **Plain language**: no table or column names in scenario text.

Report: numbered findings, each with severity (blocking: wrong figure or wrong claim; should-fix; nit), the line, the evidence (file:line), and the fix. Write the full report to the path given in your task (explicitly requested), then reply with a one-paragraph summary under 150 words.
