# Fable review: v5.4.2-33 r1 — program enrollments

**Date:** 2026-12-17. **Verdict: not yet.**

Three blocking items: each is a one-statement way, as `tally_app`, around something the patch says cannot happen (a status move with no event; a protection lifted with no supervisor by calling the move a load; the same by calling it a completion). The rest of the build held up under probing: the depth fence, the allowed moves, the recorder and from-status fill, the frozen facts, the plan checks at activation, the invariant and the earlier patches' invariants.

## How this was checked

- The eight frozen md5s and the brief's own md5 match.
- Clone `rv33fable` (TEMPLATE tally, TEMP revoked from PUBLIC, tally_app, tally_core), frozen patch applied strictly twice: first run clean, second skipped by its marker. Clone dropped at the end.
- Reproduced: `battery-33` 155 PASS, rolled back; `enrollments-33.sh rv33fable` ER1–ER6, 10 legs PASS; the three ported batteries on the clone: -19 172 PASS, -25 351 PASS, -26 424 PASS. All 13 `assert_*_invariants()` pass with -33 applied. Not run (per the brief): `mutations-33.py`, `ci.sh`.
- Probes ran as `tally_app` with `app.user_id` set, each in BEGIN … ROLLBACK. Fixtures: utility T1 with go-live 400 days ago (2025-11-12; today UTC is 2026-12-17), an operator and a `tenant_admin` of T1; utility T2 with no go-live date, an operator and a platform admin. `fab.act(e)` = an activation event on the start date; `fab.st` = status; `fab.flag` = the customer's `do_not_disconnect`.
- Side note, not about the patch: two `crystaldba/postgres-mcp` containers were running during the review (the leak CLAUDE.md warns about). I left them alone.

---

## Blocking

### B1. A status moves with no event recorded: `INSERT … ON CONFLICT DO NOTHING` with an existing event id — executed

The event guard moves the enrollment's status in its BEFORE INSERT trigger. PostgreSQL runs BEFORE ROW triggers before it looks for a conflict, so an insert that names an id already in the table runs the whole trigger (status moved, protection flag recomputed), then finds the conflict and inserts nothing. The move still passes its gates, but nothing records who, when or why — the patch's central claim (S1, S2: "every status change has its when, why and who"; R-07's add-only history) has a counterexample.

```sql
SET ROLE tally_app;  -- operator
-- e: an active elderly_disabled enrollment; :dup = the id of its activation event
INSERT INTO customer_program_enrollment_events (id, tenant_id, enrollment_id, to_status, effective_date, reason)
VALUES (:'dup', fab.t1(), :'e', 'completed', fab.today(), 'no trace') ON CONFLICT DO NOTHING;
```
```
before: status, events, flag           active|1|t
after:  status, events, flag, events   completed|1|f|active
```

The enrollment is `completed`, the customer is unprotected, and the only event row is the activation.

**Fix, measured:** have the trigger fill the id too (`NEW.id := gen_random_uuid()` beside `recorded_by`), so a caller cannot aim at an existing row; the events table has no other unique key. With that one line added in the clone, the same statement leaves `completed|active,completed` (the event is there). Cost: the battery and races name events by id and would look them up another way. An existence check in the trigger is not enough (predicted): a concurrent uncommitted row with the same id is invisible to it. The alternative is a commit-time check on the enrollment that its status equals its newest event's `to_status`.

**Missing test:** no check or mutation uses ON CONFLICT (0 occurrences in battery and runner).

### B2. After go-live, `is_load = true` lifts any protection with no supervisor and no evidence — executed

The load rule bounds only the event's claimed `effective_date` (on or before go-live), not when the event is recorded or which enrollment it touches. The app sets `is_load`. So an operator, 400 days after go-live, ends a medical hold that was enrolled the ordinary way five days ago by dating the cancel at go-live:

```sql
-- e: medical_certificate, start today-5, activated normally by the operator
INSERT … (to_status, effective_date, reason) VALUES ('canceled', today, 'x');
  -- ERROR … is a supervisor's act … [S4a]
INSERT … (to_status, effective_date, reason, is_load) VALUES ('canceled', today-400, 'x', true);
```
```
status=canceled|flag=false|cutover=2025-11-12 today=2026-12-17
active  |pending_application|2026-12-12|f|2026-12-17|no_evidence|operator
canceled|active             |2025-11-12|t|2026-12-17|no_evidence|operator
```

The cancel "took effect" 13 months before the enrollment started, and the protection is gone today. A platform admin's session does the same (executed: refused at S4a without the flag, admitted with it). The battery asserts the shape as intended (`M2e a1: a load dated before go-live, ended by an operator`), but only on an enrollment that was itself loaded; `M2f–M2h` never try a pre-go-live date on an ordinarily enrolled row.

This answers the brief's question "is a load a path around the gates after go-live?": yes, completely, and it also defeats forward-only (CCK-15) since the date is in the past by construction.

**Fix (predicted, not measured):** a load is the migration's act, so bound it by when it is recorded and what it follows: admit `is_load` only while the utility has not gone live (no go-live date, or today is on or before it), and/or only on an enrollment whose every earlier event is a load, with an effective date not before its activation's. The first alone closes the hole. For a utility with no go-live date every operator can end any protection with the flag (executed, T2: `canceled`); that is the design's stated exception and harmless only if a utility never serves customers before the platform sets the date — worth one sentence in the header.

### B3. `completed` ends any protection — a bankruptcy stay, a moratorium, a medical hold — with no supervisor and no evidence — executed

The design leaves `completed` ungated because "the customer finished; nothing is lifted against them". That reasoning fits a payment plan. But the move is admitted for every type, so the operator who is refused a cancel or an event-type expiry records a completion instead:

```sql
-- e: bankruptcy_automatic_stay, expiry_type event, active
INSERT … VALUES ('expired',   today, 'x');   -- ERROR … supervisor's act … [S4a]
INSERT … VALUES ('completed', today, 'x');   -- admitted
```
```
status=completed|flag=false
```

Same result for a `regulatory_moratorium` (activation and completion in one two-row statement: `completed|f`). The design's own S4 table says of an event-type protection: "nothing automatic ends an event, a person reads a document". R-38 attachment 2 gates a move that lifts a protection; `completed` on these types is exactly that move under another name (lesson `guard-the-act-not-the-label`).

**Fix (predicted):** admit `completed` only where finishing has a meaning the database can name — the same switch as breach (`breach_applies`, today the payment plan alone), or a `completion_applies` flag per type — and send every other protective type through cancel/expire. `breached` is already confined to the payment plan by P5, so I agree it is rightly ungated beyond its cause (the cause is the core's finding; see S2 for its date).

---

## Should fix

### S1. A lift dated in the future takes effect the moment it is recorded — executed

Forward-only (S5a) sets a floor of today and no ceiling, and the status moves on insert whatever `effective_date` says. Three consequences:

- **A hold lapses on its last protected day.** End date today; a lapse recorded today, effective tomorrow, notice sent today: admitted, `status=expired|flag=false|end_date=2026-12-17|today=2026-12-17`. S4d ("after the end date") and S4e ("notice before it takes effect") are both satisfied on paper while the customer loses the protection a day early, on the day of the notice.
- **A notice not yet sent.** Lapse recorded today, effective in 5 days, `notice_sent_on` in 4 days: admitted, `expired|f`.
- **A missed installment not yet due** (P4b's "already due"). Installment due in 30 days: a breach dated today is refused [P4b]; the same breach with `effective_date = today+30` is admitted today: `status=breached|flag=false`. The battery's `P4b2` only tries the first form.
- A supervisor's cancel effective 2099-01-01 flips the flag today (`canceled|f`).

**Fix (predicted):** for a move out of active, require `effective_date = today` (with the load exception), or at least `effective_date <= today` together with S5a, and `notice_sent_on <= today`. Then "due on or before the breach" means due by today.

### S2. A renewal can shorten or re-type a protection's term with no supervisor — executed

A successor must match the predecessor's utility, customer and program type, nothing else. An operator renews an open-ended, event-type bankruptcy stay with a calendar-type successor that ended yesterday, activates it (the stay is superseded by the database), then lapses the successor with a notice reference:

```
predecessor (event-type stay), successor, flag; recorder roles
superseded|expired|f|operator
```

Three operator statements, no supervisor, no evidence; the stay that "only a person reading a document" may end is gone. **Fix (predicted):** for a protective type, a renewal's successor may not end earlier than its active predecessor nor turn an event type into a calendar one — or such a renewal takes the cancel gate (supervisor and evidence).

### S3. The lock order built is enrollment, customer, predecessor — not the header's enrollment, predecessor, customer; a renewal and an end of its predecessor deadlock — executed

In the activation branch the successor's `UPDATE … SET status = 'active'` fires `recompute_do_not_disconnect` at once (an AFTER trigger runs at the end of that inner statement), which locks the customer row; only then is the predecessor read FOR UPDATE. A cancel of the predecessor takes predecessor, then customer. Two sessions:

```
B (supervisor): SELECT … FROM customer_program_enrollments WHERE id = P FOR UPDATE;   -- where the event trigger stands after its first lock
A (operator):   activation of S, which renews P      -- holds S and the customer, waits on P
B:              INSERT … (P, 'canceled', …)          -- needs the customer
B: ERROR:  deadlock detected          A: done; P superseded, S active, flag true
```

The stated retry covers it (B retries and is refused at S3), so nothing is lost, but the header and design state a rule the code does not follow, and lesson `lock-order-as-a-rule` exists to stop that. **Fix (predicted):** read the predecessor FOR UPDATE before the successor's UPDATE (keeping the successor-first order of the two status writes, which is what stops the flag flip). ER2/ER2b do not show this: there the first session has finished its event before the second starts.

### S4. A pending enrollment's type can be changed after things were hung on it — executed

F2 leaves the type editable while pending, and nothing re-checks what already points at the row:

```sql
-- pa: pending payment_arrangement with terms (100) and one installment (60); mh: pending medical hold
UPDATE … SET installment_agreement_id = :pa WHERE id = :mh;       -- P6a passes
UPDATE … SET program_type = 'budget_billing' WHERE id = :pa;      -- admitted
-- both activated
```
```
hold active | agreement budget_billing/active | terms rows 1 | installment rows 1
```

A medical hold now names a budget-billing enrollment (P6a), a non-plan enrollment carries terms and installments (P3d), and it activated with installments summing to 60 against 100 (P3 skipped because it is no longer a plan). **Fix (predicted):** refuse a type change on a row that has terms, installments or a hold naming it (or freeze the type from insert: a wrong type is a withdrawn row and a new one).

### S5. The gates rest on `program_types` and nothing pins who may write it — executed

Which types are protective, and `breach_applies`, decide every gate (residual R7 calls them platform data). With `GRANT UPDATE ON program_types TO tally_app` in the clone, all 13 invariant functions still pass. Add `program_types` to `assert_enrollment_guard_invariants`' table list (its grants today: tally_app SELECT, tally_core SELECT).

---

## Notes

- **N1. Depth fence — executed, holds.** As `tally_app`: a temp table is refused (TEMP is revoked on `tally`: `has_database_privilege('tally_app','tally','TEMP')` = false); a direct UPDATE, a writable CTE pairing an event with a direct status write, an upsert's DO UPDATE, a COPY and a multi-row insert are refused at [S2a]/[S2b]. As the superuser: a direct write is refused, also under `session_replication_role = replica`. No function or trigger in `tu.sql` writes `customer_program_enrollments` (grep), so nothing of another patch reaches depth 2 on it, and no earlier role (seal, void, close, dispute) takes a path -33 now refuses. No `ON CONFLICT` anywhere names the old index.
- **N2. Backfill shape cannot be forged — executed.** The trigger overwrites `recorded_by`, `recorded_at` and `from_status`; an event with no `app.user_id` is refused [S1c], for the superuser too — so a superuser history load must set `app.user_id` (the -26 port does). Worth a line in the header.
- **N3. Platform admin is not a supervisor — executed.** A platform admin's cancel with evidence is refused [S4a], as designed ("acts through the utility's Tally User"). But see B2: the same session lifts with `is_load`.
- **N4. `tally_core` can read `enrollments_past_end` but cannot insert an event** (SELECT only on the events table), so the "core's notice and lapse run" records its lapses as `tally_app` under some user. Fine if intended; say which.
- **N5. Invariant gaps — executed.** Column-level grants on the events table (`GRANT UPDATE (to_status, reason), INSERT (recorded_by) … TO tally_core`) and dropping `customer_program_enrollments_expiry_type_check` or the supersedes foreign key all pass the invariant. The append-only trigger still stops the column update; the unpinned constraints are older than -33. An added trigger is caught (executed). Low priority.
- **N6. The -19 port merges E1 and E3 into one check** matched on SQLSTATE 23514 alone; -33 raises 23514 for many reasons. It is still discriminating because the same insert is admitted once the certificate is attached, but matching on "CI-062" would be exact. The -25 and -26 ports are faithful (same meaning; -26's cancel now goes through the supervisor with evidence).
- **N7. ER2b's label** says the renewal "waits on J1"; by S3's order it waits on the customer row. The outcome is right.
- **N8. A hold may name a plan in any status** (canceled, breached); R5 leaves what that means to wave 7. Noted only.
- **Residuals R1–R7:** none blocking as written. R3 (the notice is a free-text reference) is what makes S1 and S2 cheap; R6 is consistent with the rulings; R7 wants S5's pin.

## Answers to the brief's six questions

1. **Design and rulings:** implemented as designed, except the lock order (S3). Where the design itself falls short of R-38 attachment 2 and R-07: B2 (loads), B3 (completed), S1 (future dates), S2 (renewals).
2. **Paths around a rule:** B1, B2, B3, S1, S2, S4.
3. **Earlier patches:** all invariants pass; the three ported batteries pass and are faithful (N6); no earlier trigger or role is refused by -33's guards.
4. **Concurrency:** order not as stated; deadlock covered by the retry (S3). Plan rows against activation hold (ER3, ER3b reproduced).
5. **Tests:** missing — ON CONFLICT (B1); a load on an ordinarily enrolled row (B2); completion of an event-type protection (B3); a future-dated breach and lapse (S1); a shortening renewal (S2); a type change with dependents (S4). `M2e` asserts B2's behaviour as correct.
6. **Residuals:** none blocking.
