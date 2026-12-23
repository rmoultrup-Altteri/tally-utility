Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-23 (-34 mirrored)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-34 mirrored 2026-12-23** (Ryan: "approve the mirror of r6 as frozen"). Wave 5 (notices) is done on the schema side; parity 98 of 135. Next is wave 7 (new rule types), not started.

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26, -33, -34: done (mirrored).
2. **New rule types (wave 7), next:** per-jurisdiction collections rule data (CI-067, CI-069); the late fee's grace, rate, cap and exempt programs (CI-054); breach-trigger and grace values for payment plans (CI-060); §7.45's medical-hold law row (CI-081, -33 R5); -34's R3 (notice sequences and minimum days for CI-068, §7.45's mail-or-hand rule, the Spanish duty and its exemption for CI-088). Wave 7 is shared ground with the rates stream's rule-terms work: check the board for who owns the rule tables before claiming a patch.

## Waiting on others

- **Kyle:** K-22, K-14, K-19, K-17, K-25 (posting or sending starts a bill's 15 days); the 3G-3H brief's notice questions (one consent grant or two; sent or delivered completes a step; missing language variant). -34 was built to safe defaults around them (residuals R1, R2).
- **Counsel:** *Memphis Light v. Craft*; CI-135's breach clock (-34 R8).
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board.
2. Start wave 7 the way every money patch started: a source inventory first (the open CIs above, Kyle's rulings, the law/ examples, the rates stream's rule-terms convention), triage by rule, then one question at a time to Ryan only where money, law or a rule conflict needs him.
3. The next money patch must also reissue `COMMENT ON FUNCTION public.enforce_notice_template_version()` with the two retirement cases as separate sentences. Codex r6 S1's text: "Retirement never moves an end date later than one already set. A version already in effect retires with an end date between its start and today; a version not yet in effect retires with its end exactly the day before its start, an empty bracket claiming no day. T2e also keeps every day of a sending that cites the version." (DECISION-LOG 2026-12-23.)

## In flight at wrap-up (check first)

Nothing running. `ci.sh --build` replaced the container: `tally` is a fresh build through -34; no scratch databases remain.

## Not Yet Done

- [ ] Wave 7 (above).
- [ ] The version guard's COMMENT (above).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Key Decisions (this session; DECISION-LOG has Ryan's)

| Decision | Where |
|---|---|
| Ryan 2026-12-23: mirror -34 as frozen at r6; the COMMENT fix goes to the next money patch | DECISION-LOG 2026-12-23 |
| Ryan 2026-12-23: a words-only round 6 with a confirmation by all three before the mirror | DECISION-LOG 2026-12-23 |
| A notice mailed inside an open superseding or covering decision's transaction: residual R16, bounded by AC-66 (settled by rule after checking the core's notes, at Ryan's request) | DECISION-LOG 2026-12-22; AC-66 second reason |
| Earlier -34 calls (bills included; the notice left a setting; consents; grandfathered loads) | DECISION-LOG 2026-12-21, 12-22 |

## Failed Approaches (Don't Repeat These)

- A mutation runner whose battery runs the "invariant holds as built" check early catches every body change there first: run that check last (battery-34 V5 now sits beside H4, H5).
- Consent's `recorded_at` is the clock: a read as of `now()` misses a grant made later in the same transaction (tests use `clock_timestamp()`; race fixtures elect in a separate transaction).
- A superseding decision made in the same transaction as the late log has the same `now()`: the late-log case is a sequential race (CM10), not a battery check.

- Mirror append: write the banner and body without an extra blank line, and end with one blank line after `END PATCH`, as -33's does (got both wrong once this session; fixed before the build).
- Fixture ids must be hex: `k1`, `r1` fail (again); use `f1`, `71`.
- A helper created after `SET LOCAL ROLE tally_app` fails (TEMP revoked): create pg_temp functions as owner.
- A refused check that creates a row (`refuses_at`) rolls it back: recreate it before a later check uses it.
- Row triggers fire before CHECK constraints: a trigger rule on a vocabulary column preempts the CHECK test; limit the rule to known values.
- Another utility's or an inactive user sees no rows (RLS): an UPDATE "accepts" with 0 rows; assert the row is unchanged instead of a refusal.
- A trigger requiring a fact runs before -33's guard by name order and preempts its refusals: run requirements after (`c_` prefix), fills before (`a0_`).
- Don't leave a patch in `ci.sh` PENDING while it breaks other patches' batteries (other streams run ci.sh).
- A BEFORE trigger that runs ahead of another patch's guard must refuse nothing and read nothing without a session user: row security's `get_user_tenant_id()` casts an empty `app.user_id` and raises 22P02 ahead of the guard's own refusal.

## Current State

- `tally` through -30, -26, -33, -34 (fresh build). tu.sql 61,734 lines, md5 `421eaa94dc4cdac26b9ecb7eb0ee93eb`. Counts in DEPLOY-VERIFICATION's top line.
- -34's tests now run against `tally` in `ci.sh` (58 steps, all pass); `PENDING` is empty.
- Roadmap: wave 5 done; datasets `parity` v8, `parts` v13, `phases` v29.

## Warnings

- The -16 race R17 (`utility_service_profiles`, not this stream's) missed its lock wait once in ci.sh on 2026-12-21 and passed on re-runs: a timing flake; re-run before treating it as real.

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- After any change to a pinned object, re-run `tests/v5.4.2-34/fill-manifest.py` (it refills -34's, -26's and -33's lists).
