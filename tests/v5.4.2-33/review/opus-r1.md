# v5.4.2-33 r1 review — Opus

**Verdict: not yet.** Three ways around the gates on lifting a protection (B1–B3), each executed as `tally_app` in my clone. The design's shape is sound and well tested. The fixes are small: each is a comparison or a gate inside `enforce_enrollment_event`.

## Setup and reproduction (executed)

- All eight frozen md5s match the brief, and so does the brief's own md5 (`81ee9558bd9bb56cc5b871436bb41c07`).
- Clone `rv33opus` was made from `tally`, with TEMP revoked from PUBLIC, `tally_app` and `tally_core`. The frozen patch was applied strictly twice. Run 1 finished with rc 0. Run 2 printed `v5.4.2-33: already applied … nothing to do`.
- `battery-33`: 155 PASS, 0 FAIL. The ported batteries: -19 172 PASS, -25 351 PASS, -26 424 PASS, 0 FAIL each, all rolled back.
- `enrollments-33.sh rv33opus`: ER1–ER6 all PASS.
- No function other than `enforce_enrollment_event` updates `customer_program_enrollments` (`pg_proc.prosrc ~* 'update …customer_program_enrollments'` returns only it). `tally_app` and `tally_core` have neither CREATE on `public` nor TEMP. So the depth fence admits no other writer of `status`. Nothing mirrored depends on the old `idx_cpe_one_active_per_type`: no ON CONFLICT and no lookup by name.

The probes below use the battery's own prelude and fixtures (lines 1–169: tenant a1 went live 400 days ago, `b1` is an operator, `b2` a tenant_admin of a1, `b4` a platform admin whose user belongs to a2). They run as `SET ROLE tally_app` with `app.user_id` set, and end in ROLLBACK. Scripts: `/private/tmp/claude-501/s/739398442366/scratchpad/rv33/probes{1,2,3}.sql`.

---

## B — blocking

### B1. A lift dated in the future takes effect today: an operator can end a protection months early (executed)

The guard checks `effective_date` only against the end date (S4d), the notice date (S4e) and `>= today` (S5a). It then moves `status` immediately, whatever the date. A lapse effective after a far-future end date therefore passes every gate, and the protection drops on the day it is recorded. The notice can be "sent" today, or on any day the caller names.

```
-- elderly_disabled, end = today+180, active; as b1 (operator)
O1c operator: expired, effective today+181, notice "sent" today => ADMITTED
 o1_status_now | o1_flag_now
 expired       | f
```

The same root cause shows in two more places:
- **A breach citing an installment that is not yet due (P4b):** the due date is compared with the breach's own date, not today.
  `O4e operator: breached missed_installment, effective today+30 (installment due today+30) => ADMITTED` gives `breached | f`.
- **A supervisor's cancel dated next year** ends the protection today: `O5c … canceled effective today+365 with evidence => ADMITTED` gives `canceled | f`.

The damage: `customers.do_not_disconnect` goes false now, so -26's collections decisions see an unprotected customer while the recorded event says the protection runs for six more months. A clerk alone can do this, with no supervisor (R-38 attachment 2). And the lapse comes with no real notice before it (Kyle R-07).

Fix (one place in the guard). A move that lifts a protection takes effect today: `effective_date = v_today`, which is S5a plus "not in the future", because the status moves now. A lapse also needs `notice_sent_on <= v_today` (with today after the end date, which follows). A missed installment needs `due_date <= v_today`. A future-dated end would need a scheduled move the core applies later, which is a later patch's work. Add battery checks for a future-dated lapse, cancel and breach.

### B2. `completed` lifts any protective type with a reason alone, including the event types S4 gates (executed)

Design S4 gates a cancel, and an event-type expiry, behind a supervisor plus evidence. `completed` is open to any type that is active, with no gate at all. An operator can therefore end a bankruptcy stay that they cannot cancel or expire:

```
O2c operator: expired (event) without supervisor => REFUSED 23514 … [S4a]
O2d operator: canceled without supervisor        => REFUSED 23514 … [S4a]
O2e operator: completed, reason only             => ADMITTED
 o2_status | o2_flag
 completed | f
```

A platform admin who is a user of another utility can do the same in utility a1. The S1c check admits any platform_admin, and the S4a gate never runs:

```
Q1c platform admin (a2 user): canceled a1 protection with evidence => REFUSED … [S4a]
Q1d platform admin (a2 user): completed a1 protection             => ADMITTED   (completed, recorded_by = b4)
```

The design justifies the open path as "the customer finished; nothing is lifted against them". That holds for a payment plan paid off. It does not hold for a stay, a moratorium, SCRA or a medical hold, where "completed" simply means "ended".

Fix: admit `completed` only where a completion is defined. Either a `program_types.completion_applies` column (true for payment_arrangement alone, as `breach_applies` is), or, for every other protective type, require the cancel gate (S4a plus S4b). For payment_arrangement, optionally require every installment's due date to be on or before today.

### B3. After go-live, a "load" is still a path around the supervisor gate and the never-retroactive rule (executed)

M2 bounds the load's effective date by `cutover_date`, not the day it is recorded. Years after go-live, any app user can lift a protection that has been live ever since, backdated to go-live, with no supervisor and no evidence:

```
-- a1 cutover = today-400; moratorium active (ordinary activation); as b1 (operator), today:
O3c operator today: is_load canceled, effective cutover date, no evidence => ADMITTED
 o3_status | o3_flag
 canceled  | f
```

This is a supervisor-free, 400-day-retroactive end of a protection. CCK-15's "never retroactive" exists to stop exactly this: a backdated end that appears to authorize a disconnection already done. The battery codifies the hole. Its M2e ("a1: a load dated before go-live, ended by an operator") runs on a tenant that went live 400 days ago. M2g's label says "the go-live exception is spent", but M2g only tests a load dated after go-live.

Fix: the load window closes at go-live. Refuse `is_load` when `v_cutover IS NOT NULL AND v_today > v_cutover`. Also refuse a load on an enrollment that already has a recorded, non-load event, because a load cannot rewrite live history. If late migration batches after go-live are a real need, make that a platform-only act (a platform admin's session), not any app user's. Re-label M2e and M2g, and add a check for a backdated load recorded after go-live.

---

## S — should fix

### S1. A renewal locks the customer before the predecessor, against the stated order; it deadlocks with a writer that follows the order (executed)

The header's order is enrollment, then predecessor, then customer. The renewal path instead runs `UPDATE … SET status = 'active'` on the successor first. That fires `recompute_do_not_disconnect`, which locks the customer row. Only afterwards does it run `SELECT … FOR UPDATE` on the predecessor. The real order is successor, customer, predecessor.

Two sessions in the clone, committed fixtures: E1 active (elderly_disabled), E2 pending and naming E1.
- Session B (supervisor) follows the stated order: it locks E1 `FOR UPDATE`, sleeps, then records a cancel on E1 (which takes the customer).
- Session A (operator) activates E2.

```
B: ERROR: deadlock detected … while locking tuple (0,28) in relation "customers"
   … recompute_do_not_disconnect() … enforce_enrollment_event() line 183
A: INSERT 0 1 / COMMIT   (E2 active, E1 superseded)
```

The retry rule covers the error, but the stated order is false. ER2 and ER2b pass only because each statement takes all its locks together. Fix: lock the predecessor (`SELECT … FOR UPDATE`) before the successor's UPDATE. Then the order matches the rule and M34 becomes meaningful. Add a race leg: B holds the predecessor and then ends it, while A renews.

### S2. A pending plan or hold can be retyped after it was linked, which breaks P3d and P6a (executed)

P6a ("an installment agreement is a payment_arrangement") is checked only when the hold's link changes. P3d ("terms only on a payment_arrangement") is checked only when a plan row is written. While pending, the target enrollment's `program_type` stays editable (F2):

```
R1c medical hold H naming P => ADMITTED
R1d P (still pending) retyped to budget_billing => ADMITTED
R1e activate P as budget billing => ADMITTED      -- P3's schedule check skipped: not a payment_arrangement now
 agreement_type | terms_rows | inst_rows | status
 budget_billing |          1 |         1 | active
```

The same holds in reverse: a pending medical hold carrying a link can be retyped away from `medical_certificate`. The link's target is also read without a lock, so a concurrent retype races it as well.

Fix:
- In `enforce_enrollment_lifecycle`, refuse a `program_type` change while the row has plan rows, or is named by any `installment_agreement_id`, or carries one.
- Re-check P3d at activation: refuse an activation of a non-plan type that has terms or installments.

Smaller and not blocking: P6 admits a link to a canceled plan (O7c ADMITTED). Consider requiring the target to be pending or active when the link is set.

### S3. `assert_enrollment_guard_invariants` misses column-level grants (executed)

`c_tables` compares `relacl` only. Earlier invariants (tu.sql ~39099, 39304, 40494, 42163, 46897) also read `pg_attribute.attacl`.

```
GRANT INSERT (tenant_id, enrollment_id, to_status, effective_date, reason) ON customer_program_enrollment_events TO tally_core;
GRANT UPDATE (status) ON customer_program_enrollments TO tally_core;
Q2 assert_enrollment_guard_invariants after column grants to tally_core => ADMITTED
```

Fix: add the `attacl` check over the four tables, as the earlier asserts do, and add a mutation for it.

---

## N — notes

- **N1 (predicted).** `tally_core` has only SELECT on events, matching `deposit_events`. `enrollments_past_end` is described as the core's lapse run, but the core cannot record the lapse as `tally_core`. Fine if the core records through `tally_app`; worth one line in the header.
- **N2 (predicted).** `tenants.cutover_date` may move later ("a go-live slips"). -12's bounds cover meter tests only, so moving go-live earlier leaves -33 loads dated after the new go-live. This becomes moot if B3 closes the window on the recording day.
- **N3 (predicted).** Two sessions that each write a row of the same pending plan (each holding FOR SHARE on it), and then each activate it, deadlock on the share-to-update upgrade. This is rare and covered by the retry rule.
- **N4 (executed, by reading the diff).** The ports are faithful. In -19, E1 (a hold born active) is merged into E3 and now matches any 23514 on the activation event, a bit weaker than the original. battery-33 C1b keeps the CI-062 tag on the event path, so coverage is not lost. -25 T1c and the -26 E4c–E4f and R10 ports keep their meaning. -26 E4e now needs the supervisor, which is correct.
- **N5 (executed via battery).** The earlier invariant functions (-19 … -26, wave 1, the seal, core, isolation, rule tables, no-hard-delete) all pass with -33 applied: battery H5d, and the patch's own closing DO block.
- **N6.** Renewal (S6) holds. The flag never flips (S6d). Two actives cannot survive: ER1, plus the trigger's `SET CONSTRAINTS … IMMEDIATE`. The backfill shape cannot be forged: the trigger always fills `from_status` and `recorded_by`, and runs ALWAYS.
- **N7 (residuals).** None of R1–R7 is blocking by itself. R3 (the notice is a reference and a date) is what B1 exploits: until a notice is a row, its date is whatever the caller types. Requiring `notice_sent_on <= today` is the least the guard can do.
- **N8 (tests).** These checks are weaker than their labels:
  - M2g, "the go-live exception is spent": see B3.
  - P4b2, "naming one not yet due": it means due after the breach's date, not after today.
  - S4o and S4s: no future-dated case.
  - Mutations: none exercises a future-dated lift or a load recorded after go-live, because no guard for either exists to remove.

Clone `rv33opus` dropped after the review.
