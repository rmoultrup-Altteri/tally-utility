You are Codex, reviewer of patch v5.4.2-33, review round 6.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-33/review/review-brief-33-r6.md` exactly. Check the eight frozen md5s (and the brief's md5 in review-brief-33-r6.md5) first and stop if one differs. Your earlier reports are `codex-r1.md` to `codex-r5.md` (each with the author's run of your probes appended); start your report with a table of the round-5 findings (all reviewers', as the brief lists them), closed or not.

You review SOURCE ONLY. Do not run docker, psql, ci.sh, the races or the mutation runner. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-33/review/codex-r6-probes/` (owner, fresh clone with frozen r6 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors; a COPY probe must print its own error). The author will run them.

Do not read `opus-*.md` or `fable-*.md`. The design, the r2 and r6 plans, inventory and DECISION-LOG are in tally-utility `application/`; the rulings are in `/Users/ryanscomputer/code/gas-billing-memory/application/`.

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-33/review/codex-r6.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.
