# Review brief: v5.4.2-32 r2 — Texas cities, transit authorities, districts and combined tax areas, with the published rates

**Date:** 2026-12-30. **Kind:** patch review, round 2.
**Reviewers:** Opus, Fable and Codex, independently. Do not read the other reviewers' round-two files. All three round-one reviews and Codex's probe output (`tests/v5.4.2-32/review/{opus,fable,codex}-r1.md`, `codex-r1-probe-results.txt`) are open to everyone.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-32/review/patch-32-frozen-r2.sql` | `99f8a61ffb810af838b4de11981960b3` |
| `tests/v5.4.2-32/review/battery-32-frozen-r2.sql` | `468f962647dd6f5670da9c79f488d1c4` |
| `tests/v5.4.2-32/review/mutations-32-frozen-r2.py` | `529bd3709b2dcc28084e11ae1296afb0` |
| `tests/v5.4.2-32/review/load-rules-32-frozen-r2.sh` | `b067eaef74ca1ce2c891cfc43bca8c20` |
| `tests/v5.4.2-32/review/expected-32-frozen-r2.py` | `eb6d3342001792566e9b61bfcb306d7f` |
| `tests/v5.4.2-32/review/patch-32-r1-to-r2.diff` | `fd8c67bdbaf7f15134873dd04a7c81f7` |
| `tests/v5.4.2-32/review/battery-32-r1-to-r2.diff` | `f8905d18a342ea4d32dbcccba8f6cd63` |

`patch-32-r1-to-r2.diff` and `battery-32-r1-to-r2.diff` are what changed since round one. The older-test change (battery -30, `tests/ci.sh`) is as it was in round one.

## What changed, and why

Every finding of round one and what was done with it: `application/texas-places-build-2026-12-29/v5.4.2-32-r2-plan.md` (its last section says what was built). Design (draft 3), source inventory and the contract draft are beside it. In short:

1. **An area's list counts only while it is known to be complete.** New fact kind `sales_tax_also_charged_known`, new `combined_area_list_known()`; `combined_area_admits()` raises P0002 without it, and on NULL or a place that is no area. So the lookup refuses in every combined area before 2026-10-01.
2. **Itasca** (Ryan, 2026-12-30, DECISION-LOG): its list is recorded as not known, the inferred county is gone, a bill there stops.
3. **One report, `sales_tax_premise_gaps()`,** in place of `sales_tax_over_limit()`: `over_limit`, `limit_not_known`, `area_list_not_known`, `area_place_not_recorded`.
4. **`tax_levy_reference_gaps()`:** an area whose list is not known silences nothing.
5. **The load's closing check reads the tables, both directions,** and adds up the areas from them; a start date that differs is refused.
6. **125 county codes** of the Comptroller's.
7. The header's limits L3, L4, L7 reworded; L8 (Shoreacres), L9 (ten areas whose two lists differ), L10 (Forney's date) new. The contract draft follows.

## Drafting calls to check in particular

- **Is any answer still given where the truth is not known?** The lookup, both reports, the test of one place; a date before the lists, an instant before a fact was recorded, an area whose word ended, a premise recorded in the area and nowhere else.
- **Refused for the state and the area too:** `combined_area_admits()` raises even when asked about the state. The lookup relies on it: at every premise in an area it asks about the area itself. Does any plan skip that call?
- **The report picks the answerable premises first** (materialized steps), because one refusal would end it for the whole utility. Can any premise still end it, or drop out of it unseen?
- **`area_place_not_recorded` counts a place the premise is known to be outside as not recorded.** Is that ever a false alarm nobody can clear?
- **`limit_not_known` for every state;** a state with no limit is to be recorded with 100.
- **The closing check both ways:** can a fact of a loaded kind in force on 2026-10-01 still pass unseen, or a rightful later change be refused, beyond what the header says?
- **County codes** (Codex and one other by their own route): 125, against the rate file.
- **Itasca, L8, L9 and L10:** is each stated as the sources have it? L10's quarter files could not be saved (the site refused).

## Results so far (reproduce what you may)

- **Strict apply, twice:** clean; 1,861 places and 6,844 facts, then 0 and 0.
- **`battery-32.sql`:** 146 PASS on `tally` + -32; 146 also with generic plans forced.
- **`load-rules-32.sh`:** 16 of 16. **`digests-32.sh`:** 11 of 11 (not an independent check).
- **`mutations-32.py`:** 142 of 142 where named, on the frozen files. The first full run caught 132 where named. Eight labels were moved to an earlier check that failed for the same reason. Two were faults in the tests: load rule P12 also planted a wrong date, so the parent went untested (fixed); and one mutation was caught by a refusal, not by its answer, so check R9 now runs before section K. The patch did not change for any of these.
- **`tests/ci.sh`:** 89 of 89 on the third run, with -32 and money's -37 (r5) both pending. The two runs before it, on the same files, failed on other streams' two-session tests: races -23 (CR21) in the first; races -26 (CR5) and -34 (CM8b) in the second. Each said that session B "was never seen waiting on a lock"; for CR5 and CM8b the script adds that the outcome was as expected. The machine was busy both times. Run one at a time on a clone with -32 (and -37 for the last two), all three pass: 51, 35 and 36 checks. On a clone without -32, run beside another race, races -23 failed too, at other checks (CR27). The author reads this as timing, not this patch; say so if you see otherwise.
- **Time:** 20,000 premises, all in a combined area, 40,000 memberships: the premise report 8.2 s, the published-rate report 0.2 s. (Round one's report read the limit once a row.)

## What to answer

1. Is each round-one finding answered, and does any answer open something new?
2. Is there a path around any rule (roles, row-level security, the as-of instants, NULLs, a re-apply)?
3. Does the patch break anything earlier patches had right?
4. The tests: is any claim wider than its check, or any mutation caught for the wrong reason?
5. Does the contract draft tell the core anything the schema contradicts, or leave a silent error unsaid?
6. Do L1–L10 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv32opus2`, Fable `rv32fable2`):
1. `CREATE DATABASE <name> TEMPLATE tally` (try again if refused because `tally` is in use: other streams clone it too).
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts under `tests/`. You may run your own Python over the source files, from a directory of your own under `/tmp` (`python3 -I`). Every database claim must be a probe file in `tests/v5.4.2-32/review/codex-r2-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r2 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-32.py`, `load-rules-32.sh`, `try-32.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Touch no database but your own.
- The Comptroller's website is not needed; the files are here.
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-32/review/<reviewer>-r2.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
