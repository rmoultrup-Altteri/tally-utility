Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": the cut-off patch (-37) has a second version built, not yet frozen or reviewed again

**Generated**: 2026-12-29, late evening
**Branch**: `main`
**Status**: **-37 r2 is built and its own tests pass; five planted faults need work before it is frozen for the second reviews.** -36 is mirrored. Parity 100 of 135, unchanged.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two collections patches: -35 (what lateness costs, in) and -37 (when service may be cut off).

## Completed (2026-12-29, after the -36 mirror)

- [x] Ryan: the rule in force on the day of the cut-off governs the wait (DECISION-LOG).
- [x] -37 r1: tests, nine Texas rows, patch, built and frozen (`b454433`).
- [x] r1 reviewed by Opus, Fable and Codex: all three "not yet". Codex's probes run by the author.
- [x] r2 built: every finding, its answer and its check are in `application/collections-rules-build-2026-12-23/v5.4.2-37-r2-plan.md`. No finding was Ryan's to decide.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. **Settle the five planted faults of 109 that did not read as caught** (`tests/v5.4.2-37/mutations-37.py`). The causes below are read from the output, not yet proven:
   - M55 (a forecast of too few hours): battery check W2g is now refused by the new "forecast must reach far enough" clause first, so nothing tests the hours clause alone. Add a check: a 12-hour forecast issued in the afternoon, which reaches far enough and is still too short.
   - M110 (a notice about another service): the new check D2t is refused by some other clause when this one is removed. Find which, and build a case only this clause refuses; if none can exist, the clause is redundant.
   - M28 and M94: an earlier check catches them (N4a, Q6). Confirm, then relabel.
   - M87: the fault stops the patch's own Texas rows loading, so it is caught at apply. Replace it with one that applies, or drop it.
   - Then run the battery and all faults again. Split the ids over about six runs, each with its own lowercase database: `M37_DB=m37mut0 python3 tests/v5.4.2-37/mutations-37.py M01 M07 ...`. Expected: all caught.
3. `tests/ci.sh` (with -32 pending too). The last run on r2 passed 88 of 89 steps: "races v5.4.2-25" leg DR10 was "never seen waiting on a lock"; that script passed three times of three alone with -37 applied. No fully clean run with both patches pending yet: aim for one before freezing.
4. Freeze and brief: `python3 tests/v5.4.2-37/freeze-r2.py "<faults result>" "<ci result>"` copies the files, writes the diffs from r1, `review-brief-37-r2.md`, its md5 and `codex-prompt-r2.md`. It says "256 checks": correct that if the count changes. Read the brief before sending it. Then run all three reviews.
5. **Mirror only on Ryan's approval.** Then CHANGELOG, DEPLOY-VERIFICATION, the application contracts, the parity re-grade, the roadmap.
6. Carried from -36 to a later patch: the application can re-point a held original after its copy went out, which moves the copy's day (also in -35); a bill sent 65 levels below its original stops its state's due-date law row from being closed (`invoice_lineage_root()`, also in -35).
7. Check that `tally` carries -36 before testing on it: `to_regprocedure('public.invoice_lineage_first_issued(uuid)')` is not null. A `ci.sh --build` from a clone that has not pulled puts it back to -35.

## Current State

- **Working:** tu.sql is through -31 (66,673 lines, md5 `afcfaf790af1d83d34dca22adbbd44c7`). `ci.sh`'s `PENDING` holds -32 (rates') and -37.
- **-37 r2 tests:** battery-37 256 checks, also under generic plans; `terms-37.py` 0 failures; planted faults 104 of 109. The ten two-session legs pass. `ci.sh` 88 of 89 (step 3 above).
- **Order of regeneration after an edit:** `make-schemas.py`, then `tools/law/.venv/bin/python tools/law/lawc.py check` and `emit law/disconnect/disconnect_rules.yaml -o law/disconnect/disconnect_rules.seed.sql`, then `embed.py`, then `fill-manifest.py` (the scripts are in `tests/v5.4.2-37/`).
- **Uncommitted changes:** none after this commit.

## Not Yet Done

- [ ] -37: the five faults, freeze r2, reviews, mirror. The scenarios stream's 12 notes on the board: 9, 10 and the city half of 11 are answered in r2; the rest are in the r2 plan, "left for later", or with Kyle (6, 8). The law for the other cut-off grounds (a deposit not made, a broken rule, tampering, a known danger, the customer's request) is not read: until it is, no utility can cut off on them. The notice sequence is never empty (Ryan 2026-12-23: at least one written notice saying how to dispute the bill).
- [ ] `law/dispute/dispute_rules.yaml` (-25, mirrored) cites 16 TAC 7.45(1) for whom the section covers; it is the unnumbered opening paragraph. Fix in the next patch that touches it.
- [ ] Wave 7 leftovers from the last handoff: §7.45's medical-hold law row (CI-081), notice sequences and minimum days (CI-068), the Spanish-notice duty (CI-088).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Waiting on others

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
| A cut-off follows the rule in force on the day of the cut-off (2026-12-29) | It is a condition for cutting off; a notice's own named day still holds |

## Failed Approaches (Don't Repeat These)

- **-37: judging a notice's named day by the rule of the cut-off's day** (Opus's proposed fix) would void a notice that was good when sent, against Ryan's ruling. Use the rule the notice was sent under.
- **-37: one empty answer for "nobody says" and "the bill and the meters disagree"** let a water meter take a gas cut-off. See PATCH-LESSONS `empty-set-means-two-things`.
- **Pasting terms read by `lawc.load_yaml` into a battery:** it returns numbers and true/false as text, so the pinned rows never match. Convert them.
- **Helpers used before they are created, or created after `SET LOCAL ROLE tally_app`,** fail with "permission denied for schema pg_temp": define them above the first role switch.
- **A check that alters another patch's triggers** must sit in its own savepoint, or the last invariant check fails.
- **A new clause in front of an old one** hides the old one's test (M55): rerun every fault after adding a clause.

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
