# Fable review: v5.4.2-33 r3 — program enrollments

**Date:** 2026-12-17 (UTC date during the probes: 2026-12-18). **Verdict: ready.**

My round-2 blocker is closed: under replica mode two enrollments of one type can no longer both be active, for every statement shape I tried and for two sessions racing. Nothing I found in round 3 is blocking. Two should-fix items remain, and I would rather they were settled before the mirror than after, since `tu.sql` is append-only:

- An operator alone can still end a payment plan's protection with no supervisor and no evidence, by renewing the plan with one the customer has already failed and recording the breach. Round 3 closed the one shape I showed in round 2; two neighbouring shapes still work.
- Any user of a utility can permanently close that utility's load window with one insert, because the go-live history the new check reads is a table the application may write.

I rank the first as should-fix, as I did in round 2, and not as blocking: it is the same path at the same severity, and whether an operator may replace a plan's schedule alone is a policy call for Ryan, not a defect in what r3 set out to build.

## How this was checked

- The eight frozen md5s and the brief's own md5 match.
- Clone `rv33fable3` (TEMPLATE tally; TEMP revoked from PUBLIC, tally_app, tally_core), frozen r3 applied strictly twice: first run clean, second skipped by its marker. Clone dropped at the end; the files copied into the container removed; `git status` clean.
- Reproduced: `battery-33` 220 PASS, rolled back; ported batteries on the clone: -19 172, -25 351, -26 424, all PASS; `enrollments-33.sh rv33fable3` 20 legs PASS (host load about 3.3). Battery before races, then the clone re-created for the probes. Not run, per the brief: `mutations-33.py`, `ci.sh`.
- Probes: the battery's own helpers and fixtures, then my statements, in BEGIN … ROLLBACK; as `tally_app` under `app.user_id` (operator, supervisor, platform admin), or as the owner for replica mode. Utilities: T1 live 400 days, T2 no go-live date, T5 go-live in 30 days, and one I added that went live yesterday.
- The race probes used committed rows of a utility of my own in the clone (200 customers, two pending enrollments each).
- Proposed fixes were measured by replacing the event trigger inside a rolled-back transaction; the clone's function hash matched the invariant's pin afterwards.
- Aside: two `crystaldba/postgres-mcp` containers were running on the host during the review (the leak CLAUDE.md warns about). They did not disturb the runs.

## Round-2 findings

| r2 finding of mine | Closed? | Evidence (executed unless marked) |
|---|---|---|
| B1 under replica mode two enrollments of one type both active | **closed** | See "B1 in detail" below: 12 single-session shapes, 5 two-session legs, 120 simultaneous pairs. |
| S1 (first half) a breach for new arrears or late payments cites nothing | **closed** | Operator on a live plan: `new_arrears` with no evidence, `late_payments` with evidence `.`: refused [P4c]. With a reference: admitted (Ryan's call: any user). A load breach on a live utility: refused [M2]. The load exemption is right: a load already skips the supervisor and evidence everywhere, and M2 and M3 keep it before go-live and off anything recorded live. |
| S1 (second half) a plan born overdue, then breached "in the data" | **closed only for the shape tested** | The round-2 shape (start today, installment due yesterday) is refused [P3f]. Two neighbours are admitted: see S1. |
| S2 eight r2 guards with no named check | **closed** | Each has a check (ER8b, M2p, M2q, S6u, S6v, S6w, S6x, S6y) and a mutation that changes exactly the line I changed in round 2 (M79b, M89, M90, M91, M92, M93, M94, M95). Read against the source; the runner not run. |
| N2 an added unique index on events not refused | **closed** | H5k; the invariant compares the events' index list exactly, both directions. |
| N3 go-live moved later reopens loads | **closed** | Passed go-live moved later by the owner, by a platform admin through the app, and by the owner under replica mode (the recorder is ENABLE ALWAYS: the row `"2026-12-17" -> "2026-12-28" trigger` was written): a load is then refused [M2] each time. Also at the tight edge the battery does not test: a go-live of yesterday moved to +10. Cleared to NULL: battery M2m. See S2 and N1 for what the history leg costs. |
| N1 NULL `is_load`, N4 UTC, N5 loads before go-live, N6 mutual pending pair, N7, N8 | as stated in r2 | N6 under replica mode: both activate in turn, one superseded, one active. The header now carries the notes. |

### B1 in detail

All under `session_replication_role = replica`, as the owner with `app.user_id` set, unless marked.

| Shape | Result |
|---|---|
| two activations, two statements (stay) | refused [S6f] |
| one INSERT carrying two activation rows | refused [S6f] |
| a writable CTE activating one, the main statement the other | refused [S6f] |
| two data-modifying CTEs under a SELECT | refused [S6f] |
| a pending enrollment retyped onto the active one's type, then activated | refused [S6f] |
| an active enrollment retyped onto another active one's type | refused [F1] |
| two payment plans, one multi-row insert | refused [S6f] |
| two load activations of one type (no go-live date) | refused [S6f] |
| a second renewal of an already superseded predecessor | refused [S6f] |
| a direct status update; a row born active | refused [S2a], [S2b] |
| a renewal | admitted: predecessor superseded, successor active, flag true throughout |
| origin mode, two activations; the same with the caller deferring all constraints first | refused 23P01 by the constraint |

Two sessions, session A holding its transaction open three seconds, B arriving after one:

| Leg | B waited on | Outcome |
|---|---|---|
| replica, moratorium, A commits | A's transaction (the customer row) | B refused [S6f]; one active |
| replica, budget billing (not protective), A commits | the same | B refused [S6f]; one active |
| replica, A rolls back | the same | B admitted; one active |
| origin, protective and not, A commits | the same | B refused 23P01; one active |

Then 120 pairs fired at once with no hold (80 under replica mode, 40 in origin mode): 120 customers with exactly one active, none with two, none with none. Errors: 80 [S6f], 40 from the constraint, no deadlock.

Why it holds: the successor's status update fires the flag recompute, which always rewrites the customer row, whatever the program type. The second session therefore waits on the customer before it reaches S6f, and S6f is a new statement under READ COMMITTED, so it sees the first session's committed row. The lock order (enrollment, predecessor, customer) is unchanged.

One shape S6f does not cover, and I do not ask it to: under replica mode foreign keys are off, so an enrollment can carry another utility's id for the same customer, and then two of one type are active (executed). The base's unique index had the same key (utility, customer, type), so this is not something -33 changed.

---

## Blocking

None.

---

## Should fix

### S1. An operator alone still ends a payment plan's protection: P3f closes one shape of three — executed

Operator of a live utility; the customer has an active plan PA (two installments, due in 30 and 60 days). The operator is refused a cancel [S4a] and a breach with no evidence [P4c], as intended. Then:

```
(a) PS renews PA; PS starts 30 days ago; its one installment (1.00) was due 29 days ago
    activate PS, dated its start                        admitted
    breach PS, missed installment, today                admitted
    PA superseded | PS breached | flag false | four events, all by the operator, no evidence

(b) PS renews PA; PS starts today; its one installment is due today
    activate PS                                         admitted
    breach PS the same day, missed installment          admitted
    PA superseded | PS breached | flag false
```

Why they pass: P3f compares the first installment with the plan's start date, and an activation may be backdated (design S5: a move into active may be backdated, fail toward protection). So "never born overdue" holds only for a plan that starts today or later. And P4b counts an installment due today as missed today.

The harm is only through the renewal. A fresh junk plan breached at once lifts nothing the customer had before. What is lifted is PA, a real plan, replaced by terms the customer has already failed.

Options, each measured or marked:

1. **P4b strict** (`due_date < effective_date`): an installment is missed only after its due day. Measured: shape (b)'s breach is refused. Plainly right on its own; an installment due today can still be paid today.
2. **P3f against today as well** (for a non-load, first installment due on or after today). Measured: shape (a) refused. But it also refuses a legitimate plan entered three days after it began with a down payment taken at signing, and the battery's own main plan fixture (EP: first installment due ten days ago) would need re-dating. I do not recommend this form.
3. **Gate the renewal, not the birth** (predicted, not measured): a non-load renewal of an *active* payment plan whose first installment is due on or before today counts as a lift, like the shorter-renewal gate [S6d]: supervisor and evidence. Fresh backdated plans stay allowed.

Even with 1 and 3, an operator can renew PA with a plan due tomorrow and breach it the day after. The schema cannot judge whether a schedule is fair; what it can say is who may replace an active plan's schedule. That is a question for Ryan, of the same kind as round 3's item 3: may any user replace an active payment plan with a new schedule, or is that a supervisor's act? Until he answers, the header should carry it as a residual (R9: a renewal's end date is gated, its schedule is not), and options 1 and 3 close the same-day shapes.

**Tests missing:** a backdated renewal whose installment is already due; a breach on the installment's own due day (boundary, both sides).

### S2. Any user of a utility can close its load window for good, with one insert — executed

M2's new leg reads `tenant_configuration_history`. The application may insert into that table directly: `tally_app` holds INSERT, and the table's own guard refuses only the sources `onboarding` and `trigger`, leaving `manual` and `backfill` open to a direct insert. Row security limits the user to their own utility.

```
operator of T2 (no go-live date; loads admitted: control)
  INSERT history (T2, 'cutover_date', old "2000-01-01", new null, source 'manual')   admitted
  a load on T2, by the operator, by the supervisor                                   refused [M2]

  the same with old value "soon", source 'backfill'                                  admitted
  a load on T2                                    22007 invalid input syntax for type date: "soon"
```

The history is append-only for every role, so nothing short of the owner disabling a trigger undoes it. The second form is worse to meet: every load for that utility fails with a date-parsing error that names no rule.

It fails closed: the forgery can only shut the window, never reopen it, so no protection is lifted. That is why it is not blocking. But it is the case lesson `app-written-logs-are-not-guards` describes, and a migration that cannot be finished is a real cost.

**Fix, measured:** add `AND h.change_source = 'trigger'` to the leg. Only the recorder can write that source (the guard refuses it to a direct insert). With it: both forged rows are ignored and the load is admitted; a real move (owner, platform admin, replica mode) still closes the window. M2 then also rests on `guard_tenant_configuration_history_source`, which is ORIGIN only today and pinned by no invariant; pin it with the recorder.

**Test missing:** an application-written history row does not close the window.

---

## Notes

- **N1. The closure is permanent, including after a typing mistake — executed.** A platform admin sets T5's go-live to last year by mistake and corrects it to 30 days ahead in the same transaction: loads on T5 are refused from then on, though go-live is a month away. The check cannot tell a mistake from a real go-live, and failing closed is the right default. It needs one header line and a line in the platform's runbook: a past go-live date, once saved, ends loads for that utility; the remedy is the ordinary path through its gates.
- **N2. Nothing pins the history table's append-only trigger — executed.** With `enforce_tenant_configuration_history_immutable` disabled, all 13 `assert_*_invariants()` still pass. M2 now rests on those rows surviving; -33 pins the recorder and should pin this too. Owner-only DDL.
- **N3. A change made in a transaction that began before go-live day ended (predicted).** `effective_from` is the transaction's start. A platform admin who opens a transaction on go-live day and commits the move after midnight UTC leaves a row dated go-live day, which does not close the window. It needs a platform admin holding a transaction across midnight; a header line at most.
- **N4. P3f refuses a plan whose first installment falls before its start date — executed.** A plan that starts in two weeks with a down payment due today is refused. The plan r3 rule ("a schedule's dates follow its start") intends this; the core should enter the plan's start as the day of the first installment. It applies to loads too: an old system that recorded a start after the first payment will need its start moved at load.
- **N5. A plan may be activated today with a start date in the future — executed, unchanged from r1.** The enrollment is active and the flag true at once, two weeks before its start. Fails toward protection; noted because P3f now reasons from the start date.
- **N6. The closing side of M2's boundary has no check.** M2l moves a go-live 300 days past; M2o covers the same-day side. A go-live of yesterday moved later is refused (executed), but no battery check or mutation holds that edge.
- **N7. Nothing legitimate refused that the plan did not intend**, beyond N1 and N4 (executed): a renewal under replica mode; a load before go-live; a breach with a reference by an operator; a missed-installment breach with no reference; a plan backdated three days with its first installment on its start.
- **N8. Mutations, read against the source.** M32 now removes the constraint's width and S6f together, and M85 removes S6f alone under replica mode: that split is right, since S6f backs the constraint in origin mode too (my origin-mode probes were refused by the constraint first, 23P01, as the brief says). M86 and M86b change the history leg and its boundary; M87c the load exemption. I found none that would pass for the wrong reason. Not executed, per the brief.
- **Residuals R1–R8:** none blocking. R8 (a breach's evidence is the recorder's reference) is stated as asked. S1 asks for an R9.

## Answers to the brief's questions

1. **Round-2 findings closed?** All but one. The born-overdue plan is closed for the shape tested and open for a backdated start and for a same-day breach (S1).
2. **A new path, or a legitimate refusal?** No new path around a rule. One new way to refuse something legitimate: an application-written history row closes loads for good (S2), and a corrected typing mistake does the same (N1).
3. **Earlier patches:** the ported batteries pass; the 13 invariants pass at apply. M2 now rests on -12's history table, two of whose triggers nothing pins (S2, N2).
4. **Concurrency:** the lock order holds. Two concurrent activations of one type cannot both pass S6f in either mode: both serialize on the customer row before the check (B1 in detail). M2's history read takes no lock and needs none: a move can only close the window, and an uncommitted move leaves the old, passed date in force.
5. **Tests:** missing checks named in S1, S2 and N6. No new check weaker than its label.
6. **Residuals:** none blocking.

## The brief's particular calls

- **S6f under concurrency:** no, two activations cannot both pass it (executed, both modes).
- **Is the history a sound basis?** The database writes it in every mode, and a go-live cannot be moved without a row (the recorder is ALWAYS, on INSERT and UPDATE; the application cannot update or delete rows). It can be *added to* by the application, which is S2. It is not pinned against deletion, which is N2.
- **P4c's load exemption:** right.
- **P3f and legitimate plans:** a down payment due before the plan's start is refused (N4); a backdated plan is admitted, which is what leaves S1 open.
