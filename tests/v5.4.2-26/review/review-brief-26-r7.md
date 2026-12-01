# Review brief: v5.4.2-26 r7 — collections decisions and field verification

**Date:** 2026-12-01. **Kind:** patch review, round 7.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-7 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r7.sql` | `c9408956a11886e8236de4b6a90f4349` |
| `tests/v5.4.2-26/review/battery-26-frozen-r7.sql` | `be35e4e1982532a530c4c77a7ba3d573` |
| `tests/v5.4.2-26/review/collections-26-frozen-r7.sh` | `7d8261eb0cf1b231e2aaf441d25891c5` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r7.py` | `df6e02d5ee3c0678583a95177cea56dd` |
| `tests/v5.4.2-26/review/migration-26-frozen-r7.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r7.py` | `1477cb9fa34c59472d081011bf9f77fc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r7.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r7.sql` | `a2db5166491b92abe67e91afcbdc052f` |

The live copies (`sql/v5.4.2-26-collections-decisions.sql`, `tests/v5.4.2-26/`, `tests/v5.4.2-21/battery-21.sql`, `tests/v5.4.2-22/battery-22.sql`) are identical today. Only the patch, `battery-26.sql` and `mutations-26.py` changed since round 6. Diffs from round 6 (all in `tests/v5.4.2-26/review/`): `r6-to-r7.diff` (the patch), `battery-r6-to-r7.diff`, `mutations-r6-to-r7.diff`.

## Background

Round 6 (`review-brief-26-r6.md`; your own round-6 review is `<you>-r6.md`): Opus ready, Fable ready, Codex not yet; no blocking item, three should-fix. The merged list, what Ryan decided on item 1, and what r7 did with each is `application/wave3-build-2026-10-18/v5.4.2-26-r7-plan.md` ("Round 6 reviewed", "Ryan's call on item 1", "As built"). Read it first. Round 1's brief holds the background, rulings and probing rules; they are unchanged except as below.

**Ryan's call on item 1 (2026-12-01, DECISION-LOG):** a row naming an entry written later in its own statement is **not** refused. Refusing it was built first and dropped, because it also refused shapes -22 admits for every ledger (battery-22 R9c: a recovery listed before its write-off in one statement). It is residual R10, a written rule: the core and the history loader save an entry before any row naming it, and load history oldest first. Review R10 as a residual (is it stated truly, and is anything worse than what it says reachable through it?), not as a finding to reopen.

**K-22 is still open with Kyle**: r7 still builds "a written-off late fee returns only by its recovery" (R9).

## What to answer

1. **Is each round-6 finding fixed or recorded?** The plan's items 1 to 3 and its notes, and your own round-6 items. For each: fixed, recorded as a residual (is the record true?), partly fixed, or not fixed. Try to get round each fix the way you got round the original.
2. **Did r7 break anything?** In particular:
   - **The negative branch** of `enforce_late_fee_ledger` now reads the tree's root for a row naming an ad-hoc charge and an entry. In a late-fee posting's tree it must name that tree's charge, whatever the charge [A15]; outside one it may not name a late-fee charge. Can a row in a late-fee tree still name another charge? Is any writer refused that should pass (`tally_void`, `void_invoice`, the earlier batteries' rows, a row naming an ordinary charge outside any late-fee tree)?
   - **The two figures read in one statement** (`SELECT net, written_off INTO`): do both read one snapshot (every helper on the path is STABLE)?
   - **R10:** with the out-of-order shape still admitted, is the worst reachable state the one R10 states (a written-off figure above the amount, its recovery refused, no money collected twice)? Is there a worse one?
3. **The tests.** Is any new check weaker than its label (W3g, W4g; X0–X6)? M225 is named at X1d, not X5b, because X1d's write-off is also four levels down and catches it first: agree? Do the walks' sign and depth now each have a check that fails when the condition is removed (M223–M226)?
4. **Residuals** R1, R6, R7 (with the depth-1000 line), R8, R9 (with the billed-on-a-line case) and the new R10. Is any blocking?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 420 checks, one transaction, rolled back. On frozen r6 it fails first at X2a.
- **`races/collections-26.sh`:** CR1–CR19, 35 results; `--selftest` 28 cases (needs no database).
- **`migration-26.py`:** P0–P7b, 0 failures (against a base without -26: `python3 tests/v5.4.2-26/migration-26.py ci_pre26`).
- **`mutations-26.py`:** 221 of 221 caught, each at its named check as the first failure.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** 56 steps, all pass, with -26 pending.

## How to probe

As round 1. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r7 patch. **Each reviewer works in its own folder** under the session scratchpad: Opus in `scratchpad/opus-r7/`, Fable in `scratchpad/fable-r7/` (round 6's shared folder let one reviewer's log overwrite another's). **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r7-probes/` (owner, fresh clone with frozen r7 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error; a two-session probe says which session runs which file and in what order). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh` (not even `--selftest`); `collections-26.sh --selftest` needs no database and may be run; run `collections-26.sh` itself only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and your probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r7.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
