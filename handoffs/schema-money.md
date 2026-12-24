Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": -36 (cancelling a bill) reviewed once, round 2 waits on Ryan's answer

**Generated**: 2026-12-24, afternoon
**Branch**: `main`, pushed.
**Status**: **In progress. -35 is mirrored. -36 r1 is reviewed (Opus and Codex "not yet", Fable "ready"); round 2 is not built and waits on one answer from Ryan.** Parity 100 of 135.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two collections patches: -35 (what lateness costs, in) and a second (when service may be cut off). Between them comes -36, a small fix Ryan put first ("fix the bill-cancelling bug first", 2026-12-24).

## The question Ryan has not answered

Does a request for extra time on "this and every later bill" reach a copy sent BEFORE the bill it names, when the cancelled, never-sent bill that copy replaced was dated after it? Put to Ryan 2026-12-24 with this example:

- December 10: a copy goes out, due December 25; it replaces a bill dated December 19 that was cancelled and never sent. December 14: the next bill goes out. December 15: the customer asks, naming the December 14 bill.
- **No (recommended): go by when the copy went out.** Due December 25, as printed, like an ordinary bill sent that day (battery-35 S4n). Ten days less than `tally` gives today.
- **Yes: go by the date on the cancelled bill.** Due January 4, as in `tally` today; an exception to keep, resting on a date the customer never saw.

I first told Ryan I leaned to "yes", then reversed. It moves a due date, so do not settle it by rule.

## Completed (2026-12-24)

- [x] -35 rounds 5 and 6, then mirrored (`e376546`).
- [x] -36 r1 built, tested and frozen (`0408de5`): `sql/v5.4.2-36-void-under-any-plan.sql`, `tests/v5.4.2-36/`.
- [x] All three reviews of r1, Codex's probes run by the author, two trial fixes (`2cce640`).

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. If Ryan has not answered the question above, ask it again (one decision, with the example). Record the answer and its why in `application/DECISION-LOG.md`.
3. Build -36 r2, tests first. **Part 1 (the two guards) stands: do not change it.** Part 2, `due_date_delay_bill_day()`:
   - A second copy counts from its own sending day instead of the first copy's (Opus S1, Fable S2). The bill the request names is not given the new rule (Opus S2, Fable S3). Both are wrong in `tally` too. Fix: where the original never went out, the earliest `first_issued_at` in the chain, on both sides.
   - Start from the trial for Ryan's answer in `tests/v5.4.2-36/r2-trial/`: `same-rule-as-ordinary-bills.sql` (no) or `keep-the-copy-reached.sql` (yes). Each is battery fixtures, the function, then the three cases. Run one on a clone with r1 applied. Expect: 2b due January 21 and 2c due January 12 when run on 2026-12-24 (dates move with the day). For the last case, 2a has no bill day under "no", and one under "yes".
   - Not run by the author on the trials: batteries 35 and 36. Opus ran both on its own version of the fix and they passed.
4. Also in r2:
   - A check and a break for each of the three cases; update the function's comments and COMMENT; refill the fingerprint with `build-invariant.py`.
   - Header: say what the patch takes away (if "no"); the ledger row with no label, refused before under a custom plan too (Fable N1).
   - "Refused with 3 billing runs, not with none" is not generally true: an empty table is refused too once vacuumed or analysed (Opus N2). Correct the header, DECISION-LOG and `sql/PATCH-LESSONS.md` (`permission-depends-on-the-plan`).
   - Battery 23 cancels a bill and is not in `ci.sh`'s generic-plan steps (Opus N3): add it, or say why not (250 s on a loaded machine).
5. Run battery-36, battery-35, `mutations-36.py`, strict apply twice. Then freeze r2 and ask Ryan about the reviews. Ryan approved the reviews of r1 only.
6. Before asking to mirror: one full `ci.sh` run, clean in one go. The only run so far passed 74 of 75.
7. Then the second collections patch, claimed as -37 or later on the board. Inventory: `application/collections-rules-build-2026-12-23/source-inventory.md`, second group (CI-067, 068, 069, 079, 080, 081, 088). Tests first.

## Current State

- **Working:** `tally` holds tu.sql through -35 (65,384 lines, md5 `d54644b1c4a3c12fdf7db259e4b9be28`). `ci.sh`'s `PENDING` holds -36; 75 steps.
- **-36 r1 tests:** battery-36 16 of 16; breaks 10 of 10; 23 plain batteries pass with `plan_cache_mode = force_generic_plan` (Opus repeated this; battery 22's one-second check failed once under load and passed on rerun).
- **Not clean:** the `ci.sh` run of 2026-12-24 failed "races v5.4.2-34". Which leg is not known (the step's output was cut). Three reruns alone: one with three legs inconclusive (with -36), then 36 of 36 without and with it. Load is the likely cause, not proven.
- **Uncommitted changes:** none. No scratch databases left; only `tally` and the suite's `ci_*`.

## Not Yet Done

- [ ] -36 round 2, its reviews, a clean `ci.sh` run and the mirror (above).
- [ ] The second collections patch: when service may be cut off. The notice sequence is never empty (Ryan 2026-12-23: at least one written notice saying how to dispute the bill).
- [ ] `law/dispute/dispute_rules.yaml` (-25, mirrored) cites 16 TAC 7.45(1) for whom the section covers; it is the unnumbered opening paragraph. Fix in the next patch that touches it.
- [ ] Wave 7 leftovers from the last handoff: §7.45's medical-hold law row (CI-081), notice sequences and minimum days (CI-068), the Spanish-notice duty (CI-088).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Waiting on others

- **Ryan:** the question above.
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
| -36, the bill-cancelling fix, goes before the cut-off patch | A small live fault first |

## Failed Approaches (Don't Repeat These)

- **-36 r1's day for a copy of a never-sent bill** used the asked-about bill's own sending day: right for the first copy, wrong for a second one. Use the first sending in the chain.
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
