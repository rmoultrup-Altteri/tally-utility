Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money" — cash, disputes, collections, enrollments, notices

**Generated**: 2026-11-29, early (after -26 round 5 was reviewed)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: -24 and -25 mirrored. **-26** (collections decisions): rounds 1 to 5 reviewed, all three "not yet" every time; **r6 planned, not built** (`application/wave3-build-2026-10-18/v5.4.2-26-r6-plan.md`). Ryan has not yet said "build r6".

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25: done (mirrored).
2. **-26** (collections decisions): build r6, freeze, review.
3. Enrollments.
4. Notices.
5. New rule types.

## Waiting on others

- **Kyle:** K-14 and K-19 (scenario batches, sent 2026-11-26); K-17 (a bill's credit line: which charge it reduces; no netting patch until answered); **K-22** (may a written-off late fee be charged again, or only recovered? `application/kyle-brief-2026-11-28-written-off-late-fee.md`; sent by Ryan 2026-11-28 by Slack). -26 builds "only by recovery" until he answers.
- **Counsel:** whether *Memphis Light v. Craft* (1978) reaches a Texas city's customers.
- **Ryan:** the go-ahead to build r6.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board. Check GBM and Slack for Kyle's K-22 answer.
2. **On Ryan's "build r6":** follow the r6 plan, tests first. The heart of it (item 1): count what is written off **by position**. What of a charge is written off and not recovered is minus `ledger_entry_remaining()` of each *top-level negative* `write_off` in its postings' trees (a write-off beneath another counts within it, never twice; a positive `write_off`, a credit written off, is not one). A row filed anywhere beneath a negative write-off adds nothing to what the charge holds; any other positive row adds its amount. You need an up-walk helper ("is this entry beneath a negative write-off?", bounded like `ledger_tree_root`). Then items 2–5: a restoring row naming a charge names its tree's charge [A15]; NaN refused with the sign [A1]; the K-22 alternative written up as three terms (not built); tests (a recovery taken back, a positive write-off, a partly taken-back posting written off, two postings, a row beneath a recovery, nested write-offs; a race and mutation on the restoring branch's `FOR SHARE`; the lookup index pinned; a deep positive row) and words (28 self-test cases; -23's cap; "or bills it"; the charge-edit remedy is retry, not taking the fee lock ahead of the close head).
3. After any body change: `python3 tests/v5.4.2-26/fill-manifest.py`, then battery-26, races, `migration-26.py ci_pre26`, the mutations, battery-21/-22, `ci.sh`, one at a time. Scratch runners from this session (`bat.sh`, `races.sh`, `runprobes5.sh`) are not kept: rebuild from "How a round is frozen" below.
4. Freeze only on Ryan's go-ahead; review with all three.
5. If Kyle answers K-22 "it may be charged again": three terms change (the line check, the posting bound, and a row beneath a write-off counting its amount), a recovery after a fresh posting is then refused, and it needs its own tests (Codex r5 probe 08 shows $10 from the two-term version). Record his answer in GBM (and `wiki-ingestion-pending.md`) and in DECISION-LOG.
6. At -26's mirror: AC-10; contracts for R1, R8 (short decision transactions; the field tool's arrival), the notice waiting period, the lock order for writers, batch notices, "the core takes a posting back when it waives or voids a posted fee", "the core marks a late-fee charge billed only with its line"; DEPLOY-VERIFICATION's history-load order (and a loaded late-fee row or restoration needs its gated, standing charge); a board note that -26's invariant pins nine shared helpers (three are -23's ledger walks) and refuses an added trigger on its tables and `dunning_events`; re-grade CI-067, CI-069, CI-070, CI-071, CI-075.

## In flight at wrap-up (check first)

Nothing is running. The round-5 reviewer agents are idle. Last full results on r5 (frozen `ba5bd61`): battery-26 354, races 34 (CR1–CR18b), migration P0–P7b, mutations 207/207, race self-test 28 cases, battery-21 143, battery-22 170, `ci.sh` 56/56.

## How a round is frozen and reviewed

1. After any change to a function body or a pinned object, run `fill-manifest.py`, then the tests above. A stale manifest makes the patch refuse to apply, which is the point.
2. Battery: clone `ci_pre26` (not `ci_base`, which has -26), revoke TEMP, strict-apply with `PGOPTIONS="-c search_path= -c check_function_bodies=on"`, run the battery with `ON_ERROR_STOP=1`. Races: `bash tests/v5.4.2-26/races/collections-26.sh <clone>`; `--selftest` needs no database.
3. Copy the frozen files to `tests/v5.4.2-26/review/*-frozen-rN.*` (patch, battery-26, races, mutations, migration, fill-manifest, battery-21, battery-22); write the diffs against the previous round's frozen copies.
4. Write the brief and its `.md5`, the Codex prompt (by hand), and `codex-rN-probes/`. Commit and push, then launch Opus and Fable (general-purpose agents, `model: opus` / `fable`, each writing its own review file) and Codex (`export PATH="$HOME/.nvm/versions/node/v24.15.0/bin:$PATH"; codex exec -s workspace-write -o <final> "$(cat <prompt>)" < /dev/null`).
5. Read every shell command in a Codex probe before running it. Run each on a fresh clone of `tally` with the frozen patch; two-session pairs share one clone (A to its `\prompt`, then B, then Enter to A through a fifo; a pair whose B needs A's printed instant gets it on stdin).

## Not Yet Done

- [ ] -26 r6: build, freeze, review (above). Then mirror on Ryan's approval.
- [ ] **For later money patches** (unchanged): a bill's credit line (K-17); one charge part due later; a split check for a deposit and a bill (SCN-0091 c); a pledge's received day and the credit-netting timing setting; a penalty on the ledger with no bill line (SCN-0092); a credit to the state posts no ledger row (SCN-0088 c); -27 R3's settling record (SCN-0101 b); a posting undone while its payment is pending; NaN amounts and unpinned helpers in -23 (Fable r5 S1: the ledger at large admits NaN); the two -23 escheat gaps.
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).
- [ ] R-38's supervisor rule on ending a protective enrollment: a later patch on the enrollment table.

## Key Decisions (this session; DECISION-LOG has the older ones)

| Decision | Where |
|---|---|
| -26: a late fee reaches the account by one route, a posting or a bill line (settled by rule; Fable preferred both open) | r4 plan item 3 |
| -26: a closed bill reopens only on a step whose decision names it (settled by rule) | r4 plan item 4 |
| -26: a decision begun before an unseen execution retries 40001; an execution records later blocks (`later_blocks`, settled by rule) | r4 plan item 5, R8 note |
| -26: a written-off late fee is not billed or posted again and returns only by its recovery — default by rule until Kyle answers K-22 (Ryan 2026-11-28: "We have to ask Kyle") | r5 plan "For Ryan"; r6 plan |
| -26: a row naming a late-fee charge is the guard's whatever its own type (the charge, not the label) | r5 plan item 2 |

## Failed Approaches (Don't Repeat These)

- **Counting a write-off by its rows' labels and signs** (-26 r5): a recovery taken back by an adjustment, or a positive write-off, fooled it ($10 or $7 from $5). Count by position (`a-row-is-not-its-subtree`).
- **Checking the other route only on a fresh posting or line** (-26 r4): a restoration is a route.
- **Recognising a late fee by the row's type** (-26 r4): an `adhoc` line or a `charge` ledger row naming the charge passed.
- **Calling K-22's alternative a two-term change** (-26 r5): it is three, with its own tests.
- **A mutation of the restoration's own isolation pin** (-26 r5): -23's pin duplicates it, so no check catches it; dropped.
- Earlier ones still hold: bound the arrival below and read liveness as of it; key a lock on the broad part; pin READ COMMITTED on every guard reading other rows; read previous stages from events, not the projection; refuse steps on void bills only (battery-19 logs one on a draft); a race prints FAIL only with damage; the invariant's own check runs last; run probe scripts under bash, not zsh; migration-26.py against `ci_pre26`.

## Current State

- `tally` carries -25. `ci.sh` PENDING: -26 only.
- Counts after -25: 163 tables, 125 policies, 612 triggers, 680 functions (DEPLOY-VERIFICATION). Parity 88 of 135.
- K-22 added to the roadmap's decision queue; the dashboard's decisions and phases data were refreshed this wrap-up.

## Warnings

- Don't edit a patch or its tests while ci.sh or a mutation run is going. ci.sh drops and rebuilds `ci_pre26`, which the mutation runner and migration test clone from: run them one at a time.
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run.
