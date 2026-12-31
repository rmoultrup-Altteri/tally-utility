# Review brief: v5.4.2-32 r4 — Texas cities, transit authorities, districts and combined tax areas, with the published rates

**Date:** 2026-12-30. **Kind:** patch review, round 4 (confirming).
**Reviewers:** Opus, Fable and Codex, independently. Do not read the other reviewers' round-four files. The reviews of rounds one to three and Codex's probe output (`tests/v5.4.2-32/review/{opus,fable,codex}-r{1,2,3}.md`, `codex-r{1,2,3}-probe-results.txt`) are open to everyone.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-32/review/patch-32-frozen-r4.sql` | `503d03fca27875c0e364b67c3bd1213e` |
| `tests/v5.4.2-32/review/battery-32-frozen-r4.sql` | `95812c9dfdf6cf2bccd35e96fbd799c6` |
| `tests/v5.4.2-32/review/mutations-32-frozen-r4.py` | `da5382a10b1b84cd0bedf46c67883297` |
| `tests/v5.4.2-32/review/load-rules-32-frozen-r4.sh` | `5b01beae83a2f2ec6035e5dc80a77311` |
| `tests/v5.4.2-32/review/expected-32-frozen-r4.py` | `4cca9c7d839d90b316c7efa9b945c09e` |
| `tests/v5.4.2-32/review/patch-32-r3-to-r4.diff` | `d6a6ce37142b3902716c53becd0e04b5` |
| `tests/v5.4.2-32/review/battery-32-r3-to-r4.diff` | `a6dff9d0e5e5730d5aa6c9b699b18900` |

`patch-32-r3-to-r4.diff` and `battery-32-r3-to-r4.diff` are what changed since round three.

## What changed, and why

Round three: Opus and Fable ready, Codex not yet. Every finding and what was done with it: `application/texas-places-build-2026-12-29/v5.4.2-32-r4-plan.md` (its last section says what was built). Design (draft 5) and the contract draft are beside it. In short:

1. **A list can be withdrawn inside its quarter** (Codex B1; Ryan: "yes, build round four so a list can be withdrawn"). The fact kind is now `sales_tax_also_charged_known_before`, text, holding a date ('2027-01-01'), and it stays open. A list is known on a date when the word is in force that day, as known at the instant, and the date is before the one it names. So it still ends with its quarter, and closing it withdraws it sooner. The load's special end column is gone.
2. **Tests:** section W withdraws, restores and closes through the guards; E5 is the next load as it will be done; X20 and X20b hold the report to the lookup's two rules (Opus S3); K13, K13b for the date and for a value that is no date.
3. **Words only:** L3, L11, L14, L15 and the rules of the load reworded; the contract says what happens at a quarter's end outside the areas, and that a refusal at an instant is permanent for that instant.

## Drafting calls to check in particular

- **Is there an instant or a date at which a withdrawn, superseded or expired word still counts,** or a good one does not? The close is read as known at the bill's instant; the quarter's end always holds.
- **The date is text.** A value that is not YYYY-MM-DD counts as not known; one of that form that is no date (2027-02-30) raises. Can either end in an answer, or can the cast meet another kind of fact's value?
- **The next quarter's load** closes each word on the day it names and adds a successor (E5, load rule P7). Can it be done in a way that leaves a short answer?
- **Does anything still say the word is a yes or no,** or born with its end?

## Results so far (reproduce what you may)

- **Strict apply, twice:** clean; 1,861 places and 6,844 facts, then 0 and 0.
- **`battery-32.sql`:** 193 PASS on `tally` + -32; 193 also with generic plans forced, and with money's -37 (r8) applied over it. Batteries -16, -25, -29, -30 and -31 pass on that clone too.
- **`load-rules-32.sh`:** 18 of 18. **`digests-32.sh`:** 11 of 11 (not an independent check).
- **`mutations-32.py`:** 164 of 164 where named, on the frozen files, on the first run.
- **`tests/ci.sh`:** 89 of 89 on the second run, with -32 and money's -37 (r9) both pending. The first (beside -37 r8) failed on two things: battery -19, in both plan modes, whose check B1 read a balance as known at 2026-12-31 00:00Z, an instant that passed during the run (it failed the same on a clone without -32; the money stream has mended it); and races -26 (CR12, session B "never seen waiting on a lock", outcome as expected), which passed in the second run. The patch and its tests did not change between the two.
- **Time:** not repeated; round three's figures stand (premise report 6.4 s for 5,000 premises on a busy machine).

## What to answer

1. Is each round-three finding answered, and does any answer open something new?
2. Is there a path around any rule (roles, row-level security, the as-of instants, NULLs, a re-apply)?
3. Does the patch break anything earlier patches had right?
4. The tests: is any claim wider than its check, or any mutation caught for the wrong reason?
5. Does the contract draft tell the core anything the schema contradicts, or leave a silent error unsaid?
6. Do L1–L15 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv32opus4`, Fable `rv32fable4`):
1. `CREATE DATABASE <name> TEMPLATE tally` (try again if refused because `tally` is in use: other streams clone it too).
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts under `tests/`. You may run your own Python over the source files, from a directory of your own under `/tmp` (`python3 -I`). Every database claim must be a probe file in `tests/v5.4.2-32/review/codex-r4-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r4 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE; grant every pg_temp helper to `tally_app` and `tally_core` before SET ROLE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-32.py`, `load-rules-32.sh`, `try-32.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Touch no database but your own.
- The Comptroller's website is not needed; the files are here.
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-32/review/<reviewer>-r4.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
