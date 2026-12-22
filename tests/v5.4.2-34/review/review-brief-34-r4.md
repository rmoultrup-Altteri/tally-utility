# Review brief: v5.4.2-34 r4: one record of everything sent (notices, wave 5)

**Date:** 2026-12-22. **Kind:** patch review, round 4.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's round-4 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r4.sql` | `a83b618fa181f57c7eafbd05ae4aaa63` |
| `tests/v5.4.2-34/review/battery-34-frozen-r4.sql` | `631cc07b35357bd3403f9903281e7212` |
| `tests/v5.4.2-34/review/communications-34-frozen-r4.sh` | `7b165762bcdb5b0a52bc60c20fdd55fb` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r4.py` | `912401f40190b686886ea6ad0fc23e22` |
| `tests/v5.4.2-34/review/mutations-34-frozen-r4.py` | `b8140377f53164d60547fc5b6a758933` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r2.sql` | `f250b5656cc8a92b0526320c9e50d12f` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r2.sh` | `8689f6e9610fda9f12eeabdf5d75fc87` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r2.sql` | `12bef3d28d13df126023dc6795aa4996` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |

The live copies are identical today. Battery-26, race -26 and battery-33 are unchanged since round 2 (their r2 copies apply); battery-13 since round 1. Each file changed since round 3 has an r3→r4 diff beside it: `<name>-r3-to-r4.diff`.

## Background

Read round 1's brief (`review-brief-34-r1.md`) for the patch, Ryan's calls and the rulings, then rounds 2 and 3's briefs. Rounds 1–3's reports (`opus-rN.md`, `fable-rN.md`, `codex-rN.md`, with Codex's probes and the author's run summaries) are open to everyone.

What round 3 found and what r4 was to change is the plan `application/notices-build-2026-12-21/v5.4.2-34-r4-plan.md` (items 1–9 and its "As built" section). Every item was settled by a standing rule. Item 6 (a notice mailed inside an open superseding or covering decision's transaction) was put to Ryan, who asked for the core's design notes; they settle it: AC-66 (mirrored with -26) already binds the core to write decisions in short transactions, one subject at a time, for the same cause. It is residual R16, with a second reason added to AC-66's text in `application/APPLICATION-CONTRACTS.md`. The design's section "Settled in round 4" summarises r4; the patch header has an r4 paragraph, R15 extended, R16 and R17.

## Calls to check in particular

1. **Retirement (item 1):** T2f now refuses an end later than one already set, and for a version in effect an end before its start; the empty bracket stays for a version not yet in effect. With T2b's frozen-fields clause and the bracket check, is every path that rewrites which wording answered for a past day closed? Is any true retirement refused?
2. **The retry's coverage (item 2):** `c_enforce_decision_after_notices` retries a decision of the same tenant, act, customer, bill and location whose meter equals the notice decision's or where either is location-wide (A10's coverage without the deployment test). Is that every decision that can change a notice's A4 or A10 answer? Does the wider net retry anything that could never succeed (a transaction that writes a notice and a covering decision now always fails: is that acceptable for any legitimate writer, including -26's own paths and loads)? Lock order: the decision holds the location's subject lock and reads notices under other decisions at that location.
3. **Setting loads (item 3):** in the load window, a row for the key dated after `clock_timestamp()` is refused. Any other route to a future-dated row?
4. **Loaded notices (item 4):** the step is a log line only if its communication is not a load. A load window's step citing a loaded notice is now checked live: does that refuse any history that should load (history loaded oldest first, AC-68)?
5. **The backfill (item 5):** the refusals and the insert skip bills with a bill sending on record; the projection runs during the insert (only `a_enforce_communication` is disabled). Does the projection under the owner's call do anything unwanted to a legacy bill (status pending→sent where `sent_at` was set; a void bill left as it was)?
6. **Equivalence accounts (plan, As built, item 7):** three conjuncts left without a mutation: N1b's tenant and customer (both rows carry an FK (invoice_id, tenant_id, customer_id) to the bill and N1b requires the same bill) and the retry's `kind` filter (`enforce_communication` refuses a decision on any other kind, loads included). Each was planted once and not caught. Are the accounts right?
7. **R16 and AC-66's added text:** are they accurate and sufficient?

## Results so far (reproduce them)

- **Strict apply, twice** on a fresh clone of `tally`: the first applies cleanly; the second is skipped by its marker.
- **`battery-34.sql`:** 270 checks; the invariant checks (V5, H4, H5) last.
- **`races/communications-34.sh`:** CM1–CM20, 36 checks; `--selftest` passes. CM20 (an earlier-begun location-wide decision against a committed meter notice) fails against frozen r3.
- **Ported:** battery-13, battery-26, race -26 and battery-33 pass within `ci.sh`.
- **`tests/v5.4.2-34/mutations-34.py`:** 108 mutations, full run 2026-12-22 after the self-test: 108 of 108 caught at their named checks.
- **`tests/ci.sh`** with -34 pending: all 60 steps pass (2026-12-22).

## What to answer

1. **Is each round-3 finding closed?** Go through the r4 plan's items 1–9: closed, partly closed or open, with evidence.
2. **Did r4 open anything new?** A path around a rule, a refusal of a true fact, a lock inversion, a regression in an earlier patch.
3. **The tests and the mutations.** Is any new check weaker than its label? Which guard has no mutation, or one named at the wrong check?
4. **Residuals R1–R17.** Is any blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r4.sql`. The races run as `bash communications-34-frozen-r4.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied. Do not run the mutation runner (it drops and recreates its own database and takes over an hour); read it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutations. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r4-probes/`. Each probe runs as the owner, on a fresh clone with frozen r4 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r4.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
