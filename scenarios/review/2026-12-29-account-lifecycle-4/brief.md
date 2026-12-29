# Review brief: account's life SCN-0220 – 0225, round 30 (2026-12-29)

**What to review:** `scenarios/account-lifecycle.md`, section "Two people at one house; and a move-out with something still open" (SCN-0220 – 0225), the findings items 17 – 19 and the revised "Not yet written" line; `scenarios/cast.md` rows BB-55, BB-56, PF-22 – PF-24, GP-32 – GP-34 and Pecan Flat's "Deposit refund" row. Commit c78610d.

**Context:** read the file's top (the common section, the status table) and the family's earlier scenarios as needed, especially SCN-0183, 0186, 0191, 0215, 0218. These are plain-language Given/When/Then scenarios that specify behaviour ahead of the C# core; this stream writes no schema. Standing rules: bookkeeping is settled by rule; money, law or rule conflicts go to Kyle as Open, with a provisional customer-protective outcome; a refund is never held back; fees follow the tariff as in `cast.md`; invented facts are marked **invented**; "Built" claims must match the last definition in `sql/tu.sql` (65k lines: grep, never read whole; the LAST CREATE OR REPLACE wins).

**Check:**
1. Each "Built", "Today" and "Not built" claim against `sql/tu.sql` (disputes -25; collections and disconnect orders -26, -34; payment plans and holds -33; the account status trigger -06).
2. Consistency with `disputes.md` (SCN-0174, 0176, 0178), `cash.md` SCN-0084, `deposits.md`, `service-orders.md`, and the family's earlier scenarios and findings.
3. Every figure and date (weekday, arithmetic, rounding half-up per line, the Bluebonnet tax lines).
4. Whether each "settled by rule" is really bookkeeping, or a money/law question that should be Open for Kyle; whether the provisional outcomes protect the customer.
5. Gaps: a case in these six that a test would need and that is missing.

**Output:** findings ranked blocking / should-fix / nit, each with evidence (file:line), then verdict ready / not ready.
