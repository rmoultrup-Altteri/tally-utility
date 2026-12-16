# Review brief: v5.4.2-26 r8 — collections decisions and field verification

**Date:** 2026-12-16. **Kind:** patch review, round 8, **diff only** (a short round before the mirror, as -25's r9).
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-8 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r8.sql` | `f181ef86705e4a3ed5cb4db96ff7b4bb` |
| `tests/v5.4.2-26/review/battery-26-frozen-r8.sql` | `a94df766cc409f2f15946d69a71b9675` |
| `tests/v5.4.2-26/review/collections-26-frozen-r8.sh` | `7d8261eb0cf1b231e2aaf441d25891c5` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r8.py` | `1aa0158abbfd872b1e4b08adf2461011` |
| `tests/v5.4.2-26/review/migration-26-frozen-r8.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r8.py` | `1477cb9fa34c59472d081011bf9f77fc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r8.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r8.sql` | `a2db5166491b92abe67e91afcbdc052f` |

The live copies are identical today. Only the patch, `battery-26.sql` and `mutations-26.py` changed since round 7; the other five are byte-identical to their r7 copies. Diffs from round 7 (all in `tests/v5.4.2-26/review/`): `r7-to-r8.diff` (the patch: comments, the function's COMMENT and the manifest's pinned text only; no executable line changed), `battery-r7-to-r8.diff`, `mutations-r7-to-r8.diff`.

## Background

Round 7 (`review-brief-26-r7.md`; your own round-7 review is `<you>-r7.md`): **all three ready**, no blocking item, two should-fix. The merged list and what r8 did with each is `application/wave3-build-2026-10-18/v5.4.2-26-r8-plan.md` ("Round 7 reviewed", "As built"). Read it first. Everything else (rulings, R10 as Ryan's written rule, K-22 still open with Kyle, R9) is unchanged from round 7.

## What to answer (on the diff)

1. **Item 1 (Fable r7 S1).** Battery section Y: Y1b (a take-back under an ordinary charge's ledger row naming a different ordinary charge) and Y1c (one under a ledger row naming no charge) are admitted; Y1d (one naming a late-fee charge outside its tree) is refused [A15]. Mutation M227 reduces `IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN` to `IF FOUND THEN` and is named at Y1b. Does Y1b fail under M227 as its first failure? Is any Y check weaker than its label?
2. **Item 2 (Opus r7 S1; Fable r7 N1; Codex r7 N3).** R10's new wording in the header, the comment before `enforce_late_fee_ledger`, the comment at the root's NOT FOUND, and the function's COMMENT. Is each statement true of the frozen code: such a row skips the bound and the tree's-own-charge rule; one naming a late-fee charge, even the tree's own, is refused; the reachable end states listed; the contract ("an entry before any row naming it or anything beneath it; history oldest first")? Is anything reachable through R10 that it still does not say?
3. **Did r8 change anything else?** Confirm from `r7-to-r8.diff` that no executable line of the patch changed (the manifest's pinned text changes only because the function's comment and body comments did).
4. **Verdict:** ready to mirror, or not yet.

## Results so far (reproduce what you can)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 424 checks (420 + Y1a–Y1d), one transaction, rolled back.
- **`races/collections-26.sh`:** CR1–CR19, 35 results; `--selftest` passes (needs no database).
- **`migration-26.py`:** P0–P7b, 0 failures (against `ci_pre26`).
- **`mutations-26.py`:** 222 of 222 caught, each at its named check. M227 caught at Y1b. In the full run M179 and M208 (race mutations, untouched since r3/r5) were first reported missed with "B was never seen waiting on a lock" under host load; both were caught on a rerun alone.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** two runs, each under a host load average of 9–11, failed only race steps, and only on the "session B was never seen waiting on a lock" timing check, each time a different check (LR4, CR12, SU13; then LR1, CR8 BROKEN), with the right outcome. The failing race suites (-21, -22, -23, -24, -26) then each passed when rerun alone on fresh clones of `ci_base` (-22 on its second try). Every other step passed. If you see the same, note it; it is not r8.

## How to probe

As round 7. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r8 patch. Each reviewer works in its own folder under the session scratchpad: Opus in `scratchpad/opus-r8/`, Fable in `scratchpad/fable-r8/`. **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r8-probes/` (owner, fresh clone with frozen r8 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error). Do not run `mutations-26.py` (its `m26` database is shared), `fill-manifest.py` or `tests/ci.sh`; to check M227, apply its one-line change to a copy of the frozen patch in your own folder and run the frozen battery on your own clone. `collections-26.sh --selftest` needs no database and may be run; run `collections-26.sh` itself only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and your probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r8.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence. Keep it short: this round is two items.
