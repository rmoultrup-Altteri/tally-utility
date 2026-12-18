# Review brief: v5.4.2-33 r2 — program enrollments

**Date:** 2026-12-17. **Kind:** patch review, round 2.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's round-2 files. You may read your own round-1 report (`<you>-r1.md`); the round-1 findings are listed below for everyone.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r2.sql` | `13afa7bc7b01dc738968bdcf71aa8ddf` |
| `tests/v5.4.2-33/review/battery-33-frozen-r2.sql` | `7574d3513c49ec9921f06064e5e91e5f` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r2.sh` | `4bc56c4801b531ea018d7d146a5f74cf` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r2.py` | `c027543f5f94d39b8afea9766c4c7ec0` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r2.py` | `2a2c780eada68f2f9bc7bcaaaa4eae4d` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r2.sql` | `554aeeb569ab6daff4f78252d68966cc` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` (unchanged) | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` (unchanged) | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies (`sql/v5.4.2-33-program-enrollments.sql`, `tests/v5.4.2-33/`, and battery -19) are identical today. Batteries -25 and -26 did not change in r2; their r1 frozen copies stand. Diffs from r1: `patch-33-r1-to-r2.diff`, `battery-33-r1-to-r2.diff`, `enrollments-33-r1-to-r2.diff`, `mutations-33-r1-to-r2.diff`, `fill-manifest-33-r1-to-r2.diff`, `battery-19-r1-to-r2.diff`.

## Background

Read the round-1 brief (`review-brief-33-r1.md`) for what -33 is, its rulings, the design and the base: none of that changed. Round 1 (all three "not yet") found five ways to lift a protection without its supervisor, its evidence or its event. The round-2 plan, `application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md`, settles every finding by a standing rule; read it first. Two of its items are defaults Ryan may overturn (they change what a user may do), and are built as written: a protective `completed`, a paid-off payment plan's included, needs a supervisor and evidence (item 3); nothing from the old system can be loaded once a utility's go-live has passed (item 4).

Lessons added after round 1: `sql/PATCH-LESSONS.md` `before-trigger-effects-survive-on-conflict` and `effective-date-of-an-immediate-move`.

## Round-1 findings: check each is closed

| r1 finding | r2 change (plan item) | Tests |
|---|---|---|
| ON CONFLICT (id) DO NOTHING moved a status and dropped its event (Codex B1, Fable B1) | the trigger fills the event's id (1) | S1e2, S1j–S1l; M70 |
| A lift dated in the future took effect today; a notice "sent" in the future; a breach naming an installment not yet due (Opus B1, Fable S1, Codex B3) | every move out of active is dated today: never later, never earlier unless a load [S5a] (2) | S5d, S4i2, S4s3, S5e, P4b5, M2k; M55, M55b, M55c, M56 |
| `completed` ended any protection with a reason alone (Opus B2, Fable B3) | a protective completion takes the cancel gate (3) | S4s–S4s4; M57, M57b |
| An `is_load` after go-live lifted a live protection with no supervisor (Opus B3, Fable B2, Codex B2) | loads close once go-live has passed [M2]; never after live history [M3] (4) | M2e, M2g, M2h, M2i (go-live day), M2j; M41, M42, M42b |
| Replica mode skipped -19's chain check and the customer freeze (Codex B5) | the event path checks the renewal's identity [S6c]; -33's own trigger freezes the customer [F1] (5) | S6r, F1h, S6s; M74, M76 |
| A renewal shortened a protection with no supervisor (Fable S2) | a shorter protective renewal needs a supervisor [S6d] and evidence [S6e] (6) | S6j–S6p; M77a–f |
| A pending type changed after plans or links hung on it (Codex B4, Opus S2, Fable S4) | type fixed once anything hangs on it [F2]; the link locks its plan FOR SHARE; a retype or link only under READ COMMITTED (7) | F2a–F2f, ER7, ER7b, ER8; M78a–d, M79, M80 |
| An enrollment renewed itself (Codex S2) | refused [S6c] (8) | S6q; M75 |
| The renewal locked the customer before the predecessor; a deadlock with a writer following the stated order (Codex S1, Opus S1, Fable S3) | the predecessor is locked before the successor's update (9) | ER2b relabelled, ER2d, ER2e; M34, M34b restored |
| The invariant missed column grants, NOT NULL, two older constraints and program_types' grants (Codex S3, Opus S3, Fable S5, N5) | pinned (10) | H5e–H5i; M81–M84 |
| Tests weaker than their labels: V5, F2a, P4b2, S4o/S4s, the -19 port (Codex S4, Opus N4, N8, Fable N6) | split, retyped, relabelled, future cases, matched on CI-062 (11) | V5, F2a2, P4b2, S4i2, S4s3, battery-19 E1/E3 |
| Header notes: the core records through tally_app; a superuser load sets app.user_id; a pending plan's double writer can deadlock; a hold may name a plan in any status (Opus N1, N3, Fable N2, N4, N8) | header lines (12) | — |

## Calls to check in particular

- **Each row above:** is the round-1 path closed, and closed for every role, isolation level and statement shape the round-1 report tried?
- **The dating rule (item 2)** is now on every move out of active, protective or not (`budget_billing` too). Is anything legitimate refused by it? The nested `superseded` event is dated today and carries the activation's `is_load`.
- **Loads (item 4):** the window is `today <= tenants.cutover_date` (UTC); the effective-date bound against go-live was dropped as implied (a load out of active is dated on or before today). A load's activation may be dated after today (toward protection). Is there a load path left around a gate?
- **The renewal (items 5, 6, 8, 9):** identity, the shortening gate (calendar end earlier than the predecessor's; or the predecessor had none, or was event-terminated), and the lock order now enrollment, predecessor, customer. Does anything still take the customer before the predecessor? Is "ends earlier" right for every pair of expiry types?
- **F2 (item 7):** the retype holds the row; a plan row and a link take FOR SHARE on it. Can the two still interleave so a plan's rows or a hold's link end up on the wrong type?
- **New refusals and earlier patches:** -33 r2 refuses a backdated end of any active enrollment, a protective completion by an operator, and any load after go-live. Do -19's, -24's, -25's, -26's batteries and fences still pass (they do in the author's runs), and does any already-mirrored function take a path r2 now refuses?

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`; the second run is skipped by its marker.
- **`battery-33.sql`:** 196 checks (r1: 155), one transaction, rolled back.
- **`races/enrollments-33.sh`:** ER1–ER8, 17 legs, each seen waiting on a lock (ER5, ER6, ER8 are single-session isolation checks). ER2d runs first: with the r1 lock order it ends in a deadlock (40P01), which it reports as damage.
- **Ported batteries on a clone with -33 r2:** -19 172 checks, -25 351, -26 424, all pass.
- **`mutations-33.py`:** 94 of 94 caught, each at its named check as the first failure (r1: 68; M34 is back, with M34b for r1's order). Six named checks were corrected during the build (M15, M34, M34b, M58, M70, M77d): each was caught first by another check or by an earlier race whose outcome the mutation also changed; the tests were reordered or sharpened, never the rule loosened.
- **`tests/ci.sh`:** 58 steps, all pass, with -33 r2 pending (2026-12-17).

## What to answer

1. **Is each round-1 finding closed?** Name any that is not, or that is closed only for the shape tested.
2. **Does r2 introduce a new path around a rule, or refuse something legitimate?**
3. **Earlier patches' properties** (as round 1).
4. **Concurrency.** Is the lock order followed everywhere now?
5. **The tests.** Is any new check weaker than its label? Does any mutation pass for the wrong reason?
6. **Residuals R1–R7** (unchanged).

## How to probe

As round 1, with round-2 names: Opus clones `rv33opus2`, Fable `rv33fable2`; apply `patch-33-frozen-r2.sql` strictly (the command is in the round-1 brief). Revoke TEMP on the clone right after creating it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Every database claim must be a probe file in `tests/v5.4.2-33/review/codex-r2-probes/`: owner, fresh clone with frozen r2 applied, ends in ROLLBACK, prints SQLSTATE and message for each caught error with RAISE NOTICE. The author will run the probes.

**Restrictions (everyone):** as round 1. Do not create, drop or alter any role. Do not run `mutations-33.py` or `tests/ci.sh`. Run `enrollments-33.sh` only against your own clone. Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes). Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r2.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence. Start with a table: each round-1 finding of yours, closed or not.
