# Opus review: v5.4.2-31 r3, franchise fees

**Verdict: ready.** No blocking item, and I ask for no change to the frozen SQL. S1 and S2 are wording in the draft contract; settle S1 before the contract enters `APPLICATION-CONTRACTS.md`, because read literally it bills a wrong fee. S3 is one missing test.

All seven frozen md5s match the brief. The working patch, battery and mutation runner match their frozen copies. I worked on `rv31opus`, a clone of `tally` with frozen r3 applied, now dropped. "Executed" means run there; "predicted" means read from source. I did not read the other reviewers' round-3 files.

## What I ran

| Check | Result (all executed) |
|---|---|
| Strict apply, twice | clean |
| `battery-31-frozen-r3.sql` | 146 PASS |
| `franchise-31-frozen-r3.sh` | 3 of 3 |
| Batteries 10, 21, 30 and 36 on the patched clone | 58, 143, 127 and 67 PASS, no error |
| My own probes, after the battery's fixtures, rolled back | below |
| Five mutants of my own on the new condition | two caught (K5, K11), three not (S3, N3) |

Not run: the dump and restore comparison; and, barred by the brief, the mutation runner, the preconditions script and `ci.sh`.

## Round-2 findings

| Finding | Status |
|---|---|
| **Fable S1**: a correction could cite nearly any row begun since its period | **Closed by the patch.** K3, K5, K7, K8 and K11 now run on corrections dated today. My probes agree: on a June 2025 bill corrected today, July's row is refused on the original's rates, and September 2025's on today's rates. |
| **Opus S1**: the first-day rule was switched off when the correction also changed the period | **Closed** for the case I raised, in the contract, the design and the DECISION-LOG. The mirror image of it remains: S1 below. |
| **Opus S2**: "no fee row" reported when it is the utility's profile that is missing | **Closed** in the function comment and the contract. |
| **Opus S3, Fable S2, Codex S1**: untested behaviours | **Closed**: G1e to G1i, K9 to K11, S17b, S18b, each with a check that fails for the reason it names. |
| **Fable S3, Opus N1 and N2**: AC-15's exceptions; a stop on an elected date with no row | **Closed** in the contract draft. The AC-15 edit itself is due at the mirror. |
| **Fable N2**: L4 overstated | **Closed** (one small point, N2). |

## Blocking

None.

## Should fix

### S1. An operator who elects the corrected period's own last day loses the first-day rule
*Contract draft, "a correction"; design section 4 step 5; DECISION-LOG, settled by rule (1). The database steps are **executed**; the fee billed is **predicted** from the contract.*

The contract now compares the elected date with the voided bill's period end, "never the correction's". That fixes the historical election. It leaves this case:

- The voided bill ran June 1 to 30. The correct period is June 1 to 28.
- The operator elects the custom date June 28, the day the bill would have been priced on had its period been right. "Historical" cannot give that date: it resolves to June 30, and a June 28 snapshot is refused under it (executed). A custom date is the only way to get it, and it is accepted (executed).
- The rows say `period_start`: 2% from June 1, 5% from June 15.

June 28 is not the voided bill's June 30, so the contract makes it the one day, and the fee is 5%. An ordinary bill for June 1 to 28 is priced on that same June 28, reads the first day, and charges 2%. The guard accepts either row (executed), so nothing reports the difference.

**Suggested wording:** no other date was elected when `valid_at` is the voided bill's period end **or the correction's own**. That keeps the round-2 fix. If the present rule is meant, add this case to the contract as a deliberate result.

### S2. A copy or a credit memo of a correction priced at an elected date cannot always cite the row the correction used
***Executed.** Not new in round 3, and a citation is optional, so it does not block.*

A duplicate or a credit memo is always priced at its own period end; the elected date is refused as its `valid_at`. For copies dated today of the battery's two June 2025 corrections:

- the copy of the one elected at **May 15** cannot cite May's row, the one its fee came from (23514);
- the copy of the one elected at **September 15** can cite September's row, but only because its days run to its invoice date. A credit memo of it can too.

So the wide window is not purely slack: for these bills it is what lets a later-elected row through. The contract does not say what a copy or a memo should cite.

**Fix, in words:** say in the contract that a duplicate or a credit memo takes its fee from the bill it names, and that the provenance is that bill's own snapshot; it need not cite the row itself. Add the May case to L5 or the contract.

### S3. Nothing holds the rule to corrections only
***Executed**: each mutant applied and all 146 checks still passed.*

I changed the condition from "is a correction" to "is anything but a regular bill", and separately to "names a bill it replaces". Neither was caught, because the only bill in the battery that uses the invoice-date leg (S12) is a regular one. L5 and the DECISION-LOG both state that a credit memo keeps the wide window. Add one accepted citation on a credit memo dated after its period, and a mutation. This can go in with the mirror, as it touches no SQL in the patch.

## Notes

- **N1. The contract's own example works as stated.** Executed: with the original rates elected, the correction for June 1 to 28 carries June 30; the row read on June 30 is the 5% one and says `period_start`; the row read on June 1 is the 2% one; both can be cited.
- **N2. L4 is exact for ordinary bills only.** On a correction, a row whose end falls before the bill's days is still accepted if it was in force on the elected date (executed at K1, with a row closed when it was written). Harmless.
- **N3. The refusal's new wording is not pinned.** Executed: a mutant whose message named the invoice date instead of the period's end passed all 146 checks. The frozen message is right. If S3 is done, K3 could also expect "2025-06-01 to 2025-06-30".
- **N4. A correction at today's rates still accepts another city's row in force today.** Executed. That is limit L5 (the guard does not check the city), not a gap in the new condition.

## The drafting calls

1. **Only corrections end with their period? Yes, leave it.** Narrowing credit memos and duplicates would refuse the September row in S2, the only citation such a copy can make today. A late ordinary bill has no reader on its invoice date that I found, so its wide window is slack, but it is stated and does no harm to the charge.
2. **Is a legitimate citation of a correction refused? None that I found.** The contract reads two days for rows: `valid_at`, and the first day of the correction's own period. Both are always inside what the guard accepts, including when the period was shortened. The city is read on a third day, the last of the correction's period, but the city is not cited, and that day is inside the window too. I found no levy read on an invoice date in -30's patch or in AC-47.
3. **The contract's examples.** June 1 to 30 corrected to June 1 to 28 gives 2%, as stated. A custom date equal to the voided bill's period end behaves the same way: 2%, both rows citable. A "current" election reads today's row alone, accepted, and rows between the period and today are refused. The case that does not come out well is S1.

## The brief's questions

1. **Round-2 findings closed?** Yes, by the patch, the tests or the contract, with S1 left over from my own round-2 suggestion.
2. **Does the condition do what it says?** Yes. It cannot be sidestepped afterwards: once a snapshot exists, changing the bill's type or period is refused (executed, 23001). It opens nothing, since it only narrows.
3. **The tests?** S3 and N3. I read the six new mutations and the re-anchored one; each is caught for the reason it names (predicted, except that I ran two variants of the K mutations, caught at K5 and K11).
4. **Ready for `sql/tu.sql`?** Yes.
