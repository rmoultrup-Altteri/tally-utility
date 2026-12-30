# Review brief: collections SCN-0231 – 0234, round 38 (2026-12-29)

**What to review:** the new file `scenarios/collections.md` (common section, SCN-0231 – 0234, "What this family found", "Not yet written"); `scenarios/cast.md` §7 "Cut-off rules and reconnection" and rows PF-26, BB-63, GP-35; `scenarios/README.md`'s new row. Commit bae0eb8.

**Context:** plain-language Given/When/Then scenarios that specify behaviour ahead of the C# core; this stream writes no schema. The cut-off rules are being built by the money stream as v5.4.2-37 (design: `application/collections-rules-build-2026-12-23/v5.4.2-37-design.md`; source inventory beside it; NOT in `sql/tu.sql` yet). Built and mirrored: -26 (collections decisions), -33 (enrollments, plans), -34 (communications, the notice left at a disconnection), -35 (lateness: late-fee rules, decisions citing rule rows), -36. Recent rulings: `application/DECISION-LOG.md` top entries (2026-12-29 money -37: the rule on the cut-off day decides; 2026-12-23: at least one written notice saying how to dispute; 2026-12-23 late fee by issue day; 2026-12-21 notice left at disconnection; 2026-11-25 cut-off settings required before go-live). Texas text: `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` (§7.45(4)) and `tac7-460.txt`.

Standing rules: bookkeeping is settled by rule; money, law or rule conflicts go to Kyle as Open, with a provisional customer-protective outcome; a utility's own policy is a setting stated before go-live, with no default; fees follow the tariff as in `cast.md`; invented facts are marked **invented**; "Built" claims must match the last definition in `sql/tu.sql` (66k lines: grep, never read whole; the LAST CREATE OR REPLACE wins); "(-37)" claims must match the -37 design.

**Check:**
1. Each "Built" claim against `sql/tu.sql` (enforce_collections_decision and its C3h / C4 checks; dunning_events and adhoc_charges citing decisions; the disconnect visit citing the door hanger and turn-off reading, -34; late_fee citing its rule, -35); each "(-37)" claim against the design.
2. The Texas readings in SCN-0233 against the rule text: the five working days after delinquency and the notice's five overlapping; the closed-day rule; the freeze test; the medical hold's filing window and 20 days.
3. Every figure and date (weekdays in 2027, arithmetic, rounding half-up per line, Bluebonnet's tax lines and penalty as `account-lifecycle.md` SCN-0217, Pecan Flat's penalty as SCN-0053).
4. Consistency with earlier families (`cast.md` §1 – §3, `deposits.md` SCN-0008, 0010, `account-lifecycle.md` SCN-0217, 0224, `disputes.md` SCN-0178, `unmatched-cash-and-pledges.md` SCN-0124, `service-orders.md`).
5. Whether each "settled by rule" or utility setting is really bookkeeping or the utility's own policy, or a money/law question that should be Open for Kyle; whether the provisional outcomes protect the customer.
6. Gaps: a case a test of these four would need that is missing.

**Output:** findings ranked blocking / should-fix / nit, each with evidence (file:line), then verdict ready / not ready.
