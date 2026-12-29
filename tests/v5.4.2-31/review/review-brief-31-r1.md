# Review brief: v5.4.2-31 r1 — franchise fees, keyed to the city as a place

**Date:** 2026-12-29. **Kind:** patch review, round 1.
**Reviewers:** Opus, Fable and Codex, independently. Do not read the other reviewers' files.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-31/review/patch-31-frozen-r1.sql` | `66f76de5fae0a8863cbd6ab7f4fb5b7e` |
| `tests/v5.4.2-31/review/battery-31-frozen-r1.sql` | `14c4f82cc36f4f8d63bae59d3c8241b8` |
| `tests/v5.4.2-31/review/mutations-31-frozen-r1.py` | `87130001b6870bee4fa7ba6f4c02ded7` |
| `tests/v5.4.2-31/review/preconditions-31-frozen-r1.sh` | `adbc7c11ee8c5134353f8cd921d34fcf` |
| `tests/v5.4.2-31/review/franchise-31-frozen-r1.sh` | `f468cf7ccbdb673e6b8ec69ba50c08a8` |
| `tests/v5.4.2-31/review/older-tests-31-frozen-r1.diff` | `ea9939ed5efbdcb8c66d5388b0368b70` |

`older-tests-31-frozen-r1.diff` is the change to `tests/ci.sh` (the patch, its battery, races and preconditions registered) and to battery -30: it closes a place, then alters `places` in the same transaction, which -31's own deferred check on `places` makes PostgreSQL refuse; the battery now runs the queued checks first.

## What the patch does

Design: `application/franchise-build-2026-12-29/v5.4.2-31-design.md`; sources and what was settled by rule: `franchise-inventory.md` beside it; what the core must do: `contract-draft.md` beside it. The patch header lists its parts and known limits. In short:

1. **`franchise_fee_tariffs`** replaces `franchise_fee_rules` (empty; keyed on a typed city name; the patch refuses if it holds a row). On the rule-terms template, role tariff, keyed by the city's kind and code and the customer type. Document `franchise_fee` v1, one of two shapes: a percent (rate, base, excluded rate items, exempt programs, reference date, source, citation), or none (source, citation). An insert check: the writer's own utility; a municipality of the row's state in force over the whole of the row's dates; four decimals; `gas_sales` only on gas; excluded rate items are the utility's own.
2. **A deferred check on `places`** refuses closing a city from under a fee row, as -30's does for tax levies.
3. **`franchise_fee_as_of()`**: the row in force on a date as known at an instant.
4. **`franchise_fee_setup_gaps()`**: cities and customer types with no row, and premises with nothing recorded about being in a city.
5. **`validate_snapshot_reference()`** re-issued: a snapshot may cite a `franchise_fee_tariffs` or `tax_levies` row, by a rule of its own for template tables. `franchise_fee_rules` leaves the list.
6. Comments on three old columns say no fee reads them.

Authority: Kyle 2026-11-06 (franchise fee base), 2026-10-14 (answers 2 and 4), D6-1 of 2026-07-10, 2026-09-02 (the size-tier defect); Ryan 2026-12-29 (deposits are in neither base; a bill stops where a city has no row). Kyle's files are in `../gas-billing-memory/application/`; Ryan's decisions in `application/DECISION-LOG.md`.

## Drafting calls to check in particular

- **The citation rule for template rows.** A closed row still governs the days before its end, so a close does not refuse it. The row must have been recorded by the snapshot's instant and, as known then, be in force on some day from `period_start` to the later of `period_end` and `invoice_date`. Too loose, too strict (rebills, corrections, a bill with no period), or wrong when the invoice is not visible to the caller?
- **The seven older tables' branch** of that function must behave exactly as before.
- **The insert check runs as the writer.** Rate items and places are read under row-level security; the row's own utility is filtered explicitly. Any path where the owner, a platform admin or `tally_app` gets a different answer?
- **The two checks on `places`** (this and -30's): order, locks, a succession, a deadlock between a fee row and a levy on the same city.
- **The setup report** (known limit L3): can it stay silent about a premise whose bill would stop, beyond what L3 says?
- **Dropping the table and the old lookup:** anything still naming them?

## Known limits (in the patch header)

- **L1.** The database does not check a fee line against its row until a line can name one (the money stream).
- **L2.** A row's first day is never undone; a wrong row is closed no earlier than the day after it starts (every template table).
- **L3.** The setup report reads the premise's customer and type as they stand now, and a row for one of a utility's systems answers for the service.
- **L4.** A row recorded by a transaction still open at a bill's instant can be seen by a later replay and not by the bill (-30's L7).

Texas cities are not loaded as places here (-32). CI-044 stays PARTIAL.

## Results so far (reproduce them)

- **Strict apply, twice:** clean. A dump of the patched clone restores with equal counts of relations, constraints, triggers and functions.
- **`battery-31.sql`:** 111 PASS on `tally` + -31.
- **`races/franchise-31.sh`:** 3 of 3 (a close behind a fee row; a fee row behind a close; a successor city row committed while a fee row waits).
- **`preconditions-31.sh`:** 2 of 2.
- **`mutations-31.py`:** 86 of 86 where named. On the first run 78 were; the other 8 were caught by an earlier check of the same rule or refused by the template at apply, and the runner's labels were corrected (no change to the patch or the battery).
- **`tests/ci.sh`:** all pass (82 steps), with -36 r3 pending before -31; -36 r4 has landed on `main` since.

## What to answer

1. Does each rule hold, and is there a path around any (roles, row-level security, the as-of instants, NULLs, a re-apply)?
2. Is anything read as known at an instant wrong (too early, too late)?
3. Does the patch or the older-test change break anything earlier patches had right?
4. The tests: is any claim narrower than its check, or any mutation caught for the wrong reason?
5. Does the contract draft tell the core anything the schema contradicts?
6. Do L1–L4 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv31opus`, Fable `rv31fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts. Every database claim must be a probe file in `tests/v5.4.2-31/review/codex-r1-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r1 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-31.py`, `preconditions-31.sh`, `try-31.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-31/review/<reviewer>-r1.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
