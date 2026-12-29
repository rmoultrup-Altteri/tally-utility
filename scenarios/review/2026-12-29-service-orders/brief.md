# Review brief: service orders family, round 22 (2026-12-29)

**Under review:** `scenarios/service-orders.md` (SCN-0206 – 0212), commit 577f33e, with its cast rows (`scenarios/cast.md` BB-47 – BB-51, GP-28).

**What it is.** A scenario family for the C# core: plain-language Given/When/Then cases a future test suite will encode. It writes no schema. Its "proposed" table and "For the schema" list go to the money stream (which owns `service_orders`) as a board note; that stream decides what the database enforces.

**Standing rules the family must follow** (see the earlier families for how they were applied: `scenarios/bills.md`, `scenarios/meters-and-readings.md`, and `application/DECISION-LOG.md` entries "2026-12-17 (scenarios, bills)" and "2026-12-29 (scenarios, meters and readings)"):
- A step that happens once and in order is stored, guarded and recorded; a state a later event can undo is read from the records, not stored (Ryan 2026-10-21).
- A built claim ("today accepted", "built", "refused") must match the LAST definition in `sql/tu.sql` (append-only; the last CREATE OR REPLACE wins). Disconnect orders are guarded by `enforce_disconnect_order` (v5.4.2-26) and field visits by `enforce_field_visit` and `enforce_visit_notice_and_read` (-26, -34).
- Fees follow the utility's tariff as recorded in `scenarios/cast.md`; where the tariff is silent, the platform adds none. Invented facts are marked **invented**.
- Settle bookkeeping by rule; money, law or rule conflicts go to Kyle (the domain expert) as open questions; a utility's own policy becomes a setting it states before go-live. Fail toward protecting the customer.
- No invented rules about money or law presented as settled.

**Check, in order:**
1. Every "today" and "built" claim against `sql/tu.sql` (cite line numbers).
2. The proposed table: is any move missing that a scenario needs, or allowed that a scenario refuses? Does it contradict -26's or -34's disconnect rules? Is *requires follow-up* as read-not-stored coherent? Is refusing *cancelled* after field work right, given SCN-0208 (c)?
3. Each scenario's arithmetic and dates (June 2027; Mon May 31 is Memorial Day), and its consistency with `account-lifecycle.md` SCN-0182, 0184, `meters-and-readings.md` SCN-0199, 0200, and `bills.md`.
4. Anything a scenario asserts that is a money or law rule nobody has settled.
5. Coverage: the most important order paths missing.

**Output:** findings ranked blocking / should-fix / nit, each with the file line and evidence, then a verdict: ready / not ready.
