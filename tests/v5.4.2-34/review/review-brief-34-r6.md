# Review brief: v5.4.2-34 r6: one record of everything sent (notices, wave 5) — words-only confirmation

**Date:** 2026-12-23. **Kind:** patch review, round 6: a confirmation of words.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's round-6 files.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r6.sql` | `52ce7aba5d5b86ef868514f91d3c53fe` |
| `tests/v5.4.2-34/review/battery-34-frozen-r6.sql` | `5e6e3af1286e051a2472959348d1b7f7` |
| `tests/v5.4.2-34/review/communications-34-frozen-r4.sh` | `7b165762bcdb5b0a52bc60c20fdd55fb` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r5.py` | `912401f40190b686886ea6ad0fc23e22` |
| `tests/v5.4.2-34/review/mutations-34-frozen-r6.py` | `2874496824c18321cdd3fb62d18386ad` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r2.sql` | `f250b5656cc8a92b0526320c9e50d12f` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r2.sh` | `8689f6e9610fda9f12eeabdf5d75fc87` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r2.sql` | `12bef3d28d13df126023dc6795aa4996` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |

The race script is unchanged since round 4 and the fill script since round 5 (their earlier copies apply). Each file changed since round 5 has an r5→r6 diff beside it: `<name>-r5-to-r6.diff`.

## Background

All three of you judged r5 **ready** (`opus-r5.md`, `fable-r5.md`, `codex-r5.md`). Your wording items were merged into `application/notices-build-2026-12-21/v5.4.2-34-r6-plan.md` (as built), settled by rule; Ryan asked for this confirmation before the mirror. **r6 changes no behaviour**: the patch diff touches the header, SQL comments, two `COMMENT ON` strings and one pinned md5 (the retry function's comment sits in its body). AC-66's second reason in `application/APPLICATION-CONTRACTS.md` was rewritten again.

## What to check

1. **No behaviour changed** (the patch diff).
2. **The words are right:** R16 and AC-66's second reason (a later decision that supersedes the notice's decision, told from one that only covers it, with each outcome); the retry's equivalence comment (a loaded notice citing a decision with no location); the backfill's COMMENT (void bills; -05's gate); the version guard's COMMENT (the empty bracket).
3. **The tests:** N2c's label; the runner's label scan (`refuses_state` included: 273 labels, unique) and its comment.
4. **Anything else blocking the mirror.**

## Results so far (reproduce them)

- **Strict apply, twice** on a fresh clone of `tally`: clean, then skipped by its marker.
- **`battery-34.sql`:** 273 checks.
- **`races/communications-34.sh`** (r4 copy): 36 checks; `--selftest` passes.
- **`mutations-34.py`:** 113 of 113 caught at their named checks (full run 2026-12-23).
- **`tests/ci.sh`** with -34 pending: all 60 steps pass (2026-12-23).

## What to answer

Verdict "ready" or "not yet". A wrong word is S unless it would mislead a caller into a wrong write (then B).

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r6.sql`. The races run as `bash communications-34-frozen-r6.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied. Do not run the mutation runner (it drops and recreates its own database and takes over an hour); read it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutations. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r6-probes/`. Each probe runs as the owner, on a fresh clone with frozen r6 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r6.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
