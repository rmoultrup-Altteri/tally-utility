Folder: `~/code/tally-utility-rates`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "rates" — tax, gas cost, zones, reads, dated history

**Generated**: 2026-12-29, end of this stream's sixth session
**Branch**: `main`. Run `git pull --ff-only` first.
**Status**: In progress. **v5.4.2-31** (franchise fees) was **mirrored 2026-12-29**. **v5.4.2-32** (Texas cities, transit authorities, districts and combined tax areas, with the published rates): **r2 built 2026-12-30** after all three r1 reviews said not yet (plan and what was built: `application/texas-places-build-2026-12-29/v5.4.2-32-r2-plan.md`; Ryan: "yes, mark Itasca as not known and build round two"). Battery 146, mutations 142 of 142, load rules 16, published-figure checks 11, `ci.sh` 89 of 89 on the third run (two runs before it failed on money's two-session tests, -23, then -26 and -34, on a busy machine; each passes alone). **r2 frozen and reviewed 2026-12-30: all three not yet, one blocking item each** (plan: `v5.4.2-32-r3-plan.md`). **r3 built, frozen and reviewed 2026-12-30: Opus and Fable ready, Codex not yet, one blocking item (a list cannot be withdrawn inside its quarter); r4 built (`v5.4.2-32-r4-plan.md`), frozen and reviewed the same day: all three ready, nothing blocking; one shared one-line should-fix (`v5.4.2-32-r5-plan.md`) is with Ryan, not built** (Ryan: "build round four so a list can be withdrawn"; "once they pass, freeze it and start the three reviews"): battery 193, mutations 164 of 164, load rules 18, `ci.sh` 89 of 89 on the second run (the first failed on a battery -19 check whose date had passed, since mended by money, and once on races -26). r3's figures: (Ryan: the areas' lists end with each quarter; "once the suite passes, freeze it and start the three reviews"): battery 181, mutations 162 of 162, load rules 18, `ci.sh` 89 of 89 on the first run.

## Goal

Close the rates half of the open invariants, beside the money stream (`~/code/tally-utility`). Parity stands at 100 of 135; -31 changed no class (CI-044 stays PARTIAL until a bill line names its fee, which is money's).

## How this stream differs from working alone

- **The board** (`HANDOFF.md`): read it at session start and before every mirror. Edit only this stream's lines.
- **Next free patch number:** -38 (-32 is this stream's, -37 money's). Claim it on the board, commit and push before creating its file.
- **`tests/ci.sh`:** one run at a time across clones (a lock). `PENDING` holds -32 (this stream) and -37 (money). `--build` builds `tally` from **your** clone's tu.sql: pull first, or it puts `tally` back.
- **Before replacing the container,** check with the money session (it clones `tally`).
- **Law runners:** this clone has no `tools/law/.venv`. `ci.sh` finds the main checkout's venv by itself.

## Completed this session

- [x] **-31 built, reviewed three rounds, mirrored.** `application/franchise-build-2026-12-29/` holds the inventory, design, round plans; AC-71 is the contract; DEPLOY-VERIFICATION -31 the record.
- [x] **-32 inventoried, designed, tests first, built** (`application/texas-places-build-2026-12-29/`: `source-inventory.md`, `v5.4.2-32-design.md`, `sources/`). 1,227 cities, 10 transit authorities, 512 districts, 112 combined areas; rates of these, 125 counties and the state as of 2026-10-01; `sales_tax_places_as_of`, `sales_tax_premise_gaps` (r1: `sales_tax_over_limit`), `combined_area_admits`, `combined_area_list_known`; `tax_levy_reference_gaps` leaves out what an area silences and places a premise is known to be outside.
- [x] Results: battery-32 78, load rules 9, published-figure checks 10, `ci.sh` 83 of 83 (run before -37 was pulled in). Over-limit report 13.7 s on 20,000 premises; published-rate report 1.1 s.

## Not Yet Done

1. [ ] **-32, in order, each on Ryan's word:** (done: r1 frozen and reviewed, r2 built, tested, frozen) r4 reviewed, all ready; the one-line fix in `v5.4.2-32-r5-plan.md` on Ryan's word; then the mirror, with the contract in `contract-draft.md`: the core reads `sales_tax_places_as_of`, never the memberships, and stops a bill over the limit.
   - **Ask one reviewer to check the published figures against `sources/` by their own route.** The patch's lists and the battery's expected rows both come from `expected.py`, so the tests prove the load, not the reading of the files.
   - Still to read (a script could not fetch them): Tax Code §321.102, Health & Safety Code §775.0754.
   - Open with the Comptroller or a tax adviser: whether a home in a combined area owes the city's rate or the area's; whether Itasca's area includes Hill County's 0.5% (recorded as not known, bills there stop: Ryan 2026-12-30); whether Shoreacres still levies its 2%.
   - After the mirror: the 2027-01-01 rate changes, from the Comptroller's first-quarter file. **Every quarter from then:** the areas' lists end with their quarter, and bills in every combined area stop until the next file is loaded (Ryan 2026-12-30).
   - The scenarios notes of 2026-11-24 (tax) on the board touch it.
2. [ ] Carried over: the gas-cost billing side; zones and factor tables; read ownership and replacement reads (Kyle batch 2, answer 15); dated history and the meter test fee; the backbilling tariff table (Kyle batch 2, answers 10–14; board notes of 2026-11-02 to 11-05); the meters-and-readings list (board, scenarios → rates 2026-12-29); retiring the `decimal` rate unit; retiring the old customer exempt columns (-30 L4).
3. [ ] Left from -31, none blocking:
   - a credit memo, a copy or a late bill may cite a fee begun by its invoice date (L5); nothing reads a row on the invoice date, so ending every bill's days with its period is a one-line change with checks S12, S13 and K12 turned round (Fable for, Opus and Codex against; Ryan kept it);
   - a report of rates above 2% where §182.025 applies (investor-owned only);
   - with Kyle, in the scenarios' next batch: deposits outside "all billed lines"; a customer exempt from sales tax still pays the franchise fee.
4. [ ] Small items left from -30's reviews, for the next patch that touches the file: two filters of the state's own place row in `premise_places_as_of` have no test; the race selftest does not check the run's exit status; L7 (b)'s wording; the read costs about twice r4's with four places a premise.
5. [ ] Unexplained: `ci.sh` once failed battery -22's R11d on 2026-11-22 (1.34 s against 1 s); every later run passed.

## Failed Approaches (Don't Repeat These)

- **Parsing the combined-area tables by HTML row:** some rows are never closed and were dropped; read the page's text (`sources/combined-areas.py`).
- **Census place codes as a city's key:** they change on a rename; USGS numbers did not.
- **An open-ended Texas rate planted in a test:** it overlaps the loaded one from 2026-10-01; end it there (battery -30).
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
| Combined tax areas go in with the cities (-32) | Leaving them out overcharges in an overlap |
| A bill whose local sales taxes pass the state's 2% stops (-32) | More than the limit means a record is wrong |
| Mirrored with credit memos and late bills left wide | Another round for a gap that changes no charge |

## Current State

**Working:** `tally` holds everything through -36. -32 passes its tests on clones and in `ci.sh`.
**Broken:** none known.
**Uncommitted changes:** none.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board and this file.
2. (Done 2026-12-30: reviews read, probes run, plan written.) Get Ryan's answer on Itasca; record it in the DECISION-LOG.
3. Build round two from the plan, tests first; mutations, `ci.sh`, freeze r2, three reviews.
   - Tests: `DB=<own name>` before `try-32.sh` and `load-rules-32.sh` while another stream runs `ci.sh`, which uses `lr32`.

## Warnings

- **Never edit `sql/v5.4.2-32-texas-places.sql` by hand.** `build-patch-32.py` writes it from `patch-32.template.sql`, `expected.py` and -30's report function.
- The Comptroller's rate locator exposes an access token in its public config file: do not use or store it.
- `preconditions-31.sh` skips itself now; `mutations-31.py`, `try-31.sh`, `mutations-30.sh` and `preconditions-30.sh` clone `tally` and expect it without their patch: they no longer run as written.
- Revoke TEMP after every TEMPLATE clone. At most two mutation runs at once.
- Never edit the frozen review copies or `tu.sql`'s mirrored bodies.
- Run `/verify` (the verification-loop skill) right before a commit that holds code; not for docs or tests.
- A test fixture's county must use an even code 48990–48998, never a real one.
- Before writing or reviewing patch code, read the index at the top of `sql/PATCH-LESSONS.md`.
- Ryan wants plain language with no shorthand codes in what he reads, and one decision per message.
