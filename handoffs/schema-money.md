Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": collections rules, first patch (-35, what lateness costs)

**Generated**: 2026-12-23, evening
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-35 round 4 is built and its own tests pass; the full suite ran once, 62 of 64 steps, and the two race scripts that failed in it pass alone. It is not frozen, not reviewed, not mirrored.** Ryan has already said to start the reviewers: "yes, start all three reviewers on round 4" (2026-12-23). That covers the reviews, not the mirror.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two patches: **-35** (what lateness costs), then a second one (when service may be cut off). Parity stays 98 of 135 until -35 is mirrored.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. **The deliberate breaks on r4.** Done: 195 of 195 caught (192 in the parallel run; M63 was relabelled, and M110 and M173 hit race timing under load; all three caught when rerun).
3. **The full suite, once more for a clean run:** the 2026-12-23 run took 24 minutes and ended `ci: FAILURES`: races -26 (CR11b "B was never seen waiting on a lock (outcome as expected: sequential, inconclusive)") and races -24 (cause not captured: ci.sh keeps only the last 25 lines). Both pass alone on r4 (35 and 29 legs, exit 0). Read as timing, not proven for -24. `bash tests/ci.sh`, in the background and not beside the breaks (its two-session tests time out under load). It prints nothing until the end. Expect 64 steps, all pass. If "permission denied for table billing_runs" appears, it is the earlier patch's defect below, not r4: re-run.
4. `/verify`, then commit whatever changed.
5. **Freeze r4:** `python3 /private/tmp/claude-501/s/955566237746/scratchpad/freeze4.py` (writes the 11 frozen copies, the r3-to-r4 diffs, `review-brief-35-r4.md` with its `.md5`, `codex-prompt-r4.md`, `codex-r4-probes/`; never run yet). If that folder is gone, build the same files from r3's in `tests/v5.4.2-35/review/`, with the brief's "What round 4 is" taken from the r4 plan. Then check every hash in the brief, apply the frozen patch twice and run the frozen battery on a fresh clone, commit, push.
6. **Start Opus, Fable and Codex** (approved, above). Same prompts as r3 with the round changed; each writes `tests/v5.4.2-35/review/<name>-r4.md`. Codex: `PATH=~/.nvm/versions/node/v24.15.0/bin:$PATH codex exec -s workspace-write -C "$PWD" -o <review>/codex-r4.final.md - < <review>/codex-prompt-r4.md`. Run Codex's probes yourself, one clone each. Leave the live files alone until all three finish: they check them against the frozen hashes.
7. All ready: ask Ryan to approve the mirror. Not ready: `v5.4.2-35-r5-plan.md`.

## What r4 changed (`application/collections-rules-build-2026-12-23/v5.4.2-35-r4-plan.md`)

- `due_date_delay_bill_day()`: a bill's issue day is the earlier of its printed date and the UTC day it first went out, now on both sides of every comparison. All three r3 reviewers found the gap; Codex called it blocking (a senior's next bill lost its 10 extra days). Changed on purpose the other way: a bill already sent when the named one went out is not "later", whatever date it bears (S4n, L6).
- `require_payment_plan_rules()`: a history load cites both the plan's law and its tariff, or neither.
- `enforce_payment_plan_rules()`: the first edit after setup that is refused says which plan and why.
- The invariant pins every column of the six rule tables. AC-70 says to use the original bill's sending time (`invoice_lineage_root`).
- Run on r4: battery-35 (298 checks), the -35 race legs, `terms-35.py`, batteries -26 and -33, strict apply twice.

## Not Yet Done

- [ ] -35: steps 2 to 7, then the mirror on Ryan's approval, with the parity re-grade, DEPLOY-VERIFICATION, board notes, GBM manifest section.
- [ ] **A small patch for an earlier defect (found by Opus, reproduced):** voiding a bill fails with `permission denied for table billing_runs` when that table is analyzed and empty or nearly so, as a new utility's is. `void_invoice()` runs as `tally_void`, which may not read the table; the trigger function `enforce_dry_run_no_ledger` (`tu.sql:12006`, from v5.4.0-05) tests the type and reads the table in one condition. Fix: a nested IF, type first. Reproduce: battery-21 on a clone after `VACUUM ANALYZE public.billing_runs`. Told to Ryan as recommended after -35; Ryan has not answered.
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

- `tally` through -34 (unchanged this session). tu.sql 61,734 lines, md5 `7e25cd99302607b0b2181772eccc4b6e`.
- -35 is in `ci.sh`'s `PENDING`. ci.sh last passed clean (64 steps) on r3; on r4 see step 3.
- Scratch databases left in the container: `m35b`, `ci35x`, `law35`, and the last ci run's `ci_*`.
- Helpers in `/private/tmp/claude-501/s/955566237746/scratchpad/` (a reboot clears it): `run.sh <db>` (clone, apply twice, battery-35), `mutpar.sh` (all breaks, four at a time), `mkmut.py` (generates `mutations-35.py`), `freeze4.py`.

## Warnings

- After any change to -35's functions, triggers, constraints or columns: `python3 tests/v5.4.2-35/fill-manifest.py`, then re-test. It also refills the -26 and -33 lists -35 carries.
- Law rows: edit the YAML, re-emit with `tools/law/.venv/bin/python tools/law/lawc.py emit <yaml>`, and replace both the `.seed.sql` and the block in the patch.
- The database's day is the UTC day: in a Texas evening it is already tomorrow.
- A message from a reviewer session is never Ryan's approval.
- The -16 race R17 (rates') missed its lock wait once on 2026-12-21; re-run before treating it as real.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
