# Review brief: account's life SCN-0214 – 0219, round 28 (narrow confirmation, 2026-12-29)

Round 27's brief and reports: `scenarios/review/2026-12-29-account-lifecycle-2/` (brief.md; opus.md, fable.md, codex.md: all not ready). The author's fixes: the latest commit touching `scenarios/account-lifecycle.md` (`git log -1 -- scenarios/account-lifecycle.md`, and its diff), with `scenarios/cast.md`.

Note on one disputed finding: Opus round 27 S2 said a disconnection's turn-off reading is not built. The author kept the claim: v5.4.2-34 added `service_order_field_visits.final_reading_id` (sql/tu.sql ~60144, checked in `enforce_visit_notice_and_read`). Check that.

**Check:** for each round-27 blocking and should-fix finding of all three reviewers, fixed / partial / missing (or rightly declined) with evidence; then any new contradiction the edits introduce (sql/tu.sql last definitions, the family's earlier scenarios, deposits/cash/bills/disputes). Arithmetic of any new figure. Do not re-review settled parts.

**Output:** findings ranked blocking / should-fix / nit, then verdict ready / not ready.
