You are Codex, reviewer of patch v5.4.2-31, review round 2 (you reviewed round 1: `codex-r1.md`; the author's run of your probes: `codex-r1-probe-results.txt`).

Read and follow `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-31/review/review-brief-31-r2.md` exactly. Check the frozen md5s first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh, or any script under tests/. You may run read-only shell commands over the repo. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-31/review/codex-r2-probes/` (owner, fresh clone of tally with frozen r2 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors). The author will run them.

You may read the design files in `application/franchise-build-2026-12-29/` and Kyle's decision files in `/Users/ryanscomputer/code/gas-billing-memory/application/`. Do not read `opus-r2.md` or `fable-r2.md`. The schema is `sql/tu.sql` (grep, never read whole); the DECISION-LOG is in `application/` (grep its headings).

Write the full review to `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-31/review/codex-r2.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.
