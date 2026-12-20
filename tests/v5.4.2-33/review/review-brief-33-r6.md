# Review brief: v5.4.2-33 r6 — program enrollments

**Date:** 2026-12-19. **Kind:** patch review, round 6 (a short round: wording and one test).
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-6 files. You may read your own earlier reports.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r6.sql` | `fe0d4a9edb5427868b13fb815775d6b1` |
| `tests/v5.4.2-33/review/battery-33-frozen-r6.sql` | `06159784a3b55c34e331bfc7ba3eff25` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r6.sh` (unchanged) | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r6.py` | `ef5eac0491b1c74326539eb2751994e2` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r6.py` (unchanged) | `1c89d853a2a01cc826ad07c75cdac80e` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r2.sql` (unchanged) | `554aeeb569ab6daff4f78252d68966cc` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` (unchanged) | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` (unchanged) | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies are identical today. The race script, the manifest filler and the ported batteries did not change. Diffs from r5: `patch-33-r5-to-r6.diff` (comments only: header notes and one function comment; no function body, trigger, grant or list changed), `battery-33-r5-to-r6.diff`, `mutations-33-r5-to-r6.diff`. **The review is of these diffs**, with `application/APPLICATION-CONTRACTS.md` AC-69 and the DECISION-LOG entry 2026-12-19 (money, -33 r6).

## Background

Round 5: Opus, Fable and Codex all "ready", nothing blocking. Codex N5 and Fable S1 showed the r5 header note wrongly said every UTC-day effect fails toward protection: an installment due today can be breached from 6 pm Central that day. Ryan, 2026-12-19: **the core's breach run and the app wait for the utility's local due day to end; the schema stays on UTC days** (AC-69). The plan: `application/enrollments-build-2026-12-16/v5.4.2-33-r6-plan.md`.

## Round-5 findings: check each is closed

| r5 finding | r6 change (plan item) | Tests |
|---|---|---|
| The UTC note says every effect fails toward protection (Codex N5, Fable S1) | header notes rewritten in both directions; AC-69 (Ryan); a correction on the decision record (1) | — |
| The "set today" edge is not held one day out (Opus S1) | — (2) | M2x1; M86k |
| Function comment says r4; "latest" by seq unexplained; a sequence reordered by restore or failover (Fable N1, N7, N8) | comments (3) | — |
| No behavioural check tells seq order from time order (Fable N2) | not added; reason in plan item 4 | — |
| The app can pick a typed history row's seq (Opus N2; -02's table) | board note (5) | — |

## What to answer

1. **Is each round-5 finding closed?** Is the header's account of the UTC boundaries now accurate in both directions, and is AC-69 precise enough for the core to follow?
2. **Does anything in the diffs change behaviour?** (Only M2x1 and M86k should add anything.)
3. **The new check and mutation:** does M2x1 hold the edge it claims; is M86k caught there for the right reason?

## Results so far (reproduce them)

- **Strict apply, twice:** as before.
- **`battery-33.sql`:** 245 checks (r5: 244).
- **`races/enrollments-33.sh`:** unchanged, 20 legs pass on r6 (one inconclusive leg under host load, ER1, passed on rerun).
- **Ported batteries:** -19 172, -25 351, -26 424, all pass.
- **`mutations-33.py`:** 129 of 129 caught at their named checks.
- **`tests/ci.sh`:** 58 steps, all pass, with -33 r6 pending (2026-12-19).

## How to probe

As before, with round-6 names: Opus clones `rv33opus6`, Fable `rv33fable6`; apply `patch-33-frozen-r6.sql` strictly; revoke TEMP on the clone right after creating it. Run the battery before the races.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Any database claim must be a probe file in `tests/v5.4.2-33/review/codex-r6-probes/` (owner, fresh clone with frozen r6 applied, ends in ROLLBACK, RAISE NOTICE with SQLSTATE and message). The author will run them.

**Restrictions (everyone):** as before. Do not create, drop or alter any role. Do not run `mutations-33.py` or `tests/ci.sh`. Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r6.md` (opus, fable, codex): verdict "ready" or "not yet"; first a table of the round-5 findings, closed or not; then items B, S, N, each marked executed or predicted, with the evidence.
