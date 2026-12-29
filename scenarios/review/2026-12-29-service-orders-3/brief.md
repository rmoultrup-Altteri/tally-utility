# Review brief: service orders family, round 24 (narrow confirmation, 2026-12-29)

Round 22's brief (`scenarios/review/2026-12-29-service-orders/brief.md`) still applies. Round 23's reports are in `scenarios/review/2026-12-29-service-orders-2/` (opus.md: ready with four should-fixes; fable.md and codex.md: not ready). The author's fixes are the latest commit touching `scenarios/service-orders.md` (see `git log -1 -- scenarios/service-orders.md`, and its diff), with edits to `scenarios/cast.md`, `scenarios/account-lifecycle.md` SCN-0182, and the DECISION-LOG entry "2026-12-29 (scenarios, service orders)".

**Check:** for each round-23 finding of all three reviewers (blocking and should-fix; nits briefly), fixed / partial / missing with evidence; then any new contradiction the fixes introduce (with sql/tu.sql last definitions, -26/-34, the table vs a scenario, or another scenario file). Do not re-review settled parts.

**Output:** findings ranked blocking / should-fix / nit, then verdict ready / not ready.
