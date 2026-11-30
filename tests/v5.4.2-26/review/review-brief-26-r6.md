# Review brief: v5.4.2-26 r6 — collections decisions and field verification

**Date:** 2026-11-29. **Kind:** patch review, round 6.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-6 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r6.sql` | `a2627e868af710a938859d0af5e469f9` |
| `tests/v5.4.2-26/review/battery-26-frozen-r6.sql` | `3374b72d4bf03c87011f1fc648ada364` |
| `tests/v5.4.2-26/review/collections-26-frozen-r6.sh` | `7d8261eb0cf1b231e2aaf441d25891c5` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r6.py` | `195cd2d2b3f2e5e05796787e7efcf6ef` |
| `tests/v5.4.2-26/review/migration-26-frozen-r6.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r6.py` | `1477cb9fa34c59472d081011bf9f77fc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r6.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r6.sql` | `a2db5166491b92abe67e91afcbdc052f` |

The live copies (`sql/v5.4.2-26-collections-decisions.sql`, `tests/v5.4.2-26/`, `tests/v5.4.2-21/battery-21.sql`, `tests/v5.4.2-22/battery-22.sql`) are identical today. `migration-26.py`, `fill-manifest.py`, `battery-21.sql` and `battery-22.sql` are unchanged since round 5. Diffs from round 5 (all in `tests/v5.4.2-26/review/`): `r5-to-r6.diff` (the patch), `battery-r5-to-r6.diff`, `races-r5-to-r6.diff`, `mutations-r5-to-r6.diff`.

## Background

Round 5 (`review-brief-26-r5.md`; your own round-5 review is `<you>-r5.md`) found one blocking and four should-fix items; all three said "not yet". The merged list, and what r6 did with each, is `application/wave3-build-2026-10-18/v5.4.2-26-r6-plan.md` ("Round 5 reviewed", "As built (2026-11-29)"). Read it first. Round 1's brief holds the background, rulings and probing rules; they are unchanged except as below.

**K-22 is still open with Kyle** (`application/kyle-brief-2026-11-28-written-off-late-fee.md`): whether a written-off late fee may be charged again. r6 still builds the default by rule (it may not; it returns only by its recovery). Residual R9 now describes the alternative as three terms with its own tests; nothing in r6 builds it.

## What to answer

1. **Is each round-5 finding fixed?** Go through the plan's items 1 to 5, its notes, and your own round-5 items. For each: fixed, partly fixed (what is left), or not fixed. Try to get round each fix the way you got round the original.
2. **Did r6 break anything?** In particular:
   - **The written-off count by position** (item 1): `collections_late_fee_written_off` walks each posting's tree down, stops at a negative `write_off`, and sums minus `ledger_entry_remaining` of each. Is it right through: a recovery taken back by an adjustment; a positive `write_off` (a credit written off under a take-back); a write-off of a partly taken-back posting; two postings of one charge; nested write-offs; a write-off several levels down; a tree at the 1000 bound? Does it still agree with -22's write-off cap?
   - **The up-walk** (`collections_ledger_beneath_write_off`): a positive row filed anywhere beneath a negative write-off adds nothing to what the charge holds; any other positive row adds its amount. Can a positive row reach the account without passing the tail (beneath a recovery, beneath a positive write-off, beneath a take-back of a recovery)? Is any row refused that should pass?
   - **The departure from the plan** ("As built"): after a recovery is taken back, a second recovery is admitted (the repost stays refused). Is that right, or is there a sequence that stands more than the charge?
   - **The tree's own charge** (item 2, A15 before the lock in the restoring branch): can a row in one charge's tree still name another charge? Does any earlier writer now get refused?
   - **NaN** (item 3), the invariant's index check (S10m), the plan pins on the new walks.
   - **Lock order and the writers paragraph** (item 5): true against every writer of `adhoc_charges`, `invoice_line_items` and `account_ledger`?
3. **The tests.** Is any new check weaker than its label (battery W0–W9 and S10m; race CR19; M211–M219 and the re-anchored M198 and M205)? U1l now expects -23's refusal, not -26's: agree? M214 is named at U1l, not W5a, because U1l catches it first: agree?
4. **Residuals** R1, R6, R7, R8 (now with the one-microsecond tie) and the new R9. Is any blocking?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 398 checks, one transaction, rolled back.
- **`races/collections-26.sh`:** CR1–CR19, 35 results; `--selftest` 28 cases (needs no database).
- **`migration-26.py`:** P0–P7b, 0 failures (run against a base without -26: `python3 tests/v5.4.2-26/migration-26.py ci_pre26`).
- **`mutations-26.py`:** 216 of 216 caught, each at its named check as the first failure.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** 56 steps, all pass, with -26 pending.

## How to probe

As round 1. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r6 patch. **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r6-probes/` (owner, fresh clone with frozen r6 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error; a COPY probe prints its own error; a two-session probe says which session runs which file and in what order). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh` (not even `--selftest`); `collections-26.sh --selftest` needs no database and may be run; run `collections-26.sh` itself only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r6.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
