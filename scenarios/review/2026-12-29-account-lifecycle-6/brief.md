# Review brief: account's life SCN-0226 – 0230, round 34 (2026-12-29)

**What to review:** `scenarios/account-lifecycle.md`, section "A move undone after the deposit was settled; two applicants; a refund under way; a final bill disputed; a landlord's deposit" (SCN-0226 – 0230), the findings items 20 – 23 and the revised "Not yet written" line; `scenarios/cast.md` rows BB-57 – BB-62, PF-25, and the settings rows "A refund once started" (Pecan Flat, Bluebonnet) and "Two applicants for one house" (Bluebonnet). Commit 4fff580.

**Context:** read the file's top (the common section, the status table) and the family's earlier scenarios as needed, especially SCN-0182, 0185, 0186, 0190, 0214, 0215, 0216, 0218, 0225. These are plain-language Given/When/Then scenarios that specify behaviour ahead of the C# core; this stream writes no schema. Standing rules: bookkeeping is settled by rule; money, law or rule conflicts go to Kyle as Open, with a provisional customer-protective outcome; a refund is never held back; a utility's own policy is a setting stated before go-live, with no default; fees follow the tariff as in `cast.md`; invented facts are marked **invented**; "Built" claims must match the last definition in `sql/tu.sql` (65k lines: grep, never read whole; the LAST CREATE OR REPLACE wins). Pending with Kyle (K-27): whether a deposit at a move-out pays amounts owed but not yet due.

**Check:**
1. Each "Built", "Today" and "Not built" claim against `sql/tu.sql` (the deposit sub-ledger and its event guard, -06 and -15: refund_initiated / refunded, applications while a refund is pending; the account status trigger -06; disputes -25; returned payments -23).
2. Consistency with `deposits.md` (SCN-0007, 0009, 0044), `cash.md` (SCN-0084, 0088), `disputes.md` SCN-0178, `gas-cost-zones-and-reads.md` SCN-0140, and the family's earlier scenarios and findings.
3. Every figure and date (weekday, arithmetic, rounding half-up per line, the Bluebonnet tax lines, Bluebonnet's due date moving off a weekend).
4. Whether each "settled by rule" or utility setting is really bookkeeping or the utility's own policy, or a money/law question that should be Open for Kyle; whether the provisional outcomes protect the customer.
5. Gaps: a case in these five that a test would need and that is missing.

**Output:** findings ranked blocking / should-fix / nit, each with evidence (file:line), then verdict ready / not ready.
