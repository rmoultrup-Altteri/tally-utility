# Fable review: v5.4.2-34 r6 (one record of everything sent) — words-only confirmation

**Date:** 2026-12-23 (UTC). **Verdict: ready.** No blocking item, no should-fix item. Three notes, none needing a change before the mirror.

Worked alone; did not read `opus-r6.md` or `codex-r6.md`. Read the three round-5 reports, the r6 plan and the three r5-to-r6 diffs.

r6 changes no behaviour. Every sentence it rewrote now matches what the database does, including the two I asked for in round 5 (the covering decision in R16 and AC-66; the retry comment's loaded-notice case).

## What I checked first

- The brief's md5 (`5b780735386d579bca44fba0d05d6172`, equal to `review-brief-34-r6.md5`) and all nine frozen md5s match the table. The live `sql/v5.4.2-34-communications.sql`, `tests/v5.4.2-34/battery-34.sql` and `mutations-34.py` carry the frozen r6 md5s. `fill-manifest-34-frozen-r6.py` is byte-identical to the r5 copy the brief lists.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on fresh clones of `tally` (`rv34fable`, `rv34fabler`), TEMP revoked right after creating each: clean; the second apply prints "already applied (communications exists); nothing to do". Executed.
- `battery-34-frozen-r6.sql`: 273 PASS, "battery-34: all checks passed"; V5, H4, H5 last. Executed.
- `communications-34-frozen-r4.sh` on `rv34fabler`: 36 PASS, no FAIL or BROKEN, exit 0; `--selftest`: "all cases pass". Executed.
- All fourteen zero-argument `assert_*_invariants()` pass on the patched clone. Executed.
- **Not run:** `ci.sh`, the mutation runner (read only), the ported batteries (unchanged files, unchanged behaviour).
- Both clones and my patch copy in the container are dropped. No role changed; `tally` only read; no repo file touched but this report. Two `crystaldba/postgres-mcp` containers and a database `m34` were present before I started; not mine, left alone.

---

## B: blocking

None.

## S: should fix

None.

---

## The brief's four questions

### 1. No behaviour changed. Executed.

With whole-line comments removed, `patch-34-frozen-r5.sql` and `-r6.sql` differ in three lines: the `COMMENT ON FUNCTION` strings of `enforce_notice_template_version` and `backfill_bill_sendings`, and the pinned md5 of `enforce_decision_after_notices` (`4b123c4a…` to `48945f30…`). The comment-only lines that changed are the header (the r6 line, the r6 paragraph, R16) and the retry's in-body comment. No executable line moved.

On the clone, `md5(prosrc)` of `enforce_decision_after_notices` is `48945f307be4732996734dc2adc30a12`, the new pin, and V5 (the invariant as built, every other pin unchanged from r5) passes, so every other function body is the one reviewed in round 5. Both new COMMENT strings are in the catalogue as written.

### 2. The words are right.

- **R16 (patch header) and AC-66's second reason.** Right in both cases and all outcomes, tags included. This is the wording I asked for in round 5 (S1), and it matches what I measured then (executed in round 5 on r5; the functions are unchanged, as question 1 shows):

  | Later decision | Notice cites | Result |
  |---|---|---|
  | supersedes the notice's decision, eligible | its own decision | refused [A4] |
  | | the later decision | admitted |
  | supersedes, blocked or unevaluable | its own decision | refused [A4] |
  | | the later decision | refused [A3] |
  | only covers (whole location over a meter's), eligible | its own decision | admitted |
  | only covers, blocked or unevaluable | its own decision | refused [A10] |
  | | the cover | refused [A3] |

  "A true citation" is accurate for the eligible cover: the notice's own decision was committed at the mailing. AC-66's pronoun is fixed ("the later decision" throughout). The operator's instruction and the composition rule are unchanged and right.
- **The retry's equivalence comment.** Right. It now says the implication holds for a checked notice, and that a loaded notice may cite a decision naming no location (a late fee's), for whose successor only `x.id = NEW.supersedes_id` retries. That is my round-5 probe exactly (a loaded notice citing a late-fee decision, then that decision's successor: 40001 [N1a]; with the clause replaced by `false`: admitted). "So it stays" is the right conclusion for the next reader.
- **The backfill's COMMENT.** Right. A void bill keeps its columns (attempts 0, one sending on record: executed by me in round 4, by Codex's probe B04 in round 5); the legacy pending bill with a send date and an open delivery-blocking exception stops at -05's gate, which names it (Codex's probe B11, run by the author). It agrees with R20.
- **The version guard's COMMENT.** Right, and the doubt I raised in round 5 is gone. Read against the code: for a version not yet in effect the guard refuses any end other than `effective_start - 1` (`NEW.effective_end <> OLD.effective_start - 1`), so "at exactly the day before its start (an empty bracket, claiming no day)" is exact, and it now reads apart from "today or earlier". It agrees with the guard's own error message.

### 3. The tests.

- **N2c's label.** Now "the notice left is a door hanger at the order's premises"; the check is unchanged and passes under that label (executed). It matches the rule (N2c2 shows a hand-delivered letter is refused).
- **The runner's label scan.** Executed on the frozen battery, with the runner's own pattern run by itself (the runner was not run): 273 labels, 273 distinct, no duplicate. The r5 pattern found 266; the seven `refuses_state` checks are now seen. The battery uses four checking helpers (`ok`, `admits`, `refuses_at`, `refuses_state`) and the pattern names all four; the dropped alternative `refuses` matched no helper. The 273 PASS lines of my battery run carry 273 distinct labels too.
- **Its comment.** Accurate: battery duplicates fail the self-test; the race script's labels are not checked for duplicates, because one race's PASS, FAIL and BROKEN branches repeat its label.

### 4. Nothing else blocks the mirror.

r6 takes no lock, changes no guard and no grant. Rounds 1 to 5's findings stay closed: the battery, the races and the invariants above all pass on the frozen r6.

---

## N: notes

- **N1. AC-66 does not say "so it cannot be recorded" for a blocked cover. Read.** For the superseding case AC-66 says the notice "cannot be recorded" when the later decision is blocked. For the covering case it says only that the notice under its own decision is refused; R16 adds that the cover "cannot itself authorize the notice [A3]", AC-66 does not. The same conclusion holds (refused under its own decision by [A10], under the cover by [A3]: executed in round 5), and the operator's instruction covers it. Add "so it cannot be recorded" at the next touch of AC-66, or leave it; AC-66 is outside the patch, so this moves no md5.
- **N2. The runner's comment says the race labels are "listed". Read.** The code prints their count ("N checks, unique" or "N distinct"), not the labels. "Counted" would be the exact word. No effect on any result.
- **N3. Older dated block comments keep their round's wording. Read.** As Opus noted in round 5, the r2 paragraph above the retirement rule ("no later version claims them") and the r3 notes in two functions are history notes, each followed by the later round's correction; the catalogue comments a reader sees are current. Nothing to change.

---

## Round 5's findings, one by one (r6 plan items)

| Item | State | Evidence |
|---|---|---|
| 1. R16 and AC-66: supersedes told from covers | closed | question 2; AC-66 one phrase short (N1) |
| 2. The backfill's COMMENT | closed | question 2; in the catalogue as written |
| 3. The retry's equivalence comment | closed | question 2; pin moved, V5 passes |
| 4. The version guard's COMMENT | closed | question 2, against the code |
| 5. N2c's label; the label scan; its comment | closed | question 3: 273, unique |
| 6. The door hanger's utility account (not changed) | agreed | the account holds for the app, as in round 5 |
