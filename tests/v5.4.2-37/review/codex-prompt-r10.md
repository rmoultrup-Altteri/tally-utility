You are Codex, reviewer of patch v5.4.2-37, review round 10.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-37/review/review-brief-37-r10.md` exactly. Check every md5 in its two tables (and the brief's md5 in review-brief-37-r10.md5) first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh or the races. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-37/review/codex-r10-probes/` (owner, fresh clone with frozen r10 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors; a COPY probe must print its own error, since psql leaves LAST_ERROR_SQLSTATE at 00000 after a failed COPY). The author will run them. Check your psql quoting: a probe file that stops halfway proves nothing.

Do not read `opus-r10.md` or `fable-r10.md`; all earlier reviews are open to you. The design, inventory and DECISION-LOG are in tally-utility `application/`; the rulings are in `/Users/ryanscomputer/code/gas-billing-memory/application/`.

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-37/review/codex-r10.md`: verdict "ready" or "not yet", B/S/N items, each marked executed or predicted. Modify no other file except your probes.
