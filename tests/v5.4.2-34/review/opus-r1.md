# v5.4.2-34 r1 — Opus review

**Date:** 2026-12-22. **Verdict: not yet** (2 B, 7 S, 8 N).

## How this was checked

- The eight frozen md5s and the brief's own md5 (`60739c71211b0af0d1cf879543f233bb`) match.
- Clones `rv34opus`, `rv34opusr` and, for the migration probe, `rv34opusm`, each `TEMPLATE tally` with TEMP revoked from PUBLIC, tally_app and tally_core right after creation. All three dropped at the end, along with the patch copy in the container.
- **Reproduced:** strict apply passes on the first run; the second run prints `already applied (communications exists); nothing to do`. `assert_communication_guard_invariants()` passes. battery-34 prints 158 PASS lines and `battery-34: all checks passed`. The races print 18 PASS (CM1–CM9). On the patched clone, all 14 zero-argument `assert_*_invariants()` pass (cash, collections, communication, core_role, dispute, enrollment, no_hard_delete, periods, rule_table, seal_role, shortfall, suspense_pledge, tenant_isolation, wave1).
- **How the probes ran:** each in-transaction probe was appended to battery-34's own state (the battery with its final ROLLBACK removed, then my statements, then ROLLBACK), run as tally_app under `app.user_id` unless noted. The two race probes and the migration probe committed rows on my own clones only.

---

## B — blocking

### B1. A customer can elect email bills after the grant was withdrawn: the "live grant" check reads time from the transaction's start (executed)

`customer_consent_live(.., p_at)` counts a withdrawal only when `w.recorded_at <= p_at`. Both `enforce_delivery_election` and `consent_withdrawal_forces_mail` pass `now()`, which is the start of the *calling* transaction. A withdrawal's `recorded_at` is also `now()`, the start of *its* transaction. So when the electing transaction began before the withdrawing one, the committed withdrawal sits "in the future" and is ignored. Nothing waits: the withdrawal's AFTER trigger saw the customer on mail and changed nothing, and the election takes the customer's row lock only after the withdrawal has committed.

Probe (rv34opusr; grant email/bills committed first). Session E: `BEGIN; … SELECT now(); pg_sleep(4); UPDATE customers SET billing_delivery_method='email'`. Session W starts 1.5 s later: it inserts the withdrawal and commits.

```
 W withdrawal recorded_at | 2026-12-22 15:29:04.471793+00
 E txn start              | 2026-12-22 15:29:02.927573+00
 E before update: withdrawal visible? | 1
UPDATE 1
COMMIT
 billing_delivery_method | grant_live
 email                   | f
```

The customer is now on email bills with no live grant, which is what Kyle's R-6 forbids ("electronic delivery without live consent raises an error; withdrawal always succeeds and forces mail"). CM5 covers only the other interleaving, where E starts after W.

**Fix:** a check about *now* should ignore the time. A grant is live if no withdrawal row names it (`NOT EXISTS (… w.withdraws_id = g.id)`), read after the customer lock. Keep the `p_at` form only for history questions, and stamp `recorded_at` with `clock_timestamp()` so that history reads correctly too. The same applies to the "another live grant" check in `consent_withdrawal_forces_mail`. Add a race for this interleaving: E begins, W commits, then E updates.

### B2. Once a sent bill is voided, its return or delivery can no longer be recorded (executed)

`z_project_bill_sending` on `communication_events` always runs `project_bill_sending`, which UPDATEs the invoice. -12's void seal (`enforce_invoice_immutable`) refuses any change to a void bill other than notes, metadata and updated_at. So an outcome that would change `delivery_failed_reason` or `delivery_confirmed_at` is refused.

```
OPUS Q12a send bill 03 : ADMITTED
OPUS Q12b void bill 03 : ADMITTED
OPUS Q12c the post office returns the mailed bill (moved) : REFUSED 23001 invoice B34-I3 is void and sealed (CI-012): a voided bill is never edited or un-voided; the correction is the rebill
OPUS Q12d the vendor confirms delivery of the mailed bill : ADMITTED   (vendor_accepted changes no column)
```

A bill mailed and then voided is ordinary (the void and rebill path), and the post office returning it afterwards is ordinary too. The record "of everything sent" then cannot hold the return, including a return marked deceased, which CI-085 names as a trigger the core reads. The add-only record refuses a true fact because of a side effect.

**Fix:** have `project_bill_sending` skip a void invoice (`WHERE i.id = p_invoice AND i.status <> 'void'`), or skip the update when nothing would change. Add a battery check: send, void, then return.

---

## S — should fix

### S1. A disconnection notice can be recorded against a bill that is being voided at the same moment (executed, race)

For `disconnection_notice`, `enforce_communication` does not lock the bill. Only `kind = 'bill'` takes `FOR NO KEY UPDATE`, even though the header says "then locks its bill". -26's `collections_act_check` reads `invoices.status = 'void'` (A11) without a lock. `void_invoice` holds the bill `FOR UPDATE` until it commits. The notice's foreign-key check waits on that lock, but the trigger has already passed.

Probe (rv34opusr, race fixtures; the live decision D2 for bill I5). Session A, a supervisor, runs `void_invoice(I5)` and sleeps 4 s. Session B inserts a disconnection notice for I5 under D2.

```
70268|Lock|INSERT INTO public.communications …       (B seen waiting)
A committed|2026-12-22 15:31:29.914317+00
B committed|2026-12-22 15:31:29.915212+00
 bill_status | kind                 | cites_decision
 void        | disconnection_notice | t
```

The rule refuses this in a single session, so this is a path around it. -26's own notice step is protected only because its stage projection UPDATEs the void bill and hits the seal.

**Fix:** after `collections_act_check` (which takes -26's advisory subject lock), read the bill `FOR SHARE` and refuse it if void. This order (advisory lock, then the bill) matches -26's dunning step. Locking the bill *before* the advisory lock would invert -26's order and could deadlock against a dunning step on the same bill. Add a race in CM2's style.

### S2. Any operator can switch the notice-left requirement off retroactively, with no name attached, and a disconnection without a notice is then admitted (executed)

`disconnect_notice_left_required_as_of` reads `tenant_configuration_history` by `effective_from <= arrival`. tally_app may INSERT into that table with `change_source = 'manual'` (or `'backfill'`), any past `effective_from`, and `changed_by` NULL. The source guard is enabled ORIGIN only and checks just onboarding/trigger at depth below 2. The visit's `arrived_at` may itself be in the past (-26 F2f).

```
OPUS Q5a visit without a notice (required by default) : REFUSED 23514 … [N2a]
OPUS Q5b operator inserts a manual setting row dated 2020, no changed_by : ADMITTED
OPUS Q5c the same visit without a notice : ADMITTED
 Q5 a1 tenants.settings has the key? | f | required_now f
```

So a clerk (role `operator`) releases a disconnection safeguard for every past arrival. Afterwards `tenants.settings` and the history disagree. The battery-26 and race -26 ports use exactly this channel: a `backfill` row dated 2020.

**Fix (the schema's call):** read the setting as *known* at arrival (`effective_from <= arrival AND created_at <= arrival`), or refuse back-dated rows for this key once the load window has closed. Require `changed_by` to be the session's tenant_admin for this key. Either way, add a battery check that a row back-dated after the arrival does not release the visit.

### S3. "Its final read" accepts any reading of the meter, from any date and for any purpose (executed)

N2b checks only the tenant and the meter. `meter_readings.reading_purpose` has `final_read` and `turn_off`, and `reading_date` exists.

```
OPUS Q4 executed disconnect citing a 2023 regular_cycle read as its final read : ADMITTED
 Q visits | B34-QSO4 | old_regular_read t
```

CI-070 asks for the final read at the disconnect. A 2023 monthly read does not show the meter's state when service was cut. **Fix:** require `reading_purpose IN ('final_read','turn_off')`, `status = 'active'`, and a `reading_date` on the visit's UTC day (or within a stated window). The battery-26 and race -26 ports insert `regular_cycle` reads dated 2026-03-01 and would need updating.

### S4. A bill's sending may be dated years before the bill existed, and `invoices.sent_at` takes that date (executed)

L1a bounds `sent_at` only from above.

```
OPUS Q1 bill 03 sent_at 2001-01-01 : ADMITTED
 Q1 invoice 03 | sent | 2001-01-01 12:00:00+00 | invoice_date 2026-03-01 | created_at 2026-12-22 15:27:50
```

`invoices.sent_at` is what due dates and the dunning clock read. **Fix:** a bill's sending is not before the bill was issued (`first_issued_at`, or `created_at` when that is null). Consider the same lower bound for any communication naming a subject (decision, enrollment), since the wording bracket bounds only templated kinds.

### S5. A copy's outcomes leak into the bill's own delivery columns, but only on the next projection (executed)

`project_bill_sending` excludes copies from `delivery_attempts`. The `v_fail` and `v_confirm` queries do not filter `copies_communication_id IS NULL`. The AFTER trigger on events projects only for an original's event, so the copy's outcome appears later, whenever the original next has one.

```
 Q2 after the copy's delivery            | 1 | (null)                        | (null)
 Q2 after the original's vendor_accepted | 1 | 2026-12-21 15:27:50.572644+00 | (null)      <- the landlord's copy's delivery
 Q2 after the copy's return              | 1 | 2026-12-21 15:27:50.572644+00 | returned: moved
```

A landlord receiving a copy is not the customer receiving the bill (B3: "the confirmation the first delivered"). **Fix:** add `AND c.copies_communication_id IS NULL` to both queries.

### S6. Retiring a version takes its date range out of the no-overlap constraint, so two versions of one template are in effect on the same days (executed)

The exclusion constraint covers `status = 'approved'` only, and retirement needs no end date.

```
OPUS Q6a retire VD2 (approved from 2026-06-01, open; N1 sent under it today) : ADMITTED
OPUS Q6b a new version from 2026-06-01, approved : ADMITTED
 v2 | retired  | 2026-06-01 | (open) | sendings 1
 v4 | approved | 2026-06-01 | (open) | sendings 0
```

The new version can now be cited by back-dated sendings on days the retired one was actually used, so "which wording was in effect on day D" (CI-094) has two answers. To the brief's question, a retired version's dates do matter. **Fix:** retirement requires an end date (T2e already keeps it on or after the last sending day), and the constraint covers `status IN ('approved','retired')`.

### S7. Approving a bill message is not a supervisor's act and the database does not stamp it (executed)

T4 freezes an approved `bill_messages` row, but nothing guards the approval itself.

```
OPUS Q7a an operator inserts a bill message already approved, by himself, in 2020 : ADMITTED
OPUS Q7b an operator approves draft BM2 naming another utility's user : ADMITTED
 Q7 BM2 | active | by_other_utility t
```

The design's "frozen the same way" covers the freeze. But CI-094's point is that a supervisor approved the wording on a stamped date, and T2a does that for notices. **Fix:** apply T2a's rule on INSERT/UPDATE: approval only by the session's active tenant_admin of the utility, stamped by the database, never inserted already approved. If this is out of scope, record it as a residual.

---

## N — notes

- **N1 (executed).** L6 orders outcomes by insertion, not by `occurred_at`. With a delivery recorded at −1 h, a bounce dated −2 h recorded afterwards is admitted (`Q3c … ADMITTED`), so in time order a delivery follows a bounce. Either compare `occurred_at` (refuse a bounce or return dated before an existing delivery, and the reverse) or state that the rule is about recording order. E1e and E1j test only the recording order.
- **N2 (executed).** N2a accepts a *copy* of a door hanger (sent to a contact) as the notice left at the premises (`Q10b … ADMITTED`, `cites_copy t`). N1b and N3 refuse copies. For consistency, add `v_c.copies_communication_id IS NULL`.
- **N3 (executed).** The fill "refuses nothing" only for an empty `app.user_id`. With a malformed one it raises before -33's guard: `Q16 garbage app.user_id: REFUSED 22P02 invalid input syntax for type uuid`, where the same row without a communication gets -33's `[S1c]`. This is the same class as battery-33 S1c2. It is refused either way, so it is not a hole: guard the cast (an EXCEPTION block, as `communication_recorder` does).
- **N4 (ACL executed; harmlessness predicted).** `REVOKE ALL ON FUNCTION project_bill_sending FROM PUBLIC` leaves `tally_app=X` from the default privileges (`{tally=X/tally,tally_app=X/tally}`). A direct call runs its UPDATE at depth 1, where `enforce_invoice_sending_record` refuses any change, so it cannot write. Revoke it from tally_app as well, so the comment ("called from the record's AFTER triggers only") is true.
- **N5 (executed).** The backfill (section 7) is in the patch, but the migration is only half done. On a clone of `tally` I made a bill sent before -34 (`delivery_attempts` 2, `delivery_confirmed_at` set), then applied -34. One backfilled load row appeared (`bill | email | is_load t | no_recorder t`). The first outcome recorded afterwards erased what was there: `after one outcome | sent | … | 1 | (null)`. Customers created before -34 also default to `email` with no grant, and stay that way. With nothing live this matters only for history loaded before go-live. Either backfill a `delivered` event when `delivery_confirmed_at` is set, and move pre-existing email elections that have no grant to mail, or say in the header that the backfill is approximate.
- **N6 (executed).** A history load by the owner with no session user is refused (`Q15 … [L1b]`). Loads must run under an app user. That is consistent with -33, but the M section could say so.
- **N7 (predicted).** N2a compares UTC days (R9). A door hanger left at 5:55 pm Central (23:55 UTC) on a visit that arrived at 6:05 pm Central (00:05 UTC the next day) is refused. This is acceptable under R9, but it shows in the evening hours of Texas utilities.
- **N8 (read).** The design's closing note says "the exception does not lock the bill". -05's `enforce_invoice_exception` reads the bill `FOR SHARE`, so a sending and an opened exception do serialize. The conclusion is unaffected; only the wording is wrong.

---

## Answers to the brief's questions

1. **Design and rulings.** Mostly implemented. Missed or half-done: R-6 under concurrency (B1), recording outcomes for voided bills (B2), the final read's meaning (S3), bill-message approval (S7), and the migration (N5). The bill's `sent_at`, `status = 'sent'` and the delivery columns have no direct path. Probes and battery checks: a direct UPDATE (B2a/B2b/B3a), a writable CTE (`Q13a … REFUSED [B2]`), multi-row and depth-2 writes (no mirrored trigger writes these columns; I grepped every `UPDATE public.invoices` in `tu.sql`: void_invoice ×8, the first_issued_at backfill, -25's updated_at touches, -26's dunning_stage). Replica mode does not matter, since every -34 trigger is ENABLE ALWAYS and setting replica needs a superuser.
2. **Paths around the rules.** B1, S1 and S2 are the paths found. tally_core has SELECT only on the new tables (from the grants). Loads close at go-live (M1b).
3. **Earlier patches.** All 14 invariants pass. -05's gate still runs on the projection's UPDATE (enabled ALWAYS), so a load bill is gated too. The one collision with an earlier fence is B2: -12's void seal against -34's projection. The ports are faithful and not weakened. battery-13 moves its fixture bill to pending instead of sent. battery-26 and race -26 give every execution a reading and turn the setting off from 2020; N2v–N2y test the setting. battery-33's S4o0–S4o3 replace the reference-only lapse. After S2 and S3 are fixed, the ports' `backfill` row and `regular_cycle` reads need revisiting.
4. **Concurrency.** I found no deadlock. A communication takes the version share lock, then (for a bill) the bill. An outcome locks the customer, then the bill. -26's dunning step takes its advisory lock, then the bill. Nothing takes the bill and then the customer, or the bill and then an advisory lock. The missing lock is S1. The time-based read in B1 is a separate concurrency hole that needs no lock wait at all.
5. **Tests.** Checks weaker than their labels: T2c and T2d ("an inactive supervisor / another utility's supervisor") are refused by row security, so the trigger's `is_active` and `tenant_id` tests are never reached. N2c uses a general letter with no location, so it does not separate the kind check from the location check. E1e and E1j cover recording order only. CM5 covers one of the two interleavings. Missing: S1's race, B1's interleaving, void then return (B2), a copy's outcomes (S5), a back-dated setting row (S2), old or wrong-purpose reads (S3), and a sending dated before its bill (S4). **Mutation runner, in priority order:** `enforce_invoice_sending_record` (the depth fence and each column), `enforce_communication`'s L2b conjuncts (tenant, kind, status, both bracket ends) and L3, `enforce_notice_template_version` (T2a's four conditions, T2e), `customer_consent_live` and `enforce_delivery_election`, `enforce_visit_notice_and_read`, and `enforce_dunning_communication`'s matching conjuncts.
6. **Residuals R1–R9.** None is blocking. R9 has an evening effect on N2a (N7).
