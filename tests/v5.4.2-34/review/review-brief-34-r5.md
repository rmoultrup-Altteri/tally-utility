# Review brief: v5.4.2-34 r5: one record of everything sent (notices, wave 5) — confirmation round

**Date:** 2026-12-22. **Kind:** patch review, round 5: a confirmation of words and tests.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's round-5 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r5.sql` | `ef0c2e7399db24a978551ddf38bc4d21` |
| `tests/v5.4.2-34/review/battery-34-frozen-r5.sql` | `186cc0f4fbd3003f0f4d550d639d3598` |
| `tests/v5.4.2-34/review/communications-34-frozen-r4.sh` | `7b165762bcdb5b0a52bc60c20fdd55fb` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r5.py` | `912401f40190b686886ea6ad0fc23e22` |
| `tests/v5.4.2-34/review/mutations-34-frozen-r5.py` | `2536c955cf3514b843cbab2ec0e30046` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r2.sql` | `f250b5656cc8a92b0526320c9e50d12f` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r2.sh` | `8689f6e9610fda9f12eeabdf5d75fc87` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r2.sql` | `12bef3d28d13df126023dc6795aa4996` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |

The live copies are identical today. The race script is unchanged since round 4 (its r4 copy applies); battery-26, race -26 and battery-33 since round 2; battery-13 since round 1. Each file changed since round 4 has an r4→r5 diff beside it: `<name>-r4-to-r5.diff`.

## Background

All three of you judged round 4 **ready** (`opus-r4.md`, `fable-r4.md`, `codex-r4.md`; Codex's five probes ran clean as predicted). Your should-fix items and notes were merged into `application/notices-build-2026-12-21/v5.4.2-34-r5-plan.md` (items 1–9 and "As built"), all settled by rule. **r5 changes no behaviour**: the patch's r4→r5 diff touches only the header, SQL comments, `COMMENT ON` strings and the invariant's pinned md5s (which follow the comment edits inside function bodies). AC-66's second reason in `application/APPLICATION-CONTRACTS.md` was rewritten.

## What to check

1. **No behaviour changed.** Confirm from the patch diff that every change is a comment, a `COMMENT ON` string, the header, or a pinned md5 that follows them.
2. **The words are now right.** R16 and AC-66's second reason (every outcome of a notice mailed inside an open covering decision's transaction; the operator's rule; the composition rule as a caller rule); retirement's claim (header, T2f comment, the version guard's COMMENT); R18–R20; the corrected COMMENTs of `enforce_decision_after_notices`, `project_bill_sending`, `enforce_notice_left_setting_forward` and `enforce_notice_template_version`; the equivalence comment in the retry (C4a, C3a).
3. **The new tests and mutations.** R5-6a/M123 (a notice under the location-wide decision, then a meter's decision); R5-8a/M125 (door hanger's day); R5-8b/M126 (a reading stored under another utility, as the owner); M124 (door hanger kind, at N2c2); M127 (final read's meter when the order names one, at N2f); labels T2a2/T2a3 and R3-5b; the runner's duplicate-label self-test. Is each check what its label says, and each mutation named at the right check?
4. **The equivalence accounts in the plan's As built:** the door hanger's tenant (L9), the backfill's first-refusal exemption (`invoices_pdf_sha256_pair_check`, validated), and the retry's `x.id = NEW.supersedes_id`. Are they right?
5. **Anything else blocking the mirror.**

## Results so far (reproduce them)

- **Strict apply, twice** on a fresh clone of `tally`: the first applies cleanly; the second is skipped by its marker.
- **`battery-34.sql`:** 273 checks; the invariant checks (V5, H4, H5) last.
- **`races/communications-34.sh`** (r4 copy): CM1–CM20, 36 checks; `--selftest` passes.
- **Ported:** battery-13, battery-26, race -26 and battery-33 pass within `ci.sh`.
- **`tests/v5.4.2-34/mutations-34.py`:** 113 mutations. Full run 2026-12-22: 112 of 113 caught at their named checks; M41 was reported missed because an unrelated race (CM7) stopped BROKEN first (a lock wait not observed: timing); rerun alone, caught at CM14.
- **`tests/ci.sh`** with -34 pending: all 60 steps pass (2026-12-22).

## What to answer

Verdict "ready" or "not yet", with B/S/N items. A round of words: report a wrong word as S unless it would mislead a caller into a wrong write (then B).

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r5.sql`. The races run as `bash communications-34-frozen-r5.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied. Do not run the mutation runner (it drops and recreates its own database and takes over an hour); read it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutations. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r5-probes/`. Each probe runs as the owner, on a fresh clone with frozen r5 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r5.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
