Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-21 (notices started)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-34 (notices: one record of everything sent) is drafted and tested, not frozen.** Inventory, design, two of Ryan's calls, battery (155 checks, all pass on a clone), patch, invariants filled. **Not yet in `ci.sh` PENDING**: three earlier test files must be ported first (below). Nothing is in review; the mirror queue is empty.

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26, -33: done (mirrored).
2. **Notices (wave 5): -34 in progress.**
3. New rule types (wave 7): per-jurisdiction collections rule data (CI-067, CI-069); the late fee's grace, rate, cap and exempt programs (CI-054); breach-trigger and grace values for payment plans (CI-060); §7.45's medical-hold law row (CI-081, -33 R5); now also -34's R3 (notice sequences, minimum days, §7.45's mail-or-hand rule, the Spanish duty).

## Waiting on others

- **Kyle:** K-22, K-14, K-19, K-17, K-25 (posting or sending starts a bill's 15 days); the 3G-3H brief's notice questions (one consent grant or two; sent or delivered completes a step; missing language variant). None blocks -34 (its residuals R1, R2).
- **Counsel:** *Memphis Light v. Craft*; CI-135's breach clock.
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board.
2. **Port the three earlier tests -34 breaks**, then put -34 in `ci.sh` PENDING (`sql/v5.4.2-34-communications.sql:communications`) and add `34` to the battery loop (both reverted at wrap-up so other streams' CI stays green):
   - `tests/v5.4.2-26/battery-26.sql` (~40 executed visits; first failure F2 VX): an executed disconnect now cites its final read (N2b) and, unless the utility's setting is off, a door-hanger communication (N2a). Suggested port: set `settings.disconnect_notice_left_required = false` for its tenant in the fixtures (exercises Ryan's setting) and have `pg_temp.visit()` pass a `final_reading_id` of the order's meter for executed visits (add a reading per meter); keep one check that the requirement bites when the setting is on.
   - `tests/v5.4.2-26/races/collections-26.sh` (CR11, CR15, CR15b-d): the same for its executions.
   - `tests/v5.4.2-33/battery-33.sql` (first failure S4o): a protective calendar lapse after go-live now cites a `lapse_notice` communication (N3). Suggested port: fixtures add an approved lapse template variant per tenant used; `pg_temp.ev()` with a notice builds the communication in a CTE and passes `notice_communication_id`.
   Run `ci.sh` (check the lock and `pg_stat_activity` first).
3. Write `tests/v5.4.2-34/races/communications-34.sh` (harness from `races/enrollments-33.sh`): two first sendings of one bill at once (one `sent_at`); a notice recorded while its decision is superseded; an outcome vs a resend; a consent withdrawn while email is elected; REPEATABLE READ refused. Then mutations if time.
4. Freeze -34 (hash), launch the three reviewers (memory: all three before mirror), merge findings into an r2 plan.

## In flight at wrap-up (check first)

Nothing running. Scratch databases m34, fill34 dropped. The container's `tally` is unchanged (through -33).

## Not Yet Done

- [ ] -34: ports above, races, mutations, review rounds, mirror; then the parity re-grade (CI-094 GAP, CI-095, CI-097, CI-068, CI-070, CI-088, CI-093 candidates), AC entries (the record, B2's "sent only by the record", N1-N3, P3), DEPLOY-VERIFICATION, GBM section.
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
| -26's and -33's invariants carried forward, lists only (fill script checks it) | `tests/v5.4.2-34/fill-manifest.py` |

## Failed Approaches (Don't Repeat These)

- Fixture ids must be hex: `k1`, `r1` fail (again); use `f1`, `71`.
- A helper created after `SET LOCAL ROLE tally_app` fails (TEMP revoked): create pg_temp functions as owner.
- A refused check that creates a row (`refuses_at`) rolls it back: recreate it before a later check uses it.
- Row triggers fire before CHECK constraints: a trigger rule on a vocabulary column preempts the CHECK test; limit the rule to known values.
- Another utility's or an inactive user sees no rows (RLS): an UPDATE "accepts" with 0 rows; assert the row is unchanged instead of a refusal.
- A trigger requiring a fact runs before -33's guard by name order and preempts its refusals: run requirements after (`c_` prefix), fills before (`a0_`).
- Don't leave a patch in `ci.sh` PENDING while it breaks other patches' batteries (other streams run ci.sh).

## Current State

- `tally` through -30, -26, -33 (unchanged this session). tu.sql 59,137 lines, md5 `0ef033ccec733dc6b8f4b9163093a093`.
- -34: `sql/v5.4.2-34-communications.sql` (~1,950 lines), `tests/v5.4.2-34/battery-34.sql` (155 checks), `tests/v5.4.2-34/fill-manifest.py`; `application/notices-build-2026-12-21/` (source inventory, design). Battery -13's fixture bill ported (`pending`, not `sent`).
- Roadmap: wave 5 in progress; datasets `phases` v28, `parts` v12.

## Warnings

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- After any change to a pinned object, re-run `tests/v5.4.2-34/fill-manifest.py` (it refills -34's, -26's and -33's lists).
