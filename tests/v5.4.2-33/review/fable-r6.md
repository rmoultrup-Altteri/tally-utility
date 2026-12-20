# Fable review: v5.4.2-33 r6 — program enrollments

**Date:** 2026-12-19 (UTC date during the probes: 2026-12-20; 11:17 pm Central, 10:17 pm Mountain). **Verdict: ready.**

Round 6 changes words and adds one test, and both are right. The patch header now says plainly that the UTC day cuts both ways: an installment due today can be breached from 6 pm Central on its own due date, against the customer, and the core and the app must wait for the local day to end. The new check holds the "set today" edge one day out, and the new mutation fails there for the stated reason. No function body, trigger, grant or pinned list changed.

Nothing is blocking. One should-fix, on the application contract only (not a frozen file): it tells the core to wait for the end of the day "in the utility's own time zone", but nothing in the schema gives a utility a time zone, and its Texas example is wrong for the two Texas counties on Mountain time. It should name where the zone comes from.

## How this was checked

- The eight frozen md5s and the brief's own md5 match. The live patch file has the same md5 as the frozen r6 copy.
- Clone `rv33fable6` (TEMPLATE tally; TEMP revoked from PUBLIC, tally_app and tally_core at once). Frozen r6 applied strictly twice (`search_path` empty, `check_function_bodies` on): first run clean, second skipped by its marker. Clone dropped at the end, the files copied into the container removed. `git status` shows only this report and Codex's probe folder, which is not mine.
- Reproduced: `battery-33` 245 PASS, rolled back; ported batteries on the clone: -19 172, -25 351, -26 424, all PASS; `enrollments-33-frozen-r6.sh rv33fable6` 20 legs PASS, none inconclusive, first run. Battery before races. Not run, per the brief: `mutations-33.py`, `ci.sh`.
- Behaviour unchanged, checked two ways: the r5 and r6 patches with their `--` comment lines removed differ in one line only, the text of the `COMMENT ON FUNCTION close_tenant_load_window()`; and the function's body is byte-identical between r5 and r6, so its pinned hash does not move (the invariant passes at apply and at battery H5a).
- Test strength: three variants of the closing trigger swapped in at the top of the frozen battery's own transaction (rolled back with it), plus an unchanged control, with a diagnostic printed just before the new check. This is my own replacement inside my clone, not the mutation runner.
- Not re-executed: the evening breach itself (an installment due on the UTC day just ended, breached while the Central day still runs). I executed it in round 4; the functions that decide it are byte-identical since. Marked "carried" below.
- Aside: two `crystaldba/postgres-mcp` containers were running on the host again. They did not disturb the runs.

## Round-5 findings

| r5 finding | Closed? | Evidence |
|---|---|---|
| The UTC note says every evening effect fails toward protection (Codex N5, my S1) | **closed** | Read. The header's r6 note sorts the effects by direction. Against the customer: an installment due today counts as missed from the next UTC day, which "in Texas begins at 6 pm on the due date itself; the database admits that breach", and it names who compensates (the core's breach run and the app, AC-69). Toward protection: a plan recorded active after 6 pm Central never counts an installment due that local day; a go-live mistyped and corrected across 6 pm Central closes loading. Each matches what I measured in rounds 4 and 5 (carried). The decision record has a new entry on top with the ruling, the example, the options not chosen and the cost accepted, and says the r5 note below it was wrong. See N1 for a missing pointer and S1 for the contract's wording. |
| The "set today" edge is not held one day out (Opus S1) | **closed** | Executed. Battery M2x1: utility `ad`, go-live 5 days ago, its recorder row aged exactly one day, moved later today; a load is refused [M2]. With "today" loosened by one day the battery stops at M2x1 (detail under question 3 below). |
| The function comment says r4; "latest" by seq unexplained; a sequence reordered by restore or failover (my N1, N7, N8) | **closed** | Read, and the facts executed. The comment now reads "r4, r5". The header says latest means highest `seq`, "an identity, uncached, in write order; writers on one utility wait on its row": on the clone the column is `GENERATED ALWAYS`, its sequence has cache 1, increment 1, no cycle; the waiting and the write order I showed with two sessions in round 5. The restore or failover sentence says such a reordering closes loading, toward protection; I agree (N2). My N8 wording point is also taken: "corrected across 6 pm Central" replaces "corrected after". |
| No behavioural check tells seq order from time order (my N2) | **closed as declined; reason accepted** | Read. The plan's reason is the one I gave: inside the battery's one transaction every row carries one time, so a time-order variant can be told apart only with two sessions. The body-hash pin holds it. I would still take one leg in the race script some day; it does not hold the mirror. |
| The app can pick a typed history row's seq (Opus N2; -02's table) | **closed for -33** | Read. The board carries a dated note for whoever owns `tenant_configuration_history`, stating the effect (the app names a high `seq`, the identity later collides, and every utility's next recorded change fails). Not -33's table; the right place for it. |

## Blocking

None.

## Should fix

### S1. The contract says "the utility's own time zone", but a utility has none in the schema, and the Texas example is wrong for El Paso — read; the facts executed

This is about `application/APPLICATION-CONTRACTS.md` AC-69 and one phrase in the decision record. Neither is a frozen file; the patch header need not change.

AC-69 tells the core to breach "only once the installment's due date has ended in the utility's own time zone (in Texas, from midnight Central at the start of December 21)". Two problems for whoever writes the core from it:

- **Where does the zone come from?** No table gives a utility a time zone. What the schema has (since -16) is a time-zone fact on places and two lookups, `premise_time_zone_as_of(service_location, date)` and `invoice_time_zone_as_of(invoice, date)`, both of which refuse rather than assume. So the zone is a property of a premise, not of a utility, and the contract does not say whether the core should use the customer's premise, the utility's office, or something new. The decision record's "the utility's local time zone in the schema (the schema has none)" is true of utilities but reads as if the schema had no local zone at all.
- **"In Texas, from midnight Central" is not true of all Texas.** The seed data itself records El Paso and Hudspeth counties as Mountain time (`America/Denver`, 49 CFR 71.7(e)), and the state as not uniform. There the due day ends an hour later (1 am Central), and the UTC day turns at 5 pm local in winter, not 6 pm. A core that hard-codes Central from this sentence would breach an El Paso customer an hour early. The patch header's "in Texas begins at 6 pm" has the same slip, but as a comment describing the database's behaviour it does no harm; the contract's sentence is an instruction.

The effect, in plain terms: a customer could still be breached, and lose a plan's protection, up to an hour before their own due day ends, by a core that followed the contract as written.

**Fix (text only):** in AC-69 say which zone is meant and how the core gets it. The simplest reading that matches the rest of the schema: the zone of the premise the plan's account serves, from `premise_time_zone_as_of`; if that lookup refuses, do not breach. Change the example to "for a utility on Central time". If Ryan would rather it be one zone per utility, that is a small decision of its own (a utility serving both sides of a zone line is rare but the schema already allows for it) and AC-69 should say so. Either way this can be done now, or at the mirror; it changes no function and no hash.

## Notes

- **N1. The old sentence still stands uncorrected where it is — read.** The decision record's earlier entry (the round-4 ruling) still ends its round-5 note with "Both fail toward protection; stated in the patch header." The correction lives in the newer entry above it. A reader who greps for the round-4 ruling and reads only that entry gets the wrong statement with no pointer. One clause appended there ("corrected 2026-12-19, see the r6 entry above") would do.
- **N2. The restore or failover sentence is right in direction — reasoned from round 5's probes, not executed.** If a promoted copy handed out low `seq` numbers, the highest-numbered row would be a stale one. I tried to construct a case where that keeps loading open wrongly and could not: to count as "set today" the stale row must be dated today and name the date now in force, which means that date really was set today. Every other stale row (an earlier day, or another date) closes. So the only error is a same-day correction that closes loading when it should not, which is the safe side. The header says "could make a latest row name another date"; it could equally name the same date on an earlier day. Same result.
- **N3. East of UTC the two rules stack — predicted.** AC-69 is written for places west of UTC, where the database opens the breach before the local day ends. East of UTC (Guam, for one US territory) the database keeps refusing for some hours after the local day has ended. Nothing is wrong: the core needs both conditions, and the later of the two governs. Worth one clause in AC-69 only if such a place is ever in scope.
- **N4. "Anything else the core decides from 'missed by today'" — read.** The contract's last instruction extends the rule to other decisions without naming them. For -33 the only one is the missed-installment breach, so this is precise enough today. When the core's design lists its date-driven runs, each should be checked against this sentence rather than left to the reader.
- **N5. The cost accepted is stated honestly — read; behaviour carried from round 4.** The decision record says the database does not refuse an operator's evening breach that bypasses the app. That is exactly what remains: between 6 pm and midnight Central on the due date, an operator writing through anything but the app's screen can record the breach, alone and without evidence. Accepted by Ryan, on the record, with the alternatives and their costs. I have nothing to add.

## Answers to the brief's questions

### 1. Is each round-5 finding closed? Is the header accurate in both directions, and AC-69 precise enough?

All five are closed (table above). The header's account is accurate in both directions; every clause matches behaviour I measured in rounds 4 and 5, and the times are right for Central (6 pm in winter, 7 pm in summer). AC-69 is precise about *when* (after the local due day ends), about *who* (the core's breach run and any app screen), and about what the database does and does not enforce. It is not precise about *which zone*, and its Texas example is wrong for the Mountain-time counties (S1).

### 2. Does anything in the diffs change behaviour?

No — executed. With comment lines removed, r5 and r6 differ only in the text of one `COMMENT ON FUNCTION`. The closing function's body is byte-identical, the invariant passes at apply, and the battery's 244 earlier checks all still pass. The battery diff adds one utility (`ad`), one operator and one customer for it, one aging call, one go-live move, and the check M2x1; none of the added fixtures touches another check's utility. The mutation diff adds M86k only.

### 3. The new check and mutation — executed

- **M2x1 holds the edge it claims.** The diagnostic printed just before the check shows utility `ad` with two recorder rows: the onboarding row naming the go-live of 5 days ago, dated exactly one day before today (UTC), and today's row from the move to 10 days ahead; and one closure row. So the fixture is what the label says: a passed go-live, recorded yesterday, moved today. The load is refused for the right reason: after the move the go-live is 10 days ahead, so a load dated 400 days ago would be admitted but for the closure.
- **M86k is caught at M2x1 for the right reason.** With the trigger's test loosened to "yesterday or today" (`>= v_today - 1`), the diagnostic shows no closure row for `ad`, and the battery stops at M2x1 with "accepted" after 195 passes. M2x (60 days) passes under that variant, so before r6 nothing but the body-hash pin held this edge; now a behavioural check does.
- **Two more variants, for the edges of the edge.** Loosened by two days (`>= v_today - 2`): also stops at M2x1. Rewritten as `> v_today - 1`, which means the same thing for dates: all 230 behavioural checks pass and only the body-hash pin (H5a) objects, as it should for an equivalent rewrite.
- **The aging is honest.** `age_history('ad', 1)` moves the row's time back 24 hours and puts the add-only trigger back as built; the session runs in UTC, so that is always the previous UTC date whatever the hour. M2x1 depends on the aging, which is its purpose (standing for yesterday).
- **Nothing missing that I would hold the mirror for.** The one unheld property remains seq order against time order (declined, reason accepted).

## Residuals

R1–R8: none blocking. R1 (UTC days) now has its compensating rule on the record (AC-69), subject to S1's wording.
