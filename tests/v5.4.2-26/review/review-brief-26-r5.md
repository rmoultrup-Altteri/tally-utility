# Review brief: v5.4.2-26 r5 — collections decisions and field verification

**Date:** 2026-11-28. **Kind:** patch review, round 5.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-5 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r5.sql` | `4e873173d9e41c6edbc3aa66381383b5` |
| `tests/v5.4.2-26/review/battery-26-frozen-r5.sql` | `30e19fee083d94455528963861283d56` |
| `tests/v5.4.2-26/review/collections-26-frozen-r5.sh` | `626f76ff1296b5e3483a40de582311bc` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r5.py` | `b613635ab39759a1eff9ede924d8a675` |
| `tests/v5.4.2-26/review/migration-26-frozen-r5.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r5.py` | `1477cb9fa34c59472d081011bf9f77fc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r5.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r5.sql` | `a2db5166491b92abe67e91afcbdc052f` |

The live copies (`sql/v5.4.2-26-collections-decisions.sql`, `tests/v5.4.2-26/`, `tests/v5.4.2-21/battery-21.sql`, `tests/v5.4.2-22/battery-22.sql`) are identical today. `migration-26.py`, `battery-21.sql` and `battery-22.sql` are unchanged since round 4. Diffs from round 4 (all in `tests/v5.4.2-26/review/`): `r4-to-r5.diff` (the patch), `battery-r4-to-r5.diff`, `races-r4-to-r5.diff`, `mutations-r4-to-r5.diff`, `fill-manifest-r4-to-r5.diff`.

## Background

Round 4 (`review-brief-26-r4.md`; your own round-4 review is `<you>-r4.md`) found two blocking and six should-fix items; all three said "not yet". The merged list, and what r5 did with each, is `application/wave3-build-2026-10-18/v5.4.2-26-r5-plan.md` ("Round 4 reviewed", "As built (r5)", "Tests (r5)"). Read it first. Round 1's brief holds the background, rulings and probing rules; they are unchanged except as below.

**One rule waits on Kyle (K-22, `application/kyle-brief-2026-11-28-written-off-late-fee.md`):** whether a written-off late fee may be charged again. r5 builds the default by rule: it may not; it returns only by its recovery. Review that rule as built, and say whether the alternative (a written-off fee may be billed or posted again) would be a small, safe change if Kyle chooses it.

## What to answer

1. **Is each round-4 finding fixed?** Go through the plan's items 1 to 8, its notes, and your own round-4 items. For each: fixed, partly fixed (what is left), or not fixed. Try to get round each fix the way you got round the original.
2. **Did r5 break anything?** In particular:
   - **One tail for a posting and a restoration** (item 1): `enforce_late_fee_ledger`'s `v_what` paths. Does every row that adds to what a late-fee charge holds reach the tail — an adjustment under a take-back, a `write_off_recovery`, a positive `nsf` or `void_reversal` under a late-fee tree, a row several levels down? Is any row refused that should pass (a take-back, a write-off, `tally_void`'s rows)?
   - **The written-off fee** (`collections_late_fee_written_off`): is "what the charge holds" (net plus written off and not recovered) right through a partial write-off, a partial recovery, a write-off of a partly taken-back posting, and two postings of one charge (one written off, one taken back and reposted)? Does it agree with -22's own write-off cap? The recovery of a charge waived after its write-off is refused (R7): right?
   - **The charge, not the label** (item 2): `collections_is_late_fee_charge` on lines of another type and on ledger rows naming a gated charge. Can a gated charge still reach the account under another type or reference? Does any earlier patch's writer (billing, `void_invoice`, credits, -27's netting, -24's suspense) write a row naming an adhoc charge that is now refused? Does the nested lookup keep `tally_void` (no EXECUTE on the helper) from ever calling it? A charge marked `billed`: is the new A12 clause (billed on another bill that is not void) right for a void-and-rebill (`void_invoice` releases the charge)?
   - **The amount above zero** (item 3), the index (item 7), the retry's tie (item 8: `arrived_at = now()` unless the execution's `created_at` is that instant).
   - **Lock order** (item 4): is header step 3 and the writers paragraph now complete and true against every writer of `adhoc_charges`, `invoice_line_items` and `account_ledger`?
3. **The tests.** Is any new check weaker than its label (battery U section; races CR14b, CR15c, CR15d, CR16, CR16b, CR17, CR18, CR18b; M194–M210 and the re-anchored mutations)? Does every race verdict now prove its outcome by readback, and does `collections-26.sh --selftest` drive the real producers? The build dropped one mutation (the restoration's own READ COMMITTED pin, which -23's pin duplicates): agree?
4. **Residuals** R1, R6, R7 and R8 as extended. Is any blocking?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 354 checks, one transaction, rolled back.
- **`races/collections-26.sh`:** CR1–CR18b, 34 results; `--selftest` 30 cases (needs no database).
- **`migration-26.py`:** P0–P7b, 0 failures (run against a base without -26: `python3 tests/v5.4.2-26/migration-26.py ci_pre26`).
- **`mutations-26.py`:** 207 of 207 caught, each at its named check as the first failure; classifier self-test 15/15 and the race script's self-test.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** 56 steps, all pass, with -26 pending.

## How to probe

As round 1. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r5 patch. **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r5-probes/` (owner, fresh clone with frozen r5 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error; a COPY probe prints its own error; a two-session probe says which session runs which file and in what order). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh` (not even `--selftest`); `collections-26.sh --selftest` needs no database and may be run; run `collections-26.sh` itself only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r5.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
