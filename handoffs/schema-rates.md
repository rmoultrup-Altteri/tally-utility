Folder: `~/code/tally-utility-rates`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "rates" — tax, gas cost, zones, reads, dated history

**Generated**: 2026-12-29, end of this stream's sixth session
**Branch**: `main`. Run `git pull --ff-only` first.
**Status**: Ready for the next patch. **v5.4.2-31** (franchise fees) was **mirrored 2026-12-29**. **-32 (Texas cities and districts, data)** claimed 2026-12-29: source inventory written (`application/texas-places-build-2026-12-29/source-inventory.md`), combined areas are in (Ryan 2026-12-29); a bill whose local taxes pass the state's 2% stops (Ryan 2026-12-29); design draft 2 (`v5.4.2-32-design.md` there) and the tests (`tests/v5.4.2-32/`) are written; the patch is built by `build-patch-32.py` there (never edit the SQL by hand) and passes its battery (78) and load rules (9). Next: mutation tests, freeze, three reviews (ask a reviewer to check the published figures by their own route).

## Goal

Close the rates half of the open invariants, beside the money stream (`~/code/tally-utility`). Parity stands at 100 of 135; -31 changed no class (CI-044 stays PARTIAL until a bill line names its fee, which is money's).

## How this stream differs from working alone

- **The board** (`HANDOFF.md`): read it at session start and before every mirror. Edit only this stream's lines.
- **Next free patch number:** -38 (-32 is claimed by this stream). Claim it on the board, commit and push before creating its file.
- **`tests/ci.sh`:** one run at a time across clones (a lock). `PENDING` is empty. `--build` builds `tally` from **your** clone's tu.sql: pull first, or it puts `tally` back.
- **Before replacing the container,** check with the money session (it clones `tally`).
- **Law runners:** this clone has no `tools/law/.venv`. `ci.sh` finds the main checkout's venv by itself.

## Completed this session

- [x] **-31 built, reviewed three rounds, mirrored.** `application/franchise-build-2026-12-29/` holds the inventory, design, round plans; AC-71 is the contract; DEPLOY-VERIFICATION -31 the record.

## Not Yet Done

1. [ ] **-32: Texas cities and districts as places,** with the Comptroller's rates as reference facts. Its load must follow PATCH-LESSONS `commit-checks-block-alter`: run the queued checks before altering `places`. The scenarios notes of 2026-11-24 (tax) on the board touch it.
2. [ ] Carried over: the gas-cost billing side; zones and factor tables; read ownership and replacement reads (Kyle batch 2, answer 15); dated history and the meter test fee; the backbilling tariff table (Kyle batch 2, answers 10–14; board notes of 2026-11-02 to 11-05); the meters-and-readings list (board, scenarios → rates 2026-12-29); retiring the `decimal` rate unit; retiring the old customer exempt columns (-30 L4).
3. [ ] Left from -31, none blocking:
   - a credit memo, a copy or a late bill may cite a fee begun by its invoice date (L5); nothing reads a row on the invoice date, so ending every bill's days with its period is a one-line change with checks S12, S13 and K12 turned round (Fable for, Opus and Codex against; Ryan kept it);
   - a report of rates above 2% where §182.025 applies (investor-owned only);
   - with Kyle, in the scenarios' next batch: deposits outside "all billed lines"; a customer exempt from sales tax still pays the franchise fee.
4. [ ] Small items left from -30's reviews, for the next patch that touches the file: two filters of the state's own place row in `premise_places_as_of` have no test; the race selftest does not check the run's exit status; L7 (b)'s wording; the read costs about twice r4's with four places a premise.
5. [ ] Unexplained: `ci.sh` once failed battery -22's R11d on 2026-11-22 (1.34 s against 1 s); every later run passed.

## Failed Approaches (Don't Repeat These)

- **A fixture dated as no real record is:** -31's corrections carried the original's invoice date, and a weak check passed two rounds. A correction is dated the day it is written.
- **A citation rule that forgets the date the row was read on:** a correction reads at its elected date (`valid_at`), not on the bill's own days (-31 r1).
- **Comparing a correction's elected date with one period end:** compare with the cancelled bill's and the correction's own (AC-71).
- **An as-of read at `now()` standing in for a plain read:** use `infinity` for "what is committed".
- **Waiting for a run instant's writers, then reading:** the instant itself must be one with no earlier transaction open (AC-47).
- **The same filters written twice:** pick the rows once.
- **A race leg's `FAIL` label as a mutation's catch:** name the damage, the SQLSTATE or the answer.
- **Two new battery checks sharing a premise:** one premise per claim.
- **Tightening one check can move a mutation's first catch:** rerun every mutation after editing the battery.
- **`P="docker exec …"; $P …` in zsh:** no word splitting. Use a function.
- **Shared files (board, DECISION-LOG) edited before a pull:** expect a conflict; keep both sides' lines.
- Carried over: a place-close check at the close itself refuses every succession (check at commit); `ALTER TABLE places` after a close in one transaction; reading after `COMMIT` in a session that did `SET ROLE tally_app` (22P02); a uuid as a rule-template key; non-canonical JSON numbers (`1.0`).

## Key Decisions (Ryan, DECISION-LOG 2026-12-29)

| Decision | Rationale |
|---|---|
| A security deposit is in neither base | It is the customer's money, not a sale |
| No fee row stops the bill, on the period's first day too | A missing city otherwise bills $0 and nobody is told |
| A corrected bill cites only fees of its own period or its elected date | The audit record, not the charge, was open |
| Mirrored with credit memos and late bills left wide | Another round for a gap that changes no charge |

## Current State

**Working:** `tally` holds everything through -36, -31 included. `ci.sh --build` 78/78, nothing pending.
**Broken:** none known.
**Uncommitted changes:** none after the mirror commit.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board and this file.
2. (Done 2026-12-29) -32 claimed.
3. (Done 2026-12-29; next is the design) Inventory the sources for Texas cities and districts before drafting (what -16, -29 and -30 already load, what the Comptroller publishes, what the tax scenarios ask).
   - Expected: conflicts settled by rule; ask Ryan only where money ends up differently.
4. Tests first, then the patch; strict apply twice; then `ci.sh` PENDING once its battery passes alone.

## Warnings

- `preconditions-31.sh` skips itself now; `mutations-31.py`, `try-31.sh`, `mutations-30.sh` and `preconditions-30.sh` clone `tally` and expect it without their patch: they no longer run as written.
- Revoke TEMP after every TEMPLATE clone. At most two mutation runs at once.
- Never edit the frozen review copies or `tu.sql`'s mirrored bodies.
- Run `/verify` (the verification-loop skill) right before a commit that holds code; not for docs or tests.
- A test fixture's county must use an even code 48990–48998, never a real one.
- Before writing or reviewing patch code, read the index at the top of `sql/PATCH-LESSONS.md`.
- Ryan wants plain language with no shorthand codes in what he reads, and one decision per message.
