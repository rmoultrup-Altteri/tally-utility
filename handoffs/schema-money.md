Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money" — cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-16 (after -26's mirror)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: -23, -24, -25, -26, -27 all mirrored. **-26 mirrored 2026-12-16** (Ryan: "mirror it", with K-22 still open). The mirror queue is empty and `ci.sh`'s PENDING list is empty. Next is **enrollments**: nothing designed yet.

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26: done (mirrored).
2. **Enrollments** (next).
3. Notices.
4. New rule types (wave 7: the per-jurisdiction collections rule data that CI-067 and CI-069 still need; the late fee's grace, rate, cap and exempt programs, CI-054).

## Waiting on others

- **Kyle:** **K-22** (may a written-off late fee be charged again, or only recovered? `application/kyle-brief-2026-11-28-written-off-late-fee.md`, sent 2026-11-28). -26 is mirrored with "only by recovery" (R9; AC-63). If he says "charged again": a follow-up patch with the three terms R9 names (the line check and the posting bound stop counting what is written off; a row beneath a write-off counts its amount), its own tests including a written-off fee billed on a line (its recovery refused while the line stands); record his answer in GBM (and `wiki-ingestion-pending.md`) and in DECISION-LOG. Also K-14 and K-19 (scenario batches); K-17 (a bill's credit line: which charge it reduces; no netting patch until answered). GBM had no new commits from Kyle at wrap-up.
- **Counsel:** whether *Memphis Light v. Craft* (1978) reaches a Texas city's customers.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board. Check GBM and Slack for Kyle's K-22 answer.
2. **Enrollments:** start with a source inventory (memory `source-inventory-first-triage-by-rule`): the enrollment CIs in the parity measurement (grep the CI-059–081 block for PARTIAL/GAP rows on programs and enrollments), GBM's rulings, R-38's supervisor rule on ending a protective enrollment (R7 of -26, AC-62), the scenarios stream's enrollment-related scenarios, and what -24/-26 already put on `customer_program_enrollments` (two triggers: -24's and -26's `enrollment_recompute_dnd`). Then a design, then claim the next free patch number on the board (**-31 is rates' franchise fees; check the board for the next free**), tests first.
3. A patch that replaces any of the nine helpers -26's invariant pins (`stamp_log_created_at`, `enforce_append_only`, `enforce_no_hard_delete`, `is_invoice_issued`, `recompute_do_not_disconnect`, `enforce_meter_deployment_history`, `ledger_entry_remaining`, `ledger_tree_ids`, `ledger_tree_root`) must refill -26's manifest in the same patch; an added trigger on `collections_*`, `service_order_field_*` or `dunning_events` is refused by it. Enrollments will likely touch `recompute_do_not_disconnect`.

## In flight at wrap-up (check first)

Nothing is running. Reviewer agents are done. The container was rebuilt by `ci.sh --build` at the mirror; `ci_pre26` no longer exists (and is not rebuilt), so `mutations-26.py` and `migration-26.py` can no longer run against a base without -26.

## Not Yet Done

- [ ] Enrollments (design not started).
- [ ] **For later money patches** (unchanged): a bill's credit line (K-17); one charge part due later; a split check for a deposit and a bill (SCN-0091 c); a pledge's received day and the credit-netting timing setting; a penalty on the ledger with no bill line (SCN-0092); a credit to the state posts no ledger row (SCN-0088 c); -27 R3's settling record (SCN-0101 b); a posting undone while its payment is pending; NaN amounts and unpinned helpers in -23 (the ledger at large admits NaN); the two -23 escheat gaps.
- [ ] CI-070's final read at disconnect and the notice-left flag with its content version (no columns; a later patch, perhaps with notices).
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).
- [ ] R-38's supervisor rule on ending a protective enrollment: the enrollments patch.

## Key Decisions (this session; DECISION-LOG has them)

| Decision | Where |
|---|---|
| **Ryan 2026-12-16: mirror -26 now, with K-22 still open** (R9's default by rule; a follow-up patch if "charged again") | DECISION-LOG 2026-12-16 |
| -26 r9 words only, confirmed by Opus and Codex (precedent -30 r6) (settled by rule) | r9 plan |
| Parity: CI-071, CI-075 PARTIAL → REP+PROT; CI-067, -069, -070 stay PARTIAL, each naming what is left (90 of 135) (settled by rule) | parity update 2026-12-16 |
| AC-61 to AC-68 from -26's residuals and the plans' contract notes; AC-10 updated | APPLICATION-CONTRACTS |

## Failed Approaches (Don't Repeat These)

- **Shell:** zsh does not split a command held in a variable (`X="docker exec …"; $X …` fails): use bash or a script. A race script run inside a `bash <<EOF` heredoc reads the heredoc's remaining lines as its stdin and ends the loop: give it `< /dev/null`. `git pull --rebase --autostash` while a mutation run reads the patch swaps the file back briefly: commit or wait instead.
- **Reading `ci.sh` race failures under load as findings:** at host load averages of 9–12, race suites (-16, -20, -21, -22, -23, -24, -26) fail on "session B was never seen waiting on a lock", a different check each run, with the right outcome. Rerun the suite alone on a fresh `ci_base` clone, or run `ci.sh` when load is about 4 (it then passed 56/56).
- Earlier ones still hold (-26): refusing every ledger row whose named entry is not yet written; counting a write-off by labels and signs; a shared scratch folder for reviewers; read previous stages from events, not the projection; a race prints FAIL only with damage; run probe scripts under bash.

## Current State

- `tally` carries everything through -30 (-31 not yet). `ci.sh` PENDING: empty. `ci.sh --build` 53/53 on the build.
- Counts after -26: 167 tables, 128 policies, 634 triggers, 704 functions (DEPLOY-VERIFICATION). tu.sql 58,223 lines, md5 `e359074c0d85f9ebab715679ba7ad8c6`. Parity **90 of 135**.
- Roadmap: P1's -26 line and parity (90) updated; dashboard datasets parity and phases refreshed.

## Warnings

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run.
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- battery-22's 30-second depth check (R10g) and the race suites' lock-wait checks are load-sensitive: rerun before suspecting a patch.
