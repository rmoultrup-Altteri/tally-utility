# Review brief: v5.4.2-32 r3 — Texas cities, transit authorities, districts and combined tax areas, with the published rates

**Date:** 2026-12-30. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, independently. Do not read the other reviewers' round-three files. The reviews of rounds one and two and Codex's probe output (`tests/v5.4.2-32/review/{opus,fable,codex}-r{1,2}.md`, `codex-r{1,2}-probe-results.txt`) are open to everyone.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-32/review/patch-32-frozen-r3.sql` | `5352f413e7fc095bf489fa0a62fd3c06` |
| `tests/v5.4.2-32/review/battery-32-frozen-r3.sql` | `d216ca167d67797c110cc408c776467c` |
| `tests/v5.4.2-32/review/mutations-32-frozen-r3.py` | `902e86713f1435760fa608ea5feee298` |
| `tests/v5.4.2-32/review/load-rules-32-frozen-r3.sh` | `ab590dadfd39bc4b708018b90e14420b` |
| `tests/v5.4.2-32/review/expected-32-frozen-r3.py` | `4cca9c7d839d90b316c7efa9b945c09e` |
| `tests/v5.4.2-32/review/patch-32-r2-to-r3.diff` | `60d386508b4ed58a859c6eeae52a5c2e` |
| `tests/v5.4.2-32/review/battery-32-r2-to-r3.diff` | `84e48381cf6b5f8968ad225b5b96db3c` |

`patch-32-r2-to-r3.diff` and `battery-32-r2-to-r3.diff` are what changed since round two.

## What changed, and why

Every finding of round two and what was done with it: `application/texas-places-build-2026-12-29/v5.4.2-32-r3-plan.md` (its last section says what was built). Design (draft 4), source inventory and the contract draft are beside it. In short:

1. **The lists end with their quarter** (Ryan, 2026-12-30, DECISION-LOG): each area's `sales_tax_also_charged_known` fact is born with its end, 2027-01-01; from then the lookup refuses in every combined area until the next file is loaded.
2. **Transit authorities stack** (Fable B1): the kind leaves its exclusive group, by a guarded vocabulary repair; the load refuses if a premise is already recorded under the old group, and refuses an area whose list names places one premise cannot all be recorded in.
3. **The lookup refuses a short answer** (Codex B1): in an area whose list names a place the premise is not recorded within, on the date and as known at the instant (P0002). It finds the area first, then asks about it. The report picks such premises out before the lookup.
4. **"No limit" can be recorded with 100** (Opus B1): the range ends at 101, its upper end being excluded.
5. **`tax_levy_reference_gaps()`** tests the kind of place inside the CASE (Fable S1).
6. The tests asked for in round two: the tax-axis filter (X19), the functions run as `tally_core` (S2), San Antonio (section Q), the quarter's end (section E).
7. The header: L3 reworded; L11 to L15 new; "must match" said exactly. The contract draft follows.

## Drafting calls to check in particular

- **The refusal of a short answer:** can a premise in an area still get an answer that leaves out a place its list names, at any instant? Can a rightful premise be refused with nobody able to clear it, beyond L12?
- **The report's `missing` step and the lookup's own test must agree,** or one refusal ends the report for a whole utility. Can they differ (a place's dates, a state, an axis, a closed row)?
- **The word is born with its end** and cannot be ended sooner (L15). Is there a mid-quarter correction that this blocks?
- **Lifting the group:** does anything else read it? Is the update safe on a re-apply, and against `sql/tu.sql` built from nothing?
- **From 2027-01-01** the published-rate report may ask for a tax an area silences (L3). Is that stated as strongly as it should be?
- **San Antonio itself** (L11): is disclosure enough for this patch?

## Results so far (reproduce what you may)

- **Strict apply, twice:** clean; 1,861 places and 6,844 facts, then 0 and 0.
- **`battery-32.sql`:** 181 PASS on `tally` + -32; 181 also with generic plans forced, and with money's -37 applied over it. Batteries -16, -25, -29, -30 and -31 pass on -32.
- **`load-rules-32.sh`:** 18 of 18. **`digests-32.sh`:** 11 of 11 (not an independent check).
- **`mutations-32.py`:** 162 of 162 where named, on the frozen files. The first full run caught 156 where named: five labels were moved to an earlier check that failed for the same reason or had the check itself put right (V8 planted a limit over the wrong days), one mutation was malformed SQL. The patch did not change for any of these.
- **`tests/ci.sh`:** 89 of 89 on the first run, with -32 and money's -37 (r7) both pending. -37 r8 was published during the run: `battery-32` alone was rerun over it, 181 PASS.
- **Time,** 5,000 premises, all in a combined area, round two and round three side by side on a busy machine: the premise report 6.0 s and 6.4 s. The 20,000-premise run on a quiet machine was not repeated (8.2 s in round two; 21 s in round three while two mutation runs were going).

## What to answer

1. Is each round-two finding answered, and does any answer open something new?
2. Is there a path around any rule (roles, row-level security, the as-of instants, NULLs, a re-apply)?
3. Does the patch break anything earlier patches had right?
4. The tests: is any claim wider than its check, or any mutation caught for the wrong reason?
5. Does the contract draft tell the core anything the schema contradicts, or leave a silent error unsaid?
6. Do L1–L15 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv32opus3`, Fable `rv32fable3`):
1. `CREATE DATABASE <name> TEMPLATE tally` (try again if refused because `tally` is in use: other streams clone it too).
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts under `tests/`. You may run your own Python over the source files, from a directory of your own under `/tmp` (`python3 -I`). Every database claim must be a probe file in `tests/v5.4.2-32/review/codex-r3-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r3 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE; grant every pg_temp helper to `tally_app` and `tally_core` before SET ROLE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-32.py`, `load-rules-32.sh`, `try-32.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Touch no database but your own.
- The Comptroller's website is not needed; the files are here.
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-32/review/<reviewer>-r3.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
