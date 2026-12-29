# Fable review: v5.4.2-31 r2 (franchise fees, keyed to the city as a place)

**Date:** 2026-12-29. **Reviewer:** Fable, independently (did not read `opus-r2.md`, `codex-r2.md`, `codex-r2.log` or Codex's round-2 probes).

## Verdict: ready

No blocking item. Three should-fix items; none needs a change to the frozen SQL before the mirror. S1 is the one worth Ryan's eye: on a real correction, the citation rule refuses much less than the new tests suggest, because the correction's own invoice date stretches the bill's "days".

## What I ran

All seven frozen md5s match the brief; the working patch, battery, mutation runner and race script are byte-identical to their frozen copies. Clone `rv31fable` from `tally`, TEMP revoked, frozen r2 applied strictly; dropped at the end (confirmed gone), container scratch files removed.

| Reproduced | Result |
|---|---|
| Strict apply, then a second strict apply | clean both times; the standing-invariants notice both times (**executed**) |
| `battery-31-frozen-r2.sql` | 129 PASS, "all checks passed" (**executed**) |
| `franchise-31-frozen-r2.sh rv31fable` | 3 of 3 PASS (**executed**) |
| Mutations, preconditions, `ci.sh`, the dump and restore | not run (the brief forbids the first three); the mutation list read as source, and two mutants of my own run by hand on the clone (S2) |

My probes ran after the battery's own fixtures and checks, inside its transaction, rolled back; as `tally_app`, `tally_core` and the owner.

## Round-1 items

| r1 item | State | By what |
|---|---|---|
| S1 a missing record on the period's first day became a silent zero | **closed** | Ryan 2026-12-29 (DECISION-LOG, with a worked example); contract draft, design section 4 step 3, the table comment and `franchise_fee_as_of()`'s comment now all say the same: outside every city, no fee; nothing recorded or no row, stop; a fee that begins within a period needs a row of `none` before it. I found no sentence left that says otherwise. |
| S2 a failed or testing meter dropped a premise from the report | **closed** | the report counts `active`, `failed`, `testing`; four mutations pin each status (**executed** via G1) |
| S3 a row under a system the utility does not run silenced the report | **closed** in the report; the row itself is still accepted (decided, DECISION-LOG round 2 (3)) | **executed**: a profile closed before the date, or voided, makes every row under it stop answering; a profile that starts later answers only from its start |
| S4 an inverted period raised a bare range error | **closed** | refused by name, 23514 (S18) |
| S5 a bill not found passed everything | **closed**, and for the seven older tables too | **executed** for a fee row (S17) and for `rate_item_versions` (my probe): 23503 both |
| S6 two test claims narrower than they read | **closed** | S15 cites an older table successfully; S14 cites a row whose close the instant knew; F34 and O3b cover the platform admin and PUBLIC |
| N4 a close in flight | **closed** in L4, with one wording point (N2 below) |
| N6 another utility's id looks clean | **closed** by the function comment and the contract ("run it as the utility") |
| N7 the comment naming the old table | **closed** (re-issued; O3c and a mutation). `APPLICATION-CONTRACTS.md` still names it until the mirror, as the draft says. |
| N8 a queued check blocks `ALTER TABLE places` | **closed**: `PATCH-LESSONS.md`, "commit-checks-block-alter" |
| N1, N2, N3, N5, N9 | notes; nothing to close. N5 (a fee on a corrected earlier charge) is now answered by the correction rule. |

## Blocking

None.

## Should fix

### S1. On a real correction the bill's "days" run to the day the correction is written, so K3 and K5 hold only because the fixture back-dates the correction (**executed**)

The rule accepts a row in force on some day from the period's first day to the later of its last day and the invoice date, or on `valid_at`. A correction keeps the old period but is dated when it is written. The battery's corrections of a June 2025 bill are given the invoice date 2025-07-01, the original's. Nothing binds a correction's invoice date to that.

Probe: the battery's correction elected at 2025-05-15 (snapshot 86), with its invoice date set to today, as a correction written today would carry:
- September 2025's row (K3 refuses it): **accepted**;
- August 2025's row: **accepted**;
- Battery City A's row in force from 2026-07-01, for a Battery City B premise: **accepted**.

I then moved the invoice date back to 2025-07-01 and issued the bill: accepted, with all five citations standing. (The second half is L5's stated limit; the first half is not stated anywhere.)

So for a correction the guard refuses only rows that ended before the old period began or were recorded after the instant. That is within what the header promises ("a day of the bill"), and L5 already says the guard does not prove the read, so I do not block. But the brief asks whether the rule should be the elected date alone, and this is the practical answer: the additive rule costs little on an ordinary bill, and on a correction the invoice-date leg makes the elected date nearly irrelevant.

Suggested, in order of preference:
1. For a correction, leave the invoice date out of the window (the period's own days, or `valid_at`). One condition; K3 and K5 then mean what they say whatever the invoice date. The period's days must stay: a "historical" election equals the period end, and the first-day rule then reads the period's first day.
2. Or keep the SQL and say it in L5 and the contract ("on a correction, the days run to the correction's own date"), and give the K fixtures a realistic invoice date so that the checks that still refuse (K6: a row that ended before the period) are the ones claimed.

Either way, if nothing reads a fee row or a levy on the invoice date itself, the leg has no reader on any bill; the design gives no reason for it beyond S12.

### S2. Two conditions of the report's new profile test are pinned by no check (**executed**)

The test that a fee row's system is one the utility runs compares state, service, system kind, voided and dates. Mutations cover the last three. I applied two mutants of my own to the clone and ran the frozen battery on each:
- the profile's state no longer compared to the row's: **129 PASS**;
- the profile's service no longer compared to the row's: **129 PASS**.

(The frozen patch was re-applied afterwards and the battery re-run: 129 PASS.)

The round-2 fixture change is why: T1 now also runs gas in New Mexico and water in Texas, so no row in the battery sits in a state or service the utility lacks. The unmutated code is right (**executed**: with a master-meter system run in New Mexico only, a Texas master-meter row does not answer). Suggested: one row under a system the utility runs in another state only, expected not to answer, and the two mutations. A service mismatch may be unreachable for most kinds (the profile check refuses a master-meter system for water), so one case with a kind valid for two services, or a note that it is belt and braces.

### S3. The contract's correction bullet leaves AC-15's "one pair for every lookup" literally untrue, and does not say what a stop means there (**predicted**, by reading)

The round-2 rule is sound and I found no conflict with Ryan's decisions or AC-31: the elected date picks the rate row and levies; the city is the bill's own day's. Two things to write when the contract enters:
- AC-15 says to resolve the pair once and pass the same pair to every lookup in the run. A correction now reads the premise's city on the bill's period end and the fee row on `valid_at`, and an ordinary bill with `period_start` reads a second day. AC-15 (or the new AC) should name these as the two dated reads that are not the run's `valid_at`.
- A correction at "current" rates, or at a custom date outside the row's life, finds no row whenever the utility's row for that city and type has since been closed, or had not begun. By the standing rule that stops the correction. That is consistent, but it is a different situation from a setup gap (nobody forgot anything), and the setup report cannot show it. One sentence telling the core what the operator is offered (elect another date, or record the missing dates as `none`) would save a question later.

## Notes

**N1. The brief's five drafting calls.**
- *Additive rule:* see S1. Not blocking either way.
- *Settled by rule:* no contradiction found with AC-15 (but S3), AC-31 or AC-47. An ordinary bill, a credit memo and a duplicate cannot carry a `valid_at` other than their period end (**executed**: both refused by the -10 coordinate rule), so the new `valid_at` leg opens nothing for them. A correction's election cannot be changed under its snapshot (**executed**: refused by -10's freeze), so the cited date and the recorded election cannot drift apart. A replay at the original bill's instant with a later elected date refuses a row recorded since and accepts one recorded by then (**executed**).
- *`IF NOT FOUND` for the older tables:* no path that worked before now fails. `invoices`, the snapshots and the references carry one identical tenant policy for every command, so `FOR SHARE` (which also applies the UPDATE policy) hides an invoice only where the snapshot is hidden too; `tally_core` cannot insert a reference at all; no function in `tu.sql` or -33 to -36 inserts one. (**predicted** from the catalogue, **executed** for the grants and policies.)
- *The two removed conditions:* unreachable, as claimed (**executed**). A premise's state cannot change under a live membership, to another state or to NULL; a place row's state, code, kind and start are never edited; a membership outside its place's dates or state is refused; a place is not closed under a membership in force after the close; two municipal-status memberships on one day are refused by the exclusion.
- *The profile test:* a closed or voided profile, and one that starts later, behave as intended (**executed**). With two live systems for one service, a row under the other system silences the report while `franchise_fee_as_of()` for the system that serves the premise returns nothing (**executed**); L3 states this. The change only ever adds lines to the report, so round 2 opened no new silence. One side effect: run for a date before the utility's profile begins, the report lists every city and type as `no_fee_row` although the rows exist; the true gap is the profile. Small.

**N2. L4's last sentence overstates (executed).** "A citation of a row so closed is refused, not misread" holds only when the row's end falls before the bill's days. A row closed to 2026-03-15 by a close the instant knew is not returned on the period's last day, 2026-03-31, yet a March bill cites it without refusal (it is in force on days of the bill). For a close in flight that means: the bill read the row as open on March 31, the citation is accepted, and a later replay reads no row. Suggested wording: "refused when the row's end falls before the bill's days; otherwise accepted, and a replay differs (AC-47)".

**N3. A period-less bill is not a path.** `period_start`, `period_end` and `invoice_date` are NOT NULL on `invoices` (**executed**), so the window is never unbounded once the invoice is found. Period start and end are frozen while a snapshot exists (**executed**); only the invoice date moves, which L5 states.

**N4. Mutations read as source.** The seventeen new ones are caught for the reason named. In particular "a bill not found has no dates" fails S17 by acceptance (the unbounded window admits July's row), and "a period upside down unnamed" fails S18 by SQLSTATE (22000 against 23514). The correction pair (K1, K5) is sound on the fixture; S1 is about the fixture, not the mutations.

**N5. Known limits.** L1 to L5 do not block. L3 now names everything I found in round 1. L4: N2. L5: add the correction's invoice date if S1 is settled by wording.

**N6. Housekeeping, outside the patch.** Two `crystaldba/postgres-mcp` containers were running on the host during this review (the board's leak check); I did not touch them.

## Answers to the brief's questions

1. **Round-1 findings.** All of mine are closed, by the patch, the contract or a stated limit (table above).
2. **Did round 2 break anything or open a path?** No. The `valid_at` leg is reachable only by corrections; the not-found refusal breaks no working path; the report's removed conditions are unreachable and its new one only adds lines.
3. **Tests.** K3 and K5 are narrower than they read (S1); two profile conditions are unpinned (S2).
4. **L1 to L5.** None blocks (N5).
