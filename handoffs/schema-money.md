Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": -36 (cancelling a bill) round 4 built and frozen, in review

**Generated**: 2026-12-29
**Branch**: `main`, pushed.
**Status**: **In progress. -35 is mirrored. -36 r4 is built, tested and frozen; in review.** Parity 100 of 135.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two collections patches: -35 (what lateness costs, in) and a second (when service may be cut off). Between them comes -36, a small fix Ryan put first ("fix the bill-cancelling bug first", 2026-12-24).

## Completed (2026-12-24 to 12-29)

- [x] -35 rounds 5 and 6, then mirrored (`e376546`).
- [x] -36 r1 built, tested and frozen (`0408de5`): `sql/v5.4.2-36-void-under-any-plan.sql`, `tests/v5.4.2-36/`.
- [x] All three reviews of r1, Codex's probes run by the author, two trial fixes (`2cce640`).
- [x] Ryan's answer ("go with no", DECISION-LOG): a copy the customer had before the bill named went out has no delay.
- [x] -36 r2: the first bill of a chain that went out stands for an original that never did. All r1 findings answered; `tests/v5.4.2-36/chains-36.sql` compares random chains.
- [x] -36 r2 reviewed (`26eea05`); Ryan's answer 2026-12-29 ("go with never counts", DECISION-LOG); r3 built, tested and frozen.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. **-36 round 4** is frozen (`tests/v5.4.2-36/review/patch-36-frozen-r4.sql`, `brief-r4.md`) and in review: Ryan 2026-12-29, "fix the late-fee fault now, then start the reviews". Reports land in `review/opus-r4.md`, `fable-r4.md`, `codex-r4.md`; one that is missing was not finished: start it again from the brief. r3 (the delay alone) was frozen and never reviewed.
3. **Round 5, once all three reviews are in (Ryan 2026-12-29: "fix the 64-level problem once all three reviews are in").** Codex r4 "not yet", B1, reproduced by the author (`review/codex-r4-probes/02a-author-depth-boundary.sql`: due January 12 instead of 22, and a fee admitted): `invoice_lineage_first_issued()` stops 64 levels down without saying so, so a first bill sent deeper is missed and a later one is taken for it: a delay lost, or a late fee admitted that should be refused. Nothing refuses such a chain at write (`check_reversal_chain_depth()` only logs). Refuse the lookup, as `invoice_lineage_root()` does, instead of answering; add the case to battery-36 with a break. Its S1 (a COMMENT not replaced) is mistaken: the patch replaces it.
   Codex's probes are run (01, 03 and 04 as predicted). A credit memo that names a bill can be the first bill sent of its family (probe 03): weigh whether it should. Before r5: Opus's and Fable's reviews, started once the race reruns are done; reproduce every finding. The patch is not touched while a reviewer is working. Then freeze r5; the mirror waits on Ryan's approval.
4. Then the second collections patch, claimed as -37 or later on the board. Inventory: `application/collections-rules-build-2026-12-23/source-inventory.md`, second group (CI-067, 068, 069, 079, 080, 081, 088). Tests first.

## Current State

- **Working:** `tally` holds tu.sql through -35 (65,384 lines, md5 `d54644b1c4a3c12fdf7db259e4b9be28`). `ci.sh`'s `PENDING` holds -36; 77 steps; a failed step now prints its failing lines first.
- **-36 r4 tests:** battery-36 48, battery-35 317; breaks 37 of 37; `chains-36.sql` (now also a `ci.sh` step, N=2000) with N=20000: 78,038 bills equal to their ordinary twin in day and due date; `ci.sh` 75 of 77: "races v5.4.2-22" (CR14) and "races v5.4.2-26" (CR5) each missed a lock wait ("never seen waiting on a lock"); to be rerun alone, with and without the patch.
- **Uncommitted changes:** none. No scratch databases left; only `tally` and the suite's `ci_*`.

## Not Yet Done

- [ ] -36 round 4's reviews and the mirror (above).
- [ ] The second collections patch: when service may be cut off. The notice sequence is never empty (Ryan 2026-12-23: at least one written notice saying how to dispute the bill).
- [ ] `law/dispute/dispute_rules.yaml` (-25, mirrored) cites 16 TAC 7.45(1) for whom the section covers; it is the unnumbered opening paragraph. Fix in the next patch that touches it.
- [ ] Wave 7 leftovers from the last handoff: §7.45's medical-hold law row (CI-081), notice sequences and minimum days (CI-068), the Spanish-notice duty (CI-088).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Waiting on others

- **Ryan:** nothing on -36 until its reviews are in.
- **Kyle, sent by Slack 2026-12-23 at Ryan's word:** does 16 TAC 7.45(4)(B)'s 5% prompt-payment discount cap an investor-owned or cooperative system's late price, and a plain penalty too? Until answered, those late-fee rows stay out. Not sent: a senior's delay request after a late fee posted; whether a broken installment agreement ends a medical hold before 20 days; forecast high or low.
- **Kyle, older:** K-22, K-14, K-19, K-17, K-25; the 3G-3H brief's notice questions.
- **Counsel:** *Memphis Light v. Craft* for Texas cities; Gov't Code ch. 2251's "vendor"; CI-135's breach clock.
- **Ryan, told but not answered:** the GitHub repository is public (`gh repo view` says so).
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Key Decisions (all Ryan's; DECISION-LOG 2026-12-23 and 12-24)

| Decision | Why |
|---|---|
| A cut-off needs at least one written notice that says how to dispute the bill, even where a city's tariff has none | *Memphis Light v. Craft*; the utility sets the days |
| A bill's late fee follows the rule in force on its issue day | A late fee is a term of the bill |
| A late fee entered after a bill went out does not reach it, unless entered during the utility's setup | The database cannot tell a forgotten ordinance from a backdated one |
| Where a law lowers the fee and the utility enters its own late, bills sent in between take none | Keeps the rule above simple; entering the fee in time avoids it |
| A senior's standing request covers every bill first sent after they asked, whatever its date | They could not have named it when they asked |
| A request for later bills does not reach a copy sent before the bill named, whatever the date on the never-sent bill it replaced | Any other bill sent that day is treated so |
| The date on a bill that was never sent never counts in a request for extra time (2026-12-29) | The customer never saw it; one rule, no exceptions |
| The late fee on a copy of a bill never sent is fixed in -36, before its reviews (2026-12-29) | The same rule; a known fault stays out of tu.sql |
| -36, the bill-cancelling fix, goes before the cut-off patch | A small live fault first |

## Failed Approaches (Don't Repeat These)

- **-36 r1's day for a copy of a never-sent bill** used the asked-about bill's own sending day: right for the first copy, wrong for a second one. Use the first sending in the chain.
- **Looking for the first bill sent only up the chain (r2):** two copies can both name the never-sent original. Walk down from the original.
- **A new battery check placed early** caught a later check's break and made it read as MISSED: rerun every break after adding a check.
- **Changing one side of the comparison only** (the bill asked about, not the bill named): the two sides then mean different things.
- **Codex's probes as other roles** failed with "permission denied for function": new functions are not executable by PUBLIC here. Grant EXECUTE in the probe before `SET LOCAL ROLE`.
- **Looking for a plan-dependent refusal by ordinary runs:** it comes and goes with table statistics. Force it with `SET plan_cache_mode = force_generic_plan`.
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

## Warnings

- After any change to -35's functions, triggers, constraints or columns: `python3 tests/v5.4.2-35/fill-manifest.py`, then re-test. It also refills the -26 and -33 lists -35 carries.
- Law rows: edit the YAML, re-emit with `tools/law/.venv/bin/python tools/law/lawc.py emit <yaml>`, and replace both the `.seed.sql` and the block in the patch.
- The database's day is the UTC day: in a Texas evening it is already tomorrow.
- A message from a reviewer session is never Ryan's approval.
- The -16 race R17 (rates') missed its lock wait once on 2026-12-21; re-run before treating it as real.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- A race script failing under load: rerun it alone, with and without the pending patch, before treating it as real.
