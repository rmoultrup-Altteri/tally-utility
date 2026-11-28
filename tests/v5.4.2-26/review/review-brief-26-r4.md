# Review brief: v5.4.2-26 r4 — collections decisions and field verification

**Date:** 2026-11-28. **Kind:** patch review, round 4.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-4 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-26/review/patch-26-frozen-r4.sql` | `4b50ae522ee86b9cc6c97c34684bb920` |
| `tests/v5.4.2-26/review/battery-26-frozen-r4.sql` | `dee1ef37b5c686dd9c3e9948871a2bb8` |
| `tests/v5.4.2-26/review/collections-26-frozen-r4.sh` | `26367147c0ded0ecca4fe4b7fbf7f509` |
| `tests/v5.4.2-26/review/mutations-26-frozen-r4.py` | `a03daf6bb32dd4baca264cabff945405` |
| `tests/v5.4.2-26/review/migration-26-frozen-r4.py` | `607a7f540c80a24dc6cb76f4a6871152` |
| `tests/v5.4.2-26/review/fill-manifest-26-frozen-r4.py` | `2d5b35f42ef92918cc0e4cda8be7ac02` |
| `tests/v5.4.2-26/review/battery-21-for-26-frozen-r4.sql` | `6374028ac799c67b2f5ff37f69a6b115` |
| `tests/v5.4.2-26/review/battery-22-for-26-frozen-r4.sql` | `a2db5166491b92abe67e91afcbdc052f` |

The live copies (`sql/v5.4.2-26-collections-decisions.sql`, `tests/v5.4.2-26/`, `tests/v5.4.2-21/battery-21.sql`, `tests/v5.4.2-22/battery-22.sql`) are identical today. `migration-26.py` is unchanged since round 2; battery-21 and battery-22 changed only in a header line. Diffs from round 3 (all in `tests/v5.4.2-26/review/`): `r3-to-r4.diff` (the patch), `battery-r3-to-r4.diff`, `races-r3-to-r4.diff`, `mutations-r3-to-r4.diff`, `fill-manifest-r3-to-r4.diff`, `battery-21-r3-to-r4.diff`, `battery-22-r3-to-r4.diff`.

## Background

Round 3 (`review-brief-26-r3.md`; your own round-3 review is `<you>-r3.md`) found two blocking and seven should-fix items; all three said "not yet". The merged list, and what r4 did with each, is `application/wave3-build-2026-10-18/v5.4.2-26-r4-plan.md` ("Round 3 reviewed", "As built (r4)", "Tests (r4)"). Read it first. Round 1's brief holds the background, rulings and probing rules; they are unchanged except as below.

## What to answer

1. **Is each round-3 finding fixed?** Go through the plan's items 1 to 9, its notes, and your own round-3 items. For each: fixed, partly fixed (what is left), or not fixed. Try to get round each fix the way you got round the original.
2. **Did r4 break anything?** In particular:
   - **Isolation and the charge's lock** (item 1): `collections_late_fee_lock` pins READ COMMITTED (25000) and takes the charge's advisory lock; both guards then read the charge `FOR SHARE`. Is every late-fee write path through it, before any read of other rows? Can a writer change the charge's status or amount between the check and commit?
   - **The net bound** (item 2): `collections_late_fee_net` sums `ledger_entry_remaining()` over the charge's `late_fee` postings. A new posting, and any positive row filed under a `late_fee` posting's reversal tree, must keep the net at or below the charge's amount. Can a chain of reversals, restorations, adjustments, or a write-off and its recovery push it over? Does the tree-root lookup add a read, a lock, or a refusal to `tally_void` or any other writer of `account_ledger` (`triggers-run-as-every-writer`)? Is a negative row (taking back) ever refused that should not be?
   - **One route per charge** (item 3, settled by rule): no posting while a bill that is not void carries the charge's line; no line while anything of the charge stands on the ledger. Is the check symmetric under concurrency (both take the charge's lock)? Can a credit memo, a rebill after `void_invoice`, or a bill moving to void inside the same transaction slip through?
   - **Closed bills** (item 4, settled by rule): from `resolved` or `written_off`, only a step whose decision names this bill moves it. `collections_dunning_stage` now keys on an ungated escalation step; `enforce_dunning_event` leaves a closed bill where it is when the step's decision names another bill. Is a resolved bill still resolvable, a written-off bill still recoverable, and does battery E2's ladder still hold?
   - **A decision begun before an unseen execution** (item 5): a `disconnect_order` or `disconnect_execute` decision refuses 40001 when an executed visit at its location, for its customer, has an arrival after the decision's own `now()`. Is the read under the subject lock both sides hold? Does it reach a meter-level decision and a location-wide one alike? Can it refuse a decision that should pass (an arrival in the future given by the caller)?
   - **`later_blocks`** (R8, settled by rule): the database fills it at the sync from `collections_cover_blocks()` as recorded now. Can a caller set it, or change it later?
   - **The invariant** (item 7): the exact trigger set over -26's tables and `dunning_events`, the nine helpers and `meter_deployments`' history trigger, `service_orders.created_at`'s NOT NULL. Does it catch what its comment says, and does it now refuse anything legitimate another stream might add (a trigger on one of those tables in a later patch)?
   - **Lock order** (header step 3 and the writers outside the guards): with the new charge lock and `FOR SHARE`, is it still deadlock-free against every writer of `adhoc_charges`, `invoices`, `invoice_line_items` and `account_ledger` (including `void_invoice` and the tenant's close head)?
3. **The tests.** Is any new check weaker than its label (battery T section, S4b–S4f as changed, S10i–S10l; races CR7c, CR7d, CR12–CR15b; M181–M193 and the re-anchored M168–M173)? Do the race producers now read every exit status and prove every admission by readback? Does any mutation pass for the wrong reason?
4. **Residuals** R1, R6, R7 and R8 as extended. Is any blocking?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped.
- **`battery-26.sql`:** 323 checks, one transaction, rolled back.
- **`races/collections-26.sh`:** CR1–CR15b, 26 results.
- **`migration-26.py`:** P0–P7b, 0 failures (run against a base without -26: `python3 tests/v5.4.2-26/migration-26.py ci_pre26`, as `ci.sh` does).
- **`mutations-26.py`:** 190 of 190 caught, each at its named check as the first failure; classifier self-test 15/15.
- **`battery-21.sql`** (143) and **`battery-22.sql`** (170) with -26 applied: pass.
- **`tests/ci.sh`:** 56 steps, all pass, with -26 pending.

## How to probe

As round 1. Scratch clones: Opus `rv26opus`, Fable `rv26fable`; revoke TEMP from PUBLIC, `tally_app` and `tally_core` after creating each; strict-apply the frozen r4 patch. **Codex reviews source only**; its probes go in `tests/v5.4.2-26/review/codex-r4-probes/` (owner, fresh clone with frozen r4 applied, ending in ROLLBACK, printing SQLSTATE and message for each caught error; a COPY probe prints its own error; a two-session probe says which session runs which file and in what order). Do not run `mutations-26.py`, `fill-manifest.py` or `tests/ci.sh` (not even `--selftest`); run `collections-26.sh` only against your own clone. Do not create, drop or alter roles. Modify nothing but your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-26/review/<you>-r4.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
