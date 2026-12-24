You are Codex, reviewer of patch v5.4.2-36, review round 1.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/brief-r1.md` exactly. Check the md5 of both frozen files first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh or the races. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/codex-r1-probes/` (run as owner on a fresh clone of `tally` with frozen r1 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors; `SET LOCAL ROLE` for a role's own view; `SET LOCAL plan_cache_mode = force_generic_plan` to get a generic plan at once; a COPY probe must print its own error, since psql leaves LAST_ERROR_SQLSTATE at 00000 after a failed COPY). The author will run them. `build-invariant.py --check` is source-only and you may run it.

The schema is `/Users/ryanscomputer/code/tally-utility/sql/tu.sql` (65,384 lines: grep, do not read it whole). It is append-only: the last definition of a function is the live one. The reviews of -35 may be read. Do not read this round's reviews by the others (`opus-r1.md`, `fable-r1.md`).

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/codex-r1.md`: verdict "ready" or "not yet", with blocking / should fix / notes, each marked executed or predicted. Modify no other file except your probes.
