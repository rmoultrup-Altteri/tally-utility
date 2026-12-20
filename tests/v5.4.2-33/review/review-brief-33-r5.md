# Review brief: v5.4.2-33 r5 — program enrollments

**Date:** 2026-12-19. **Kind:** patch review, round 5 (a short round).
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-5 files. You may read your own earlier reports.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r5.sql` | `d0a97e2635bd3b3922b4cba88567ad28` |
| `tests/v5.4.2-33/review/battery-33-frozen-r5.sql` | `b7fc4f8248038e433c4e01f526119758` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r5.sh` (unchanged) | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r5.py` | `c960d04c239d4bb73138f0f99b752004` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r5.py` | `1c89d853a2a01cc826ad07c75cdac80e` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r2.sql` (unchanged) | `554aeeb569ab6daff4f78252d68966cc` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` (unchanged) | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` (unchanged) | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies are identical today. The race script and the ported batteries did not change. Diffs from r4: `patch-33-r4-to-r5.diff`, `battery-33-r4-to-r5.diff`, `mutations-33-r4-to-r5.diff`, `fill-manifest-33-r4-to-r5.diff`. **The review is of these diffs**; read the rest only as the diffs need it.

## Background

Round 4: Opus, Fable and Codex all "ready", nothing blocking. Ryan, 2026-12-19, chose a short round 5 for the remaining items before the mirror, rather than mirroring r4 and following up in a new patch. The plan, `application/enrollments-build-2026-12-16/v5.4.2-33-r5-plan.md`, settles every item by a standing rule.

## Round-4 findings: check each is closed

| r4 finding | r5 change (plan item) | Tests |
|---|---|---|
| A go-live retyped as one of the utility's earlier go-live dates and corrected the same day still closes loading (Opus S1; Fable N3) | the closing trigger reads only the latest recorder row (by `seq`): "set today" only if it set this very date today; no row, or a latest row naming another date, counts as in force before today (closes) (1) | M2y, M2z; M86i, M86j, M86h |
| No check holds the closing trigger's main branch (Codex S1, Fable S1, Opus N1) | — (2) | M2x (recorder rows aged as owner, `pg_temp.age_history`); M86b |
| The plan rule's lower edge refused only 29 days out (Fable N9) | — (3) | P4k; M88e |
| -12's go-live trigger on tenants not pinned (Fable N4) | pinned one way (4) | H5q; M100 |
| UTC days in Texas evenings (Opus N2, Fable N1) | header note; a dated note on the 2026-12-19 decision record (5) | — |

## Calls to check in particular

- **`seq` as "latest":** is `tenant_configuration_history.seq` assigned in insertion order for recorder rows in every path (several changes in one transaction, concurrent transactions on one tenant)? Can a recorder row carry a `seq` that is not the latest while being the latest written?
- **A latest row naming another date closes.** Is any legitimate path refused by that (a go-live set at onboarding and moved within the recorder's normal working)?
- **The aged fixtures** (`age_history`, `age_active`) disable an append-only trigger as owner inside the battery's transaction. Does any check pass only because of that, beyond standing for an earlier day?

## Results so far (reproduce them)

- **Strict apply, twice:** as before.
- **`battery-33.sql`:** 244 checks (r4: 238).
- **`races/enrollments-33.sh`:** unchanged, 20 legs pass on r5.
- **Ported batteries on a clone with -33 r5:** -19 172, -25 351, -26 424, all pass.
- **`mutations-33.py`:** 128 of 128 caught, each at its named check as the first failure (r4: 124).
- **`tests/ci.sh`:** 58 steps, all pass, with -33 r5 pending (2026-12-19).

## What to answer

1. **Is each round-4 finding closed?**
2. **Does r5 introduce a new path around a rule, or refuse something legitimate?**
3. **The tests.** Is any new check weaker than its label? Does any mutation pass for the wrong reason?
4. **Anything else in the diffs.**

## How to probe

As before, with round-5 names: Opus clones `rv33opus5`, Fable `rv33fable5`; apply `patch-33-frozen-r5.sql` strictly (the command is in the round-1 brief); revoke TEMP on the clone right after creating it. Run the battery before the races on a clone.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Every database claim must be a probe file in `tests/v5.4.2-33/review/codex-r5-probes/`: owner, fresh clone with frozen r5 applied, ends in ROLLBACK, prints SQLSTATE and message for each caught error with RAISE NOTICE. The author will run the probes.

**Restrictions (everyone):** as before. Do not create, drop or alter any role. Do not run `mutations-33.py` or `tests/ci.sh`. Run `enrollments-33.sh` only against your own clone. Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r5.md` (opus, fable, codex): verdict "ready" or "not yet"; first a table of the round-4 findings, closed or not; then items B, S, N, each marked executed or predicted, with the evidence.
