# Fable review: v5.4.2-33 r5 — program enrollments

**Date:** 2026-12-19 (UTC date during the probes: 2026-12-20). **Verdict: ready.**

Every round-4 item is closed in the code and the tests. The closing trigger now asks one question of the go-live history: did the latest row the recorder wrote set this very date today? If yes, the move is a same-day correction and loading stays open; in every other case a passed go-live that is moved or cleared closes loading at once. I found no way around it and no legitimate move it refuses.

Nothing is blocking. One should-fix, in wording only: the new UTC note says all three evening effects "fail toward protection", and the first one does not. An installment due today can be breached from 6 pm Central the same day, six hours before the customer's due day ends. The behaviour is the accepted one; the sentence describing it is wrong, in the patch header and in the decision record.

## How this was checked

- The eight frozen md5s and the brief's own md5 match.
- Clone `rv33fable5` (TEMPLATE tally; TEMP revoked from PUBLIC, tally_app, tally_core at once). Frozen r5 applied strictly twice: first run clean, second skipped by its marker. Clone dropped at the end, the files copied into the container removed, `git status` clean apart from this report.
- Reproduced: `battery-33` 244 PASS, rolled back; ported batteries on the clone: -19 172, -25 351, -26 424, all PASS; `enrollments-33-frozen-r5.sh rv33fable5` 20 legs PASS. Battery before races. Not run, per the brief: `mutations-33.py`, `ci.sh`.
- Test strength: nine variants of the patch's functions, each swapped in at the top of the frozen battery's own transaction (rolled back with it), to see which check fails first. This is my own replacement inside my clone, not the mutation runner.
- Probes: 13 utilities of my own in one rolled-back transaction, the go-live moved by a platform administrator through the application role; "set on an earlier day" made as the battery makes it (the owner ages the recorder rows with the add-only trigger off and on again). Two two-session probes on committed rows in the clone.
- Aside: two `crystaldba/postgres-mcp` containers were running on the host again. They did not disturb the runs.

## Round-4 findings

| r4 finding | Closed? | Evidence (executed unless marked) |
|---|---|---|
| A go-live retyped as one of the utility's earlier go-live dates and corrected the same day still closes loading (Opus S1; my N3) | **closed** | A utility whose earlier go-live (recorder row 150 days old naming it) was retyped today by a platform administrator and corrected today: no closure. The same retype left for a day (rows aged one day), then corrected: closure written. Battery M2y holds it: with the oldest row read in place of the latest, or with "today" tightened by a day, M2y is the first check to fail. |
| No check holds the closing trigger's main branch (Codex S1, my S1, Opus N1) | **closed** | Battery M2x: a utility made with the recorder on, its go-live row aged 60 days, moved later, a load refused [M2]. With the trigger made to treat every latest row as set today, the battery stops at M2x ("accepted") after 194 passes. In round 4 the same kind of change ran to the body-hash pin; now a behavioural check catches it first. My own probe as a platform administrator gives the same closure. |
| The plan rule's lower edge refused only 29 days out (my N9) | **closed** | Battery P4k: an installment due the day before the plan was recorded active, breach refused [P4b]. With the edge loosened by one day (`>= v_recorded - 1`) the battery stops at P4k ("accepted"). |
| -12's go-live rule on tenants not pinned (my N4) | **closed** | The invariant now refuses (0LP01) each of: the rule's trigger disabled, switched to ORIGIN only (battery H5q), switched to REPLICA only, dropped, re-created for UPDATE only, renamed to sort after the closing trigger; its function body emptied, made SECURITY DEFINER, its search_path reset. An extra trigger added to `tenants` is still not noticed; the plan says so ("pinned one way") and I agree with the reason (other patches add triggers there). |
| UTC days in Texas evenings (Opus N2, my N1) | **closed, with a wording error** | The header note and the dated note on the decision record are there and state the three effects correctly. The closing sentence is wrong for one of them (S1). |

## Blocking

None.

## Should fix

### S1. "Each fails toward protection" is not true of the first evening effect — read, and executed in round 4

The header's r5 note lists three effects of the UTC day turning at 6 pm Central and ends "Each fails toward protection". The decision record's dated note says "Both fail toward protection" of the first two.

- A plan recorded active after 6 pm Central is recorded on the next UTC day, so an installment due that local day is never counted: toward protection. Correct.
- A go-live typed wrong and corrected after 6 pm Central closes loading: toward protection. Correct.
- An installment due today is missed from the next UTC day, "which may be this evening in Texas": this one goes **against** the customer. A customer whose installment is due on the 15th has, in their own time, until midnight to pay. The schema lets the breach be recorded from 6 pm Central on the 15th (my round-4 probe: a breach refused before the UTC date turns is admitted after it, by an operator alone, no evidence). A breach ends the plan's protection.

Nothing in the behaviour changed in r5 and I do not ask for a change to it (the cure is the utility's local day, which is a wider question than this patch). But the decision record is what a later reader, or the core's author, will rely on, and it now says this edge is safe. It should say the opposite and name who must compensate.

**Fix (text only, no function body changes, so no hash moves):** in the header note and the decision record, say that the first effect falls against the customer by up to six hours, and that the core's automatic breach run must wait until the utility's local day has ended before recording a missed installment. The decision record is not frozen and can be corrected now; the header line can be corrected at the mirror.

## Notes

- **N1. `seq` is the right "latest", and the row's time would be wrong — executed.** The brief asks whether a recorder row can be the latest written without carrying the latest `seq`. Not in any path I could build. Recorder rows are written only by the trigger on `tenants`, under the lock on that utility's row, and `seq` is taken when the row is inserted, so for one utility the order of `seq` is the order of the changes. Two-session probe: session B begins its transaction, session A then mistypes the go-live to a past date and commits, B then changes it to another past date and commits. B's history row carries the later `seq` (2493 after 2492) but the **earlier** time (the time is the transaction's start). A correction afterwards the same day: no closure, as it should be. Had the trigger ordered by time, it would have read A's row, found another date, and closed loading falsely. Second probe: A holds an uncommitted mistyped date; B's correction waits on the row, then runs, sees A's just-committed history row and writes no closure. Several changes in one transaction (five in a row, including a clear and `-infinity`): the latest row is always the one just written.
- **N2. No functional check tells `seq` order from time order — executed.** With `ORDER BY h.effective_from DESC` swapped in, all behavioural checks pass (229) and the battery stops only at the body-hash pin (H5a). One transaction cannot show the difference, since every row in it carries the same time; it takes two sessions, as in N1. The pin holds the line today. If a check is wanted, it is one leg in the race script; I would not hold the mirror for it.
- **N3. A latest row naming another date: nothing legitimate refused — executed.** With the recorder on, the latest row always names the date in force, so this branch is reached only when the date was changed with the recorder off (battery M2z; my probe gives the same closure). Legitimate moves tried as a platform administrator, none closed: a go-live set at onboarding in the past and corrected the same day; none, then a past typo, then two future dates; a future date mistyped twice and corrected; cleared, mistyped and restored; a go-live moved on its own day; yesterday's date typed today and corrected; the date set to itself; other columns changed alone; a typo corrected in a statement that changes other columns too. Closed, as they should be: a go-live in force 60 days moved later, cleared, moved to another passed date (the closure keeps the first date), or moved through INSERT … ON CONFLICT DO UPDATE.
- **N4. Typed history still cannot open or close anything — executed.** An operator's `manual` row typed today, naming the passed go-live in force, is the latest row by `seq`; the platform's move still wrote the closure (only recorder rows are read). The operator's attempt to type a row with source `trigger` is refused by the source guard. Under r5 a forged recorder row dated today would keep loading open for any utility (under r4, only for one with no recorder rows), so the source guard and its pin (r4) carry a little more weight; no application path reaches it.
- **N5. The aged fixtures — read and executed.** `age_history` and `age_active` change one thing, a row's recorded time, and put the add-only trigger back as built (the invariant passes afterwards, H5a). M2x and P4k pass because of the aging, which is its purpose: standing for an earlier day. M2y would pass under r5 without the aging; the aging is what makes it fail under the round-4 logic and under the "oldest row" variant, so it is doing honest work. M2z does not depend on aging. No check passes for another reason that I can find.
- **N6. The mutations, by my own replacement in the battery — executed for nine, read for the rest.** First failure for each: every latest row counts as set today → M2x; oldest row read → M2y; value not compared → M2z; no row means open → M2l; typed history believed → M2s; lower edge loosened a day → P4k. Each matches the check the mutation file names, and each for the stated reason. M100 (the go-live rule switched to ORIGIN only) is caught at apply by the invariant, as H5q shows.
- **N7. Sequence order after a restore or a failover — predicted, not executed.** `seq` is an identity sequence. A dump and restore keeps it. A copy built by logical replication does not carry sequence positions; if such a copy were promoted, new history rows would take low numbers and "latest by `seq`" would read an old row. In almost every case that row is from an earlier day, so the trigger closes (toward protection); a same-day correction would close falsely. This belongs in the runbook for any future failover, not in this patch.
- **N8. Smaller.** The trigger function's comment still opens "v5.4.2-33 r4" though its body is r5's. The header's "typed wrong and corrected after 6 pm Central" means typed before 6 pm and corrected after; a typo made and corrected within the same evening closes nothing.
- **Residuals R1–R8:** none blocking. R1 (UTC days) is the root of S1.

## Answers to the brief's questions

1. **Round-4 findings closed?** Yes, all five; the fifth with one wrong sentence (S1).
2. **A new path, or a legitimate refusal?** Neither found (N1, N3, N4).
3. **The tests.** No new check is weaker than its label; no mutation passes for the wrong reason (N5, N6). The one property without a behavioural check is `seq` order against time order (N2).
4. **Anything else in the diffs.** The wording in S1; N8.

## The brief's particular calls

- **`seq` as "latest":** assigned in the order of changes for one utility in every path tried, including a transaction that began earlier and wrote later (N1). It is the correct key; the row's time is not.
- **A latest row naming another date closes:** reached only when the recorder was off; no legitimate move is refused by it (N3).
- **The aged fixtures:** no check passes only because the add-only trigger was switched off, beyond standing for an earlier day (N5).
