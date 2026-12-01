Folder: `~/code/tally-utility`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: schema stream "money" — cash, disputes, collections, enrollments, notices

**Generated**: 2026-12-01 (after -26 round 7 was reviewed)
**Branch**: `main`, pushed (this wrap-up's commit).
**Status**: -24 and -25 mirrored. **-26** (collections decisions): **round 7 reviewed, all three ready** (the first time; no blocking item). **r8 planned, not built** (`application/wave3-build-2026-10-18/v5.4.2-26-r8-plan.md`): one battery check and mutation, and R10's wording. Ryan has not yet said "build r8".

## Goal

Close this stream's half of the open invariants, in order (Ryan, 2026-11-02):
1. -23, -27, -24, -25: done (mirrored).
2. **-26** (collections decisions): build r8, freeze, a short diff-only review, then the mirror on Ryan's approval.
3. Enrollments.
4. Notices.
5. New rule types.

## Waiting on others

- **Kyle:** K-14 and K-19 (scenario batches); K-17 (a bill's credit line: which charge it reduces; no netting patch until answered); **K-22** (may a written-off late fee be charged again, or only recovered? `application/kyle-brief-2026-11-28-written-off-late-fee.md`, sent 2026-11-28). -26 builds "only by recovery" until he answers (residual R9). GBM had no new commits at wrap-up.
- **Counsel:** whether *Memphis Light v. Craft* (1978) reaches a Texas city's customers.
- **Ryan:** the go-ahead to build r8; later, the mirror.

## Resume Instructions

1. `git pull --ff-only`; fetch GBM; read the board. Check GBM and Slack for Kyle's K-22 answer.
2. **On Ryan's "build r8":** follow the r8 plan, tests first.
   - Item 1 (Fable r7 S1): a battery check that a take-back under an ordinary charge's ledger row, naming a different ordinary charge, is admitted (outside any late-fee tree); a mutation reducing `IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN` to `IF FOUND THEN`, named at that check. No guard change.
   - Item 2 (Opus r7 S1, Fable and Codex notes): R10's wording only. Such a row skips both the bound and the tree's-own-charge rule (it may name an ordinary charge, either sign); one naming the late-fee charge itself is still refused [A15]. Also reachable: $5 standing with $5 written off, a write-off on a waived charge, a written-off figure with no ceiling ($15 from $5), a stuck fee refusing every later positive row and its bill line. The contract reads "an entry before any row naming it or anything beneath it; history oldest first".
   - Header counts (battery, mutations) and `fill-manifest.py` (comments are pinned).
3. After any body or comment change: `python3 tests/v5.4.2-26/fill-manifest.py`, then battery-26, races, `migration-26.py ci_pre26`, the mutations, battery-21/-22, `ci.sh`, one at a time. Scratch runners are rebuilt each session (see "How a round is frozen").
4. Freeze only on Ryan's go-ahead; review with all three, on the diffs (as -25's r9).
5. If Kyle answers K-22 "it may be charged again": three terms change (R9: the line check, the posting bound, and a row beneath a write-off counting its amount); a recovery after a fresh posting is then refused; its own tests, including a written-off fee billed on a line (its recovery refused while the line stands). Record his answer in GBM (and `wiki-ingestion-pending.md`) and in DECISION-LOG.
6. At -26's mirror: AC-10; contracts for R1, R8 (short decision transactions; the field tool's arrival), **R10 (an entry before any row naming it or beneath it; history oldest first)**, the notice waiting period, the lock order for writers, batch notices, "the core takes a posting back when it waives or voids a posted fee", "the core marks a late-fee charge billed only with its line"; DEPLOY-VERIFICATION's history-load order (oldest first; a loaded late-fee row or restoration needs its gated, standing charge); a board note that -26's invariant pins nine shared helpers (three are -23's ledger walks) and refuses an added trigger on its tables and `dunning_events`; re-grade CI-067, CI-069, CI-070, CI-071, CI-075; move the oldest CHANGELOG entries to the archive.

## In flight at wrap-up (check first)

Nothing is running. The round-7 reviewer agents are idle. Last full results on r7 (frozen `a10dbc5`, live `77fa5aa`): battery-26 420, races 35 (CR1–CR19), self-test 28, migration P0–P7b, mutations 221/221, battery-21 143, battery-22 170, `ci.sh` 56/56.

## How a round is frozen and reviewed

1. After any change to a function body, comment or pinned object, run `fill-manifest.py`, then the tests above. A stale manifest makes the patch refuse to apply, which is the point.
2. Battery: clone `ci_pre26` (not `ci_base`, which has -26), revoke TEMP, strict-apply with `PGOPTIONS="-c search_path= -c check_function_bodies=on"`, run the battery with `ON_ERROR_STOP=1`. Races: `bash tests/v5.4.2-26/races/collections-26.sh <clone>`; `--selftest` needs no database. Everything runs through `docker exec -i tally-pg psql -U tally` (no local psql).
3. Copy the frozen files to `tests/v5.4.2-26/review/*-frozen-rN.*` (patch, battery-26, races, mutations, migration, fill-manifest, battery-21, battery-22); write diffs against the previous round's frozen copies for the files that changed.
4. Write the brief and its `.md5`, the Codex prompt (copy the last one, change the round), and `codex-rN-probes/`. Give Opus and Fable each its own scratch folder (`scratchpad/opus-rN/`, `scratchpad/fable-rN/`). Commit and push, then launch Opus and Fable (general-purpose agents, `model: opus` / `fable`, each writing its own review file) and Codex (`export PATH="$HOME/.nvm/versions/node/v24.15.0/bin:$PATH"; codex exec -s workspace-write -o <final> "$(cat <prompt>)" < /dev/null`). Copy each reviewer's scratch folder into `tests/v5.4.2-26/review/<who>-rN-probes/` when it finishes (the scratchpad is not durable).
5. Read every Codex probe for shell commands before running it. Run each on a fresh clone of `tally` with the frozen patch (one clone per numbered probe); two-session pairs share one clone (A to its `\prompt` through a fifo, then B in the background or to completion, then Enter to A; a pair whose B needs A's printed instant gets it on stdin).

## Not Yet Done

- [ ] -26 r8: build, freeze, short review (above). Then mirror on Ryan's approval.
- [ ] **For later money patches** (unchanged): a bill's credit line (K-17); one charge part due later; a split check for a deposit and a bill (SCN-0091 c); a pledge's received day and the credit-netting timing setting; a penalty on the ledger with no bill line (SCN-0092); a credit to the state posts no ledger row (SCN-0088 c); -27 R3's settling record (SCN-0101 b); a posting undone while its payment is pending; NaN amounts and unpinned helpers in -23 (the ledger at large admits NaN); the two -23 escheat gaps.
- [ ] The late fee's grace, rate, cap and exempt programs still have no data home (CI-054).
- [ ] R-38's supervisor rule on ending a protective enrollment: a later patch on the enrollment table.

## Key Decisions (this session; DECISION-LOG has the older ones)

| Decision | Where |
|---|---|
| -26: what of a late fee is written off is counted by position (minus what is left of each negative write-off not beneath another); a row beneath a negative write-off adds nothing (settled by rule, the reviewers' fix) | r6 plan item 1 |
| -26: after a recovery is taken back, a second recovery is admitted (the fee is written off again; the repost stays refused) | r6 plan "As built" |
| -26: a ledger row listed before the entry it corrects, in one statement, is a written rule, not a refusal (**Ryan 2026-12-01: "go with the written rule"**) | DECISION-LOG 2026-12-01; r7 plan; R10; roadmap R-35 |
| -26: a row in a late-fee tree that names a charge names the tree's own, either sign (settled by rule) | r7 plan item 2 |

## Failed Approaches (Don't Repeat These)

- **Refusing every ledger row whose named entry is not yet written** (-26 r7, Opus r6 S1's suggestion): -26 cannot tell such a row's tree, so it refused shapes -22 admits for every ledger (battery-22 R9c, a recovery listed before its write-off); battery-22 R8 and R9 failed on the message. Don't edit battery-22's fixtures to dodge it.
- **Counting a write-off by its rows' labels and signs** (-26 r5): count by position (`a-row-is-not-its-subtree`).
- **Checking the other route only on a fresh posting or line** (-26 r4); **recognising a late fee by the row's type** (-26 r4); **calling K-22's alternative two terms** (-26 r5); **a mutation of the restoration's own isolation pin** (-26 r5).
- **A shared scratch folder for reviewers** (-26 r6): one reviewer's log overwrote another's.
- Earlier ones still hold: bound the arrival below and read liveness as of it; key a lock on the broad part; pin READ COMMITTED on every guard reading other rows; read previous stages from events, not the projection; refuse steps on void bills only; a race prints FAIL only with damage; the invariant's own check runs last; run probe scripts under bash, not zsh; migration-26.py against `ci_pre26`.

## Current State

- `tally` carries -25. `ci.sh` PENDING: -26 only.
- Counts after -25: 163 tables, 125 policies, 612 triggers, 680 functions (DEPLOY-VERIFICATION). Parity 88 of 135.
- Roadmap: R-35 added (answered); P1's -26 line updated; dashboard datasets phases and decisions refreshed.

## Warnings

- Don't edit a patch or its tests while ci.sh or a mutation run is going. ci.sh drops and rebuilds `ci_pre26`, which the mutation runner and migration test clone from: run them one at a time.
- Revoke TEMP after every TEMPLATE clone. Never edit frozen review copies or bodies mirrored into `tu.sql`.
- Before a mirror or `ci.sh --build`, check that no other stream is mid-run.
- battery-22's 30-second depth check (R10g) failed once under a reviewer's load and passed on rerun: if it fails in `ci.sh`, rerun before suspecting -26.
