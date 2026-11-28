# Review brief: v5.4.2-26 r3 — collections decisions and field verification

**Date:** 2026-11-28. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-3 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r3.sql` | `1e9d4275dd4f2af62f38de8966d1f5cb` |
| `tests/v5.4.2-26/review/battery-26-frozen-r3.sql` | `4321888386d2c27a0e72923ee8c89094` |
| `tests/v5.4.2-26/review/collections-26-frozen-r3.sh` | `4b12930fad4fc21ed48081bfa83e3a39` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r3.py` | `8cbfe2321b15d6de16521b95a66f8716` |
| `tests/v5.4.2-26/review/migration-26-frozen-r3.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r3.py` | `c7178c0a1655a1f4c4bdbf62bc8ae9cc` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r3.sql` | `0b1fc800443eecee12e184eac9eab5d4` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r3.sql` | `61b094fb85196e66d008582afad13e34` |

The live copies (`sql/v5.4.2-26-collections-decisions.sql`, `tests/v5.4.2-26/`, `tests/v5.4.2-21/battery-21.sql`, `tests/v5.4.2-22/battery-22.sql`) are identical today. `migration-26.py` and `battery-21.sql` are unchanged since round 2. Diffs from round 2: `r2-to-r3.diff` (the patch), `battery-r2-to-r3.diff`, `races-r2-to-r3.diff`, `battery-22-r2-to-r3.diff` (all in `tests/v5.4.2-26/review/`).

## Background

Round 2 (`review-brief-26-r2.md`; your own round-2 review is `<you>-r2.md`) found three blocking and eight should-fix items; all three said "not yet". The merged list, and what r3 did with each, is `application/wave3-build-2026-10-18/v5.4.2-26-r3-plan.md` ("Round 2 reviewed", "As built (r3)", "Tests (r3)"). Read it first. Round 1's brief holds the background, rulings and probing rules; they are unchanged except as below.

## What to answer

1. **Is each round-2 finding fixed?** Go through the plan's items 1 to 11, its notes, and your own round-2 items. For each: fixed, partly fixed (what is left), or not fixed. Try to get round each fix the way you got round the original.
2. **Did r3 break anything?** In particular:
   - **An execution judged as of its arrival** (item 1, residual R8): `collections_act_check`'s new `p_at` and `collections_cover_blocks()`. A4 reads "no successor recorded at or before the arrival"; A10 reads the decisions recorded by then. Can a caller choose an arrival that makes a since-blocked decision pass (the arrival is bounded below by the order and the decision, above by `now()`)? Is a same-transaction successor still a successor (battery S1b)? Is it right that only executions pass `p_at`?
   - **Premises still the order's customer's** (item 2): the location row read `FOR SHARE` after the order's row. Is the lock order (header, step 2) deadlock-free against every writer of `service_locations` and `disconnect_orders`?
   - **The order's own decisions at execution** (item 5): the order's subject locked before the execute decision's. Same question about lock order.
   - **A removed meter's block** (item 6): a meter-level decision counts only while that meter is deployed at the location on the act's date. Does any path read deployment wrongly (a meter removed the same day, a meter at two locations over time, a location-wide decision)?
   - **The late-fee line and the ledger** (items 3 and 4): `enforce_late_fee_line` (a standing charge, at its amount, once on a bill that is not void, under the charge's advisory lock) and the new `a_enforce_late_fee_ledger` on `account_ledger`, a mirrored table. List every role that writes `account_ledger` and `invoice_line_items` (`triggers-run-as-every-writer`); `tally_void` writes the ledger. Can a charge be billed twice through a void-and-rebill, a credit memo, or two concurrent bills? `battery-22` now depends on -26 objects, as `battery-21` does: acceptable?
   - **Closed bills** (item 7, settled by rule between two reviewers who disagreed): from `payment_plan` any escalation step moves the bill; from `resolved` or `written_off` only a gated step does. Is the rule coherent with the forward-only ladder, and is either reviewer's case now wrong?
   - **Void bills only** (the draft-bill note, narrowed in the build): a dunning step is refused on a void bill, not on a draft one, because `battery-19` logs a reminder on a draft bill. The plan says why. Agree?
   - **The order's recorded time** (item 8): stamped `now()` unless a superuser writes it, then written once. Can a non-superuser path set or change it?
   - **The invariant's wider lists** (item 10) and **the race classifier** (item 9): does `assert_collections_guard_invariants()` now catch the drift Codex's round-2 probe 03 showed, and anything else it says it pins? Does the race script print FAIL only with read-back damage, and does the mutation runner's self-tested classifier count only real catches?
3. **The tests.** Is any new check weaker than its label (the S section, CR8e, CR9, CR10, CR10b, CR11, CR11b, M156–M180)? Does any mutation pass for the wrong reason? The invariant's checks now run last: does that hide anything?
4. **Residuals** R1, R6, R7 and the new R8. Is any blocking?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 288 checks, one transaction, rolled back.
- **`races/collections-26.sh`:** CR1–CR11b, 19 results.
- **`migration-26.py`:** P0–P7b, 0 failures.
- **`mutations-26.py`:** 177 of 177 caught, each at its named check as the first failure; classifier self-test 10/10.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** 56 steps, all pass, with -26 pending.

## How to probe

As round 1. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r3 patch. **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r3-probes/` (owner, fresh clone with frozen r3 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error; a COPY probe prints its own error). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh`; run `collections-26.sh` only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r3.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
