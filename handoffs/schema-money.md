Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money": cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-20 (after -33's mirror)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: **-33 (program enrollments) mirrored into tu.sql on 2026-12-20** after six review rounds (all three reviewers ready on round 6). The mirror queue is empty and `ci.sh` PENDING is empty. Nothing of this stream is in review. Next: notices.

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25, -26, -33: done (mirrored).
2. **Notices (wave 5)**: not started. Start with a source inventory, then triage by rule (memory: source inventory first).
3. New rule types (wave 7): per-jurisdiction collections rule data (CI-067, CI-069); the late fee's grace, rate, cap and exempt programs (CI-054); breach-trigger and grace values for payment plans (CI-060); §7.45's medical-hold law row, the 20 days and 5 working days, keyed by owner type (CI-081, -33 R5).

## Waiting on others

- **Kyle:** K-22 (whether a written-off late fee may be charged again or only recovered; -26 R9, AC-63); K-14, K-19, K-17. Kyle said he ruled on batches 3–8 in a GBM file not yet pushed (scenarios' CHANGELOG 2026-12-17). Check GBM `HEAD..origin/main` at start.
- **Counsel:** whether *Memphis Light v. Craft* (1978) reaches a Texas city's customers.
- **Whoever owns `tenant_configuration_history`** (board note 2026-12-19): the app can name its own `seq` on a `manual` or `backfill` row; -33's closing trigger reads the highest seq.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board.
2. Ask Ryan whether to start notices (the next item in his 2026-11-02 order) or something else; then claim a patch number on the board before creating any file.
3. For notices: inventory sources first (GBM invariants in the CI-082–099 block that mention notices, Kyle's rulings, `law/`, the scenarios repo), triage by rule, design, tests first.

## In flight at wrap-up (check first)

Nothing is running. Clone `pre33` is gone (the `--build` replaced the container). The container now holds a fresh `tally` built from tu.sql through -33. Two `crystaldba/postgres-mcp` containers may still run (not this stream's; leave them).

## Not Yet Done

- [ ] Notices (wave 5).
- [ ] **For later money patches** (unchanged): a bill's credit line (K-17); one charge part due later; a split check for a deposit and a bill (SCN-0091 c); a pledge's received day and the credit-netting timing setting; a penalty on the ledger with no bill line (SCN-0092); a credit to the state posts no ledger row (SCN-0088 c); -27 R3's settling record (SCN-0101 b); a posting undone while its payment is pending; NaN amounts and unpinned helpers in -23; the two -23 escheat gaps; `dunning_events`' plan events citing an enrollment event (-33 R4).
- [ ] CI-070's final read at disconnect and the notice-left flag with its content version (may fit notices).
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).

## Key Decisions (this session; DECISION-LOG has Ryan's)

| Decision | Where |
|---|---|
| Ryan 2026-12-17: a breach for new arrears or late payments cites evidence; any user may record it | DECISION-LOG 2026-12-17 |
| Ryan 2026-12-19: a missed installment counts only if due on or after the day the plan was recorded active, and before the breach | DECISION-LOG 2026-12-19 (r4) |
| Ryan 2026-12-19: the core waits for the local due day (the premise's zone) to end before breaching; the schema stays on UTC days | DECISION-LOG 2026-12-19 (r6); AC-69 |
| Ryan 2026-12-20: mirror -33 with one post-verdict header comment fix, no seventh round | DECISION-LOG 2026-12-20 |
| Loading from the old system closes for good once a passed go-live is moved or cleared (`tenant_load_window_closures`; settled by rule) | -33 r4 plan |

## Failed Approaches (Don't Repeat These)

- **Battery fixtures:** ids must be hex (`dg` fails; use `d0`); a sed rename hit the original fixtures (rename by line range); user id `b4` is the platform admin. Aging a tenant's history lets a load-window mutation slip through: keep one tenant un-aged.
- **Timing:** race ER1 and mutation M14 failed once each on timing and passed rerun alone. Rerun alone before suspecting the patch (race lock-wait checks are load-sensitive).
- **Shell:** a background `ci.sh > file` redirect failed once with "no such file"; `touch` the file first. zsh does not split a command held in a variable; race scripts in a heredoc need `< /dev/null`.
- Earlier ones still hold (-26): refusing every ledger row whose named entry is not yet written; counting a write-off by labels and signs; a shared scratch folder for reviewers; read previous stages from events, not the projection.

## Current State

- `tally` carries everything through -30, -26 and -33. tu.sql 59,137 lines, md5 `0ef033ccec733dc6b8f4b9163093a093`. `ci.sh` 56/56 on the build (2026-12-20); PENDING empty.
- Counts after -33: 171 tables, 132 policies, 645 triggers, 712 functions, 866 indexes (DEPLOY-VERIFICATION). Parity **93 of 135** (33 PARTIAL, 8 GAP).
- -33's record: `sql/v5.4.2-33-program-enrollments.sql`, `tests/v5.4.2-33/` (battery 245, races 20, mutations 129), reviews in `tests/v5.4.2-33/review/`, AC-69.
- Roadmap: wave 4 done; dashboard datasets `phases` v27, `parts` v11, `parity` v7.

## Warnings

- Before a mirror or `ci.sh --build`, check that no other stream is mid-run (`pg_stat_activity`, the ci lock).
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- -33 added a trigger on `tenants` (`b_close_tenant_load_window`): a test elsewhere that moves a passed `cutover_date` will now record a closure.
