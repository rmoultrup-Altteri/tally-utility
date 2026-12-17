Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money" — cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-17 (after -33's review round 1)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-33 (program enrollments) built, reviewed round 1: all three "not yet"; the round-2 plan is written, r2 not built.** -33 is in `ci.sh`'s PENDING list and first in the mirror queue (under review, not approved).

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26: done (mirrored).
2. **Enrollments: -33**, in review (round 2 next).
3. Notices.
4. New rule types (wave 7: per-jurisdiction collections rule data for CI-067, CI-069; the late fee's grace, rate, cap and exempt programs, CI-054; §7.45's medical-hold details, -33 R5).

## Waiting on others

- **Ryan (not blocking r2):** two defaults in the r2 plan he may overturn: (item 3) marking a protective enrollment `completed`, a paid-off payment plan included, needs a supervisor and evidence like a cancel; (item 4) history from the old system can no longer be loaded once a utility is past go-live. Told at wrap-up 2026-12-17.
- **Kyle:** K-22 (a written-off late fee charged again or only recovered; -26 R9, AC-63); K-14, K-19, K-17. Kyle says he ruled on batches 3–8 in a GBM file that is not pushed yet (scenarios' CHANGELOG 2026-12-17). GBM had no new commits at wrap-up.
- **Counsel:** whether *Memphis Light v. Craft* (1978) reaches a Texas city's customers.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board.
2. **Build -33 r2** from `application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md` (items 1–12), tests first: the battery and races get a named check for each item, `mutations-33.py` a mutation per new guard (and M34 back if the reordered lock makes it visible). Read PATCH-LESSONS `before-trigger-effects-survive-on-conflict` and `effective-date-of-an-immediate-move` (added this session). Event ids become the trigger's: the battery's `pg_temp.ev`/`act` and the race script name events by id today and must look them up by enrollment instead.
3. Re-run: strict apply twice, battery-33, `races/enrollments-33.sh`, the three ported batteries, `mutations-33.py` (base `tally`, db `m33`), then `tests/ci.sh` (one run at a time; run when load is about 4).
4. Freeze r2 into `tests/v5.4.2-33/review/` (`*-frozen-r2.*`, r1-to-r2 diffs), a brief listing each r1 finding for the reviewers to check, the Codex prompt; launch Opus (`model: opus`), Fable (`model: fable`) and Codex as r1 did (see the r1 brief and `codex-prompt-r1.md`; Codex: `PATH=~/.nvm/versions/node/v24.15.0/bin:$PATH codex exec -s workspace-write -C <repo> -o <final> "<prompt>" < /dev/null`), then run Codex's probes on fresh clones and append the results.

## In flight at wrap-up (check first)

Nothing is running. All three reviewers are done; their clones (`rv33opus`, `rv33fable`) and the probe clone are dropped. Scratch databases b33, r33, m33, cx33 are dropped. Two `crystaldba/postgres-mcp` containers were running all session (not this session's; left alone, Ryan told).

## Not Yet Done

- [ ] -33 r2 (plan above), then review rounds until ready, then Ryan's approval to mirror; at the mirror: DEPLOY-VERIFICATION, parity re-grade (CI-060, -065, -081, -082, -083), AC entries for what the core must do (record lapses from `enrollments_past_end` with a notice, through `tally_app`; retry 40P01/40001), the board's notes to rates and scenarios.
- [ ] **For later money patches** (unchanged): a bill's credit line (K-17); one charge part due later; a split check for a deposit and a bill (SCN-0091 c); a pledge's received day and the credit-netting timing setting; a penalty on the ledger with no bill line (SCN-0092); a credit to the state posts no ledger row (SCN-0088 c); -27 R3's settling record (SCN-0101 b); a posting undone while its payment is pending; NaN amounts and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4).
- [ ] CI-070's final read at disconnect and the notice-left flag with its content version.
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).

## Key Decisions (this session; DECISION-LOG has Ryan's)

| Decision | Where |
|---|---|
| **Ryan 2026-12-16: an end date alone does not end a protection**; a protective enrollment leaves active only by a recorded status change; scope as inventoried; patch -33 | DECISION-LOG 2026-12-16 |
| An activation takes effect on its start date; a calendar lapse after the end date (the last protected day); loads bounded by `tenants.cutover_date` (settled by rule) | design S3b, M2 |
| Renewal: the one-active index becomes a deferrable exclusion constraint of the same name; successor first, then the predecessor superseded, so the flag never flips (settled by rule) | design "Built" |
| r2: every r1 finding settled by rule (R-38 att. 2, CCK-15, R-07); items 3 and 4 reported to Ryan as defaults | r2 plan |

## Failed Approaches (Don't Repeat These)

- **Shell:** zsh does not split a command held in a variable (`X="docker exec …"; $X …` fails): use bash or a script. A race script run inside a `bash <<EOF` heredoc reads the heredoc's remaining lines as its stdin and ends the loop: give it `< /dev/null`. `git pull --rebase --autostash` while a mutation run reads the patch swaps the file back briefly: commit or wait instead.
- **Reading `ci.sh` race failures under load as findings:** at host load averages of 9–12, race suites (-16, -20, -21, -22, -23, -24, -26) fail on "session B was never seen waiting on a lock", a different check each run, with the right outcome. Rerun the suite alone on a fresh `ci_base` clone, or run `ci.sh` when load is about 4 (it then passed 56/56).
- Earlier ones still hold (-26): refusing every ledger row whose named entry is not yet written; counting a write-off by labels and signs; a shared scratch folder for reviewers; read previous stages from events, not the projection; a race prints FAIL only with damage; run probe scripts under bash.

## Current State

- `tally` carries everything through -30 and -26 (the mirrors so far). `ci.sh` PENDING: -33. `ci.sh` 58/58 with -33 r1 pending (2026-12-17).
- -33 files: `sql/v5.4.2-33-program-enrollments.sql`, `tests/v5.4.2-33/` (battery 155 checks, races ER1–ER6, mutations 68/68, fill-manifest), design and plans in `application/enrollments-build-2026-12-16/`, reviews in `tests/v5.4.2-33/review/`.
- Counts after -26: 167 tables, 128 policies, 634 triggers, 704 functions (DEPLOY-VERIFICATION). Parity **90 of 135** (unchanged until -33 mirrors).
- Roadmap: P1's summary and wave parts updated (wave 3 done, wave 4 in progress); dashboard datasets `phases` v26, `parts` v10.

## Warnings

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run.
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- -33 is in `ci.sh` PENDING: another stream's `ci.sh` applies it. If r2 changes how tests plant enrollments, say so in a board note.
- Race suites' lock-wait checks are load-sensitive: rerun alone before suspecting a patch.
