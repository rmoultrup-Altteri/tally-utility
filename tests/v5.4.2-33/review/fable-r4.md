# Fable review: v5.4.2-33 r4 — program enrollments

**Date:** 2026-12-19 (UTC date during the probes: 2026-12-20). **Verdict: ready.**

My round-3 should-fix is closed for every shape I tried: an operator can no longer replace a real payment plan with one the customer has already failed and breach it the same day. The rule Ryan chose (a missed installment fell due on or after the day the plan was recorded active, and before the breach) holds in every path I could find, and the recorded day cannot be typed by anyone. The load window's closure is now a fact the database writes at once; I found no way to move a passed go-live without it, and no way for the application to write, change or remove it.

Nothing is blocking. One should-fix, in the tests only: no battery check holds the closing trigger's main branch, the one every utility created from now on will take. Notes follow, the first of which Ryan should read: the "not until tomorrow" wait is a UTC midnight, which for a Texas utility is 6 pm.

## How this was checked

- The eight frozen md5s and the brief's own md5 match.
- Clone `rv33fable4` (TEMPLATE tally; TEMP revoked from PUBLIC, tally_app, tally_core). Frozen r4 applied strictly twice: first run clean, second skipped by its marker. Clone dropped at the end, the files copied into the container removed, `git status` clean apart from this report.
- Reproduced: `battery-33` 238 PASS, rolled back; ported batteries on the clone: -19 172, -25 351, -26 424, all PASS; `enrollments-33-frozen-r4.sh rv33fable4` 20 legs PASS. Battery before races; the clone re-created before the probes. Not run, per the brief: `mutations-33.py`, `ci.sh`.
- Probes: the battery's own helpers and fixtures (lines 69–266), then my statements in BEGIN … ROLLBACK, as `tally_app` under `app.user_id` (operator, supervisor, platform admin) or as the owner for replica mode. "Recorded a day ago" is made as the battery makes it: the owner ages the activation event (or the go-live history row) with the append-only trigger off and on again.
- One two-session probe on committed rows of a utility of my own in the clone.
- One test-strength probe: the closing function replaced inside a transaction that ran the frozen battery and rolled back; the function's hash matched the pin afterwards and the invariant passed.
- Aside: two `crystaldba/postgres-mcp` containers were running on the host again. They did not disturb the runs.

## Round-3 findings

| r3 finding | Closed? | Evidence (executed unless marked) |
|---|---|---|
| An operator alone ends a real plan's protection through a backdated renewal, or one due today breached today (my S1, Opus S3) | **closed** | See "The plan rule in detail". Both r3 shapes refused [P4b], in origin and replica mode, with a typed `recorded_at`, as a load, and naming another plan's installment. What remains is the wait itself (N1). |
| One statement moves a passed go-live and loads (Codex B1) | **closed** | Platform admin through the app, origin mode: the move in a CTE and the load in the main statement; the load in the CTE and the move in the main statement; cleared to NULL in a CTE. All refused [M2]. The battery's M2t covers the owner under replica mode. |
| An operator's typed history row closes or breaks loading (my S2, Codex S1, Opus S1) | **closed** | M2 reads only the closures table. A closure typed directly is refused for an operator (battery H5m), a platform admin, a platform admin inside a CTE of a tenants update, and the owner under replica mode. The closing trigger reads only recorder rows, and a platform admin cannot insert a row with source `trigger` (refused by the source guard). |
| A go-live typed in the past and corrected at once closes loading for good (my N1, Opus S2) | **closed** | A utility whose go-live was typed today as 400 days ago, moved later the same day: no closure, a load admitted. A utility with go-live in 30 days mistyped to last year and corrected the same day: no closure, a load admitted. The same first utility with its history row aged one day: closure written, load refused. One rare false closure remains (N3). |
| Existing closures at apply | **as stated** | Read, not executed (the template has no tenants): the backfill takes recorder rows only, guards the date text before casting, and is labelled an approximation. |
| Pins (my N2) | **closed** | The invariant refuses (0LP01) each of: the closing trigger disabled, dropped, or re-created as AFTER; its function body replaced; the written-once trigger disabled; the closures' no-truncate trigger dropped; an extra trigger on closures; UPDATE on closures granted to the app; row security off; the history's source guard disabled; the history's no-truncate trigger dropped. DELETE on the history granted to the app is caught by -21's retention invariant. Two things on `tenants` are not pinned (N4). |
| The closing edge of go-live (my N6) | **closed** | Battery M2v (go-live yesterday: a load refused). |
| Notes (my N3, N5; Opus N1) | **closed** | The header carries them. |

### The plan rule in detail

Operator of a utility live for 400 days. The customer has a real plan PA (installments due in 30 and 60 days). Controls: the operator's cancel is refused [S4a]; a breach for late payments with no evidence is refused [P4c].

| Shape | Result |
|---|---|
| PS renews PA, starts 30 days ago, one installment due 29 days ago; activated; breached today for it (r3 shape a) | activation admitted, breach refused [P4b] |
| PS starts today, installment due today; breached today (r3 shape b) | refused [P4b] |
| PS with two installments, due yesterday and today; breached today naming either | both refused [P4b] |
| the breach dated tomorrow | refused [S5a] |
| the breach recorded as a load, dated today or 20 days ago | refused [M2] (live utility) |
| the breach naming PA's installment | refused [P4b] |
| the activation event inserted with `recorded_at` typed 40 days ago, then the breach | the stored time is the database's; breach refused [P4b] |
| the app updates the activation's `recorded_at` | refused (no UPDATE privilege) |
| PS's installment date edited after activation | refused [P3c] |
| a second activation event for PS | refused [S3] |
| owner under replica mode: the same breach; `recorded_at` typed on the activation; `recorded_at` updated | refused [P4b]; stamped by the database; refused [S1d] |
| a utility 30 days before go-live: PA live, PS activated as a load | refused [M3] (the superseded event on PA would be a load after live history) |
| the same, PS activated live, then breached as a load | refused [M3] |
| the same, PS breached live for an installment due before it was recorded | refused [P4b] |

**One activation event per enrollment, in every path.** Active is entered only from pending and never re-entered [S3]; a row born active and a direct status update are refused in both modes (r3). Across all probes, including renewals, loads and replica mode, the most activation events any enrollment had was one. `recorded_at` is overwritten with `now()` by the ALWAYS trigger and the row cannot be updated by anyone short of the owner disabling the append-only trigger.

**Loads keep the old rule, and that is safe.** A load is refused on a live utility [M2] and on any enrollment with live history [M3], and a load renewal cannot supersede a plan that has live history (above). Before go-live a load needs no supervisor anywhere, by design.

---

## Blocking

None.

---

## Should fix

### S1. No battery check holds the closing trigger's main branch — executed

The closing trigger writes a closure when a passed go-live is moved and either (a) a recorder row set that date on an earlier day, or (b) the utility has no recorder rows at all. Every closure the battery produces (utilities a4 and a9) comes through (b), because those fixtures are created with the recorder switched off. Every utility created from now on will have recorder rows, so (a) is the branch production will take.

I replaced the function with branch (a) removed (`AND (false AND EXISTS (…`) and ran the frozen battery in the same transaction: 224 checks passed, every M2 check among them, and the first failure was H5a, the invariant's pin on the function body, which catches any change of body and says nothing about behaviour. So a wrong value comparison in (a) (for example a different JSON form of the date than the recorder writes) would pass every functional check.

The branch does work today: a utility whose go-live row was aged one day, then moved by a platform admin, got its closure and its load refused (my probe t2).

**Fix:** one check and one mutation. A utility created with the recorder on and a passed go-live, its history row aged a day as the owner (as `age_active` does for events), then moved later: a load is refused [M2]. Mutation: branch (a) removed, caught at that check.

---

## Notes

- **N1. "Not missed until tomorrow" means UTC tomorrow, which is 6 pm in Texas — executed by aging, the clock itself not moved.** A renewal recorded yesterday with an installment due that same day is breached today by the operator alone: PA superseded, PS breached, protection flag false, every event by the operator, no evidence. That is Ryan's rule working as written, and it is the wait I said in round 3 the schema cannot remove. What the decision record does not say is how short the wait can be. Days are UTC dates (residual R1), so an operator who enters the renewal at 5:55 pm Central with an installment due that day can breach it at 6:01 pm, when the UTC date turns. The same edge touches honest use: the core's automatic breach run, if it runs after 6 pm Central, would breach a customer who still has until local midnight to pay. I do not ask for a change in this patch (the cure is utility-local days, which is R1's question, not -33's). I ask for one line in the header's residuals and one in the decision record, so the core's breach run is written to wait for the utility's local day to end.
- **N2. A miss from before the plan was recorded can never be counted — executed.** A plan loaded before go-live whose installment fell due before the load, and a live plan entered late: a live breach for that installment is refused [P4b]. The decision record accepts this cost. The remedies work: before go-live the breach is recorded as a load (admitted); after, as late payments or new arrears with a reference (admitted, any user). An active plan with no activation event at all (only possible for rows older than the patch; the template has none) is refused the same way, and its message prints an empty day.
- **N3. One false closure remains — executed.** A go-live D set while it was still ahead, moved away before it came, and then, after D has passed, mistyped back to D and corrected the same day: a closure is written, because an old recorder row with the same value exists. The date was never in force on the day it passed. It fails closed, needs a platform admin to retype an old date exactly, and the remedy is the ordinary path. A header line at most. Also predicted, not executed: a past date typed just before midnight UTC and corrected just after counts as in force "before today" and closes.
- **N4. Two things on `tenants` that M2 now leans on are not pinned — executed.** With -12's go-live trigger (`a_enforce_tenant_cutover_date`, the rule that only the platform sets the date) disabled, all 13 `assert_*_invariants()` still pass. And an extra BEFORE trigger added to `tenants` is not noticed (the invariant pins named triggers there, not the exact set); one sorting after the closing trigger could change the date after the closure was judged. Both are owner-only DDL, and the first is -12's gap, not r4's.
- **N5. Ways to change the go-live that might skip the trigger: none found — executed.** INSERT … ON CONFLICT DO UPDATE, MERGE, a multi-column assignment from a subquery, a clear to NULL, a move to another passed date and then to a future one, the owner under replica mode: each wrote the closure and the next load was refused. Setting the date to itself writes nothing, correctly. No function other than the closing trigger writes the closures table, no function other than the recorder writes the history, and no function assigns `cutover_date` (catalogue search). COPY cannot update. The recorder's stored form of the date equals `to_jsonb(date)` (probe t2 matched a real recorder row).
- **N6. The depth fence — executed and read.** `tally_app` has no TEMP and no CREATE on `public` in the clone. Seven trigger functions run dynamic SQL; each builds a SELECT or a LOCK from trigger arguments or catalogue names, none an INSERT, so none can carry the application to depth 2 on the closures table.
- **N7. Nothing legitimate refused — executed.** A go-live moved from 30 to 40 days ahead; a utility with none given one; a go-live moved on its own day; a go-live of yesterday typed today and corrected: no closure in any, loads admitted where the date allows. A tenant admin moving the go-live is refused by -12's rule, as before. A plan with a down payment due before its start activates (battery P3g).
- **N8. Concurrency — executed.** Session A (owner) moves a passed go-live and holds four seconds. Session B (operator): a load is refused at once [M2] on the old, passed date, without waiting; a live event waits on A's lock on the tenant row (the foreign key's share lock against -12's FOR UPDATE) and completes when A commits; a load after the commit is refused by the closure, which the operator can see. B holds its enrollment and customer while waiting for the tenant, and A takes neither, so there is no cycle. The lock order rule is unchanged; the closing trigger adds an insert under a tenant lock A already holds.
- **N9. Tests, smaller.** The refusal side of P4b's lower edge is tested 29 days out (P4h), not one day out: `>= v_recorded - 1` would pass the battery. My probe (due the day before recording: refused; due on the day: admitted) shows the edge is right today. The mutations, read against the source and not run: M88–M88d each change one edge and name the check that sits on it; M86b, M86c, M86e are caught on the refusal side by M2s and M2o for the right reason; M86h holds branch (b). None passes for a wrong reason that I can see; S1 is the missing one.
- **Residuals R1–R8:** none blocking. R1 gains weight from N1.

## Answers to the brief's questions

1. **Round-3 findings closed?** Yes, all. The plan finding is closed for every shape tried; the wait that remains is the rule itself (N1).
2. **A new path, or a legitimate refusal?** No new path around a rule. One rare false closure (N3); misses from before recording cannot be counted, as the decision accepts (N2).
3. **Earlier patches:** the three ported batteries pass and all 13 invariants pass at apply. -12's go-live rules still run first and still refuse a tenant user. Nothing pins -12's trigger (N4).
4. **Concurrency:** the lock order holds (N8).
5. **Tests:** the closing trigger's main branch has no check (S1); P4b's lower edge is loose by a day on the refusal side (N9). No new check is weaker than its label otherwise.
6. **Residuals:** none blocking.

## The brief's particular calls

- **P4b's recorded day:** exactly one activation event per enrollment in every path, and its time is the database's stamp, in both modes.
- **The closing trigger:** no way found to change the go-live without it (N5). The "in force before today" test is sound against the recorder's real rows; its two soft spots fail closed (N3).
- **The depth fence:** no other trigger takes the application to depth 2 on the closures table (N6).
- **Anything legitimate refused:** a plan entered late whose customer had already missed cannot be breached for that miss, by decision (N2); a go-live moved before it comes and a utility with no go-live are untouched (N7).
