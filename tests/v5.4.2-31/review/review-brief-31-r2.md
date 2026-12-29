# Review brief: v5.4.2-31 r2 — franchise fees, keyed to the city as a place

**Date:** 2026-12-29. **Kind:** patch review, round 2. Round 1: Opus and Codex "not yet", Fable "ready".
**Reviewers:** Opus, Fable and Codex, independently. You may read all three round-1 reviews; do not read the other reviewers' round-2 files.
**Stream:** rates (`~/code/tally-utility-rates`). Read the repo at that path.

## Frozen files

Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-31/review/patch-31-frozen-r2.sql` | `50d6a59402a881494ff6b1c9ccabdfc4` |
| `tests/v5.4.2-31/review/battery-31-frozen-r2.sql` | `a69b3e7e1eb608a884bcbf35097a6c08` |
| `tests/v5.4.2-31/review/mutations-31-frozen-r2.py` | `d35294887272710c957744d4679ecb86` |
| `tests/v5.4.2-31/review/preconditions-31-frozen-r2.sh` | `adbc7c11ee8c5134353f8cd921d34fcf` |
| `tests/v5.4.2-31/review/franchise-31-frozen-r2.sh` | `f468cf7ccbdb673e6b8ec69ba50c08a8` |
| `tests/v5.4.2-31/review/older-tests-31-frozen-r2.diff` | `ea9939ed5efbdcb8c66d5388b0368b70` |
| `tests/v5.4.2-31/review/r1-to-r2.diff` | `d286d7a31c98856c238773ab7511658a` |

The `r1-to-r2` diff covers the patch, the battery, the mutation runner and the race and precondition scripts.

## What changed since round 1

The findings and what was done with each: `application/franchise-build-2026-12-29/v5.4.2-31-r2-plan.md` (Outcomes at its end). What the patch does as a whole: the round-1 brief, the design (now r2) and the patch header.

1. **Corrections** (Opus B1, Codex B1; both probes reproduced by the author). A `franchise_fee_tariffs` or `tax_levies` row is also citable when it is in force, as known then, on the snapshot's `valid_at`. The comment on `get_correction_rate_date()` names the new lookups.
2. **The first day** (Opus B2, Fable S1). Ryan, 2026-12-29: nothing recorded for the period's first day stops the bill, as on its last. Contract, design, DECISION-LOG and comments; no SQL rule.
3. **A bill not found** is refused, for every citable table (Codex S1, Fable S5). **An inverted period** is refused by name on the two new tables (Fable S4, Opus N3).
4. **The setup report** counts failed and testing meters as well as active ones, and ignores a fee row for a system the utility has no profile for on the date (Opus S1, Fable S2, S3). Two conditions on the city's place row were removed as unreachable: -16 refuses a membership outside its place's dates or state, and a close under a membership.
5. **Known limits** reworded: L2 (a wrong first day), L3 (what the report does not see), L4 (a close in flight), L5 new (what a citation proves; a draft's invoice date).
6. **Tests:** the reviewers' cases, and 17 new mutations.

## Drafting calls to check in particular

- **The citation rule is additive.** A correction priced at an elected date may still cite a row of the bill's own days. The guard cannot tell which was read (L5). Should it be the elected date alone?
- **Settled by rule, in the contract and DECISION-LOG:** on a correction the elected date picks the row and the levies; the city stays the one of the bill's own day; the first-day rule applies only when the elected date is the period's end. Does any of it contradict AC-15, AC-31, AC-47 or Ryan's decisions?
- **`IF NOT FOUND` now refuses for the seven older tables too.** Any path that worked before and now fails?
- **The two removed conditions:** is a city row not in force, or of another state, truly unreachable in the report?
- **The profile test in the report:** a utility with two systems for one service, a profile closed or voided, one that starts later.

## Results so far (reproduce them)

- **Strict apply, twice:** clean. A dump of the patched clone restores with equal counts of relations, constraints, triggers and functions.
- **`battery-31.sql`:** 129 PASS on `tally` + -31.
- **`races/franchise-31.sh`:** 3 of 3. **`preconditions-31.sh`:** 2 of 2.
- **`mutations-31.py`:** 103 of 103 where named. The first round-2 run caught 100: two misses were fixture gaps (T1 ran one system in one state, so it now also runs gas in New Mexico and water in Texas), and one mutation changed nothing (PUBLIC has no default EXECUTE here) and was replaced.
- **`tests/ci.sh`:** all pass (82 steps), with -36 r5 pending before -31.

## What to answer

1. Is each round-1 finding closed, by the patch, the contract or a stated limit?
2. Did round 2 break anything round 1 had right, or open a path around a rule?
3. The tests: is any claim narrower than its check, or any mutation caught for the wrong reason?
4. Do L1–L5 block?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv31opus`, Fable `rv31fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Right after creating it, revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core`.
3. `docker cp` the frozen patch into the container (as `/tmp/<name>.sql`) and apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f /tmp/<name>.sql
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the scripts. Every database claim must be a probe file in `tests/v5.4.2-31/review/codex-r2-probes/`. Each probe runs as the owner on a fresh clone of `tally` with frozen r2 applied, ends in ROLLBACK, and prints the SQLSTATE and message of each caught error with RAISE NOTICE. The author runs them and appends the output.

**Restrictions (everyone):**
- Do not create, drop or alter any role.
- Do not run `mutations-31.py`, `preconditions-31.sh`, `try-31.sh` or `tests/ci.sh`; they use fixed database names.
- Never modify `tally`, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clone when done.

## Output

Write your full review to `tests/v5.4.2-31/review/<reviewer>-r2.md` (`opus`, `fable` or `codex`): a verdict ("ready" or "not yet"); blocking items (B1…) with the concrete path or repro; should-fix items (S1…); notes (N1…). Mark each claim **executed** or **predicted**. If you cannot write the file, send the review to main as several messages, each under 3 KB. Your final message gives the verdict, the blocking items in one line each, and the file path.
