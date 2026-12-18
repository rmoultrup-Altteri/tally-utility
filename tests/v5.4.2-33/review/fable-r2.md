# Fable review: v5.4.2-33 r2 — program enrollments

**Date:** 2026-12-17 (UTC date during the probes: 2026-12-18). **Verdict: not yet.**

Every round-1 finding of mine is closed, for every role and statement shape I tried again. One blocking item remains, and it is narrow: under replica mode (a superuser's history load) the one-active-per-type rule is no longer enforced at all, because -33 turned the unique index into a deferrable constraint whose recheck trigger does not fire in that mode. It is the same class as the replica-mode finding the r2 plan itself ranked blocking (item 5), it fails toward protection, and the measured fix is one statement. If Ryan holds that replica-mode loads are out of scope, this drops to a should-fix and the verdict is "ready".

## How this was checked

- The eight frozen md5s and the brief's own md5 match.
- Clone `rv33fable2` (TEMPLATE tally; TEMP revoked from PUBLIC, tally_app, tally_core), frozen r2 applied strictly twice: first run clean, second skipped by its marker. Clone dropped at the end; the files copied into the container removed.
- Reproduced: `battery-33` 196 PASS, rolled back; `enrollments-33.sh rv33fable2` ER1–ER8, 17 legs PASS (ER2d included: no deadlock); ported batteries on the clone: -19 172, -25 351, -26 424, all PASS; the 13 `assert_*_invariants()` pass at apply. Not run, per the brief: `mutations-33.py`, `ci.sh`.
- The races commit rows, so the battery no longer runs on a clone after them (duplicate `customers_pkey` at its fixtures). I re-created the clone before the later probes. Worth one line in the brief's "How to probe": battery first, or a fresh clone.
- Probes: as `tally_app` under `app.user_id` (an operator, a `tenant_admin`, a platform admin), or as the owner for replica mode, each in BEGIN … ROLLBACK. Utilities: T1 went live 400 days ago, T2 has no go-live date, T3 goes live today.
- Test-strength probes: I applied single-line changes to the two trigger functions in my clone (CREATE OR REPLACE, restored after, invariant and battery re-checked clean) and ran the frozen battery against each. This is not the mutation runner.

## Round-1 findings

| r1 finding | Closed? | Evidence (executed unless marked) |
|---|---|---|
| B1 a status moved with no event (`ON CONFLICT DO NOTHING` on an existing event id) | **closed** | Same statement on an active enrollment: `completed`, events `active, completed`. A `MERGE … WHEN NOT MATCHED THEN INSERT` keeps its event too. A NULL `is_load` or NULL date with ON CONFLICT is refused (NOT NULL / S4a), nothing moved. |
| B2 `is_load` after go-live lifted a protection | **closed** | T1: a load cancel dated go-live day, or today, by the operator and by a platform admin: refused [M2]. A load after a live event: refused [M3] (T2). |
| B3 `completed` ended any protection | **closed** | Operator on a bankruptcy stay: `completed`, `expired`, `canceled` all refused [S4a]. The two-row activate-and-complete statement on a moratorium: refused, enrollment still pending. |
| S1 a lift dated in the future took effect today | **closed** | Lapse dated tomorrow [S5a]; lapse today on the end date [S4d]; notice sent today or tomorrow [S4e]; lapse dated yesterday [S5a]; supervisor's cancel dated 2099 or yesterday [S5a]; breach dated +30 on an installment due then [S5a], dated today [P4b]. A lapse dated today, one day past the end, notice yesterday: admitted. |
| S2 a renewal shortened a protection with no supervisor | **closed** | Event-type stay renewed by a calendar successor ended yesterday, operator: refused [S6d]. Not shorter and admitted for an operator: an event-type successor; a calendar successor with no end; the same end date. Dates cannot be edited after activation [F1]. |
| S3 lock order (customer before predecessor), deadlock | **closed** | ER2d reproduced: the renewal waits on the held predecessor, no deadlock. The code takes the enrollment, the predecessor, then the customer. |
| S4 a pending type changed after things hung on it | **closed** | A plan named by a hold, a hold with its link, link cleared in the same statement, an upsert's DO UPDATE: all refused [F2]. Retype-and-link in one statement to another customer's plan: [P6a]. ER7, ER7b reproduced. |
| S5 `program_types` grants unpinned | **closed** | H5i in the battery; the table is in the invariant's list. |
| N2 a superuser load must set `app.user_id` | closed | header line |
| N4 who records the core's lapses | closed | header line |
| N5 column grants, older constraints unpinned | **closed** | H5e–H5h; dropping NOT NULL on `is_load` is refused by the invariant (it matters: see N1). |
| N6 the -19 port matched on SQLSTATE alone | closed | battery-19 r2 diff matches on CI-062; 172 PASS |
| N7 ER2b's label | closed | relabelled |
| N8 a hold may name a plan in any status | closed | header line (R5) |

---

## Blocking

### B1. Under replica mode two enrollments of one type are both active: the one-active rule is not checked at all — executed

Before -33 the rule was a unique index, which PostgreSQL enforces in every mode. -33 replaces it with a deferrable exclusion constraint. A deferrable constraint never refuses at insert time; a conflict is handed to an internal recheck trigger (`Unique_ConstraintTrigger_NNN` on `customer_program_enrollments`), and that trigger is enabled for ORIGIN only (`tgenabled = 'O'`, read from the clone). Under `session_replication_role = replica` it never fires.

```sql
-- owner, app.user_id set, SET LOCAL session_replication_role = replica
x1: bankruptcy_automatic_stay, activated
x2: bankruptcy_automatic_stay, same customer, no renewal link, activated
```
```
replica x1,x2                      active|active
(back in origin mode) actives of one type for the customer:  2
assert_enrollment_guard_invariants()   passes
```

The same with two payment plans (each with its own terms): two active plans for one customer; a supervisor's cancel of one in origin mode leaves the other active. Controls: the same two activations in origin mode are refused (`idx_cpe_one_active_per_type`); a plain partial unique index (the base's shape) refuses the duplicate under replica mode.

Why I rank it blocking: the r2 plan ranked "replica-mode history loads lean on ORIGIN-only checks" blocking (item 5) and r2 moved the renewal's identity and the customer freeze onto ALWAYS triggers for that reason. This is the third ORIGIN-only check on the same path, and -33 itself made it so; the brief's row "closed for replica mode" holds only for the two shapes tested (S6r, F1h). It is narrow: a superuser, replica mode only, and the result fails toward protection (the flag stays true). It lifts nothing.

**Fix A, measured:** `ALTER TABLE public.customer_program_enrollments ENABLE ALWAYS TRIGGER "Unique_ConstraintTrigger_NNN"` (name looked up from `pg_trigger`). With that in the clone, under replica mode: the second active is refused by the constraint, and a renewal still swaps (`x1 superseded, x3 active`). The invariant would need to pin that internal trigger's mode (it skips `tgisinternal` today).
**Fix B, predicted:** in the event trigger, after the move, refuse if another active row has the same utility, customer and type; the trigger is already ALWAYS and holds the customer's lock by then. No catalog-name lookup, and a mutation can test it.
**Missing test:** two activations of one type under replica mode.

---

## Should fix

### S1. `breached` is now the one way an operator ends a payment plan's protection alone, and its "evidence in the data" is data the same operator can write — executed

Plan item 3 gated `completed` and kept `breached` ungated "because the breach's evidence is in the data". Two shapes show that this holds for neither kind of cause:

```
operator, live plan p (installment due in 30 days)
  cancel p / complete p                         refused [S4a]
  breach p, cause new_arrears, no evidence      admitted -> breached, flag false
```
Nothing in the data is read for `new_arrears` or `late_payments`. And for `missed_installment`:

```
operator: s renews p; s's terms 1.00, its one installment due yesterday; activate s (admitted: not "shorter")
operator: breach s, missed_installment, that installment          admitted
p superseded | s breached | flag false      recorders: operator ×4, no evidence_ref
```

In round 1 I agreed breach was rightly ungated; with completion now gated, breach is what the refused operator reaches for (lesson `guard-the-act-not-the-label`). I do not rank it blocking because a breach is the automatic path (CCK-15: no operator gate), the core records through `tally_app` under a user so a supervisor gate would stop the core's own run, and "schema represents, core evaluates" puts the finding in the core. But it should not ship as a silent gap:

- State it as a residual (R8): a breach's cause is the recorder's claim; only a missed installment's due date is checked.
- Cheap and in the schema's remit (predicted): at activation, refuse a plan whose first installment is due before its start date [P3], so a plan cannot be born overdue. A loaded plan keeps its real dates.
- It is a question for Ryan as a default, like items 3 and 4: may any user of the utility declare a payment plan broken, or does a breach for new arrears or late payments need an evidence reference?

### S2. Eight single-line changes to r2's new guards pass the battery, and the races do not reach them — executed (battery), by inspection (races)

Each change below, applied alone, passes 187 battery checks; the first and only failure is H5a, the body-hash pin, which the runner's own rule counts as missed ("a mutation only the invariant catches is missed"). The races use no `is_load`, no link under REPEATABLE READ, and only longer, protective, calendar renewals of the same customer.

| Change | What is untested |
|---|---|
| the link half of the READ COMMITTED pin dropped from the lifecycle trigger | a hold linked to a plan under REPEATABLE READ (M79 removes both halves at once; ER8 retypes only) |
| the nested `superseded` event never a load (`NEW.is_load` → `false`) | the brief's "carries the activation's `is_load`": no load renewal exists in the battery |
| a load renewal made to meet the shortening gate (`NOT NEW.is_load` dropped) | the same |
| an event-type successor with an end date counted as shorter (`v_e.expiry_type = 'calendar'` dropped) | "ends earlier" for a calendar predecessor and an event successor |
| S6c's customer leg dropped | under replica mode, a renewal across customers (M74 tries the type leg only) |
| S6c's utility leg dropped | the same, across utilities |
| the shortening gate applied when the predecessor is not active | an operator activating a shorter renewal of an ended predecessor |
| the shortening gate applied to non-protective types | an operator's shorter budget-billing renewal |

Control: turning the notice bound from `>=` to `>` is caught at S4m, as named. Add a check and a mutation for each row (plan item 11: "every new guard gets a named check and a mutation"). The load-renewal behaviour itself is right (executed on T2: a load renewal skips S6d and its nested event is a load; a load renewal of a predecessor with live history is refused [M3]).

---

## Notes

- **N1. NULL `is_load` — executed, held by the constraint alone.** With `is_load` NULL the trigger's dating rule and every lifting gate evaluate to NULL and are skipped; the insert is then refused by the column's NOT NULL. The invariant now pins that NOT NULL (executed: dropping it is refused), so this is closed, but one `coalesce` in the trigger would make the gates stand on their own.
- **N2. The invariant does not refuse an added unique index on the events table — executed.** `CREATE UNIQUE INDEX … (enrollment_id, to_status)` and the invariant still passes; any second unique key reopens round 1's ON CONFLICT path (the trigger's comment says the id is "the table's only unique key"). Owner-only DDL; pin the events table's index list.
- **N3. Moving go-live later reopens the load window — executed.** T3, go-live moved to yesterday by the platform admin: an operator's load is refused [M2]. Moved to +30 days: the same operator's load cancel of a loaded protection is admitted. Only a platform admin can move the date (an operator is refused, 42501), and only enrollments with no live event are exposed [M3]. The plan's "moving go-live earlier no longer matters" is right; later does. A header line, or leave it to the platform's own rules.
- **N4. UTC (R1) now sits on every end.** An end recorded after 18:00 Central carries tomorrow's date, and must be sent as the UTC date or it is refused [S5a]; a calendar lapse is admitted six hours before local midnight of the last protected day; the load window closes six hours before local midnight of go-live day. R1 covers it; the app contract should say the event's date is the UTC date.
- **N5. Before go-live, or with no go-live date, `is_load` skips every gate including the new shortening gate** (executed, T2: an operator's load renewal replaced an event-type stay with a successor ended yesterday, then lapsed it by a load). As designed [M2]; M3 keeps it off anything recorded live.
- **N6. Two pending enrollments that name each other** (the link is editable while pending; -19's chain check admits it) activate without harm (executed: one superseded, one active). Two sessions activating both at once lock in opposite orders (predicted); the stated retry covers it.
- **N7. Nothing legitimate refused that the plan did not intend** (executed): an operator's same-day end of budget billing; a lapse the day after the end with yesterday's notice; a load on go-live day; a renewal with the same end; an event-type or open-ended successor. Refused by design: any backdated end, a paid-off plan completed by an operator.
- **N8. Earlier patches.** No function in `tu.sql` writes `customer_program_enrollments` or names the old index (grep; the only hit is the index's own creation), so no mirrored code takes a path r2 refuses. The three ported batteries pass.
- **Residuals R1–R7:** none blocking. R1 carries more weight (N4). S1 asks for an R8.

## Answers to the brief's questions

1. **Round-1 findings closed?** All of mine, yes. The replica-mode row (Codex B5) is closed for the two shapes tested and open for the one-active rule (B1).
2. **New path around a rule, or a legitimate refusal?** No new path. Breach is the remaining operator-only exit from a payment plan (S1). Nothing legitimate refused beyond the plan's stated defaults (N7).
3. **Earlier patches:** hold (N8), except the one-active rule under replica mode (B1), which was a unique index before -33.
4. **Concurrency:** the order is enrollment, predecessor, customer everywhere I traced: the event path, the nested supersede, plan rows (share on the enrollment), the link (the hold, then share on the plan, then the customer through the flag recompute). Nothing takes the customer before an enrollment. F2's two interleavings serialize (ER7, ER7b).
5. **Tests:** S2 (eight unreached changes); B1's missing replica test.
6. **Residuals:** none blocking.
