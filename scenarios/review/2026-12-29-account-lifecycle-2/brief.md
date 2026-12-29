# Review brief: account's life, new scenarios SCN-0214 – 0219, round 27 (2026-12-29)

**Under review:** the section "Moves that come undone, and records that arrive late" in `scenarios/account-lifecycle.md` (SCN-0214 – 0219), the new items 12 – 16 of its "What this family found", and the cast rows BB-52 – BB-54, PF-21, GP-29 – GP-31 (`scenarios/cast.md`). The rest of the file was reviewed on 2026-12-01; read its common section (the status proposal table, the day of a move, the keying-time gap) as the frame, not as the object of review.

**What it is.** Scenarios for the C# core: plain Given/When/Then cases a future test suite will encode. This stream writes no schema; proposals go to the schema streams as board notes.

**Standing rules:** a once-only step is stored and a state a later event can undo is read (Ryan 2026-10-21); a built claim must match the LAST definition in `sql/tu.sql` (append-only, the last CREATE OR REPLACE wins); fees follow the tariff as recorded in `cast.md`; invented facts marked **invented**; bookkeeping settled by rule, money/law/rule conflicts to Kyle as open questions with a provisional, customer-protective outcome; a utility's own policy becomes a setting stated before go-live; a refund is never held back; no invented money or law rule presented as settled.

**Check, in order:**
1. Every "today", "built" and "refused" claim against `sql/tu.sql` (cite lines): the account-status guard (`enforce_customer_lifecycle`), deposits (`enforce_deposit`, return evidence `enforce_deposit_return_due_evidence`, return reasons), returned payments, disputes' shelter (-25), disconnection (-26, -34).
2. Arithmetic (Bluebonnet R-U: $12.80, $2.96/Mcf, $5.35/Mcf commodity, June 2027 gas cost $0.40, city 1% and district 0.25%, half-up to the cent) and dates (2027; weekends; due dates).
3. Consistency with the family's own earlier scenarios (SCN-0181 – 0192), `deposits.md` (SCN-0007, 0009, 0044), `cash.md` SCN-0084, `bills.md`, `disputes.md`, `service-orders.md`.
4. Any money or law rule asserted as settled without authority; whether each "Open (Kyle)" is framed so he can answer it.
5. Coverage: important cases these six miss.

**Output:** findings ranked blocking / should-fix / nit, with file lines and evidence; then verdict ready / not ready.
