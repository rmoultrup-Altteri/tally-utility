# v5.4.2-34 r6: Opus review (words-only confirmation)

**Date:** 2026-12-23. **Verdict: ready** (0 B, 0 S, 3 N).

r6 changes no behaviour. Every wording item from my round 5 (S1, S2, N4) and the others' that I checked (Fable S1, S2, N2, N3; Codex S1, S2, S3) is in, and the new words say what the database does.

## How this was checked

- **Hashes (executed).** The brief's md5 `5b780735386d579bca44fba0d05d6172` matches `review-brief-34-r6.md5`. All nine frozen md5s match the table. The live `sql/v5.4.2-34-communications.sql`, `tests/v5.4.2-34/battery-34.sql` and `mutations-34.py` have the frozen md5s. `fill-manifest-34-frozen-r6.py` is byte-identical to the r5 copy the brief names.
- **Clone (executed).** I created `rv34opus` with `TEMPLATE tally` and revoked TEMP from PUBLIC, tally_app and tally_core right after creating it. Frozen r6 was applied strictly, as the brief shows. Afterwards the clone and my patch copy in the container were dropped. I made no race clone, because the race script is unchanged since r4.
- **Restrictions kept.** No role was touched. `ci.sh` and the mutation runner were not run. No repo file was changed except this report. Two `crystaldba/postgres-mcp` containers were running; they are not mine and I left them alone.
- **Reproduced (executed):**
  - Strict apply, twice: the first run is clean (rc 0). The second prints `v5.4.2-34: already applied (communications exists); nothing to do`.
  - battery-34 frozen r6: 273 PASS, then `battery-34: all checks passed`. V5, H4 and H5 run last, and the 273 PASS labels are distinct.
  - On the clone, `md5(prosrc)` of `enforce_decision_after_notices` is `48945f307be4732996734dc2adc30a12`, which is the new pin. Both changed catalogue comments carry the r6 text.

## The brief's four questions

### 1. No behaviour changed (executed)

I diffed r5 and r6 with whole-line comments removed. Exactly three lines differ:
- the `COMMENT ON` string of `enforce_notice_template_version`;
- the `COMMENT ON` string of `backfill_bill_sendings`;
- the pinned md5 of `enforce_decision_after_notices`, whose body gained comment lines only. The pin matches the applied body.

No executable line changed. The battery diff changes one label (N2c). The runner diff changes one regex and one comment.

### 2. The words

- **R16 and AC-66's second reason are right (read; the outcomes were executed in r5, and r5 and r6 behave the same, per question 1).**
  - The superseding branch: refused under its own decision [A4]. Under the later decision, refused when that one is blocked or unevaluable [A3], and admitted when it is eligible. My r5 Q11 and Q12 showed these.
  - The covering branch: admitted under its own decision when the cover is eligible (r5 Q9). Refused [A10] when the cover is blocked or unevaluable (r5 Q10).
  - The parenthetical "a whole-location decision over a meter's notice" is the only covering case that is not also a supersession. A same-meter decision for the same subject is a successor, which -26's C4a enforces. So the example names the case exactly.
  - AC-66's "that decision" is now "the later decision", so the pronoun Fable flagged is gone. See N1 for one sentence AC-66 leaves out.
- **The retry's equivalence comment is right (read).**
  - For a checked notice, the comment says `x.id = NEW.supersedes_id` is implied by the coverage clause. My r5 N2 showed that.
  - For a loaded notice that cites a decision naming no location (a late fee's), the coverage clause's `x.location_id = NEW.location_id` compares NULL and is never true. Only the first clause fires, so "it stays" is the right conclusion. This is Fable's r5 executed case.
- **The backfill's COMMENT is right (read).**
  - It now names both edges. A void bill keeps its columns: `project_bill_sending` returns early for a void bill, which I executed in r4 as B5b. A pending bill with a send date and an open delivery-blocking exception stops the patch at -05's gate, which names the bill; Codex's r5 B11 ran this.
  - It matches R20.
- **The version guard's COMMENT is right (read).** "and, for one not yet in effect, at exactly the day before its start (an empty bracket, claiming no day)" now sets the second case apart from "today or earlier". See N2.

### 3. The tests (executed)

- **N2c's label** now says "a door hanger at the order's premises". That matches N2c2, which shows a hand-delivered letter is refused.
- **The runner's label scan.** The pattern `ok|admits|refuses_at|refuses_state` finds 273 labels in the frozen battery, all distinct (counted by running the same regex in Python). Dropping the old bare `refuses` alternative loses nothing, because the battery defines no `pg_temp.refuses(` and has no call to it (grep count 0). The defined helpers are `refuses_at`, `refuses_state`, `ok` and `admits`.
- **The scan's comment.** It now says race labels are listed, not checked. That matches the code: a duplicate counts as a failure only for the `.sql` file.

### 4. Anything else blocking the mirror

Nothing.

## N: notes

- **N1. AC-66's covering branch leaves out what R16 says about the cover itself (read).**
  - R16 says a blocked or unevaluable cover "cannot itself authorize the notice [A3]". AC-66 stops at "refused when the cover is blocked or unevaluable". So it does not say, for that case, that the notice cannot be recorded under either decision. The superseding branch does say this.
  - No caller is misled into a wrong write: the database refuses a citation of a blocked decision [A3], and the operator's rule ("never cite a decision that was not committed at the mailing") covers both branches.
  - Optional, at the mirror or later: add ", and a blocked cover cannot itself authorize it, so it cannot be recorded".
- **N2. The version guard's COMMENT still opens with "today or earlier" for both cases (read).** "at exactly" makes the second case unambiguous, so a careful reader gets it right. Fable's r5 split into two clauses would read more easily, but no change is needed.
- **N3. The plan's item 6 (the door hanger's utility account) is recorded as the account's scope (read).** This matches my r5 N1: under row security the app cannot reach the gap. No change needed.
