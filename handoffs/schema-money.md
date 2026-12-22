Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-22 (-34 round 2 built)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-34 (notices) round 1 reviewed by all three (not yet); round 2 built and tested, not frozen.** `ci.sh` all pass (60 steps, -34 in PENDING). Battery-34 209 checks; races 29 (CM1-CM16; CM10-CM15 each fail against r1; CM16 added for the projection's lock); mutations `tests/v5.4.2-34/mutations-34.py` 65, every one caught at its named check (in runs made while fixing; do one clean full run at freeze). Ported batteries: -13 94, -26 428, -33 249; race -26 35. Plan: `application/notices-build-2026-12-21/v5.4.2-34-r2-plan.md` (Q1 Ryan, Q2 Kyle's coda ruling; both in DECISION-LOG 2026-12-22).

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26, -33: done (mirrored).
2. **Notices (wave 5): -34 round 2 built, to freeze.**
3. New rule types (wave 7): per-jurisdiction collections rule data (CI-067, CI-069); the late fee's grace, rate, cap and exempt programs (CI-054); breach-trigger and grace values for payment plans (CI-060); §7.45's medical-hold law row (CI-081, -33 R5); now also -34's R3 (notice sequences, minimum days, §7.45's mail-or-hand rule, the Spanish duty).

## Waiting on others

- **Kyle:** K-22, K-14, K-19, K-17, K-25 (posting or sending starts a bill's 15 days); the 3G-3H brief's notice questions (one consent grant or two; sent or delivered completes a step; missing language variant). None blocks -34 (its residuals R1, R2).
- **Counsel:** *Memphis Light v. Craft*; CI-135's breach clock.
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board.
2. One clean full mutation run: `python3 tests/v5.4.2-34/mutations-34.py` (about 70 min; expect 65/65). The shell is zsh: pass ids as separate words (`xargs`), not one `$ids`.
3. Freeze r2: copies `tests/v5.4.2-34/review/*-frozen-r2.*` (patch, battery-34, race, fill script, mutations, the four ported files), r1→r2 diffs, a brief r2 (what each r1 finding became; the two plan items built differently: item 4 has no changed_by rule, Q2's elections need no session user), Codex prompt r2; hash; strict apply twice on a fresh clone.
4. Launch Opus, Fable, Codex (memory: reports to files; Codex in the background with `< /dev/null`), run Codex's probes, merge.

## In flight at wrap-up (check first)

Nothing running. Scratch database m34 (patched clone) may remain; drop it. The container's `tally` is unchanged (through -33).

## Not Yet Done

- [ ] -34: r2 freeze and review, mirror; then the parity re-grade (CI-094 GAP, CI-095, CI-097, CI-068, CI-070, CI-088, CI-093 candidates), AC entries (the record, B2's "sent only by the record", N1-N3, P3), DEPLOY-VERIFICATION, GBM section.
- [x] Board note for rates and scenarios updated with r2 (setting trigger on `tenant_configuration_history`, -26's `enforce_dunning_event` redefined).
- [ ] Board: `customers` gains -34's trigger (`a_enforce_delivery_election`) and its default changes to `mail`; `bill_messages` gains a freeze trigger; tell rates and scenarios at freeze (a note is on the board).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4).
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).

## Key Decisions (this session; DECISION-LOG has Ryan's)

| Decision | Where |
|---|---|
| Ryan 2026-12-21: one record of everything sent, bills included (option 2 of 3) | DECISION-LOG 2026-12-21 |
| Ryan 2026-12-21: the notice left at a disconnection is a utility setting, required by default (option 2 of 3) | DECISION-LOG 2026-12-21 |
| `billing_delivery_method` default becomes `mail`; electronic election needs a live grant (Kyle R-3/R-6; settled by rule) | design P3 |
| A notice's communication is the act checked against its decision; the dunning step logs it (-26's "the act's own record is the act") | design N1 |
| Approval stamps the session's user (-26's approval pattern) | design, settled list |
| Ryan 2026-12-22: a withdrawal leaves email while a bills consent remains; a duplicate live consent is refused | DECISION-LOG 2026-12-22 |
| Kyle's coda R-3/R-6: paperless customers loaded are grandfathered in the load window, never given a grant; a reader lists them | DECISION-LOG 2026-12-22 |
| -26's and -33's invariants carried forward, lists only (fill script checks it) | `tests/v5.4.2-34/fill-manifest.py` |

## Failed Approaches (Don't Repeat These)

- A mutation runner whose battery runs the "invariant holds as built" check early catches every body change there first: run that check last (battery-34 V5 now sits beside H4, H5).
- Consent's `recorded_at` is the clock: a read as of `now()` misses a grant made later in the same transaction (tests use `clock_timestamp()`; race fixtures elect in a separate transaction).
- A superseding decision made in the same transaction as the late log has the same `now()`: the late-log case is a sequential race (CM10), not a battery check.

- Fixture ids must be hex: `k1`, `r1` fail (again); use `f1`, `71`.
- A helper created after `SET LOCAL ROLE tally_app` fails (TEMP revoked): create pg_temp functions as owner.
- A refused check that creates a row (`refuses_at`) rolls it back: recreate it before a later check uses it.
- Row triggers fire before CHECK constraints: a trigger rule on a vocabulary column preempts the CHECK test; limit the rule to known values.
- Another utility's or an inactive user sees no rows (RLS): an UPDATE "accepts" with 0 rows; assert the row is unchanged instead of a refusal.
- A trigger requiring a fact runs before -33's guard by name order and preempts its refusals: run requirements after (`c_` prefix), fills before (`a0_`).
- Don't leave a patch in `ci.sh` PENDING while it breaks other patches' batteries (other streams run ci.sh).
- A BEFORE trigger that runs ahead of another patch's guard must refuse nothing and read nothing without a session user: row security's `get_user_tenant_id()` casts an empty `app.user_id` and raises 22P02 ahead of the guard's own refusal.

## Current State

- `tally` through -30, -26, -33 (unchanged this session). tu.sql 59,137 lines, md5 `0ef033ccec733dc6b8f4b9163093a093`.
- -34: `sql/v5.4.2-34-communications.sql` (~1,950 lines), `tests/v5.4.2-34/battery-34.sql` (155 checks), `tests/v5.4.2-34/fill-manifest.py`; `application/notices-build-2026-12-21/` (source inventory, design). Battery -13's fixture bill ported (`pending`, not `sent`).
- Roadmap: wave 5 in progress; datasets `phases` v28, `parts` v12.

## Warnings

- The -16 race R17 (`utility_service_profiles`, not this stream's) missed its lock wait once in ci.sh on 2026-12-21 and passed on re-runs: a timing flake; re-run before treating it as real.

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- After any change to a pinned object, re-run `tests/v5.4.2-34/fill-manifest.py` (it refills -34's, -26's and -33's lists).
