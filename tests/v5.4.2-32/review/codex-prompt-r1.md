You are Codex, reviewer of patch v5.4.2-32, review round 1.

Read and follow `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-32/review/review-brief-32-r1.md` exactly. Check the frozen md5s first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh, or any script under tests/. You may run read-only shell commands over the repo. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-32/review/codex-r1-probes/` (owner, fresh clone of tally with frozen r1 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors). The author will run them.

You may read the design files in `application/texas-places-build-2026-12-29/` and Kyle's decision files in `/Users/ryanscomputer/code/gas-billing-memory/application/`. Do not read `opus-r1.md` or `fable-r1.md`. The schema is `sql/tu.sql` (grep, never read whole); the DECISION-LOG is in `application/` (grep its headings).

Write the full review to `/Users/ryanscomputer/code/tally-utility-rates/tests/v5.4.2-32/review/codex-r1.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.

Your first task is the independent check of the published figures (the brief's first drafting call). Write your own script under `/tmp/codex-32/` and run it with `python3 -I`; write it before reading `tests/v5.4.2-32/expected.py` or `build-patch-32.py`. Save a copy beside your probes as `codex-r1-probes/figures.py`.
