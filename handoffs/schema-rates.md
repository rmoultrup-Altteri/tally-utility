Folder: `~/code/tally-utility-rates`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "rates" — tax, gas cost, zones, reads, dated history

**Generated**: 2026-12-30, end of this stream's seventh session
**Branch**: `main`. Run `git pull --ff-only` first.
**Status**: In progress, waiting on one answer from Ryan. **v5.4.2-32** (Texas cities, transit authorities, special districts and combined tax areas, with the published rates) is at **round 4, frozen, all three reviewers ready, nothing blocking, not mirrored**. A one-line fix all three asked for is planned, not built.

## Goal

Close the rates half of the open invariants, beside the money stream (`~/code/tally-utility`). Parity stands at 100 of 135.

## The question that is open with Ryan

Make the one-line fix and have the reviewers check just the changed lines (recommended), or mirror r4 as it is? Asked 2026-12-30; he wrapped up without answering. **Neither the fix nor the mirror is approved.**
The fix: a list recorded as known until an impossible date (February 30) can keep raising an error after it is closed and replaced, and stops both reports for the whole utility. Never a wrong bill; no such date is loaded. Plan: `application/texas-places-build-2026-12-29/v5.4.2-32-r5-plan.md`.

## Completed this session

- [x] **-32 r1 reviewed (three not yet), r2 built and reviewed (three not yet), r3 built and reviewed (Opus and Fable ready, Codex not yet), r4 built and reviewed (all ready).** Plans `v5.4.2-32-r2-plan.md` to `-r5-plan.md`; reviews, frozen copies, Codex's probes and their output in `tests/v5.4.2-32/review/`.
- [x] **r4 figures** (md5 `503d03fca27875c0e364b67c3bd1213e`): battery 193 (also generic plans), mutations 164 of 164, load rules 18, published-figure checks 11, `ci.sh` 89 of 89 beside -37 r9 (second run). The first run failed on battery -19 (a check whose date had passed; money mended it in `e95164b`) and on races -26 (CR12, "never seen waiting on a lock"; passed in the second run, unchanged).
- [x] The lists were checked against `sources/` by a reviewer's own route (r1), and the embedded data is unchanged since r3 (Codex r4).

## Not Yet Done

1. [ ] **-32, on Ryan's word:** round 5 from its plan (fix, two battery checks, one mutation, header and contract words), all tests, `ci.sh`, freeze, a narrow confirming review; then, **on his separate word**, the mirror with `contract-draft.md` as the next contract number (AC-72 when last checked).
2. [ ] **The 2027 first-quarter file, right after the mirror.** The lists are good only before 2027-01-01. From that day every bill in a combined area stops until the Comptroller's first-quarter file is loaded, and again each quarter (Ryan 2026-12-30). In one transaction: close each word at the day it names, load the new list, add the new word naming 2027-04-01, and compare each word with the quarter's end.
3. [ ] Open with the Comptroller or a tax adviser: whether a home in a combined area owes the city's rate or the area's; whether Itasca's area includes Hill County's 0.5% (recorded as not known, its bills stop); whether Shoreacres still levies its 2%. Still to read: Tax Code §321.102, Health & Safety Code §775.0754.
4. [ ] Carried over: the gas-cost billing side; zones and factor tables; read ownership and replacement reads (Kyle batch 2, answer 15); dated history and the meter test fee; the backbilling tariff table (Kyle batch 2, answers 10–14; board notes of 2026-11-02 to 11-05); the tax notes of 2026-11-24 and the meters-and-readings list of 2026-12-29 (board, scenarios → rates); retiring the `decimal` rate unit; retiring the old customer exempt columns (-30 L4).
5. [ ] Left from -31, none blocking: a credit memo, a copy or a late bill may cite a fee begun by its invoice date (L5; Ryan kept it); a report of rates above 2% where §182.025 applies (investor-owned only); for Kyle's next batch: deposits outside "all billed lines", and a tax-exempt customer still pays the franchise fee.
6. [ ] Small items from -30's reviews, for the next patch that touches the file: two filters of the state's own place row in `premise_places_as_of` have no test; the race selftest does not check the run's exit status; L7 (b)'s wording; the read costs about twice r4's with four places a premise.
7. [ ] Unexplained: `ci.sh` once failed battery -22's R11d on 2026-11-22 (1.34 s against 1 s); every later run passed.

## Failed Approaches (Don't Repeat These)

- **A fact born with its end date** (r3): a fact is closed once, so it can never be closed sooner and a wrong list could not be withdrawn. Name the date in the value and leave the fact open (r4).
- **A cast guarded only by a pattern** (r4): `2027-02-30` has the form and still raises; and the planner may run it before the row's own dates are checked. Test the value with `pg_input_is_valid` inside the same CASE.
- **A test with a fixed "future" instant:** it fails once the day passes (battery -19). Use `now()` or `infinity`.
- **Building the patch in a script that is not executable, then committing:** the first r3 commit lacked its frozen files. Check `git status` for them before the commit.
- **Mutation runs started without looking:** at most two at once across streams; check for `m*mut*` databases first.
- **Parsing the combined-area tables by HTML row:** unclosed rows are dropped; read the page's text (`sources/combined-areas.py`).
- **Census place codes as a city's key:** they change on a rename; USGS numbers did not.
- **An open-ended Texas rate planted in a test:** it overlaps the loaded one from 2026-10-01; end it there (battery -30).
- **A fixture dated as no real record is** (-31): a correction is dated the day it is written.
- **A citation rule that forgets the date the row was read on:** a correction reads at its elected date (`valid_at`); compare with the cancelled bill's period and its own (AC-71).
- **An as-of read at `now()` standing in for a plain read:** use `infinity` for "what is committed".
- **Waiting for a run instant's writers, then reading:** the instant itself must be one with no earlier transaction open (AC-47).
- **A race leg's `FAIL` label as a mutation's catch:** name the damage, the SQLSTATE or the answer.
- **Two new battery checks sharing a premise:** one premise per claim. **Tightening one check** can move a mutation's first catch: rerun every mutation after editing the battery.
- **`P="docker exec …"; $P …` in zsh:** no word splitting. Use a function.
- **Shared files (board, DECISION-LOG) edited before a pull:** expect a conflict; keep both sides' lines.
- Carried over: a place-close check at the close itself refuses every succession (check at commit); `ALTER TABLE places` after a close in one transaction; reading after `COMMIT` in a session that did `SET ROLE tally_app` (22P02); a uuid as a rule-template key; non-canonical JSON numbers (`1.0`).

## Key Decisions (Ryan, DECISION-LOG 2026-12-29 and 12-30)

| Decision | Rationale |
|---|---|
| Combined tax areas go in with the cities | Leaving them out overcharges in an overlap |
| A bill whose local sales taxes pass the state's limit stops | More than the limit means a record is wrong |
| Itasca's area is recorded as not known; its bills stop | The state's two lists disagree |
| The areas' lists end with each quarter | An old list would go on billing with both reports clean |
| A list can be withdrawn inside its quarter | What is not known is never billed on |

## Current State

**Working:** `tally` holds everything through -36. -32 r4 passes its tests on clones and in `ci.sh`.
**Broken:** none known, but see the impossible-date weakness above.
**Uncommitted changes:** none. No runs, reviewers or scratch databases left by this stream.

## Code Context

```sql
combined_area_list_known(p_area uuid, p_on date, p_recorded_at timestamptz) -- r5 changes only this body
sales_tax_places_as_of(premise, on, recorded_at)  -- what the core reads; P0002 when an area's list is not known
sales_tax_premise_gaps(tenant, on); tax_levy_reference_gaps(tenant, on)     -- the two reports
-- fact kind sales_tax_also_charged_known_before: text '2027-01-01', the first day the list is NOT good for
```

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board and this file; ask Ryan the open question if he has not answered it.
2. **If "fix it":** tests first (`battery-32.sql`, beside K13b), then edit `patch-32.template.sql` and run `python3 application/texas-places-build-2026-12-29/build-patch-32.py`.
   - `DB=<own name> tests/v5.4.2-32/try-32.sh`: expect 1,861 places and 6,844 facts, then 0 and 0; the battery all PASS.
   - Then `load-rules-32.sh`, `digests-32.sh`, `mutations-32.py`, `tests/ci.sh` (one at a time; it waits for the lock), copy `make-freeze-r4.sh` to r5, freeze, review.
3. **If "add it as it is":** follow the board's pre-mirror check; ask the money session before replacing the container. -37 r10 is also reviewed ready and waiting for Ryan: agree which goes first, and run the second one's tests over the first.

## How this stream differs from working alone

- **The board** (`HANDOFF.md`): read it at session start and before every mirror. Edit only this stream's lines. Claim a patch number there (check it for the next free one), commit and push before creating the file.
- **`tests/ci.sh`:** one run at a time across clones (a lock). `PENDING` holds -32 and -37. `--build` builds `tally` from **your** clone's tu.sql: pull first, or it puts `tally` back.
- **Law runners:** this clone has no `tools/law/.venv`. `ci.sh` finds the main checkout's venv by itself.

## Warnings

- **Never edit `sql/v5.4.2-32-texas-places.sql` by hand.** `build-patch-32.py` writes it from `patch-32.template.sql`, `expected.py` and -30's report function.
- The Comptroller's rate locator exposes an access token in its public config file: do not use or store it.
- `mutations-31.py`, `try-31.sh`, `mutations-30.sh` and `preconditions-30.sh` clone `tally` and expect it without their patch: they no longer run as written.
- Revoke TEMP after every TEMPLATE clone (PUBLIC, tally_app, tally_core).
- Never edit the frozen review copies or `tu.sql`'s mirrored bodies.
- Run `/verify` right before a commit that holds code; not for docs or tests.
- A test fixture's county must use an even code 48990–48998, never a real one.
- Before writing or reviewing patch code, read the index at the top of `sql/PATCH-LESSONS.md`.
- Ryan wants plain language with no shorthand codes in what he reads, and one decision per message.
