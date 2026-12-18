# Review brief: v5.4.2-33 r3 — program enrollments

**Date:** 2026-12-17. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-3 files. You may read your own earlier reports (`<you>-r1.md`, `<you>-r2.md`); the round-2 findings are listed below for everyone.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r3.sql` | `b62b315e9b065ba45f069404b1419e19` |
| `tests/v5.4.2-33/review/battery-33-frozen-r3.sql` | `06cce2bb9b7f4be5bb88c2b1a884292d` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r3.sh` | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r3.py` | `591485d8c435ec1c2171afdd67fd54e8` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r3.py` | `33cae8673b4358d3f763f3a35de3f8c2` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r2.sql` (unchanged) | `554aeeb569ab6daff4f78252d68966cc` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` (unchanged) | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` (unchanged) | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies (`sql/v5.4.2-33-program-enrollments.sql`, `tests/v5.4.2-33/`) are identical today. Batteries -19, -25 and -26 did not change in r3; their r2 (-19) and r1 (-25, -26) frozen copies stand. Diffs from r2: `patch-33-r2-to-r3.diff`, `battery-33-r2-to-r3.diff`, `enrollments-33-r2-to-r3.diff`, `mutations-33-r2-to-r3.diff`, `fill-manifest-33-r2-to-r3.diff`.

## Background

The round-1 brief (`review-brief-33-r1.md`) describes -33, its rulings and the base; the round-2 brief and plan describe r2. Round 2: Codex and Opus "ready", Fable "not yet" on one narrow blocker. The round-3 plan, `application/enrollments-build-2026-12-16/v5.4.2-33-r3-plan.md`, settles every finding by a standing rule, and one by Ryan's call (DECISION-LOG 2026-12-17, money, -33 r3): **a breach for new arrears or late payments cites its evidence; any user of the utility may record it.** Ryan did not overturn r2's two defaults (a protective completion needs a supervisor and evidence; no loads once go-live has passed).

## Round-2 findings: check each is closed

| r2 finding | r3 change (plan item) | Tests |
|---|---|---|
| Under replica mode two enrollments of one type are both active: the deferrable constraint's recheck trigger is ORIGIN only (Fable B1) | the event trigger refuses an activation that leaves another active of the same utility, customer and type [S6f] (1) | S6t, S6t2; M85, M32 (now both guards) |
| A go-live moved later (or cleared) reopens loads on migrated protections (Opus S1, Fable N3) | the window stays closed once any go-live has passed: a `cutover_date` change in `tenant_configuration_history` made after the old date had passed closes it [M2]; the recorder and its trigger are pinned (2) | M2l, M2m, M2n, M2o (go-live day), H5l; M86, M86b, M98 |
| A breach for new arrears or late payments cites nothing (Opus S2, Fable S1) | evidence required [P4c], any user, a load exempt (3, Ryan) | P4e, P4f, P4g, M2r; M87, M87b, M87c |
| A plan born overdue, then breached "in the data" (Fable S1) | the first installment is due on or after the plan's start [P3f] (4) | P3f, P3f2; M88, M88b |
| Eight r2 guards with no named check (Fable S2, Opus N1) | a check and a mutation each (5) | ER8b (M79b), M2p/M2q (M89, M89b, M90), S6u (M91), S6x (M92), S6y (M93), S6v (M94), S6w (M95) |
| The invariant misses the enrollments' NOT NULL and an added unique index on events (Opus N2, Fable N2) | pinned (6) | H5j, H5k; M96, M97 |
| Plan terms against a retype (Opus N3) | race legs, both orders (7) | ER7c, ER7d |
| A load renewal's superseded dated today (Opus N5) | dated the earlier of the renewal's start and today (8) | M2q; M89b |
| Header wording (Codex N6); residual R8; notes (Opus N6, N7, Fable N6) | header (9) | — |

## Calls to check in particular

- **Each row above:** is the round-2 path closed, for every role, mode and statement shape your round-2 report tried?
- **S6f** runs after the renewal's supersede, holding the customer row (through the recompute). In origin mode the deferrable constraint refuses first (23P01); S6f is what holds under replica mode. Can two concurrent activations, under either mode, both pass it?
- **M2's history leg** reads `tenant_configuration_history` rows for `cutover_date` (`old_value` a JSON string date; `effective_from` the change's time, as UTC date). A change made on the go-live day itself does not close the window. Is the history a sound basis (who writes it, can it be missing, can the app write it)? Is there a way to move go-live that leaves no row?
- **P4c** exempts loads. Is that right, given M2 and M3 bound loads?
- **P3f** reads `min(due_date)` at activation. Does any legitimate plan have its first installment before its start?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped by its marker.
- **`battery-33.sql`:** 220 checks (r2: 196), one transaction, rolled back.
- **`races/enrollments-33.sh`:** ER1–ER8 (new: ER7c, ER7d, ER8b), 20 legs; ER2d runs first.
- **Ported batteries on a clone with -33 r3:** -19 172 checks, -25 351, -26 424, all pass.
- **`mutations-33.py`:** 114 of 114 caught, each at its named check as the first failure (r2: 94). M32 now removes both the constraint's width and S6f: with S6f in place, widening the constraint alone is refused by S6f (measured), so M32 alone is redundant; M85 removes S6f alone, under replica mode. M14 was first reported missed in the full run (ER3's lock wait not seen under host load about 4, the right outcome); run alone it was caught at ER3b.
- **`tests/ci.sh`:** 58 steps, all pass, with -33 r3 pending (2026-12-17).

## What to answer

1. **Is each round-2 finding closed?** Name any that is not, or closed only for the shape tested.
2. **Does r3 introduce a new path around a rule, or refuse something legitimate?**
3. **Earlier patches' properties** (as before).
4. **Concurrency.** Is the lock order followed everywhere?
5. **The tests.** Is any new check weaker than its label? Does any mutation pass for the wrong reason?
6. **Residuals R1–R8.**

## How to probe

As before, with round-3 names: Opus clones `rv33opus3`, Fable `rv33fable3`; apply `patch-33-frozen-r3.sql` strictly (the command is in the round-1 brief); revoke TEMP on the clone right after creating it. Run the battery before the races on a clone (the races commit rows).

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Every database claim must be a probe file in `tests/v5.4.2-33/review/codex-r3-probes/`: owner, fresh clone with frozen r3 applied, ends in ROLLBACK, prints SQLSTATE and message for each caught error with RAISE NOTICE. The author will run the probes.

**Restrictions (everyone):** as before. Do not create, drop or alter any role. Do not run `mutations-33.py` or `tests/ci.sh`. Run `enrollments-33.sh` only against your own clone. Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r3.md` (opus, fable, codex): verdict "ready" or "not yet"; first a table of your round-2 findings, closed or not; then items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
