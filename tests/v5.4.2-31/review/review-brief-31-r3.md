# Review brief: v5.4.2-31 r3 — franchise fees, keyed to the city as a place

**Date:** 2026-12-29. **Kind:** patch review, round 3, a delta. Round 2: Opus, Fable and Codex all "ready", nothing blocking. Ryan chose to fix one weak check before the mirror.
**Reviewers:** Opus, Fable and Codex, independently. You may read all the round-1 and round-2 reviews; do not read the other reviewers' round-3 files.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

**Scope: what changed since round 2** (`r2-to-r3.diff`) and what it can reach. Do not repeat the whole review; anything outside the delta is welcome as a note, and a blocking item anywhere still blocks.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-31/review/patch-31-frozen-r3.sql` | `5c2a6efd39012ecf07e2d69281aeb17f` |
| `tests/v5.4.2-31/review/battery-31-frozen-r3.sql` | `a9903bbb39d2ed78f6b67afcffa9f628` |
| `tests/v5.4.2-31/review/mutations-31-frozen-r3.py` | `6455d4c4ddc0e842f52b490ad1a53e91` |
| `tests/v5.4.2-31/review/preconditions-31-frozen-r3.sh` | `adbc7c11ee8c5134353f8cd921d34fcf` |
| `tests/v5.4.2-31/review/franchise-31-frozen-r3.sh` | `f468cf7ccbdb673e6b8ec69ba50c08a8` |
| `tests/v5.4.2-31/review/older-tests-31-frozen-r3.diff` | `69a95ffec3df697c8cae42826ca99892` |
| `tests/v5.4.2-31/review/r2-to-r3.diff` | `22b54e31b1f3715b8165ebdcf0e9722b` |

## What changed since round 2

The findings and what was done with each, with what was not taken: `application/franchise-build-2026-12-29/v5.4.2-31-r3-plan.md`.

1. **The one change of behaviour** (Fable r2 S1, reproduced by the author). `validate_snapshot_reference()`, for `franchise_fee_tariffs` and `tax_levies` only: a correction's days end with its period (`invoice_type = 'correction'`); every other bill's still run to its invoice date when later. The row may still be in force on `valid_at` instead. The refusal's message names the same day.
2. **Words in the patch:** L4, L5, the comments on the guard and on `franchise_fee_setup_gaps()` (Fable N2, Opus S2).
3. **Contract draft, design, DECISION-LOG** (not in the frozen files; read them in the repo): the first-day rule on a correction compares the elected date with the **voided** bill's period end; the city is taken on the last day of the correction's own period; what the operator is offered when the elected date has no row; AC-15's two exceptions at the mirror (Opus S1, N1, N2; Fable S3).
4. **Tests:** the corrections are dated today; 17 more checks; 6 new mutations (Opus S3, Fable S1, S2, Codex S1).

## Drafting calls to check in particular

- **Only `invoice_type = 'correction'`.** A credit memo that names a bill, a duplicate or an ordinary bill dated long after its period keeps the wide window (L5). Should any of them end with its period too?
- **Is a legitimate citation now refused?** The contract reads a correction's rows on `valid_at`, or on the first day of its own period: is there a third day anything reads?
- **The contract's new correction bullets:** does the example (June 1 to 30 corrected to June 1 to 28) come out as stated, and do a "current" election and a custom date equal to the voided bill's period end?

## Results so far (reproduce them)

On `tally` rebuilt from the `tu.sql` that carries -36 (mirrored 2026-12-29, after round 2's freeze):

- **Strict apply, twice:** clean. A dump of the patched clone restores with equal counts of relations, constraints, triggers and functions.
- **`battery-31.sql`:** 146 PASS. Against the round-2 patch the same battery fails first at K3, the gap.
- **`races/franchise-31.sh`:** 3 of 3. **`preconditions-31.sh`:** 2 of 2 (on `tally` before -36).
- **`mutations-31.py`:** 109 of 109 where named. One older mutation's anchor had to follow the edit.
- **`tests/ci.sh --build`:** all pass, 80 steps.

`older-tests-31-frozen-r3.diff` also shows the money stream taking -36 off `ci.sh`'s pending list; that part is not this patch's.

## What to answer

1. Is each round-2 finding closed, by the patch, the tests, the contract or a stated limit?
2. Does the one condition do what it says, refuse nothing legitimate and open nothing?
3. The tests: is any claim narrower than its check, or any new mutation caught for the wrong reason?
4. Is the patch ready to enter `sql/tu.sql`?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv31opus`, Fable `rv31fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts. Every database claim must be a probe file in `tests/v5.4.2-31/review/codex-r3-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r3 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-31.py`, `preconditions-31.sh`, `try-31.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-31/review/<reviewer>-r3.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
