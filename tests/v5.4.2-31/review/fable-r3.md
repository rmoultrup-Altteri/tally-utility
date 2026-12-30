# Fable review: v5.4.2-31 r3 (franchise fees, keyed to the city as a place)

**Date:** 2026-12-29. **Reviewer:** Fable, independently (did not read `opus-r3.md`, `codex-r3.md`, `codex-r3.log` or Codex's round-3 probes). A delta review: what changed since round 2 and what it can reach.

## Verdict: ready

No blocking item. The one change of behaviour does what it says: a corrected bill can now record a fee or tax row as its source only if the row was in force in the bill's own period or on the date the operator chose. I found no legitimate citation it refuses and nothing it opens. Two should-fix items, both about tests and words; neither needs a change to the frozen SQL before the mirror.

## What I ran

All seven frozen md5s match the brief, and the brief's own md5 matches its `.md5` file (**executed**). The working patch, battery and mutation runner are byte-identical to their frozen copies (**executed**). Clone `rv31fable` from `tally` (which carries -36 and not -31), TEMP revoked, frozen r3 applied strictly; dropped at the end, confirmed gone, container scratch files removed; `tally` untouched.

| Reproduced | Result |
|---|---|
| Strict apply, then a second strict apply | clean both times; the standing-invariants notice both times (**executed**) |
| `battery-31-frozen-r3.sql` | 146 PASS, "all checks passed" (**executed**) |
| `franchise-31-frozen-r3.sh rv31fable` | 3 of 3 PASS (**executed**) |
| The six new mutations, applied by hand to the clone, the frozen battery run on each | each fails first at the check the runner names (table under "Tests") (**executed**) |
| `mutations-31.py`, `preconditions-31.sh`, `ci.sh`, the dump and restore | not run (the brief forbids the first three). I did not confirm "109 of 109" or "80 steps". |

My probes ran after the battery's own fixtures and checks, inside its transaction, rolled back. After the hand mutants the frozen patch was re-applied and the battery re-run: 146 PASS.

-36 entered `tu.sql` after round 2's freeze. It redefines none of the objects this patch defines or replaces (**executed**: compared the two lists of functions, triggers and tables), so the patch's re-issue of the citation guard reverts nothing of -36's.

## Round-2 items

| r2 item | State | By what |
|---|---|---|
| S1 a correction's "days" ran to the day it was written, so almost any later row could be cited | **closed** by the patch | **executed**: with the corrections dated today, September 2025's row and another city's row of July 2026 are refused on the May election; July's and August's on the September election. With the condition taken back out (the round-2 behaviour), the battery fails first at K3. |
| S2 two conditions of the setup report's profile test were pinned by no check | **closed** by the tests | **executed**: a profile of another state, of another service and one not yet begun each fail a named check when the condition is removed. The service case I thought might be unreachable is reached with an electric row. |
| S3 the contract left "one date for every lookup" literally untrue, and did not say what a stop on a correction means | **closed** in the contract draft | **predicted** (reading): the draft's header names the two dated reads that are not the run's one date; a new bullet says what the operator is offered when the elected date has no row, and that the setup report does not show that case. It takes effect when the draft enters the contracts file at the mirror. |
| N2 the limit on a close in flight overstated what is refused | **closed** | L4 now says: refused where the row's end falls before the bill's days, otherwise accepted and a replay differs. |
| N1 side effect: a report run for a date before the utility's profile begins lists every city as missing a fee row | **closed by words** | the function comment and the contract say: record the profile, not the row again. A gap kind of its own was not taken; I agree it is not needed. |

## Blocking

None.

## Should fix

### S1. What the patch keeps for a credit memo, a copy and a late bill is pinned by no check, and the refusal message's day by none (**executed**)

The decision record and limit L5 say that every bill other than a correction still runs to its invoice date, a credit memo included. Three mutants of my own, applied to the clone, each passed the whole battery, 146 of 146:
- a credit memo and a copy of a bill also end with their period;
- every bill that names another bill ends with its period;
- the refusal message goes back to naming the later of the period end and the invoice date (the round-2 text), while the test itself uses the new day.

So a later edit could narrow or widen what L5 states without a test noticing, and the "message names the same day" claim in the brief rests on reading alone. Suggested: one accepted citation by a credit memo dated after its period (my probe below is that case), and one K check that looks for the day in the message (`2025-06-01 to 2025-06-30`) rather than only the rate date. If the answer to the brief's first question becomes "narrow them too", the first check becomes a refusal instead.

### S2. The contract's correction bullet decides "was another date chosen" by comparing two dates, which treats a chosen date that happens to equal the old bill's last day as no choice (**predicted**, by reading; the database side **executed**)

The bullet says: compare the elected date with the voided bill's period end; equal means no other date was elected and a row that reads the period's first day is read there. Two elections land on "equal" without being the "original rates" election: a custom date typed as the old bill's last day, and a "current" election made on that very day (possible for a bill issued before its period ends). In both the first-day rule then applies. Worked through the brief's example (old bill June 1 to 30, corrected to June 1 to 28, 2% from June 1 and 5% from June 15, both rows reading the first day): a custom date of June 30 gives 2%, the same as "original rates", not 5%.

I think that outcome is the right one: choosing the original date should price as the original did. But the bullet reads as if it were a fact about the election ("no other date was elected") when it is a rule about the date. One sentence would do: "a custom or current date that equals the voided bill's period end is treated the same way". The database cannot tell the cases apart and need not: it accepted both rows for all three elections (below).

## Notes

**N1. The brief's three drafting calls.**

- *Only corrections.* **Executed**: a credit memo naming the voided June 2025 bill, a copy of it, and an ordinary bill for June 2025, each dated today, all accept September 2025's row and another city's row of July 2026, and refuse May's. That is exactly the weakness round 3 closes for corrections, and the reason is the same for a credit memo or a copy written months later. I still do not find anything in the design or the contract that reads a fee row or a levy on the invoice date, on any bill; the leg's only witness is the S12 check. So my answer to "should any of them end with its period too" is yes in principle, for every bill, and no for this patch: Ryan's decision of today keeps it and L5 states it; the charge is never affected, only which row the audit record may name; and the change is one line later (the `ELSE` branch), with S12 and S13 turned round. Not blocking. The type is a sound key to hang the rule on: **executed**, the bill's type cannot be changed while a snapshot exists (refused, to `regular` and to `credit_memo`), and **predicted** from the -10 rule's source, a snapshot is refused for any bill that names another bill unless it is a correction, a credit memo or a copy, so a rebill cannot keep the wide window by being typed `regular`.
- *Is a legitimate citation now refused?* I found no third day. The contract reads a correction's rows on the elected date, or, when that date is the voided bill's last day and the row says so, on the first day of the correction's own period. Both are inside what the guard accepts. **Executed**, a correction for June 1 to 10 of a voided June 1 to 30 bill at original rates: the snapshot must carry June 30 (June 10 is refused by the -10 rule), so the elected date lies outside the correction's own period; the 2% row (June 1 to 14) is accepted through the period, the 5% row (June 15 to 30) through the elected date alone, July's and May's rows are refused. A "current" election (snapshot dated today): the row open today and June's are accepted, September 2025's and May's refused. A levy has no date key of its own in its terms, so the same two days cover it. The invoice date of a correction can still be moved under its snapshot (**executed**), and it no longer matters.
- *The contract's example.* **Executed** at the lookup: read on June 30 the row is 5% and says "first day"; read on June 1 it is 2%; both citations are accepted for the correction to June 1 to 28. So the example comes out as stated, 2%. The contract draft, design step 5 and the decision record now say the same thing about the voided bill's period end; I found no sentence left with the old test. "Current" and a custom date equal to the old period end: S2.

**N2. One consequence of "original rates" on a shortened period, for the record (predicted).** When the correction's period ends earlier than the voided bill's (June 1 to 28) and a new row begins in the cut-off days (June 29), "original rates" reads the row of June 30, under which no day of the corrected period fell. That follows from one rate date for every lookup and I would not change it; it is the mirror of the 2%-not-5% case and the core's tests should carry it.

**N3. Tests read against their claims.** K3, K5, K7, K8 and K11 now hold for the reason they state, with the corrections dated today (K0 checks that). K10's title says "the same for levies" but cites June's levy under the May election only; the September election cites September's. The branch is shared with the fee rows, so nothing is unpinned, the title is slightly wider than the check. S17b's eight tables are refused before the row is looked up, as the claim says.

**N4. Known limits.** L4 and L5 now state what I found in round 2. Nothing in L1 to L5 blocks.

**N5. Housekeeping, outside the patch.** Two `crystaldba/postgres-mcp` containers were running on the host during this review (the board's leak check); I did not touch them.

## Tests: the new mutations, run by hand (**executed**)

| Mutation | Fails first at | For the reason named? |
|---|---|---|
| a profile of another state counts | G1f | yes: the master-meter row answers through the New Mexico profile |
| a profile of another service counts | G1i | yes: the electric row answers through a gas profile |
| a profile yet to start counts | G1f | yes: the propane row answers in March through the profile that begins in May |
| a correction's days run to its invoice date | K3, "accepted" | yes |
| the day after a correction's period let in | K7, "accepted" | yes |
| a correction cites its elected date alone | K9, refused 23514 | yes |
| (mine) the elected-date leg removed | K1 | as expected |

## Answers to the brief's questions

1. **Round-2 findings.** All closed, by the patch (S1), the tests (S2), the contract draft (S3) or the limits' wording (N2).
2. **The one condition.** It does what it says, refuses nothing legitimate that I could construct, and opens nothing: for a correction the accepted days only shrink; for every other bill nothing changes; the type it keys on is frozen under a snapshot.
3. **The tests.** No new mutation is caught for the wrong reason. Two things the round states are pinned by no check (S1); one title is wider than its check (N3).
4. **Ready to enter `sql/tu.sql`?** Yes.
