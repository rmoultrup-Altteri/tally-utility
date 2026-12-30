# Review brief: v5.4.2-32 r1 — Texas cities, transit authorities, districts and combined tax areas, with the published rates

**Date:** 2026-12-30. **Kind:** patch review, round 1.
**Reviewers:** Opus, Fable and Codex, independently. Do not read the other reviewers' files.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-32/review/patch-32-frozen-r1.sql` | `c2ecaee14d48e5a31ca55ddad8fb9da0` |
| `tests/v5.4.2-32/review/battery-32-frozen-r1.sql` | `a54278bcd867c67fc1e00ffd7f3dee75` |
| `tests/v5.4.2-32/review/mutations-32-frozen-r1.py` | `e90d94fc35be2886b2f8300e4ae02b1e` |
| `tests/v5.4.2-32/review/load-rules-32-frozen-r1.sh` | `70d187eedd69139c5e5d16686ca42b92` |
| `tests/v5.4.2-32/review/expected-32-frozen-r1.py` | `2ce6416fe20659aeb810fb90ad0d2ccf` |
| `tests/v5.4.2-32/review/older-tests-32-frozen-r1.diff` | `b59cc2a9c0ff2739c50898913330f0e5` |

`older-tests-32-frozen-r1.diff` is the change to `tests/ci.sh` (this patch's lines only are ours; money's -37 registered itself in the same file) and to battery -30, whose planted Texas rate now ends where the loaded one begins.

## What the patch does

Design: `application/texas-places-build-2026-12-29/v5.4.2-32-design.md`; sources and what does not line up: `source-inventory.md` beside it; what the core must do: `contract-draft.md` beside it. The patch header lists its parts, the load's rules and known limits L1–L7. The SQL is written by `build-patch-32.py` from `patch-32.template.sql`; read the frozen SQL, whose lists are about 1,900 lines. In short:

1. A new kind of place, `combined_tax_area` (34 TAC §3.334(g)(2)), four kinds of fact, two vocabulary rows widened (one behind a guard lifted for the statement).
2. The load, one DO block: 1,227 cities, 10 transit authorities, 512 districts, 112 combined areas; published rates of these, of 125 counties and of the state.
3. `combined_area_admits()`, `sales_tax_places_as_of()`: whose sales tax is charged at a premise.
4. `sales_tax_over_limit()`: premises whose local taxes pass the state's limit.
5. `tax_levy_reference_gaps()` (-30's) re-issued: skips what a combined area silences, and places a premise is known to be outside.

Authority: Kyle 2026-10-14 (answer 1; `../gas-billing-memory/application/`); Ryan 2026-09-30 and 2026-12-29 (`application/DECISION-LOG.md`): combined areas are in; a bill over the limit stops.

## Drafting calls to check in particular

- **The reading of the published files (Codex first; others sample).** The patch's lists and the battery's digests both come from `tests/v5.4.2-32/expected.py`, so no test here proves that the files were read correctly. Derive the rows from `application/texas-places-build-2026-12-29/sources/` by a script of your own, written before you read `expected.py`, and compare with the lists in the frozen patch: every city, code, rate, start date, residential answer, combined area, its city, and what still charges there. Report counts and every difference. The `.tsv` files were extracted from Comptroller pages; the rate file, Gazetteer and 2020 places file are as published.
- **Which cities:** 1,224 active on the Census 2025 list plus Brock, Bloomington and Mustang, because each levies a city sales tax. The special cases (Itasca with Hill County's 0.5%, the Forney crime district, two districts found only on the residential list).
- **The dates:** 1900-01-01 for cities on the 2020 list, 2025-01-01 for newer ones, the published effective date for the rest, 2026-10-01 for facts. Does any misstate something a bill or a later load would read?
- **The load's rules:** never overwrites; judged as of 2026-10-01; a no-op when re-applied after later changes. Any state of the database where it silently loads something wrong, or refuses where it should not?
- **An area silences everything its facts do not name,** the city included. Any premise where the lookup answers wrongly: two areas, an area recorded but the premise `outside` it, a city recorded on the regulatory axis only, an instant before the facts were recorded (they are recorded when the patch runs)?
- **`tax_levy_reference_gaps`** skips a place only where every premise in it is silenced; it reads as committed now. Is anything -30 reported right now lost?
- **The over-limit report** counts the utility's own rows and today's customer type. Can it stay silent about a bill that would pass the limit, beyond L7?
- **The guard on the vocabulary:** lifted for one UPDATE in the transaction and set back to ALWAYS.

## Results so far (reproduce them)

- **Strict apply, twice:** clean.
- **`battery-32.sql`:** 98 PASS on `tally` + -32.
- **`load-rules-32.sh`:** 12 of 12 (the load on a planted database: refusals, re-apply, later changes).
- **`digests-32.sh`:** 10 of 10 (the battery's figures equal `expected.py`'s; not an independent check).
- **`mutations-32.py`:** 96 of 96 where named. The first run (94) caught 88 where named: four labels were corrected, one check now names the function that refused, and one check was weak and was replaced (a place the premise is outside, tested on a premise whose area silenced it anyway). Before that run the battery had grown by the checks each filter lacked. The patch did not change.
- **`tests/ci.sh`:** 89 of 89, with -32 and money's -37 both pending.
- **Time:** 20,000 premises with 40,000 memberships: the over-limit report 13.7 s, the published-rate report 1.1 s.

## What to answer

1. Are the loaded rows what the published files say?
2. Does each rule hold, and is there a path around any (roles, row-level security, the as-of instants, NULLs, a re-apply)?
3. Does the patch or the older-test change break anything earlier patches had right?
4. The tests: is any claim narrower than its check, or any mutation caught for the wrong reason?
5. Does the contract draft tell the core anything the schema contradicts?
6. Do L1–L7 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv32opus`, Fable `rv32fable`):
1. `CREATE DATABASE <name> TEMPLATE tally` (try again if refused because `tally` is in use: other streams clone it too).
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts under `tests/`. You may run your own Python over the source files, from a directory of your own under `/tmp` (`python3 -I`). Every database claim must be a probe file in `tests/v5.4.2-32/review/codex-r1-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r1 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-32.py`, `load-rules-32.sh`, `try-32.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Touch no database but your own.
- The Comptroller's website is not needed; the files are here.
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-32/review/<reviewer>-r1.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
