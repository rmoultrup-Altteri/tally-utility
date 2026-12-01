You are Codex, reviewer of patch v5.4.2-26, review round 7.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/review-brief-26-r7.md` exactly. Check the eight frozen md5s (and the brief's md5 in review-brief-26-r7.md5) first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh, the races or the mutation runner (`collections-26.sh --selftest` needs no database and you may run it). Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/codex-r7-probes/` (owner, fresh clone with frozen r7 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors; a COPY probe must print its own error, since psql leaves LAST_ERROR_SQLSTATE at 00000 after a failed COPY; a two-session probe names its files A and B and says the order to run them in). The author will run them.

Do not read `opus-r7.md` or `fable-r7.md` (your own earlier reviews, `codex-r1.md` to `codex-r6.md` with their probes' `.author-run.txt` results, and the r7 plan are yours to read). The design, inventory and DECISION-LOG are in tally-utility `application/`; the rulings are in `/Users/ryanscomputer/code/gas-billing-memory/application/`.

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-26/review/codex-r7.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.
