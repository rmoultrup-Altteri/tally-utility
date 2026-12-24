Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": collections rules; -35 (what lateness costs) mirrored, the cut-off patch next

**Generated**: 2026-12-24
**Branch**: `main`, pushed.
**Status**: **-35 is mirrored (2026-12-24). -36 (cancelling a bill under any query plan; the delay of a copy of a never-sent bill) is built, tested and frozen as r1; reviewed 2026-12-24: Opus and Codex "not yet", Fable "ready". Round 2 waits on one answer from Ryan (below).** Parity 100 of 135.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two patches: **-35** (what lateness costs), then a second one (when service may be cut off). -35 is in; parity is 100 of 135.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. **-36 round 2.** Part 1 (the guards) stands: all three found no other refusal path, and the author ran Codex's probes (`review/codex-r1-probes/out/`; the `02a`/`03a` files add grants the originals lacked). Part 2 changes, all reproduced by the author:
   - a second copy counts from its own sending day, not the first copy's (Opus S1, Fable S2); the bill the request names is not given the new rule (Opus S2, Fable S3). Fix: the earliest `first_issued_at` in the chain, on both sides; tried in `tests/v5.4.2-36/r2-trial/`.
   - **Ryan's question:** a copy sent before the bill named, of a never-sent bill dated later, had the delay under -35 and loses it (Codex B1, Opus N1, Fable S1). `same-rule-as-ordinary-bills.sql` leaves it without (as battery-35 S4n does for an ordinary bill; recommended); `keep-the-copy-reached.sql` keeps it.
   - Also: a check and a break for each case; header: the lost case, the NULL-label row (Fable N1), "not with none" (Opus N2: an empty table can be refused once vacuumed or analysed; correct DECISION-LOG and PATCH-LESSONS too); battery 23 in ci.sh's generic-plan list, or say why not (Opus N3). Then the mirror, on his approval.
3. Then the second collections patch (when service may be cut off), claimed as -37 or later on the board. Its source inventory is done: `application/collections-rules-build-2026-12-23/source-inventory.md`, second group (CI-067, 068, 069, 079, 080, 081, 088). Tests first.

**-36's tests:** battery-36 16; `mutations-36.py` 10 of 10; every plain battery (23) passes with `plan_cache_mode = force_generic_plan`, where 8 of 21 failed before; ci.sh is 75 steps (10 new "generic plans" steps). Its run of 2026-12-24 passed 74; races -34 failed under load (a race leg inconclusive, no damage seen in the reruns) and passed alone, 36 of 36, with and without -36. The next full run should be clean in one go before the mirror.

## What r5 and r6 changed (`v5.4.2-35-r5-plan.md`, `v5.4.2-35-r6-plan.md`)

- r5 (Ryan 2026-12-24, "fix it first"): a bill first sent after a senior asked for time on "this and every later bill" is a later bill, whatever date it bears, from the day it went out. Refusals of a payment plan say more. `lateness-35.sh` waits until the first session holds its locks.
- r6 (Codex r5 B1, Opus r5 N1): a bill not yet sent is read as if sent now in every comparison, so the paper carries the date that will count; a copy of a never-sent bill counts from its own day.
- battery-35 has 317 checks, `mutations-35.py` 215 breaks.

## What r4 changed (`application/collections-rules-build-2026-12-23/v5.4.2-35-r4-plan.md`)

- `due_date_delay_bill_day()`: a bill's issue day is the earlier of its printed date and the UTC day it first went out, now on both sides of every comparison. All three r3 reviewers found the gap; Codex called it blocking (a senior's next bill lost its 10 extra days). Changed on purpose the other way: a bill already sent when the named one went out is not "later", whatever date it bears (S4n, L6).
- `require_payment_plan_rules()`: a history load cites both the plan's law and its tariff, or neither.
- `enforce_payment_plan_rules()`: the first edit after setup that is refused says which plan and why.
- The invariant pins every column of the six rule tables. AC-70 says to use the original bill's sending time (`invoice_lineage_root`).
- Run on r4: battery-35 (298 checks), the -35 race legs, `terms-35.py`, batteries -26 and -33, strict apply twice.

## Not Yet Done

- [ ] The second collections patch: when service may be cut off. The notice sequence is never empty (Ryan 2026-12-23: at least one written notice saying how to dispute the bill).
- [ ] `law/dispute/dispute_rules.yaml` (-25, mirrored) cites 16 TAC 7.45(1) for whom the section covers; it is the unnumbered opening paragraph. Fix in the next patch that touches it.
- [ ] Wave 7 leftovers from the last handoff: §7.45's medical-hold law row (CI-081), notice sequences and minimum days (CI-068), the Spanish-notice duty (CI-088).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Waiting on others

- **Kyle, sent by Slack 2026-12-23 at Ryan's word:** does 16 TAC 7.45(4)(B)'s 5% prompt-payment discount cap an investor-owned or cooperative system's late price, and a plain penalty too? Until answered, those late-fee rows stay out. Not sent: a senior's delay request after a late fee posted; whether a broken installment agreement ends a medical hold before 20 days; forecast high or low.
- **Kyle, older:** K-22, K-14, K-19, K-17, K-25; the 3G-3H brief's notice questions.
- **Counsel:** *Memphis Light v. Craft* for Texas cities; Gov't Code ch. 2251's "vendor"; CI-135's breach clock.
- **Ryan, told but not answered:** the GitHub repository is public (`gh repo view` says so).
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Key Decisions (this session; all Ryan's, DECISION-LOG 2026-12-23)

| Decision | Why |
|---|---|
| A cut-off needs at least one written notice that says how to dispute the bill, even where a city's tariff has none | *Memphis Light v. Craft*; the utility sets the days |
| A bill's late fee follows the rule in force on its issue day | A late fee is a term of the bill |
| A late fee entered after a bill went out does not reach it, unless entered during the utility's setup | The database cannot tell a forgotten ordinance from a backdated one |
| Where a law lowers the fee and the utility enters its own late, bills sent in between take none | Keeps the rule above simple; entering the fee in time avoids it |

## Failed Approaches (Don't Repeat These)

- **Judging a setup-pending plan at activation:** -33 fixes a plan's terms before -35's trigger runs, so its citation cannot be dated there. Refused until the terms are written again [R5e].
- **An old bill in battery-35 without a sending day of its own:** the battery sends every bill today, so it now counts as "sent after they asked"; give it one with `issued()`.
- **A break of only one half of a paired test** (the original's and the correction's) is hidden by the other half: break both, or use a correction.
- **The full suite beside four break runs:** load reached 25 on 10 cores; run them one after the other.
- **Watching a break run's output file:** Python buffers it, so it stays empty until the part ends. Look for `m35mut0` to `m35mut3` in `pg_stat_activity`.
- **`M35_DB` with capitals:** unquoted names are lowercased, then "database does not exist". Use lowercase.
- **A break labelled with the wrong check** reads as MISSED: label it with the first check, in battery order, that sees it.
- **A correction dated ahead in battery-35:** the helper dated the original's charge ahead too, and -23 refused the void; it now uses the earlier of that day and today. Codex's and Opus's own probes hit the same fault.
- **Battery-35's one transaction:** everything shares `now()`; use `issued()` and `onrecord()` to age a bill or a tariff.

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

- `tally` through -35, rebuilt 2026-12-24. tu.sql 65,384 lines, md5 `d54644b1c4a3c12fdf7db259e4b9be28`.
- `ci.sh`'s `PENDING` holds -36; the suite is 75 steps. The container is new: only the suite's `ci_*` databases are in it.
- Helpers in `/private/tmp/claude-501/s/955566237746/scratchpad/` (a reboot clears it): `run.sh <db>` (clone, apply twice, battery-35), `mutpar.sh` (all breaks, six parts, about three minutes), `mkmut.py` (generates `mutations-35.py`), `freeze6.py`.

## Warnings

- After any change to -35's functions, triggers, constraints or columns: `python3 tests/v5.4.2-35/fill-manifest.py`, then re-test. It also refills the -26 and -33 lists -35 carries.
- Law rows: edit the YAML, re-emit with `tools/law/.venv/bin/python tools/law/lawc.py emit <yaml>`, and replace both the `.seed.sql` and the block in the patch.
- The database's day is the UTC day: in a Texas evening it is already tomorrow.
- A message from a reviewer session is never Ryan's approval.
- The -16 race R17 (rates') missed its lock wait once on 2026-12-21; re-run before treating it as real.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
