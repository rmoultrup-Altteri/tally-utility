# Fable review: v5.4.2-34 r1 (one record of everything sent)

**Date:** 2026-12-22. **Verdict: not yet.** Three blocking items, eight should-fix, notes.

Worked alone; did not read `opus-*.md` or `codex-*.md`.

## What I checked first

- The brief's md5 (`60739c71211b0af0d1cf879543f233bb`) and all eight frozen md5s match.
- Strict apply (`search_path = ''`, `check_function_bodies = on`) on a fresh clone of `tally` (`rv34fable`), twice: the first clean, the second skipped by its marker ("already applied (communications exists)"). `assert_communication_guard_invariants()` passes after it, and the patch's closing DO block (fourteen invariants, -05 to -33's included) passed during the apply.
- `battery-34-frozen-r1.sql`: "battery-34: all checks passed".
- `communications-34-frozen-r1.sh` on `rv34fabler`: 18 of 18 PASS (CM1 to CM9d).
- TEMP revoked on both clones from PUBLIC, tally_app, tally_core right after creating them. Both clones dropped at the end; no role changed; `ci.sh` not run; `tally` only read.

Every probe below ran on `rv34fabler` (the race fixtures: tenant `…34f0`, live, cutover 400 days ago; operator `…34f1`; supervisor `…34f2`) as `tally_app` under `app.user_id`, unless stated. "Executed" means I ran it and quote what came back; "predicted" means from reading.

---

## B: blocking

### B1. An electronic bill election survives the withdrawal of its grant (three routes). Executed.

The rule (P3, Kyle R-6): electronic delivery only with a live grant; a withdrawal forces mail. Both guards read `customer_consent_live(..., now())`. `now()` is the caller's transaction start, and a grant or withdrawal is stamped with its own transaction's start (`recorded_at`). So a guard in a transaction that began before the other writer's does not count that writer's committed row. This is the lesson `as-of-now-is-not-committed`. No lock wait is involved in routes 1 and 2, so the customer-row lock does not help.

**Route 1: the election's transaction began before the withdrawal's.** Customer C5 on mail with one live email grant for bills.

```
A: BEGIN; SELECT now();                      -- 15:26:44.22
B: BEGIN; INSERT withdrawal of the grant; COMMIT;   -- recorded_at 15:26:45.23
A: UPDATE customers SET billing_delivery_method = 'email' WHERE id = C5; COMMIT;   -- admitted
```
Read back: `C5 election|email|live grant now(infinity)?|f`.

**Route 2: two grants, two withdrawals, the earlier-begun one landing last.** Customer C6 on email with two live grants (scope `bills`, scope `all`).

```
A: BEGIN; SELECT now();                               -- 15:27:02.31
B: BEGIN; withdraw the 'all' grant; COMMIT;           -- 15:27:03.35; the other grant is still live, so no move to mail (correct)
A: withdraw the 'bills' grant; COMMIT;                -- the AFTER trigger asks "live at 15:27:02.31?" and still counts the 'all' grant
```
Read back: `C6 election|email|any live email grant for bills?|f`. The withdrawal that "always succeeds and forces mail" left the customer on email with nothing live.

**Route 3: REPEATABLE READ.** `enforce_delivery_election` has no isolation pin (the consent trigger has one; the `customers` trigger does not). Customer C8 on mail with one live grant; here the elector began *after* the withdrawer, so route 1's cause is absent.

```
A: BEGIN; INSERT withdrawal; pg_sleep(3); COMMIT;          -- began 15:29:22.89
B: BEGIN ISOLATION LEVEL REPEATABLE READ;                  -- began 15:29:23.91
   UPDATE customers SET billing_delivery_method = 'email' WHERE id = C8; COMMIT;
```
B waits on the customer row, A commits without having changed that row (the customer was on mail, so the AFTER trigger updated nothing), B continues on its old snapshot. Read back: `C8 election|email|live?|f`.

**Why CM5 passes:** in the race both transactions start together and the election's statement waits on the lock; neither route above is that shape.

**Fix to measure:** both guards read what is committed, not what was recorded by `now()`: `customer_consent_live(..., 'infinity')` (the function is fine as an as-of reader for the core; the guards should not use `now()`). Pin `enforce_delivery_election` to READ COMMITTED when the election is electronic (not for every customer update: other writers of `customers` should not be refused). Add all three as race legs.

### B2. An outcome for a bill that was voided after it was sent cannot be recorded. Executed.

Concrete input: bill I1 was sent (two sendings on record). A supervisor voids it for a rebill (`void_invoice`). Two weeks later the post office returns the first mailing marked deceased, or the email vendor reports it delivered.

```
INSERT INTO communication_events (... communication_id = <I1's sending>, outcome 'returned', reason 'deceased' ...)
ERROR:  invoice R34-I1 is void and sealed (CI-012): a voided bill is never edited or un-voided; the correction is the rebill
INSERT ... outcome 'delivered' ...
ERROR:  invoice R34-I1 is void and sealed (CI-012): ...
INSERT ... outcome 'vendor_accepted' ...   -- admitted (it changes no column)
```

What goes wrong: the outcome's AFTER trigger projects onto the bill (`delivery_failed_reason`, `delivery_confirmed_at`), and -02's seal on a void bill (`enforce_invoice_immutable`) admits only `notes`, `metadata`, `updated_at`. The whole insert rolls back, so the add-only record refuses a true fact. Void-and-rebill is the routine correction, and mail returned as deceased is the event CI-085 says the core reads. The same refusal would meet a bounce of an emailed bill voided the next day.

**Fix to measure (one of):** the projection skips a void bill (its delivery columns stay as they were at the void; the record holds the rest), or -02's seal admits the three projection columns at trigger depth 2 or more. The first touches only -34's function. Either way add the battery check: send, void, then `returned` and `delivered` are admitted and the events exist.

### B3. An end date before a sending's day is admitted under REPEATABLE READ (T2e). Executed.

`enforce_notice_template_version` reads `communications` to refuse an end date before the day of a sending that used the version, and relies on the sending's share lock on the version. It has no isolation pin (lesson `every-guard-reading-other-rows-pins-isolation`). A share lock does not change the row, so a REPEATABLE READ updater gets no serialization failure and judges from a snapshot taken before the sending committed.

```
A (supervisor): BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT count(*) FROM communications;   -- snapshot
B (operator):   INSERT a reminder citing version VA's variant, sent now; COMMIT;
A:              UPDATE notice_template_versions SET effective_end = today - 1 WHERE id = VA; COMMIT;   -- admitted
```
Read back: `version|2020-01-01|2026-12-21|approved|sending day|2026-12-22`. The record now says a reminder went out on 2026-12-22 in wording that ended 2026-12-21, which is exactly what T2e exists to prevent. CM8 covers READ COMMITTED only; CM9 pins the record, outcomes, consents and format needs, not the version.

**Fix:** pin READ COMMITTED on a version UPDATE that sets an end date (or on every version UPDATE; the approval's T2c read of variants is in the same position though harmless, since variants cannot be removed). Add the race leg.

---

## S: should fix

### S1. A re-sending racing an outcome leaves the bill's attempt count wrong. Executed.

`project_bill_sending` reads the record (count of sendings, latest failure, first delivery) and only then updates the bill. An outcome locks the customer, not the bill, before that read; a sending locks the bill, not the customer. So an outcome's projection can count while a sending is in flight, wait on the bill, and then overwrite the count the sending just wrote.

```
A: INSERT a second sending of bill I4; (sees delivery_attempts = 2); pg_sleep(3); COMMIT;
B: INSERT 'vendor_accepted' for I4's first sending; COMMIT;     -- waits on the bill at the UPDATE, after it counted 1
```
Read back: `bill I4: delivery_attempts|1|sendings on record|2`. It stays wrong until the next sending or outcome of that bill. This is the brief's "a check that reads without the lock that orders it": the header says an outcome locks "the customer row, then the bill", but the bill lock is taken after the read. `status` and `sent_at` are safe (they are computed from the row inside the UPDATE).

**Fix to measure:** `project_bill_sending` locks the bill row (`SELECT … FOR NO KEY UPDATE`) before it reads the record. Add the race leg.

### S2. A copy's outcomes are projected onto the bill as if the customer's. Executed.

The count and the triggers exclude copies (`copies_communication_id IS NULL`); the failure and confirmation queries inside `project_bill_sending` do not. Bill I5: the original mailed to the customer, a copy emailed to a third-party contact; the copy is reported delivered; nothing yet about the original.

```
1 after copy delivered           |sent|1||f      -- delivery_confirmed_at NULL (a copy's outcome does not fire the projection)
2 after original vendor_accepted |sent|1||t      -- delivery_confirmed_at now set, from the copy's delivery
```
What goes wrong: the bill reads "delivery confirmed" when only the landlord's copy arrived, and the same record projects two different ways depending on which row was inserted last. A copy's bounce would likewise become the bill's `delivery_failed_reason`.

**Fix:** add `AND c.copies_communication_id IS NULL` to both queries (or decide copies count and fire the projection for them too; either, but one rule).

### S3. Any app user can switch the notice-left requirement off for a past visit by inserting a backdated history row. Executed.

This answers the brief's backdating question. `disconnect_notice_left_required_as_of` reads only `tenant_configuration_history`. `tally_app` holds INSERT on that table, the existing source guard admits `change_source` `manual` or `backfill` from anyone, and `effective_from` is the caller's. `tenants.settings` need not change at all. As the operator (role `operator`, not a supervisor):

```
1 required yesterday?|t|tenants.settings has key|f
INSERT INTO tenant_configuration_history (... 'settings.disconnect_notice_left_required', new_value false, effective_from now() - 2 days, 'manual' ...);
INSERT ... new_value true, effective_from now() - 1 hour, 'manual' ...;
2 required yesterday?|f|required now?|t|tenants.settings has key|f
```
So: the setting is on; a crew disconnects on Monday and leaves nothing; on Tuesday the visit (arrival Monday) is refused; a clerk inserts the two rows above; the visit is admitted, and the history then says the requirement was off on Monday, which was never true on Monday. It cannot release a visit already recorded (the guard runs at insert only, and visits are append-only); it does admit one that should be refused. Ryan's call was "a utility setting, required by default": the setting itself is not what was read here.

**Fix to measure (pick one, by rule: a fact a guard depends on is written by the database):** for this key, refuse a history row whose `effective_from` is earlier than its own insert (a CHECK-like trigger on `tenant_configuration_history` for `settings.disconnect_notice_left_required`, with the load window as the only exception), or have the reader also require the row to have been recorded by the arrival (`created_at <= p_at`, with `created_at` stamped). Note that both ported -26 test files install the setting with exactly such a row (`effective_from 2020-01-01`, `backfill`); they would move to the load window or to a real settings change.

### S4. Retiring a version frees its whole past bracket, and a version can be approved for days before its approval. Executed.

The brief asks whether a retired version's bracket matters. It does. The no-overlap constraint covers `status = 'approved'` only, retirement needs no end date, and nothing ties `effective_start` to the approval day.

```
UPDATE notice_template_versions SET status = 'retired' WHERE id = VF;          -- VF: 2020-01-01 to open, used by a sending today
INSERT version 2 of the same template, effective_start 2020-01-01; add a variant; approve it;   -- admitted
versions of template TR|1|retired |2020-01-01||approved_at 2026-12-22 15:23
versions of template TR|2|approved|2020-01-01||approved_at 2026-12-22 15:30
INSERT a reminder, sent_at now() - 300 days, citing version 2's variant;       -- admitted
admitted: sent|2026-02-25|in version approved at|2026-12-22
```
What goes wrong: the record says a reminder left on 2026-02-25 in wording that was written and approved on 2026-12-22; and for every day from 2020 two versions of one template both claim to have been in effect (the retired one still cited by its own sendings). CI-094's "which wording was in effect on the day" can no longer be read from the brackets. Conversely a notice truly sent last month in the now-retired wording, recorded late, can only be recorded falsely (cite version 2) or not at all (L2f refuses a retired version).

**Fix to measure:** retirement closes the bracket (requires or stamps an end date no later than today, still subject to T2e) and the exclusion covers approved and retired versions; and either a version's start is not before its approval day, or a sending's day is not before its version's approval day (loads excepted). A late-recorded sending may then cite a retired version that was in effect on its day.

### S5. The bill-message freeze (T4) is keyed on the approval stamp, which nothing requires. Executed.

```
born|draft|                                              -- approved_by NULL
UPDATE bill_messages SET status = 'active' ...;          -- admitted with no approval
UPDATE bill_messages SET message_body = 'Body two…' ...; -- admitted
a|active||Body two, edited while active and unapproved
```
A message can be active (printed on bills) with no approval, and is then editable in place: the fault the GBM brief found, still open for every message the app does not stamp. Two more:

- Approve first, activate second, is a dead end: after `UPDATE … SET approved_by, approved_at` on a draft, `UPDATE … SET status = 'active'` is refused ("bill message … is approved: … frozen … [T4]"), and nothing can ever activate it. Only an approval and activation in one statement works. T4c tests end-and-archive, not this.
- The approval is the caller's: `approved_by = <an operator>`, `approved_at = '2020-01-01'` is admitted (probe c). T2a stamps the session's tenant_admin; T4 says "frozen the same way".

**Fix (guard the act, not the label):** freeze on `status IN ('active', 'archived')` as well as on the stamp, allow approved draft → active, and either require the stamp to go active or say in the header that a bill message's approval is the app's (a residual).

### S6. The "final read" is any reading of the meter, of any age. Executed (through the ports).

N2b checks only that the cited reading is the order's meter's (and the tenant's). Both ported -26 files satisfy it for executions dated today (2026-12-22) with one fixture reading per meter dated 2026-03-01 (`battery-26-port-for-34.diff`, `collections-26-port-for-34.diff`), and the race passes 35 of 35 that way. So a clerk can cite last spring's cycle read as the final read at a disconnect. Nothing checks the reading's day against the visit, nor its `status` (a voided or replaced reading passes).

**Fix to measure:** the reading's date is the visit's day (same UTC-day rule as the notice left, or a stated window), and it is not voided or replaced. Predicted companions in the same trigger: the notice left may be a copy (to a contact) or the same door hanger cited by two visits; neither is checked. N1b and N3 refuse a copy; N2a should too.

### S7. One communication can be cited over and over. Predicted.

- **Lapse (N3).** `require_enrollment_lapse_notice` asks only for a `lapse_notice` to the enrollment's customer, not a copy, whose day equals the event's notice day; -33 then asks that day be before the lapse. A communication carries no enrollment. So the notice sent for the 2026 lapse is accepted again for the 2027 lapse of the renewed enrollment, and for a lapse of a different protective program. R-07 is "a lapse follows its notice"; this admits a lapse with no notice of its own. Fix to measure: the notice's day is on or after the enrollment's start (it cannot predate the thing it warns about), and a communication is cited by at most one lapse (a partial unique index on `notice_communication_id`; note -33's invariant pins that table's indexes, so its list is refilled).
- **Dunning steps (N1b).** Nothing stops two `reminder_sent` steps, or two `shutoff_notice_sent` steps, citing one communication: one mailing logged as two steps of the sequence. Whether a step "counts" is the core's (R2), but "the step cites the communication it logs" reads as one each. A partial unique index on `dunning_events (communication_id)` settles it; -26's invariant pins that table too.

### S8. Tests: what is missing, and where a mutation runner matters most.

No check is weaker than its label that I found, but these have no test at all:

- B1's three routes, B3, S1 (races); B2, S2, S4, S5 (battery).
- P3: a customer **inserted** electing email is refused (the `TG_OP = 'INSERT'` branch; executed here: refused with [P3]); `both` and `portal_only`; a grant of the wrong scope (`notices`) or wrong channel (`portal` for `email`) does not admit (executed here: refused).
- B2/B3 shapes the brief names. Executed here as the owner, all refused: `status = 'sent'` and `sent_at` under `session_replication_role = replica`; `delivery_attempts` in a writable CTE; `status = 'sent'` in a writable CTE feeding another insert as tally_app. The battery has only the plain UPDATEs (B2a, B2b, B3a). An invoice **inserted** as sent is untested.
- The load-window branches of N1b (an uncited reminder or notice step at a utility not yet live) and of N3 (a lapse with a reference and a day only, before go-live): the stated exemption has no fixture (lesson `every-branch-and-stated-default-tested`). M1a covers only a loaded communication.
- T1's update fence (key, kind fixed); a draft retired directly; a version inserted as approved; an end date given to a retired version.
- L6: a delivery recorded, then a bounce, is admitted (the order the guard allows).

Mutation runner, in the order I would want them: (1) `enforce_invoice_sending_record`'s depth test (`>= 2` to `>= 1` or removed; each of its four comparisons); (2) the `FOR SHARE` on the version and the customer and bill locks (each removed must fail a race, with the damage named); (3) each isolation pin; (4) the `AND NOT NEW.is_load` and `tenant_load_window_open` conditions (each exemption widened); (5) the copy filters in `communication_project_bill` and `project_bill_sending` (S2 shows one already missing with the suite green); (6) each tenant or customer equality in L9, L5, N1b, N2, N3.

---

## N: notes

- **N1. The fill before -33's guard (the brief's question).** It does what it says. It can turn a row -33 would refuse (no notice day, no reference) into one -33 admits only by copying a day and a reference from a communication the session can see; every such row then meets `c_require_enrollment_lapse_notice`, which refuses a wrong kind, customer, tenant or a copy. With no session user it reads nothing and -33 refuses first. A cited id that is invisible or does not exist is refused by the later trigger (all comparisons are `IS DISTINCT FROM` against a NULL row). I found no row it launders. Predicted, from reading both functions.
- **N2. The direct-write fence on the bill (the brief's question).** Sound as far as I could push it. Nothing mirrored writes `status = 'sent'`, `sent_at` or the three delivery columns: the only functions that update `invoices` are `dunning_move_stage` (the stage), `validate_calculation_snapshot` (`updated_at`), `void_invoice` (the void columns) and -34's projection (catalogue search, executed). No function inserts invoices. The depth-2 exemption therefore admits only fixed-column writers, and stays a fence only while `tally_app` can define no code (TEMP revoked). `project_bill_sending` is executable by `tally_app` (the default grant) but a direct call runs at depth 1 and can only write what the record already says (executed: admitted, no change).
- **N3. A bill can pass `pending` without ever being sent.** `UPDATE invoices SET status = 'overdue'` on a pending bill is admitted (`overdue, never sent|overdue|` with `sent_at` NULL). "One meaning of sent" holds for the word `sent`; a past-due bill nobody sent is the status clean-up the design defers (B4). Worth a line in the residuals.
- **N4. `delivery_failed_reason` is sticky by design.** Bounced, re-sent, delivered gives `attempts 2, failed reason 'bounced', confirmed` together (executed). That is B3 as written ("the latest bounce or return"); a reader must not take the failure column alone as "undelivered".
- **N5. The no-delivery-after-a-bounce rule follows recording order, not `occurred_at`.** Delivered-then-bounced is admitted when recorded in that order and refused when the earlier delivery is recorded late (executed: [L6]). With two vendor feeds arriving out of order the same facts are accepted or refused by arrival. Comparing `occurred_at` would make it order-free.
- **N6. Loads are not a path around the rules after go-live.** `is_load` on a live utility is refused for every role ([M], executed), a load still needs a session user of the utility, and a loaded bill sending still meets -05's gate inside the projection. A utility with no `cutover_date` and no closure stays open indefinitely; that is -33's rule restated, not new.
- **N7. No load path for existing electronic elections.** A customer cannot be inserted on email, a grant's `granted_via` is only `portal` or `email_confirmed`, and its time is the database's. A utility migrating with paperless customers must load them on mail and record fresh grants. That may be exactly what Kyle R-3/R-6 intends (consent is not inherited), but it is a policy consequence nobody has been asked about; the design's section M does not mention it.
- **N8. The backfill (design M) is in the patch** (section 7) and is a no-op on `tally` (no invoices). On real data it would: skip a sent bill that has an image URL but no hash or the reverse (a sent bill with no record, silently); skip `status = 'sent'` with `sent_at` NULL; abort on an image URL with no letter or digit; and leave earlier `delivery_confirmed_at` / `delivery_failed_reason` values to be overwritten with NULL at the bill's next outcome (no events are backfilled). Nothing is live, so none of this matters today; say so in the header.
- **N9. The header's lock order is not what a notice does.** "A communication share-locks its version, then locks its bill, then -26's decision locks": only a `bill` communication locks the bill; a disconnection notice takes the version, then -26's advisory subject lock, and reads the bill unlocked (-26's own A11 read). -26's dunning step takes the subject lock and then the bill, so "bill then decision" as written would be the inverse of -26; as coded there is no inversion. Restate it as the rule over rows actually taken. I found no deadlock outside the 40P01 retry: outcomes (customer then bill) against sendings (bill only) cannot cycle, and -33's order (enrollment then customer) meets -34 only at the customer.
- **N10. Deleting wording is stopped by grants alone.** The three wording tables have no `no_hard_delete` / `no_truncate` triggers (the four record tables do). A cited variant is held by the foreign key; an uncited approved one is not. Also unpinned by the invariant: the one-withdrawal unique index on consents (the trigger's own check covers it under the lock), and the `'mail'` default (a revert fails loudly, every insert refused).
- **N11. Approval does not name what was approved.** A supervisor reads a draft, a clerk changes a variant, the supervisor approves: the frozen wording is the unseen one. An approval carrying the variants' hashes it saw would close it; for the core or a later round.
- **N12. UTC days (R9).** Not blocking, but the notice-left rule is the sharp case: a crew arriving 5:50 pm Central (23:50 UTC) that hangs the notice at 6:05 pm (00:05 UTC) is refused unless the time is misstated. A window (the hanger's time within some hours of the arrival) avoids asking a clerk to falsify.
- **N13. Stale comments in `assert_communication_guard_invariants`:** "r2 (Codex S3, Opus S3): every column of the three new tables … enrollments or program_types" and "r3 (Fable N2): the events' indexes" are -33's, carried into -34's own function. Existing customers get no `preferred_language` row in the dated history (none exist today).
- **N14. Where a notice "threatens".** A notice decision names a bill; when it names no location, the communication's location is any of the customer's (L9), not checked against the bill's own `location_id`.

---

## The brief's six questions, briefly

1. **Design and rulings.** Implemented, except: P3 under concurrency (B1); the add-only outcomes record against a voided bill (B2); T2e under REPEATABLE READ (B3); T4 half-done (S5); N2's setting readable through a forged history row (S3); the final read (S6). Kyle 5.1 holds: any channel is admitted without consent (L4b, and probes here).
2. **Paths around a rule.** B1, B3, S3, S4, S7. The bill fence, loads and tenancy held (N2, N6).
3. **Earlier patches.** All fourteen invariants pass after the apply. The carried -26 and -33 invariants differ from `tally`'s only in list entries (four and four lines, all -34's triggers, foreign keys and one column; executed diff of `pg_get_functiondef`). `log_customer_attribute_changes` differs only by the three `preferred_language` additions. No mirrored function inserts customers, so the new default and trigger break no database path. The one collision with an earlier patch's guard is B2 (-02's void seal against -34's projection). The four ports are faithful; battery-13's fixture bill is pending instead of sent, which changes no check's meaning; the -26 ports turn the notice-left requirement off for the whole file by a backdated history row (see S3, S6).
4. **Concurrency.** S1 (a read before its lock), B1 and B3 (guards with no pin or reading at `now()`), N9 (the stated order).
5. **Tests.** S8.
6. **Residuals R1 to R9.** None blocking. R9 has one sharp edge (N12).
