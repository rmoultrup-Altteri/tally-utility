You are Codex, reviewer of patch v5.4.2-34, review round 3.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-34/review/review-brief-34-r3.md` exactly. Check the nine frozen md5s (and the brief's md5 in review-brief-34-r3.md5) first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh, the races or the mutation runner. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-34/review/codex-r3-probes/` (owner, fresh clone with frozen r3 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors; a COPY probe must print its own error, since psql leaves LAST_ERROR_SQLSTATE at 00000 after a failed COPY). The author will run them.

Round 1 and round 2 reports (opus-r1, fable-r1, codex-r1, opus-r2, fable-r2, codex-r2) are open to you. Do not read `opus-r3.md` or `fable-r3.md`. The r3 plan, design, inventory and DECISION-LOG are in tally-utility `application/`; the rulings are in `/Users/ryanscomputer/code/gas-billing-memory/application/`.

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-34/review/codex-r3.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.
