# Review brief: v5.4.2-26 r9 — confirmation (words only)

**Date:** 2026-12-16. **Kind:** confirmation of a words-only round before the mirror (precedent: -30 r6). **Reviewers:** Opus and Codex, independently. Do not read each other's round-9 files.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r9.sql` | `3b880597c2e727a88d3ce572a21350ee` |
| `tests/v5.4.2-26/review/battery-26-frozen-r9.sql` | `a94df766cc409f2f15946d69a71b9675` |
| `tests/v5.4.2-26/review/collections-26-frozen-r9.sh` | `7d8261eb0cf1b231e2aaf441d25891c5` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r9.py` | `1aa0158abbfd872b1e4b08adf2461011` |
| `tests/v5.4.2-26/review/migration-26-frozen-r9.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r9.py` | `1477cb9fa34c59472d081011bf9f77fc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r9.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r9.sql` | `a2db5166491b92abe67e91afcbdc052f` |

Only the patch changed since round 8; the other seven are byte-identical to their r8 copies. The diff is `tests/v5.4.2-26/review/r8-to-r9.diff`: comments, the function's COMMENT and its pinned body md5 only.

## Background

Round 8: all three ready (`<you>-r8.md`). r9 makes only the wording changes listed in `application/wave3-build-2026-10-18/v5.4.2-26-r9-plan.md` (Codex r8 S1 in three parts; Fable r8 N1; Opus r8 N1, N2). Read the plan first.

## What to answer

1. Does each wording change say what the plan says, and is each statement true of the frozen code (unchanged since r7)? In particular R10's "cannot yet be found", the stuck fee's refusals and the zero-net pair, the void charge, and the COMMENT's order.
2. Confirm from the diff that no executable line changed.
3. Verdict: **confirmed** (ready to mirror) or not.

## Results

battery-26 424; mutations-26 222 of 222; `ci.sh` 54 of 56 under host load 10–12, the two failures (races -16 and -20, lock-wait timing) passing rerun alone on fresh `ci_base` clones. Nothing executable differs from r8, on which every test was reproduced by Opus and Fable.

## How

Opus: you may strict-apply the frozen patch to your own clone `rv26opus` (TEMPLATE `ci_pre26`; revoke TEMP from PUBLIC, `tally_app`, `tally_core`) and run the frozen battery; folder `scratchpad/opus-r9/`. Codex: source only; any probe in `tests/v5.4.2-26/review/codex-r9-probes/` (as in round 8). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh`. Modify nothing but your output file (and probes).

**Output:** `tests/v5.4.2-26/review/<you>-r9.md` (opus, codex): **confirmed** or not, with any item B/S/N, executed or predicted. Short.
