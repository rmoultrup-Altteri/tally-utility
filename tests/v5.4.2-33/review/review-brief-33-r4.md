# Review brief: v5.4.2-33 r4 — program enrollments

**Date:** 2026-12-19. **Kind:** patch review, round 4.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-4 files. You may read your own earlier reports (`<you>-r1.md` … `<you>-r3.md`; Codex's carry the author's probe runs).

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r4.sql` | `c7c6aa96524d0f7f47ad7d7b8d4978be` |
| `tests/v5.4.2-33/review/battery-33-frozen-r4.sql` | `cef47931426a6a73860e8d9c9cee43c4` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r4.sh` (unchanged) | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r4.py` | `cf582998a6ff069a360df10b891e59c1` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r4.py` | `c72792f9eeefd8e5bf19a93c60837955` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r2.sql` (unchanged) | `554aeeb569ab6daff4f78252d68966cc` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` (unchanged) | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` (unchanged) | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies are identical today. The race script did not change in r4 (its r4 copy equals r3's). Diffs from r3: `patch-33-r3-to-r4.diff`, `battery-33-r3-to-r4.diff`, `mutations-33-r3-to-r4.diff`, `fill-manifest-33-r3-to-r4.diff`.

## Background

Round 3: Opus and Fable ready; Codex not yet, its blocker confirmed by the author's run of its probes (`codex-r3.md`, end). The round-4 plan, `application/enrollments-build-2026-12-16/v5.4.2-33-r4-plan.md`, settles every finding by a standing rule except one, by Ryan's call (DECISION-LOG 2026-12-19, money, -33 r4): **an installment counts as missed only if it fell due on or after the day its plan was recorded active, and before the breach.** r3's P3f (first installment on or after the start) is withdrawn. Ryan's earlier calls stand (a breach for new arrears or late payments cites evidence; a protective completion needs a supervisor and evidence; no loads once go-live has passed).

## Round-3 findings: check each is closed

| r3 finding | r4 change (plan item) | Tests |
|---|---|---|
| An operator alone ends a real plan's protection: a backdated renewal whose installment already fell due, or one due today breached today (Fable S1, Opus S3) | a missed installment fell due on or after the plan's recorded-active day (its activation event's `recorded_at`, UTC date) and before the breach [P4b]; a load keeps due-on-or-before; P3f withdrawn (1) | P4h, P4i, P4j0/P4j, P3g, M2w; M88–M88d, M38, M39 |
| One statement moves a passed go-live and loads before the AFTER history row exists (Codex B1, confirmed) | `tenant_load_window_closures`, written at once by `b_close_tenant_load_window` (BEFORE UPDATE OF cutover_date ON tenants, ALWAYS); M2 reads it (2) | M2t (dependent CTE, owner, replica); M86, M86d |
| An operator's typed history row closes or breaks loading (Codex S1, Opus S1, Fable S2, confirmed) | M2 no longer reads `tenant_configuration_history`; the closures table takes inserts only nested (depth fence), no update, delete or truncate; the closing trigger reads only recorder rows (3) | M2u0/M2u, M2s0/M2s, H5m, H5n, H5n2; M86e, M86f, M86g |
| A go-live typed in the past and corrected at once closes loading for good (Opus S2, Fable N1) | a closure needs the passed date to have been in force before today: a recorder row set it on an earlier day, or no recorder rows exist (older than the recorder) (4) | M2s, M2s2, M2o, M2l, M2m; M86b, M86c, M86h |
| Existing closures at apply | backfill from `trigger` recorder rows whose change came after the old date had passed: an approximation (5) | — |
| Pins (Fable N2) | the closures table, the closing trigger and function, the history table's three triggers and two guard functions (6) | H5o, H5p; M99, M99b |
| The closing edge of go-live (Fable N6) | — | M2v |
| Notes (Opus N1, Fable N3, N5) | header (8) | — |

Fixture note: the battery runs in one transaction, so every event is recorded today. A plan "recorded days ago" is made so by aging its activation event's `recorded_at` as owner (`pg_temp.age_active`, append-only trigger off and on again). Tenants a4, a6 and a9 are created with the go-live recorder off, standing for go-lives set before today.

## Calls to check in particular

- **P4b's recorded day** reads the enrollment's `to_status = 'active'` event. Is there exactly one per enrollment in every path (renewal, load, replica)? Can its `recorded_at` be anything but the database's stamp?
- **The closing trigger** fires BEFORE UPDATE OF cutover_date, after -12's `a_enforce_tenant_cutover_date`. Is there a way to change `cutover_date` that skips it (a column list, a replica owner, COPY, an INSERT … ON CONFLICT DO UPDATE)? Is the "in force before today" test sound against the recorder's real rows (value format, `effective_from` as transaction start)?
- **The depth fence on the closures table:** can `tally_app` reach depth 2 by any trigger other than the closing one?
- **Is anything legitimate refused** (a plan entered late whose customer has missed, a go-live moved before it comes, a utility with no go-live)?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped by its marker.
- **`battery-33.sql`:** 238 checks (r3: 220), one transaction, rolled back.
- **`races/enrollments-33.sh`:** unchanged, 20 legs pass on r4.
- **Ported batteries on a clone with -33 r4:** -19 172 checks, -25 351, -26 424, all pass.
- **`mutations-33.py`:** 124 of 124 caught, each at its named check as the first failure (r3: 114).
- **`tests/ci.sh`:** 58 steps, all pass, with -33 r4 pending (2026-12-19).

## What to answer

1. **Is each round-3 finding closed?** Name any that is not, or closed only for the shape tested.
2. **Does r4 introduce a new path around a rule, or refuse something legitimate?**
3. **Earlier patches' properties** (as before), including -12's go-live rules on tenants.
4. **Concurrency.** Is the lock order followed everywhere?
5. **The tests.** Is any new check weaker than its label? Does any mutation pass for the wrong reason?
6. **Residuals R1–R8.**

## How to probe

As before, with round-4 names: Opus clones `rv33opus4`, Fable `rv33fable4`; apply `patch-33-frozen-r4.sql` strictly (the command is in the round-1 brief); revoke TEMP on the clone right after creating it. Run the battery before the races on a clone (the races commit rows).

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Every database claim must be a probe file in `tests/v5.4.2-33/review/codex-r4-probes/`: owner, fresh clone with frozen r4 applied, ends in ROLLBACK, prints SQLSTATE and message for each caught error with RAISE NOTICE. The author will run the probes.

**Restrictions (everyone):** as before. Do not create, drop or alter any role. Do not run `mutations-33.py` or `tests/ci.sh`. Run `enrollments-33.sh` only against your own clone. Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r4.md` (opus, fable, codex): verdict "ready" or "not yet"; first a table of the round-3 findings, closed or not; then items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
