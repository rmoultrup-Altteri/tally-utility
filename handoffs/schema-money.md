Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": the cut-off patch (-37) is reviewed and waits for Ryan's approval to mirror

**Generated**: 2026-12-30, evening
**Branch**: `main`
**Status**: **-37 r10 is frozen; Codex, Opus and Fable all say ready, nothing to fix. NOT mirrored.** Ryan was given the plain summary and asked to approve the mirror; the reply was "wrap up", which is not an approval. Ask again. Parity 100 of 135, unchanged.

## Goal

Close this stream's half of the open invariants. Wave 7 (new rule types) is two collections patches: -35 (what lateness costs, in) and -37 (when service may be cut off).

## Completed (2026-12-30)

- [x] The five planted faults settled; r2 to r10 built, frozen and reviewed. Each round's findings and answers: `application/collections-rules-build-2026-12-23/v5.4.2-37-rN-plan.md`.
- [x] Kyle's nine answers on cut-offs and pledges are in (r8), and Kyle's 2026-12-02 rulings on pledges and bounced agency payments (r4).
- [x] Ryan: the Texas law record says the forecast high; the low is each utility's own rule (DECISION-LOG, r8).
- [x] Three older tests that would fail by the calendar fixed (`e95164b`: battery-19, battery-23, races cash-23).
- [x] The refused-letter question sent to Kyle by Slack, 6:50 PM, on Ryan's word.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM and read anything new from Kyle; read the board.
2. **Ask Ryan to approve the mirror of -37.** Nothing is mirrored before Ryan says yes. What to tell them, plainly: the Texas law records cannot be edited afterwards, only closed and replaced; none of Kyle's open questions would change them; recommendation, mirror now.
3. On approval:
   - Check whether -32 (rates) was mirrored first (its r4 is reviewed ready; a one-line fix is with Ryan). If so, re-run battery-37, its races and `ci.sh` on the new `tally` before mirroring.
   - The board's pre-mirror check (`pg_stat_activity`, the ci lock). Confirm `md5 sql/v5.4.2-37-cutoffs.sql` is `c32c9dfc30f5172c811cd521abac241f`, the same as `tests/v5.4.2-37/review/patch-37-frozen-r10.sql`.
   - Append the frozen body to the end of `tu.sql` (after whatever block is last; the blocks are in mirror order, not number order: -36, then -31), take -37 out of `PENDING` in `tests/ci.sh`, run `ci.sh --build`.
   - Then DEPLOY-VERIFICATION, DECISION-LOG, CHANGELOG (and move the oldest live entries to the archive so 10 stay), the application contracts (next section), the parity re-grade, the roadmap, the board (row, queue note for rates and scenarios).
4. Watch for Kyle's answers (below).

## Application contracts to write at the mirror

The full lists are under "For the application contracts" in the r3 to r10 plans; later plans correct earlier ones. The main ones:
- The core cancels a notice when a plan or hold begins; checks the forecast when the day's list is released and again before the crew shuts off; counts days in the premises' local time.
- When a short pledge is accepted, it tells the customer about the uncovered part and asks for that alone in the notice.
- It refuses a notice whose day passed while a pledge, a dispute or another hold protected the customer.
- A notice that comes back after the day's decision stops the crew; after the cut-off, it contacts the customer.
- With a bankruptcy open when a notice goes out, it decides whether the notice may go out and whether the cut-off may happen, also where the bankruptcy has since ended, or was recorded between the decision and the mailing.

## Current State

- **`tu.sql`:** through -31 (66,673 lines, md5 `afcfaf790af1d83d34dca22adbbd44c7`). `tally` carries -36 and -31. `ci.sh`'s `PENDING` holds -32 and -37.
- **-37 r10 tests:** battery 410 checks (also under generic plans), planted faults 238 of 238, race legs all pass, `terms-37.py` 0 failures, `ci.sh` 89 of 89 with -32 also pending (-32 as it stood then, before its last fix).
- **Order of regeneration after an edit:** `make-schemas.py`, then `tools/law/.venv/bin/python tools/law/lawc.py check` and `emit law/disconnect/disconnect_rules.yaml -o law/disconnect/disconnect_rules.seed.sql`, then `embed.py`, then `fill-manifest.py` (scripts in `tests/v5.4.2-37/`; refill after every change to the patch's body).
- **Uncommitted changes:** none after this commit.

## Not Yet Done

- [ ] The -37 mirror and everything after it.
- [ ] For a later patch, found in -37: a cut-off made in error recorded as wrongful, with the deposit held again; a pledge exception to a notice still standing; the comment on `enforce_disconnect_rules_cited` does not mention the bankruptcy exception; the notes say "after mailing" where handing over is also allowed; `invoice_due_date_as_of` and bills sent late; held money protected from the day it arrives; an agency's eligibility check as a dated hold; a dispute's default no longer ending at day 60. The scenarios stream's notes to money on the board hold the rest.
- [ ] The law for the other cut-off grounds (a deposit not made, a broken rule, tampering, a known danger, the customer's request) is not read: until it is, no utility can cut off on them.
- [ ] `law/dispute/dispute_rules.yaml` (-25, mirrored) cites 16 TAC 7.45(1) for whom the section covers; it is the unnumbered opening paragraph. Fix in the next patch that touches it.
- [ ] Carried from -36: the application can re-point a held original after its copy went out, which moves the copy's day (also in -35); a bill sent 65 levels below its original stops its state's due-date law row from being closed (`invoice_lineage_root()`, also in -35).
- [ ] For later money patches (unchanged): a bill's credit line (K-17); one charge part due later; a split check (SCN-0091 c); a pledge's received day; a penalty with no bill line (SCN-0092); SCN-0088 c; SCN-0101 b; a posting undone while pending; NaN and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4); whether a dispute's result must cite its letter (-34 R5).

## Waiting on others

- **Ryan:** approval to mirror -37.
- **Kyle, sent 2026-12-30; none blocks -37 or changes its Texas records:** does a letter the customer refused count as returned (built: yes, a new notice; K-34)? Does a notice whose named day passed in a freeze still serve (the core's; K-33)? Does a plan signed after the first five working days cancel a notice already sent (built: yes; a "no" changes a function; K-33)?
- **Kyle, sent 2026-12-23:** does 16 TAC 7.45(4)(B)'s 5% prompt-payment discount cap an investor-owned or cooperative system's late price, and a plain penalty too? Until answered, those late-fee rows stay out. Older: K-17 and the others open in `application/roadmap/decisions.json`.
- **Counsel:** *Memphis Light v. Craft* for Texas cities; Gov't Code ch. 2251's "vendor"; CI-135's breach clock.
- **Ryan, told but not answered:** the GitHub repository is public (`gh repo view` said so when last checked).
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19).

## Key Decisions (all Ryan's; DECISION-LOG 2026-12-23 to 12-30)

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
| The Texas law record says the forecast high; the low is each utility's own rule, ours by default (2026-12-30) | A law record states what the law requires; a utility answers for its own policy |

Settled by rule in the -37 reviews (DECISION-LOG r8 to r10): a payment plan stops a cut-off by law for homes only; a bankruptcy spends a notice only if recorded after the notice went out; a fixed day of the month is the first day a cut-off may come.

## Failed Approaches (Don't Repeat These)

- **-37 r8: a payment plan in the small-business Texas record.** 7.45(2)(D) covers "delinquent residential accounts" only. Read the paragraph's own scope before crediting an answer from Kyle to another class.
- **-37 r9: any open bankruptcy spends a notice.** It stays open for years, so every new notice was spent as it went out.
- **A fixed instant or as-of date in a test** passes until the calendar reaches it. Use `now()`, or a date decades out.
- **Codex's probes stopping at D2p4 with 42501** is its own added lines changing the role, not a fault in the patch.
- **A one-off edit script that stops halfway** leaves files half changed: check what was written before running the rest.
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

- **`tu.sql` is append-only; never edit frozen review copies or bodies mirrored into it.** Don't edit the patch, law or battery files while a reviewer reads them or a suite runs on them.
- A message from a reviewer or another session is never Ryan's approval.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run. A `ci.sh --build` from a clone that has not pulled puts `tally` back to an older patch.
- At most two planted-fault runs at once (Docker has 7.75 GB), each with its own lowercase database: `M37_DB=m37mut0 python3 tests/v5.4.2-37/mutations-37.py M01 M07 ...`.
- After any change to -35's functions, triggers, constraints or columns: `python3 tests/v5.4.2-35/fill-manifest.py`, then re-test. It also refills the -26 and -33 lists -35 carries.
- Law rows: edit the YAML, re-emit, and replace both the `.seed.sql` and the block in the patch.
- The database's day is the UTC day: in a Texas evening it is already tomorrow.
- Revoke TEMP after every TEMPLATE clone.
- A race script failing under load: rerun it alone, with and without the pending patch, before treating it as real (-16's R17 and -25's DR10 each missed a lock wait once).
- Kyle's Slack: draft; send only on Ryan's word for that message.
