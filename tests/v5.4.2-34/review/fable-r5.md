# Fable review: v5.4.2-34 r5 (one record of everything sent) — confirmation round

**Date:** 2026-12-22. **Verdict: ready.** No blocking item. Two should-fix items, both wording (neither can lead a caller into a wrong write), and notes.

Worked alone; did not read `opus-r5.md` or `codex-r5.md`.

r5 changes no behaviour, the corrected words now match what the database does in every case I ran, and each new check and mutation is what its label says. What is left:

- **S1.** R16 and AC-66 give the outcomes for a decision that *supersedes* the notice's decision, but their opening sentence also names one that *covers* it, and for that one the first stated outcome ("under its own decision it is refused [A4]") is not what happens. AC-66's "If that decision is blocked" also reads as the notice's own decision; it means the later one.
- **S2.** The new comment in the retry says `x.id = NEW.supersedes_id` is implied by the coverage clause. It is, for every notice the notice rule checked; it is not for a loaded disconnection notice, which can cite a decision that names no location (a late-fee decision). There, only that clause fires.

## What I checked first

- The brief's md5 (`25cf113f720925ffa6e237b25dc898c8`) and all nine frozen md5s match. The live patch, battery and mutation runner have the frozen md5s.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on fresh clones of `tally` (`rv34fable`, `rv34fabler`), TEMP revoked right after creating each: clean; the second apply prints "already applied (communications exists); nothing to do".
- `battery-34-frozen-r5.sql`: 273 PASS, "battery-34: all checks passed"; V5, H4, H5 last.
- `communications-34-frozen-r4.sh` on `rv34fabler`: 36 PASS, exit 0; `--selftest`: "all cases pass".
- All fourteen zero-argument `assert_*_invariants()` pass on the patched clone.
- **Not run:** `ci.sh`, the mutation runner (read only), the ported batteries (unchanged files, unchanged behaviour; run in round 4). I planted eight mutations by hand on my clone, one at a time, restoring the function after each (`pg_get_functiondef` compared equal; the invariant passed afterwards).
- Both clones and my patch copy in the container are dropped. No role changed; `tally` only read; no repo file touched but this report. Two `crystaldba/postgres-mcp` containers were running before I started; not mine, left alone.

"Executed" means I ran it and quote what came back. Probes ran inside the battery's own transaction (the battery up to a chosen line, my statements, ROLLBACK), as `tally_app` under `app.user_id` unless stated.

---

## B: blocking

None.

---

## S: should fix

### S1. R16 and AC-66: the stated outcomes are a successor's; a covering decision behaves differently, and one pronoun points the wrong way. Executed.

Both texts open with "a decision that supersedes or covers its decision" and then state: "Under its own decision it is refused [A4]; under a blocked or unevaluable successor too [A3] …; under an eligible successor it is admitted". For a successor that is exactly right. For a covering decision (the whole location over a meter's notice) the first sentence is not:

```
bill 03 at d2; DN3 is the live whole-location decision; every stamp is the transaction's instant
(the same comparison as R16's: the later decision's stamp <= the notice's sent_at)

a successor E of DN3, eligible:      notice citing DN3   REFUSED 23514 … is superseded by one recorded by … [A4]
                                     notice citing E     ADMITTED
a successor E of DN3, blocked:       notice citing DN3   REFUSED [A4]
                                     notice citing E     REFUSED 23514 … is blocked — only an eligible decision authorizes an act [A3]
a meter's decision PM, then an eligible whole-location successor of DN3 (covers PM):
                                     notice citing PM    ADMITTED
a meter's decision PM, then a blocked whole-location successor of DN3:
                                     notice citing PM    REFUSED 23514 … is eligible, but the live decision … covering it is not … [A10]
                                     notice citing the block   REFUSED [A3]
```

So under a covering decision the notice is refused under its own decision only when the cover is blocked or unevaluable, and by [A10], not [A4]; when the cover is eligible it is admitted under its own decision, correctly (that decision was committed at the mailing; nothing false is cited). The r5 plan's item 1 says this ("an eligible covering decision refuses nothing"); the built text dropped it.

In AC-66, "Under its own decision it is refused. If that decision is blocked or unevaluable, it is refused under it too" reads as the notice's own decision being blocked; it means the later decision.

Neither misleads a caller into a wrong write: the instruction (never cite a decision not committed at the mailing; decide first, then notify) is right and complete. Suggested wording for both places:

> A later decision that **supersedes** the notice's: the notice is refused under its own decision [A4]; under the later one it is refused too if that one is blocked or unevaluable [A3], and admitted if it is eligible, though it was not committed at the mailing. A later decision that **covers** it (the whole location): if blocked or unevaluable the notice is refused [A10] and cannot be recorded; if eligible the notice is admitted under its own decision.

The composition rule is now accurate in both texts (executed: a notice recorded with an earlier instant, then a decision covering it in the same transaction, is admitted; the notice "now" first is 40001 at R3-2d, R4-2a, R5-6a; the decision first, then the notice, is admitted).

### S2. The retry's equivalence comment holds only for a notice the notice rule checked. Executed.

The comment: "`x.id = NEW.supersedes_id` is implied by the coverage clause (-26's C4a …; C3a: a notice decision names its location)". The second premise assumes the notice cites a *notice* decision. The notice rule (N1a) guarantees that only for a notice that is not a load; a loaded disconnection notice may cite any decision of its customer (the foreign key binds utility and customer only), including one that names no location, where the coverage clause's `x.location_id = NEW.location_id` is never true:

```
utility a2 (load window open), as its operator, one transaction:
D1 a late_fee decision for bill 05                                               ADMITTED
D2 a loaded disconnection notice, sent now, citing the late-fee decision         ADMITTED
D3 the late-fee decision's successor                                             REFUSED 40001 … retry … [N1a]

with `x.id = NEW.supersedes_id` replaced by `false` on my clone:
D3                                                                               ADMITTED
```

Nothing of value hangs on that case (the retry there protects no check: a loaded notice is never judged as of its mailing), so the account's conclusion stands: not worth a mutation. But the comment should say what it relies on, or the next reader removes the clause as dead: "implied by the coverage clause for a notice checked by N1a (it cites a notice decision, which names its location); a loaded notice may cite a decision with no location, where only this clause applies and nothing depends on it."

The same probe shows a loaded disconnection notice may cite a late-fee decision at all. That is a load's trusted content (R4-4a checks the step that cites it, live); a note for the loader, not a change.

---

## N: notes

- **N1. No behaviour changed (the brief's question 1). Executed.** With whole-line comments removed, `patch-34-frozen-r4.sql` and `-r5.sql` differ in six lines: four `COMMENT ON FUNCTION` strings (`enforce_notice_template_version`, `project_bill_sending`, `enforce_decision_after_notices`, `enforce_notice_left_setting_forward`) and two pinned md5s. On the clone, `md5(prosrc)` of the two functions whose bodies gained comment lines equals the new pins (`784e0ebc…`, `4b123c4a…`); the other two comments are outside function bodies, so their pins did not move. The manifest script is byte-identical to r4's.

- **N2. The corrected words (question 2).**
  - *R16, AC-66:* right for a successor in all three outcomes, tags included (executed, S1); the cover case is S1.
  - *Retirement (header, T2f comment):* now exact: the start day for a version in effect, every day up to the last sending that cites it (T2e), and an end may come back toward that day. This is what I measured in round 4 (N1).
  - *The version guard's COMMENT:* correct, but it can be read two ways: "closes the bracket at today or earlier, …, and for one not yet in effect at the day before its start". A version starting in five days retires with an end four days ahead, which is not "today or earlier" (from the code; the behaviour was executed in round 4). Putting the two cases apart ("a version in effect: an end no later than today nor than one already set, not before its start; a version not yet in effect: the day before its start") removes the doubt. Take it with S1 or leave it.
  - *`project_bill_sending`, `enforce_notice_left_setting_forward`, `enforce_decision_after_notices`:* each now says what the function does (r3's exact projection with the void exception; past dates only before go-live; supersedes or covers, with R16 named).
  - *R18:* accurate (the owner's `created_at`; executed in round 4). *R19:* accurate (predicted, as in round 4: the load window is read with `now()`). *R20:* the void half is what I ran in round 4 (attempts 0, one sending on record). The second half is stated as a condition; in round 4 I could not make such a bill through -05's own guards, so it can exist only in data that predates them.

- **N3. The new tests and mutations (question 3). Executed, each planted by hand, the frozen battery run to its first failure:**

  | Planted | First failure |
  |---|---|
  | M123 (drop `x.meter_id IS NULL OR`) | `FAIL R5-6a …: accepted` |
  | M114 (drop `NEW.meter_id IS NULL OR`) | `FAIL R4-2a …: accepted` |
  | M124 (drop the door hanger kind) | `FAIL N2c2 a letter at the premises is not a door hanger: accepted` |
  | M125 (drop the door hanger's day) | `FAIL R5-8a …: accepted` |
  | M126 (the read's utility) | `FAIL R5-8b …: accepted` |
  | M127 (the order's meter) | `FAIL N2f the final read is of the order's meter: accepted` |

  Each is caught at its named check and nowhere earlier. M114's new description matches what it removes; M123 is the direction I asked for in round 4 (S1). R5-8b's "accepted" under M126 confirms the conjunct is live for the owner. R5-8a, R5-8b and R5-6a are what their labels say; T2a2/T2a3 and R3-5b's narrowed label are right; M31 still names T2e, now unique.
  - *Labels:* the 273 PASS lines of my run carry 273 distinct labels. The runner's self-test pattern sees 266 of them (the plan says 267): it does not match `pg_temp.refuses_state(`, which labels seven checks (L1c, L1d, E1h, N2j, P1h, P2h, H2). No mutation names one of those seven today and they are unique, so nothing is wrong now; adding `refuses_state` to the pattern closes it.
  - *One stale label, older than r5:* N2c reads "the notice left is a door hanger or hand delivery at the order's premises"; the rule is a door hanger (N2c2 shows a hand-delivered letter is refused).

- **N4. The equivalence accounts (question 4).**
  - *The door hanger's utility:* right. Executed, as the owner under the other utility's user: utility a3's door hanger for its own customer at a1's premises d1: `REFUSED 23514 … location … is not this customer's [L9]`; a loaded one of a2: the same. L9 compares the location's utility with the communication's directly. The account needs one more link to be complete, and it holds: the order's premises are the order's utility's, because a disconnect order cites a decision at its location and -26 refuses a decision at another customer's location (executed as the owner: `REFUSED … is not customer …'s [C3c]`; the order without a decision there: `23503 … not found`). Planting the removal of the tenant conjunct reaches only V5 (the pin), as an equivalent should.
  - *The backfill's first-refusal exemption:* right. `invoices_pdf_sha256_pair_check` is validated (catalogue: `CHECK ((pdf_url IS NULL) = (pdf_sha256 IS NULL))`), so the first leg holds for no bill at all; the second (`sent` with no `sent_at`) cannot hold for a bill with a sending, whose `sent_at` the projection wrote and the fence keeps (read; the void case is not `sent`).
  - *The retry's `x.id = NEW.supersedes_id`:* right for checked notices; S2 for the one case where it is not implied. Planting its removal reaches only V5 in the battery.

- **N5. Nothing else blocks the mirror (question 5).** r5 takes no new lock and changes no guard; rounds 1 to 4's findings stay closed (the battery, races and invariants above). S1 and S2 are comment and contract text: fixing them before the mirror moves one pinned md5 again (R16 is header text and moves none; the retry's comment is inside a function body and moves that function's). If the author prefers not to touch the frozen patch again, both can go in at the next touch of these functions with AC-66 corrected now, since AC-66 is outside the patch.

---

## Round 4's findings, one by one (r5 plan items)

| Item | State | Evidence |
|---|---|---|
| 1. R16 and AC-66's second reason | closed for a successor; the cover case and one pronoun are S1 | probes in S1 |
| 2. Stale comments | closed | N2; the version guard's sentence can be read two ways |
| 3. Retirement's claim | closed | N2 |
| 4. Backfill notes | closed | R20 |
| 5. Equivalence notes; M114's description | closed, with S2 | D1 to D3; M114 planted |
| 6. The retry's second direction | closed | R5-6a; M123 planted |
| 7. Labels | closed | 273 distinct; the pattern misses `refuses_state` (N3) |
| 8. The visit rule's coverage inventory | closed | M124 to M127 planted; the tenant account right (N4) |
| 9. The backfill exemption | closed (equivalent) | N4 |
