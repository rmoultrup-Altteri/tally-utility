You are Codex, reviewer of patch v5.4.2-36, review round 4.

Read and follow `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/brief-r4.md` exactly. Check the md5 of both frozen files (in `review/`) first and stop if one differs.

You review SOURCE ONLY. Do not run docker, psql, ci.sh or the races. Every database claim must be a probe file in `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/codex-r4-probes/` (run as owner on a fresh clone of `tally` with frozen r4 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message for caught errors). New functions are not executable by other roles here: GRANT EXECUTE on your own pg_temp functions before `SET LOCAL ROLE`. The author will run them. `build-invariant.py --check` is source-only and you may run it.

The schema is `/Users/ryanscomputer/code/tally-utility/sql/tu.sql` (65,384 lines: grep, do not read it whole). It is append-only: the last definition of a function is the live one. All r1 and r2 reviews may be read. Do not read this round's reviews by the others (`opus-r4.md`, `fable-r4.md`).

Write the full review to `/Users/ryanscomputer/code/tally-utility/tests/v5.4.2-36/review/codex-r4.md`: verdict "ready" or "not yet", with blocking / should fix / notes, each marked executed or predicted. Modify no other file except your probes.
