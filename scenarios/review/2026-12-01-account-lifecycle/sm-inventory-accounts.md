# State-machine inventory: accounts, premises, meters, readings, orders, rates

Source: `sql/tu.sql` as of commit 0846b83 (56,306 lines). Line numbers are tu.sql lines. "Live" means the last definition in the file. Every trigger listed is enabled. Read-only research; no repo file was edited.

Notation: **A** = allowed by the schema, **R** = refused by the schema, **free** = allowed with no guard (only the CHECK value list applies). "App role" means `tally_app`. "Superuser/owner" is the migration/history-load path, which most guards exempt.

General facts that apply to most tables below:
- **No hard delete.** `no_hard_delete` / `no_truncate` (loop at 13264-13293) cover tenants, customers, customer_tax_exemptions, service_locations, meters, meter_deployments, meter_readings, read_cycle_instances, service_orders, wna_monthly_adjustments. The rate tables get the same at 15945-15965. `read_cycle_meters` is **not** in either list, so its rows can be deleted.
- **No account table.** No `accounts` or `service_agreements` table exists. The customer row is the account (CI-122 agrees). `account_ledger` is the money ledger, not an account record.
- **No occupancy table** (details in section 2).
- **No deceased status** (details in section 1.4).

---

## 1. customers (status, deposit_status) and customer_state_events

### 1.1 Live values
- `customers.status`: active, inactive, final_billed, collections, closed. CHECK `customers_status_check`, line **2538** (never altered). Default 'active'.
- `customer_state_events.to_status` / `from_status`: the same five values (from_status may also be NULL). Lines **17759-17760**. `source` is one of operator, system, initial, backfill (17761).
- `customers.deposit_status`: none, held, partial_applied, applied, refunded, refund_pending. Line **2532**. This is a projection of the `deposits` rows (1.3). `deposits.status` (line 18126) also has `released`, which the customer projection never shows.

### 1.2 Guards on `status`: `enforce_customer_lifecycle()` (17783-17828), trigger `a_enforce_customer_lifecycle` (BEFORE INSERT OR UPDATE, 18782)
- **INSERT:** any of the five values is accepted. A customer can be created already `closed` or `final_billed`. `status_changed_at` is stamped by the server; any `status_reason` supplied is cleared. `z_log_customer_state_event` (17834, trigger 17846) writes the initial event with from NULL, reason 'account created', source 'initial'.
- **Any status change** needs a non-blank `status_reason`, otherwise it is refused (17796-17800). The trigger itself writes the event row: from, to, effective_at = clock_timestamp(), reason, changed_by, source 'operator'. Then it clears `status_reason` and `status_changed_by`. `status_changed_by` must be a user of the same tenant (`assert_same_tenant_user`).
- **closed → anything except active:** refused (17801-17804). closed → active (reopen) is allowed.
- **→ closed while the customer has a deposit in held, partial_applied, applied or refund_pending:** refused (17806-17810). The only way through is to record the refund (a zero refund when the deposit was fully applied) or to release the instrument. This applies from any source status, including collections → closed.
- **Nothing else is checked.** Closing does not look at the balance, open bills, meters or premises still attached, open service orders, pending one-off charges, or open disputes. Kyle's wider transition matrix is not encoded (DECISION-LOG D-2026-08-28-34: "only two matrix rules are enforced... the rest is Kyle's").

| From → To | Result | Guard / requirement | Line |
|---|---|---|---|
| (insert) → any of the 5 | A | initial event written; reason cleared | 17788-17794, 17834 |
| any → different status, no reason | R | status_reason required | 17796 |
| active → inactive / final_billed / collections | A (free + reason) | reason; event row | 17796, 17814 |
| active / inactive / final_billed / collections → closed, deposit unsettled | R | deposit gate | 17806 |
| active / inactive / final_billed / collections → closed, no unsettled deposit | A | reason; event | — |
| final_billed → active / inactive / collections | A (free) | reason only | — |
| collections → active / final_billed / inactive | A (free) | reason only | — |
| inactive → any non-closed | A (free) | reason only | — |
| closed → active | A | reason | 17801 |
| closed → inactive / final_billed / collections | R | "closed reopens only to active" | 17801-17804 |
| same → same with a reason | no-op | the reason is dropped, no event | 17820-17824 |

Terminal states: none. `closed` can be reopened to active.

### 1.3 deposit_status (derived; never written directly)
- `deposits.status` is set by `project_deposit_status()` (18565, AFTER INSERT on deposit_events, 18587). By event type: refunded → refunded; released → released; refund_initiated → refund_pending; applied_to_balance → applied if the remainder is 0, otherwise partial_applied.
- `customers.deposit_*` are set by `project_customer_deposit_scalars()` (18590, trigger 18633). The value is the latest open deposit's status. With no open deposit it is `refunded` if any deposit was ever refunded, otherwise `none`.
- A direct UPDATE of any `deposit_*` column is refused (`enforce_customer_deposit_projection`, 18651, trigger 18668; depth fence).
- Each change is logged to `customer_attribute_history` (17944; live body of `log_customer_attribute_changes` at 49887).
- Scenarios should test the deposit through deposit events. Writing `deposit_status` is never a valid scenario step. The full deposit state machine belongs to the deposits family and is not inventoried here.

### 1.4 Death / deceased: NOT BUILT
- No status value, column, `program_types` code or contact role exists for a deceased customer. A grep for deceas, death or estate in tu.sql finds nothing.
- Kyle's ruling (GBM `application/kyle-decisions-2026-10-15-waves-1-to-7-and-texas-first.md:35`, R-08) says:
  - death is a customer status with a date;
  - changing ownership needs proof (death certificate, obituary, and a will, conservatorship or spouse documentation);
  - a hold blocks shutoff and collections until the account passes to a family member;
  - after one month with no update, the system raises a medium-priority review exception.
- Parity row CI-085 (measurement doc line 416): GAP, high. Waves plan: "status or protective enrollment" (`application/step1-sequencing-2026-10-13.md:38`).

### 1.5 History and agreement
- `customer_state_events` (17743) is append-only: the `append_only` and `no_truncate` loop is at 18676-18681.
- Only the database writes it. `enforce_event_written_by_db()` (19141, trigger 19161) refuses any direct insert, except by a superuser.
- The stored status agrees with the log by construction: every change goes through the BEFORE trigger, which writes the event.
- `customer_status_as_of(customer, at)` (17773) reads the log. It returns NULL before the first event.
- Customers that existed before the log was added got one backfill row each, at created_at (18710).
- A superuser can still insert events that disagree with the row. That is an owner-only path.

### 1.6 Gaps
1. **G-C1.** Close with an open balance, open bills, live meters or premises still attached, or one-off charges still pending: not refused. CI-124 says "no schema guard stops a charge going pending after final_billed; that is scenario material".
2. **G-C2.** INSERT straight into `closed` / `final_billed` / `collections` is accepted.
3. **G-C3.** No order is enforced among active, final_billed, collections and inactive. For example, collections → active, final_billed → active and inactive → collections all pass with only a reason.
4. **G-C4.** Deceased status, its date, its hold and its one-month review are missing (R-08, CI-085).
5. **G-C5.** `status_reason` is free text with no reason catalogue (comment at 17740).
6. **G-C6.** The `customers` row carries no move-out or effective date of its own beyond `status_changed_at`, which is the server clock and not the business date. A backdated move-out has no stored business date on the status.
7. **G-C7.** Which statuses trigger a deposit refund is hard-coded as `c.status IN ('closed','final_billed','inactive')` (18318-18326, and the `account_closed` return-reason row at 31557). Whether `inactive` belongs is open Kyle question K8 (comment at 31557).
8. **G-C8.** INSERT with `deposit_status` other than 'none' is not refused, because the projection guard is BEFORE UPDATE only (18668).

### 1.7 Scenarios touching these moves
- Move-out to a final bill, with the deposit applied and the rest refunded: SCN-0009, 0029, 0044 (zero refund recorded, which is what lets a close pass the deposit gate), 0146, 0155, 0162, 0164, 0167, 0168.
- Former or written-off customer: SCN-0026, 0052, 0075 (a customer, a meter or a cycle can't be deleted).
- Collections: SCN-0031, 0033, 0058, 0120, 0124, 0126, 0128 (disconnection and collections bars, not the status move itself).
- **No scenario names a status move as its event**: active → final_billed → closed, reopen, closed → final_billed refused, a reason required, close refused while a deposit is unsettled. The first two plus the deposit-refusal case would cover the only built guards.
- Deceased: none.

---

## 2. service_locations and occupancy

### 2.1 Live values
`service_locations.status`: active, inactive, demolished. Line **4469**. Default 'active'.

### 2.2 Guards
- **None on `status`.** Triggers on service_locations:
  - `set_updated_at` (8462);
  - `a_enforce_service_location_state_vs_places` (26802), about the geographic `state` column (TX and so on) against place memberships;
  - `z_record_service_location_state` (49749), which also records the geographic state.
- Neither of the last two concerns `status`. `service_location_state_history` (49668) is the **geographic state** history, not a lifecycle history.
- All moves among active, inactive and demolished are free, in both directions. `demolished` → active is allowed. No code path sets `demolished`.
- **Deleting** a premise is refused (no_hard_delete, 13277).

| From → To | Result | Guard | Line |
|---|---|---|---|
| any → any of the 3 | A (free) | none | 4469 only |
| delete | R | no_hard_delete | 13277 |

### 2.3 Occupancy (Kyle 10-15, R-10): NOT BUILT
- No table records occupancy. A grep for occupan, vacan, owner_held or move_out finds only comments.
- The only link is `service_locations.customer_id uuid NOT NULL` (4443, FK 10439). That is one current customer, undated, and a premise can never be vacant.
- `customers.move_in_date` (2507) and `customers.landlord_customer_id` / `landlord_responsible` / `is_property_owner` are undated scalars.
- R-10 (GBM `kyle-decisions-2026-10-15...md:41`) asks for:
  - a separate dated occupancy record linking customer to location, with no overlap at one location;
  - each premise vacant, held by the owner, or held by a customer;
  - the account staying open while the customer moves between premises.
- Who held a premise at a past date is reconstructible only from `meter_readings.location_id` snapshots and invoices.

### 2.4 Related, but not occupancy
- `premise_place_memberships` (26584): a premise's jurisdictions, dated, void-only, no overlap.
- `service_location_acquisitions` (24513): the date a predecessor utility's premise was acquired, write-once.

### 2.5 History and agreement
No status history at all. Status changes are recorded only in `updated_at`.

### 2.6 Gaps
1. **G-L1.** Occupancy (vacant / owner / customer, dated, no overlap) is missing (CI-120 PARTIAL).
2. **G-L2.** `customer_id NOT NULL`, so a premise cannot be vacant.
3. **G-L3.** A demolished premise can return to active. It can also keep active meters (no check on meters.location_id), take new meter installs, and take new service orders.
4. **G-L4.** No status history.
5. **G-L5.** Changing `customer_id` on a premise (an occupant change) is free and leaves no history.

### 2.7 Scenarios
- Next occupant / vacancy after a move-out: SCN-0155 (the estimated final bill is put right at the next occupant's first actual), SCN-0167 (no next occupant), SCN-0161 (a new customer with no history).
- Two customers inside a correction window: SCN-0037.
- A meter moved between houses: SCN-0145.
- Premise not deleted: SCN-0075 (by implication).
- Demolished, inactive premise, owner-held, transfer between premises: **none**.

---

## 3. meters (status) and meter_deployments

### 3.1 Live values
- `meters.status`: active, inactive, removed, failed, testing. Line **3722**. Default 'active'.
- The tenant's `meter_redeployment_policy` is one of reuse_record, new_record, either (4614, CHECK 4625, default 'either').

### 3.2 Guards: `sync_meter_deployments()` (841-935, the only definition), trigger `trg_sync_meter_deployments` AFTER INSERT OR UPDATE (8567)
- **INSERT:**
  - with policy reuse_record and `replaces_meter_id` set: refused (858);
  - inserted `active` with a location: deployment no. 1 is created at `start_date` (863-873);
  - inserted in any other status: no deployment.
- **removed → active under policy new_record:** refused (884-889).
- **active → inactive / testing / failed / removed:** the open deployment is closed. Removal date = `meters.removal_date` or CURRENT_DATE; removal read = `last_read_value`. Removal reason is coalesced: testing gives testing_required, failed gives hardware_failure, inactive and removed give NULL (891-907).
- **inactive / testing / failed → active:** a new deployment, number = max + 1, is created at `start_date` or CURRENT_DATE, at the meter's current `location_id` (910-925).
- **removed → active** under reuse_record or either: **allowed, and no deployment is created.** 'removed' is left out of the reactivation branch at 910, so the meter becomes active with no open deployment (see G-M1).
- **Non-active ↔ non-active** (for example testing → failed → removed, or removed → inactive): free; deployments are untouched.
- **active → active** with a changed `location_id` (a move by edit): free. No deployment closes or opens (AC-7; SCN-0145(d) wants this refused).
- **Rate schedule:** `enforce_rate_schedule_assignable()` (15172; triggers on meters 15196 and meter_deployments 15199) refuses assigning a draft or archived schedule. Side effect: reactivating a meter whose schedule was archived since then fails, because the new deployment row's INSERT is checked.
- **Activation gate** (zone and pressure class confirmed, SCN-0136): application logic only. The columns are pair-CHECKed (12111-12116); the status is not gated.

**meter_deployments** (3356):
- `meter_deployments_no_overlap_excl` (12872): one meter has no two overlapping deployments, `[install, removal)`. A second open deployment is always refused.
- `removal_after_install_check` (12868).
- `enforce_meter_deployment_history()` (23787, trigger 23844), for the app role only:
  - an insert already removed is refused (that is a history load, which only the owner does);
  - meter_id, location_id, install_date, created_at and removal_recorded_at are frozen;
  - removal_date and removal_reason are write-once;
  - `removal_recorded_at` is stamped on the NULL → date transition.
- No rule stops two different meters being deployed at one premise at the same time. Whether that is intended is not stated.

| From → To (meters.status) | Result | Effect / guard | Line |
|---|---|---|---|
| insert active + location | A | deployment #1 opened | 863 |
| insert other status | A | no deployment | — |
| insert with replaces_meter_id, policy reuse_record | R | policy | 858 |
| active → inactive / testing / failed / removed | A | open deployment closed (date, read, reason) | 891 |
| inactive / testing / failed → active | A | new deployment opened at the current location | 910 |
| removed → active, policy new_record | R | policy | 884 |
| removed → active, policy reuse_record / either | A | **no deployment opened** (G-M1) | 910 omits it |
| non-active ↔ non-active | A (free) | none | — |
| active, location_id edited | A (free) | no deployment change (AC-7) | — |
| deployment insert already removed (app role) | R | history load is the owner's | 23806 |
| deployment removal date or reason changed once set | R | write-once | 23826 |
| second open deployment of one meter | R | exclusion | 12872 |
| assign a draft or archived schedule | R | assignable | 15172 |
| delete meter or deployment | R | no_hard_delete | 13279 |

Terminal states: none in the schema. Under new_record, `removed` is terminal for reactivation only.

### 3.3 History and agreement
- No meter status history table.
- `meter_deployments` is the installation history. It only partly agrees with `meters.status`: the sync covers active ↔ non-active, with the hole at removed → active.
- `meters.install_date` / `removal_date` / `end_date` are not reconciled with deployments.
- Nothing refuses "meter active with no open deployment" or "meter removed with an open deployment". The latter is reachable when the owner inserts a deployment directly.

### 3.4 Gaps
1. **G-M1.** removed → active under reuse_record or either leaves an active meter with no deployment. The comment at 938 says reuse_record is exactly the "reactivate the same row" pattern.
2. **G-M2.** A meter can move premises by editing `location_id`, with no removal or installation (SCN-0145(d); AC-7; CI-027 PARTIAL).
3. **G-M3.** No meter status history beyond deployments. inactive ↔ testing ↔ failed moves leave no record.
4. **G-M4.** Removal does not require a removal reading. `removal_read_value` takes `last_read_value`, which may be stale.
5. **G-M5.** No "cannot remove while ..." guard: for example a meter in an open billing run, or under an open correction case.
6. **G-M6.** A meter can be active at a demolished or inactive premise.

### 3.5 Scenarios
- Removal + installation (change-out): SCN-0144, 0145, 0150 (destroyed, no removal reading).
- Meter not deleted: SCN-0075.
- Deployment as a correction bound: SCN-0035, 0037, 0040, 0041.
- Pressure zone confirmed before activation: SCN-0136.
- removed → active, testing / failed states, redeployment policy: **none**.

---

## 4. meter_readings (status, validation_status) and read_validation_exceptions

### 4.1 Live values
- `status`: active, disputed, under_review, replaced, voided. Line **3584**.
- `validation_status`: pending_review, reviewed_clean, reviewed_with_exception, approved, released_to_billing, locked, void_released, excluded. Line **3585**.
- `meter_readings_consumed_flag_check` (36962): locked or void_released requires `billing_period_locked`.

### 4.2 validation_status
Live `enforce_reading_validation_workflow()` is at **55261** (re-created by -25; earlier bodies at 239, 36764, 38317). Trigger `trg_enforce_reading_validation_workflow` is BEFORE UPDATE (8532). Three other functions also guard the column: `enforce_read_exception_gate()` (17205, trigger 17330), `enforce_reading_born_unconsumed()` (36930, trigger 36951) and `enforce_dry_run_no_read_locks()` (12028).

| From → To | Result | Requirement | Line |
|---|---|---|---|
| insert as locked / void_released, or with any lock field | R (app) | born unconsumed; superuser history load exempt | 36936 |
| insert as pending_review / reviewed_* / approved / released_to_billing / excluded | A | approved / released need no open exception (none can exist yet), so **born billable is allowed** (G-R1) | 17205 |
| pending_review → reviewed_clean | A | no open exception | 17240 |
| pending_review → reviewed_with_exception | A | at least one exception row exists for the read | 17245 |
| pending_review → approved | A | no open exception; first validation stamps validated_at; consecutive-estimate cap | 17252, 17267 |
| pending_review → excluded | A (free) | no reason required | 55304 |
| reviewed_clean → approved / excluded | A | approved: no open exception | 55306 |
| reviewed_with_exception → approved | A | no open exception (all resolved) | 17252 |
| reviewed_with_exception → excluded / pending_review | A | — | 55308 |
| approved → released_to_billing | A | no open exception | 55310 |
| approved → excluded / pending_review | A | re-entry does not re-count the estimate streak | 55310 |
| released_to_billing → locked | A | billing_period_locked = true, locked_by_billing_run_id set; locked_at stamped; not by a dry run | 55325-55338, 12028 |
| excluded → pending_review | A | — | 55314 |
| locked → void_released | A only as `tally_void` (inside void_invoice()) | locked_by_invoice_id cleared, voided_from_invoice_id = that bill | 55282, 55374 |
| locked → anything else | R | "locked readings are terminal" | 55291 |
| void_released → released_to_billing | A | the correction run re-locks | 55316 |
| void_released → anything else | R | matrix | 55319 |
| released_to_billing → anything but locked | R | matrix | 55319 |
| any other pair (e.g. reviewed_clean → pending_review, excluded → approved) | R | matrix | 55319 |
| consumed read (flag set): any column outside the whitelist | R | Block 2 freeze | 55366 |
| validated read: is_estimated, register_type, meter_id, reading_date changed | R | streak derivation | 17228 |

Terminal: `locked`, except for the void.

### 4.3 status (active / disputed / under_review / replaced / voided)
Guard: `enforce_reading_dispute_status()` (**55431**, trigger 55471), plus the deferred check `enforce_dispute_reading_released()` (55479).
- Insert as disputed: refused (55441).
- → disputed: needs an open dispute naming the reading (55457).
- disputed → anything: refused while any open dispute names the reading (55462).
- A transaction that closes a reading's last open dispute must also move the reading out of disputed. Checked at commit (55479-55498).
- **Every other move is free.** That includes active ↔ under_review ↔ replaced ↔ voided, and voided → active. `status` is on the editable whitelist even for a billed (locked) reading (55349).
- Nothing ties `replaced` to `replaced_by_reading_id` or `replaces_read_id` (FKs only, 10007/10015). No code path sets `replaced`, `voided` or `under_review`.

| From → To | Result | Guard | Line |
|---|---|---|---|
| insert disputed | R | born not disputed | 55441 |
| → disputed, no open dispute | R | dispute record first | 55457 |
| → disputed with an open dispute | A | — | — |
| disputed → any while a dispute is open | R | stays until resolved or withdrawn | 55462 |
| dispute closed, reading left disputed | R at commit | — | 55479 |
| any ↔ active / under_review / replaced / voided | A (free) | none (G-R3) | — |

### 4.4 read_validation_exceptions
Table at 17063. `status` is open or resolved (**17099**). Guard `enforce_read_validation_exception()` (17135, trigger 17199). The open-row unique index (17114) allows one open row per (reading, rule).

| From → To | Result | Requirement | Line |
|---|---|---|---|
| insert not open | R | born open | 17158 |
| insert on a reading that is locked / void_released | R | correct a billed read with a replacement | 17148 |
| insert whose tenant or meter differs from the reading's | R | — | 17152 |
| open → resolved | A | disposition + non-blank reason code + resolved_by (resolved_at stamped) | 17103 CHECK, 17175 |
| resolve as field_order_dispatched | A | field_order_id names a service order for the same meter | 17105, 17178 |
| resolve as manual_read_entered / read_corrected | A | replacement_reading_id is a different reading of the same meter | 17106, 17183 |
| resolve as estimate_accepted / excluded / override | A | reason code only | 17107 |
| consecutive_estimate_over_cap resolved other than override / field_order_dispatched | R | — | 17108 |
| resolved → anything (any edit) | R | resolved is frozen | 17167 |
| identity columns of an open row changed | R | — | 17173 |
| delete | R | no_hard_delete | 17663 |

Terminal: `resolved`. No separate history; the resolved row is the record.

### 4.5 History and agreement
- No event table for either reading status. `validated_at` (first validation, server clock), `locked_at` and `voided_from_invoice_id` are stamps on the row.
- Dispute status agrees with `disputes` by trigger plus the commit check.
- Validation status agrees with exceptions only at the entry gates. Nothing re-checks a read that is already approved when a new exception is raised; a new exception on an approved read is allowed. The next forward step is then gated, but `approved` stays.

### 4.6 Gaps
1. **G-R1.** A reading can be **inserted** directly as approved or released_to_billing, skipping review. That is only safe if the tenant's `auto_approve_clean_reads` policy is honoured by the core.
2. **G-R2.** A move to `excluded` needs no reason, and nothing links it to an exception disposition. An exception resolved as `excluded` does not force the reading to `excluded`.
3. **G-R3.** `status` replaced / voided / under_review are unguarded and set by no code path. A billed reading's status can be flipped to voided or active freely. `replaced` need not agree with the replacement pointer.
4. **G-R4.** A new exception on an already approved or released read leaves it approved or released. It blocks only the next step: released → locked is a billable step, so it is re-gated.
5. **G-R5.** No reading status history.

### 4.7 Scenarios
- Re-read replaces a failed read, both kept: SCN-0139.
- Customer re-read: SCN-0140.
- Exceptions and the estimate cap: SCN-0141, 0142, 0148, 0151, 0159.
- Rollover / reverse read: SCN-0143.
- Stopped meter: SCN-0152.
- Self-read card failing checks: SCN-0165.
- Locked read voided and rebilled (locked → void_released → released_to_billing → locked): SCN-0002, 0027, 0033, 0132, 0133, 0157, 0162, 0166.
- Reading disputed before the bill: SCN-0172. Dispute closes and releases the reading: SCN-0174, 0176, 0178, 0180.
- Dry run changes nothing: SCN-0079.
- Billed at most once: SCN-0067.
- `excluded`, reviewed_with_exception → pending_review, born-approved, status voided / under_review: **none**.

---

## 5. read_cycle_instances and read_cycle_meters

### 5.1 Live values
- `read_cycle_instances.status`: draft, issued, reading, reads_complete, billed, cancelled. Line **4324**. The column comment gives the intended order: draft → issued → reading → reads_complete → billed, with cancelled as the abandon path.
- `read_cycle_meters.read_status`: pending, reading, captured, validated, approved, skipped, cant_read. Line **4371**.
- `skip_reason` is one of eight values, and `other` needs notes (11493, 11497).

### 5.2 Guards
**None on either status.** The only triggers are `set_updated_at` (8441, 8448).
- Any move is free: billed → draft, cancelled → issued, approved → pending, and so on.
- The "draft (editable) / issued (locked)" behaviour in the comment is not enforced. The locked meter set can be edited after issue.
- `skipped` or `cant_read` does not require a `skip_reason`.
- `captured` does not require `captured_reading_id`.
- The counters (`total_*`) are not maintained by any trigger.
- No code path sets any status. `billing_runs.read_cycle_instance_id` (FK 9047) does not move the instance to billed.
- Deleting `read_cycle_meters` rows is not refused (that table is not in the no-delete set). Deleting instances is refused.

| From → To | Result | Line |
|---|---|---|
| any → any (both tables) | A (free) | 4324 / 4371 only |
| delete read_cycle_instances | R | 13281 |
| delete read_cycle_meters | **A** | not protected |

### 5.3 History
None.

### 5.4 Gaps
- **G-RC1.** No lifecycle order is enforced.
- **G-RC2.** No issue lock on the meter set.
- **G-RC3.** skipped / cant_read need no reason.
- **G-RC4.** `read_cycle_meters` rows can be deleted.
- **G-RC5.** `billed` is not tied to a billing run.

### 5.5 Scenarios
Month missed / skipped read: SCN-0147, 0156, 0159 (inconclusive). Billed once per run: SCN-0067. **No scenario walks the read cycle lifecycle.**

---

## 6. service_orders

### 6.1 Live values
`status`: open, scheduled, dispatched, in_progress, on_hold, awaiting_billing_action, completed, requires_followup, cancelled, superseded. Line **4525**.

### 6.2 Guards
- **None on `status`.** Triggers: `set_updated_at` (8469) and `service_order_parent_cycle` (12437, parent links only).
- CHECKs constrain only who or what an order names, by order type:
  - 4521 `service_orders_check`: new_connect / reconnect / disconnect / transfer need a customer and a location;
  - 4522 `_check1`: meter types need a meter;
  - 4523 `_check2`: premise-type orders need a location;
  - 12298 `_final_read_referents_check`: final_read needs a customer, a location and a meter;
  - 12305 `_incident_location_check`;
  - 37376 `_ai_audit_required_check`.
- The comment (4540) says `completed` means billing consequences are applied **and** `billing_applied_at` is set. That is not CHECKed.
- `cancelled` does not require cancelled_at, cancelled_by or cancellation_reason.
- No status is terminal: completed → open and cancelled → in_progress are allowed.
- No code path sets `superseded`.
- Completing a final_read, new_connect or transfer order changes nothing else: no customer status, no reading, no deployment (CI-122 REP only: "core orchestrates").
- Deleting an order is refused (13283).

| From → To | Result | Line |
|---|---|---|
| any → any | A (free) | 4525 only |
| delete | R | 13283 |

### 6.3 History
None (`dispatched_at`, `started_at`, `completed_at`, `cancelled_at` are plain columns).

### 6.4 Gaps
- **G-SO1.** completed without billing_applied_at.
- **G-SO2.** cancelled without who, when or why.
- **G-SO3.** No terminal states.
- **G-SO4.** No status history.
- **G-SO5.** `superseded` is unused.
- **G-SO6.** Finishing a move-in or move-out order does not require the reading or the customer status move it implies (CI-122).

### 6.5 Scenarios
- Field order resolving an estimate-cap exception: SCN-0142, 0148, 0151.
- Tampering order: SCN-0018.
- Crossed meters: SCN-0038.
- **No scenario follows an order's lifecycle.**

---

## 7. tenants

### 7.1 Live values
`status`: onboarding, active, suspended, churned. Line **4628**.

### 7.2 Guards
- **None on `status`.** The tenant triggers guard other columns:
  - `cutover_date` (22091), platform-set only and bounded by meter tests;
  - `regulatory_class_mode` (23528);
  - aging edges (41242);
  - `create_accounting_close_head` (40743).
- `record_tenant_configuration_change()` (live body 46605) historises a fixed list of policy keys, and `status` is **not** among them, so a tenant status change leaves no history.
- Nothing reads `tenants.status`: no grep hit outside the CHECK. Suspended or churned tenants are not blocked from billing or anything else at the schema level.
- Going from onboarding to active does not require `cutover_date`.
- Deleting a tenant is refused (13275).

| From → To | Result | Line |
|---|---|---|
| any → any | A (free) | 4628 only |

### 7.3 Gaps
- **G-T1.** No order enforced: for example churned → active.
- **G-T2.** No history.
- **G-T3.** onboarding → active needs nothing (no cutover date, no first period).
- **G-T4.** No effect of suspended or churned anywhere.

### 7.4 Scenarios
Onboarding-related but not the status: SCN-0039 (before go-live), SCN-0040 (migrated meter), SCN-0050 (opening balances before the first period closes). Tenant status moves: **none**.

---

## 8. rate_schedules, rate_items, rate_schedule_items

### 8.1 rate_schedules

**Live values:**
- status: draft, active, archived. Line **14996**, which replaced the original 4219 that also had `expired`. D-2026-08-28-06 removed `expired`.
- `archive_reason`: abandoned_draft, superseded_by_filing, service_discontinued (14999).
- `rate_schedules_lifecycle_consistent_check` (15002) ties status to archive_reason, archived_at and activated_at.

**Guards:**
- `enforce_rate_schedule_lifecycle()` (15018, trigger 15059).
- `enforce_reference_header()` (live 38247), which needs a version receipt for every lifecycle move: `assert_reference_version()` in the same transaction.
- The app role may UPDATE only status, updated_at, archive_reason, activated_at and archived_at (38310).

| From → To | Result | Requirement | Line |
|---|---|---|---|
| insert not draft | R | born draft | 15024 |
| draft → active | A | an open version row exists; activated_at stamped; version receipt | 15040, 38274 |
| draft → archived | A | archive_reason = abandoned_draft; no open unexpired version; archived_at stamped | 15046, 38293 |
| active → archived | A | reason superseded_by_filing or service_discontinued; every open version has an expiry_date | 15002, 38293 |
| active → draft | R | — | 15036 |
| archived → anything | R | terminal | 15033, 38286 |
| archive_reason / archived_at / activated_at changed without a status move | R | — | 15052 |
| any lifecycle move without the version receipt | R | CI-011 | 38274 |
| new version on an archived schedule | R | bitemporal guard | 14660 |
| assign a draft or archived schedule to a meter or deployment | R | 15172 | — |
| delete | R | header guard | 38259 |

Terminal: archived.

**Gap G-RS1:** archiving an active schedule does not check meters or deployments still assigned to it; they keep billing on it. Is that intended? An expiry date on every version is required, so billing past the end finds no version. Scenario-worthy.

### 8.2 rate_items

**Live values:** active, paused, archived. Line **4110**.

**Guards:**
- `enforce_reference_header` (trigger 15542, live body 38247): identity frozen; version receipt for any change; archived terminal; archiving needs no open unexpired `rate_item_versions` row.
- `enforce_reference_header_birth` (38238): born at version 1.
- The app role may UPDATE only status and updated_at (38311).
- There is no status check on insert: a rate item may be born `paused` or `archived`.
- active ↔ paused is free, apart from the version receipt.

| From → To | Result | Line |
|---|---|---|
| active ↔ paused | A (receipt) | 38274 |
| active / paused → archived | A (receipt; no open unexpired version) | 38293 |
| archived → any | R | 38286 |
| insert as archived / paused | A (G-RI1) | — |

### 8.3 rate_schedule_items (bitemporal rows)

**Live values:**
- status: active, paused, archived. Line **4169**.
- `rate_schedule_items_archived_has_end_check` (15642): archived needs an expiry_date.
- `closed_type`: superseded or retracted (15636).

**Guards:** `a_enforce_bitemporal_assertion` (15662) with mutable columns `notes,metadata,updated_at` only.
- `status` cannot change in place on an asserted row. Every status change is close (recorded_until, closed_type, closed_reason) plus insert of a successor (`supersedes_id`, change_type succession or correction).
- A correction needs a change_reason (15632).
- Closed rows are immutable.
- Born `backfill`: refused.
- Born closed: refused.
- Delete: refused (14630).

| From → To | Result | Line |
|---|---|---|
| status edited in place | R | 14690 |
| close + successor with the new status | A | 14614 |
| archived without expiry_date | R | 15642 |
| edit a closed row | R | 14676 |

**Agreement:** history *is* the table (transaction time). Valid time is effective_date / expiry_date.

### 8.4 Scenarios
- Rate keyed wrong, corrected by a new record: SCN-0069.
- Row retracted: SCN-0070.
- Dated customer schedule: SCN-0077.
- Mid-period rate change: SCN-0001.
- Setup records retired, not deleted: SCN-0075.
- Draft → active → archived schedule, paused item, archive refused with an unexpired version, assigning an archived schedule refused: **none**.

---

## 9. customer_tax_exemptions

### 9.1 Live values
`status`: pending_verification, active, expired, revoked, rejected. Line **2883**. Default pending_verification (15760).

CHECKs:
- `active_is_verified_check` (15766): active, expired and revoked need verified_by and verified_at.
- `assertion_state_check` (15769): pending_verification and rejected are drafts with recorded_at NULL; active, expired and revoked are asserted.
- `revoked_check` (15773): revoked_at, revoked_by and effective_end.
- `expired_check` (15776): effective_end.

### 9.2 Guards
- Live `enforce_tax_exemption_lifecycle()` (**20252**, trigger 15835).
- `b_enforce_bitemporal_assertion` (15838; mutable notes, metadata, updated_at).
- An exclusion constraint allows no two open asserted rows per (customer, type, bracket) (D-2026-08-28-04).

| From → To | Result | Requirement | Line |
|---|---|---|---|
| insert pending_verification / rejected | A | draft | — |
| insert active / expired / revoked | A | verified_by/at; certificate evidence (an alphanumeric certificate_number or url) unless the category is flag-only; recorded_at stamped | 20280 |
| pending_verification → active | A | verified; certificate evidence | 20262, 20280 |
| pending_verification → rejected | A | — | 20262 |
| pending_verification → expired / revoked | R | — | 20262 |
| rejected → anything | R | terminal | 20259 |
| active → expired / revoked in place | R | asserted rows never change status; close + successor row with effective_end and status | 20265 |
| close active + insert revoked / expired successor | A | revoked: revoked_at, revoked_by, effective_end; expired: effective_end | 15773-15776 |
| edit a closed row | R | bitemporal | 14676 |

Terminal: rejected (a draft); closed rows.

**History:** the table itself (bitemporal). `customer_tax_exemption_as_of()` reads it.

**Gap G-TX1:** the legacy `customers.is_tax_exempt` / `tax_exemption_*` columns stay unguarded and can disagree with this table. This is a recorded residual (D-2026-09-04-06).

### 9.3 Scenarios
- Exempt customer, only for the covered service and period: SCN-0107.
- State-agency exemption: SCN-0054.
- Business vs home use: SCN-0111.
- Pending → rejected, revocation as a successor row, expiry, a certificate missing at verification: **only SCN-0107 touches them** (check its cases before adding).

---

## 10. wna_monthly_adjustments

### 10.1 Live values
`status`: pending, approved, applied, archived. Line **4955**. `assertion_state_check` (15872): pending is a draft (recorded_at NULL); any other status needs recorded_at, approved_by and approved_at.

### 10.2 Guards
- `enforce_wna_adjustment_lifecycle()` (15899, trigger 15916).
- Bitemporal guard (15919), with `status,notes,updated_at` mutable in place. This is the one table where an asserted row's status moves in place (D-2026-08-28-04).
- The open-row unique index allows one asserted open row per zone and month (15895).

| From → To | Result | Requirement | Line |
|---|---|---|---|
| pending → approved / applied / archived | A | approved_by and approved_at (CHECK); recorded_at stamped. **pending → applied or → archived directly is allowed** (G-W1) | 15872, 15906 |
| approved → applied / archived | A | — | 15904 |
| applied → archived | A | — | 15904 |
| any backward (applied → approved, archived → any, approved → pending) | R | forward only | 15904 |
| HDD or factor restated | close + successor (correction) | change_reason | 15878 |

Terminal: archived.

### 10.3 Scenarios
None. The SCN-0180 hit is a false match.

---

## 11. Parity grades CI-120 to CI-124 (`application/invariant-parity-measurement-2026-10-13.md` lines 451-455)

There is no later dated update to these rows; the families table at line 248 counts them.

| Invariant | Grade | What exists | What is missing |
|---|---|---|---|
| **CI-120** Premise persists independent of occupancy | partial / PARTIAL, med | service_locations is its own table; dated, void-only place memberships with no overlap; no delete | `service_locations.customer_id` is NOT NULL, so a premise cannot await its next occupant; no occupancy or tenancy history. Needs a dated occupancy table (or a nullable customer_id with history) so the occupant on any past date is reproducible. |
| **CI-121** Account lifecycle state discipline | partial / REP+PROT, high | status CHECK; `enforce_customer_lifecycle` (reason required, closed reopens only to active, no close with an open deposit); append-only DB-stamped `customer_state_events`; `customer_status_as_of()`; attribute history | The core decides which transitions are legal; the schema enforces only closed → active and the deposit gate. |
| **CI-122** Move-in / move-out events produce the required billing events | partial / REP, med | service_order types (new_connect, transfer, final_read, seasonal_*); referent CHECKs; deployments; readings; invoices | The core orchestrates: completing a move-in or move-out order emits the initial or final read, the prorated final bill and the deposit disposition. No service_agreements table. |
| **CI-123** Meter change-out propagates to billing | app-discipline / REP+PROT, med | deployment no-overlap exclusion; DB-stamped `removal_recorded_at`; history-load vs app split; change-out orders need a meter | The core must read deployments before billing and split consumption at the swap date. A late-recorded removal is visible through removal_recorded_at. |
| **CI-124** Final bill only after pending adjustments settle | app-discipline / REP, med | `final_billed` status; one-off charges pending / billed / void_pending_rebill with their immutability guard; void_invoice() and the reversal chain | The core gates the final bill on zero pending adjustments and issues a corrected final or post-closure invoice. **No schema guard stops a charge going pending after final_billed — "scenario material".** |

Related: CI-085 (deceased hold) is GAP, high (line 416).

---

## 12. Suggested scenario coverage: the built guards no scenario yet exercises

1. Customer: a status change without a reason is refused; closed → final_billed is refused and closed → active is allowed; a close is refused while a deposit is held or applied-unsettled, and allowed after the zero refund is recorded (SCN-0044 is the money side); status as of a past date is read from the log.
2. Meter: under new_record, removed → active is refused. Under reuse_record, testing → active opens a new deployment and removed → active opens none (a gap to record as expected-refused). An app-role insert of an already-removed deployment is refused. A deployment's removal date is write-once. A second open deployment is refused.
3. Reading: the validation matrix refusals (locked → approved; released_to_billing → approved; a void outside void_invoice); reviewed_clean refused with an open exception; reviewed_with_exception refused with no exception row; an exception refused on a locked read; a resolved exception is frozen; over-cap resolutions are limited to override or field order.
4. Rate schedule: born draft; activation refused with no version; draft archived only as abandoned_draft; archive refused with an unexpired version; archived terminal; an archived or draft schedule can't be assigned.
5. Tax exemption: pending → rejected is terminal; activation refused without certificate evidence; revocation by successor row only.
6. WNA: forward only once approved.
7. Expected-refused but unbuilt (write against the rulings, and say so): a deceased status with its hold (R-08); a vacant or owner-held premise and dated occupancy (R-10); a move by location edit (SCN-0145(d)); close with an open balance; the read-cycle and service-order lifecycles; demolished premise effects; tenant suspended or churned effects.
