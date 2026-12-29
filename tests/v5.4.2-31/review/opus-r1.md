# Opus review: v5.4.2-31 r1, franchise fees

**Verdict: not yet.** Two blocking items. B1 needs a change to the citation rule and to one function comment, and B2 a change to the draft contract and design; the fee table and its insert check, the check on closing a city, and the lookup held under every probe I ran.

All six frozen md5s match the brief. Work was done on `rv31opus` (a clone of `tally` with frozen r1 applied strictly, twice, clean), now dropped. "Executed" means run there; "predicted" means read from source.

## Blocking

### B1. A correction priced at an elected date cannot cite the fee row it used, and can cite one it did not
*Patch lines: the citation branch of `validate_snapshot_reference()`, which tests the bill's period to its invoice date. **Executed**, on the real correction path.*

A correction is priced at the date the operator elected: `get_correction_rate_date()`, enforced on the snapshot's `valid_at` (AC-31). AC-15 says one pair of coordinates goes to every lookup in the run, and names `franchise_fee_as_of`. The resolver's own comment says to pass the date to "all ... franchise_fee_rules queries". The new citation rule never reads `valid_at`.

Repro: battery-10 through its F15b (a June 2025 bill issued, voided, corrected; custom election 2025-09-15; the snapshot accepted at that date), plus two fee rows, one to 2025-09-01 and one from it:

```
franchise_fee_as_of(... 2025-09-15, now())  -> row 2 (from 2025-09-01)
cite row 2 (the one read)      -> 23514 "not in force on any day of the bill, 2025-06-01 to 2025-07-01"
cite row 1 (never read)        -> accepted
```

The same rule applies to `tax_levies` (predicted; same branch). A "current" election is refused in the same way when the row in force today starts after the correction's invoice date (predicted).

The draft contract does not settle it: it says the period's last day, with no word on corrections, against AC-15 and AC-31. So the core is told two dates, and the guard admits only one.

**Decide which date a correction's franchise fee and levies follow, then make all of these agree:** the citation rule, the draft contract, AC-15, and the comment on `get_correction_rate_date()`, which still names the dropped table (executed: it is the one stale function comment left). If they follow the election, the smallest fix I see is to accept a row also when it is in force on the snapshot's `valid_at` (not tested). An ordinary bill's `valid_at` is its `period_end`, so nothing changes there. If they do not, say so in the contract. The battery has no correction case; add one either way.

### B2. The contract turns a missing row on the first day into a silent "no fee"
*`contract-draft.md`, "the first day"; design section 4 step 3. **Executed** for the lookup results; the bill's outcome is **predicted** from the contract.*

For a row that says `period_start`: "No city or no row there: no fee." Ryan's 2026-12-29 decision is that a city with no row stops the bill, never a zero, and that a premise with nothing recorded about a city stops too. The contract's exception brings back the silent zero for exactly those two cases.

Repro: small commercial in city A, one row ending 2026-03-01, its successor entered from 2026-03-10 (a ten-day slip), both `period_start`. For the March bill, the lookup returns one row on March 31 and none on March 1. The contract says no fee for the month; nobody is told.

**Fix:** on the first day, tell the cases apart. Recorded outside every city: no fee. In a city with no row, or nothing recorded: stop the bill. A fee that really began mid-period then needs a row stating `none` before it, which is how the design already states "nothing charged"; if that burden is unwanted, it is a question for Ryan, not a drafting choice.

## Should fix

**S1. The setup report is silent about premises whose meter is `failed` or `testing`. Executed.** It counts `m.status = 'active'` only. With the meters of three premises in city A set to `failed` or `testing`, their two gaps (commercial; small commercial, two premises) vanished from the report. `meters.status` describes `failed` as "mechanically dead, awaiting replacement": the premise is still served and would be billed on an estimate (predicted), and that bill stops. L3 does not say this, and the contract makes "returns no row" the go-live test. Count every status but `removed` (and decide on `inactive`), or state it in L3 and the contract.

**S2. The report is also silent about a service with no meter. Predicted.** Sewer, trash and stormwater may be billed with no meter row, and `all_billed_lines` fee rows are allowed for them. Same remedy: cover them or say so.

**S3. L2 costs more here than its wording suggests. Executed.** With `period_start`, a row's first day is the day that decides a whole bill. A government row entered at 20 percent from 2026-01-01 can close no earlier than January 2; the right row can then start only on January 2 (from January 1: 23P01). For a January 1 to 31 bill, the last day's row says `period_start`, and January 1 answers 20 percent. No later entry repairs it, and calendar-month billing makes this the ordinary case. I would not hold the patch for a rule every template table shares, but L2 should say it, and the contract should say what the core does (hold the bill). The usual remedy, a void on the template, is its own patch.

**S4. An invoice date can move after a citation is accepted. Executed.** A row in force from 2026-04-02 was cited on a bill dated April 2; the invoice date was then changed to March 31, and the citation stayed, in force on no day of the bill. The period is frozen under a snapshot; the invoice date is not. Either re-check when the date changes, or state that the date test holds only when the citation is written.

**S5. Three behaviours can be broken with battery-31 still passing. Executed** (each broken in the clone, the battery run to its end, exit 0, then restored):
- the insert check refusing a platform admin who writes another utility's row (I ran the unbroken path: admitted, and the row's own utility's rate items are the ones checked);
- the report ignoring whether the city's place row is in force on the date;
- the report no longer trimming and upper-casing the premise's state.

"86 of 86" is true of the mutations written; these are not among them. The first deserves a check. For the second, -16 may make the state unreachable; if so, say so.

## Notes

- **N1. The citation check does not compare city, customer type or service. Executed:** a wholesale row of city B was accepted on a residential bill in city A. L1 covers it in spirit, but the contract says only that the *day* is unchecked. Say that none of these is checked.
- **N2. A deadlock is possible between a fee load and a place load. Executed:** one transaction adding fee rows for cities X then Y, another closing Y then X, gives 40P01 in one of them. No damage. It is the existing "retry 40P01" rule; the contract should list it beside 40001.
- **N3. An invoice whose `period_start` is after both its `period_end` and its invoice date** would give a raw 22000 from `daterange()`, not a named refusal (predicted). `invoices` has no check on the order of its period.
- **N4.** AC-14, AC-15 and AC-19 still name `franchise_fee_rules`; the draft already schedules those edits.

## The brief's questions

1. **Do the rules hold?** On the table, yes. Tried: another utility, a platform admin acting as `tally_app`, no user set, `tally_core` reads, another utility's rate item, a second apply. No way around found. A caller with an empty `app.user_id` gets 22P02 from the existing helper, not an answer.
2. **As known at an instant?** The lookup and the citation both use `end_as_known` and `created_at`, and agree with each other. The fault is in the valid date (B1), not the recorded instant. An invoice the caller cannot see is not a reachable hole that I found: the snapshot is read first under the same tenant policy, and both period columns are NOT NULL.
3. **Anything earlier broken?** The seven older tables' branch is unchanged apart from the list and message text (diffed against `tally`). On the clone, batteries 10 (58), 16 (97), 20 (80), 30 as amended (127) and 31 (111) all pass. The battery-30 change is sound: it runs the queued checks rather than skipping them.
4. **The tests?** See S5, and the missing correction case in B1. The race script passes 3 of 3 and its selftest passes.
5. **The contract?** B1 and B2 contradict existing contracts and Ryan's decision; N1 and N2 are omissions.
6. **Do L1 to L4 block?** No. L2 and L3 need fuller wording (S1, S2, S3).

**Not reproduced:** the dump and restore comparison (I took a schema dump, did not restore it), the mutation run, the preconditions script and `ci.sh` (the last three are barred by the brief).
