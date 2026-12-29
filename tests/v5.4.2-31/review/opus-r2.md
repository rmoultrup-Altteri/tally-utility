# Opus review: v5.4.2-31 r2, franchise fees

**Verdict: ready.** No blocking item, and I ask for no change to the frozen SQL. S1 is a wording error in the draft contract that would bill a wrong fee; correct it before the contract enters `APPLICATION-CONTRACTS.md`.

All seven frozen md5s match the brief. I worked on `rv31opus`, a clone of `tally` with frozen r2 applied, now dropped. "Executed" means run there; "predicted" means read from source. I did not read the other reviewers' round-2 files.

## What I ran

| Check | Result (all executed) |
|---|---|
| Strict apply, twice | clean |
| `battery-31-frozen-r2.sql` | 129 PASS |
| `franchise-31-frozen-r2.sh` | 3 of 3 |
| Batteries 10, 16, 20, 21, 30 on the patched clone | 58, 97, 80, 143, 127 PASS, no error |
| `validate_snapshot_reference()` and the comment on `get_correction_rate_date()`, `tally` against the clone | diffed; only the intended changes |
| Three mutations of my own, plus three controls | the controls were caught at G1f, K1 and G1f; mine were not caught (S3) |

Not run: the dump and restore comparison, and (barred by the brief) the mutation run, the preconditions script and `ci.sh`.

## Round-1 items

| Item | Status |
|---|---|
| **B1** correction at an elected date | **Closed.** Rows in force on the elected date are accepted: custom dates before and after the bill (K1, K2, K4), and a "current" election (my probe). The comment is corrected. The second half, citing a row the run did not read, is now a stated limit (L5). |
| **B2** missing first-day row as a silent zero | **Closed** by Ryan's decision; contract, design, DECISION-LOG and comments agree. |
| **S1** failed and testing meters | **Closed** (G1 and its mutations). |
| **S2** service with no meter | **Closed** as a stated limit, in L3, the function comment and the contract. |
| **S3** wrong first day | **Closed** as a stated limit (L2) and in the contract. |
| **S4** invoice date moved after a citation | **Closed** as a stated limit (L5) and in the contract. |
| **S5** three untested behaviours | **Closed.** The administrator (F34) and the typed state (G1) are tested; the city-row condition was removed as unreachable, which I confirmed (below). |
| **N1, N2, N3** | **Closed**: contract, contract, and refused by name (S18). |
| **N4** AC-14, -15, -19 name the old table | Open, scheduled for the mirror. See N1 below for AC-15. |

## Blocking

None.

## Should fix

### S1. The contract switches off the first-day rule on a historical correction whose period was itself corrected
*Contract draft, "a correction"; design section 4 step 5; DECISION-LOG, settled by rule (1). The database steps are **executed**; the bill's outcome is **predicted** from the contract.*

The contract says that when `valid_at` "is not the bill's period end it is the one day: the first-day rule does not apply". A "historical" election resolves to the **voided** bill's period end. The correction may carry a different period, for example when a read date was the mistake. The two dates then differ although the operator elected no other date.

Repro, on the battery's June fixtures:
- The original bill, June 1 to 30, is issued and voided, with a `historical` target.
- The correction's period is June 1 to 28.
- The snapshot at June 30 is accepted. At June 28, the correction's own period end, it is refused (23514).
- The city's rows say `period_start`: 2% from June 1, 5% from June 15.

The row says June 1 decides, so the fee is 2%. Followed literally, the contract makes June 30 the one day, so the fee is 5%, and nothing reports it. The citation guard accepts either row, so it will not catch this.

**Fix, in words only:** test the elected date against the **voided** bill's period end, not the correction's. Also say which bill's day gives the city: "the bill's own day" has the same two readings if the premise was annexed between them. Correct the design and the DECISION-LOG line to match.

### S2. The setup report says "no fee row" when the fee row is there and the utility's profile is not
*`franchise_fee_setup_gaps()`, the new profile test. **Executed**.*

I ended T1's gas profile on 2026-02-01 and started its successor on 2026-03-02. For March 1, every city and customer type with a good fee row was reported as `no_fee_row`. For March 2 those lines went away.

The error is on the safe side, but the label sends the operator to add a row that exists, and adding one cannot clear it. The contract now asks for the report on the *first* day of the first billed period too. A utility whose profile was recorded from its go-live date would meet this there (predicted).

**Fix:** say in the function comment and contract that `no_fee_row` can also mean no profile in force on that date. A gap kind of its own would be clearer if another round is opened anyway.

### S3. Two round-2 behaviours have no test
***Executed**: each was broken in the clone, all 129 checks still passed, then it was restored.*

- **The profile test's start date, state and service.** The report still passes when a profile that starts later counts, and when a profile of any state or service counts. Only the system kind, a void and an end date are tested. The brief asks about "one that starts later"; the code is right (S2's probe shows it), but nothing holds it there.
- **The additive citation rule.** I made the guard refuse a row of the bill's own days on a correction elected outside them. Nothing failed. If additive is the decision, add one accepted citation that shows it.

## Notes

- **N1. AC-15 needs more than the removal of a name.** It says to pass one pair of coordinates to every lookup in the run. The contract now has two exceptions: the first-day read, and a correction's city read on the bill's day while its rows are read on the elected date. Write both into AC-15 at the mirror. It lists `franchise_fee_as_of`, whose arguments have also changed.
- **N2. Some elected dates can never have a row. Executed.** For a city incorporated June 10, a `none` row for May is refused, because the city was not in force. A June bill corrected at a May date therefore stops, and no entry can clear it. Stopping is right; the contract should name the remedy, which is another election.
- **N3. L5 and the brief slightly overstate what the guard cannot know.** When the elected date differs from the voided bill's period end, the contract makes it the only day read, so the guard could refuse the bill's own days. See question 1 below for why I would leave it.

## The drafting calls

1. **Additive citation: keep it.** Executed: a correction priced at 2025-09-15 may cite a June row it did not read. The strict rule would have to separate a real election from S1's corrected period. It would gain little, since the guard does not check the city, customer type or service either. L5 states the limit.
2. **Settled by rule.** The elected date for rows and levies agrees with AC-31 and with AC-15's intent. The city on the bill's day does not contradict AC-47, which governs the instant and not the date. The first-day clause needs S1, and AC-15 needs N1.
3. **A bill not found, for the seven older tables: no working path is lost, as far as I found.** The snapshot's invoice is required by a foreign key, and both tables carry the same tenant policy. Battery 21, which cites an older table, passes, as do S15 and S16.
4. **The two removed conditions are unreachable. Executed:** refused were a change of the premise's state under its memberships, a Texas city on a New Mexico premise, a membership running past its city row's end, and a close under an open membership. The state check ignores only voided memberships, which the report ignores too.
5. **The profile test.** A closed, voided or later-starting profile does not count. With two systems for one service, a row for either answers for both, as L3 says. The label is S2.

## The brief's questions

1. **Round-1 findings closed?** Yes, by the patch, the contract or a stated limit, apart from the contract edits already scheduled for the mirror.
2. **Did round 2 break anything?** Not in the SQL. S1 is new in the contract.
3. **The tests?** S3. S17's expected text, "not found", would also match the missing-snapshot refusal; the message printed shows that the invoice check is the one that fired.
4. **Do L1 to L5 block?** No.
