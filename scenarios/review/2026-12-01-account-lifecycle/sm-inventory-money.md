# State machines of the money and billing records: what moves `tu.sql` allows and refuses

Read-only inventory of `sql/tu.sql` (56,306 lines, as of commit 0846b83). The last definition of each object wins. Line numbers are tu.sql lines. "Scn" lists the existing scenarios in `scenarios/*.md` that exercise a move; "none" means no scenario does yet.

Conventions used throughout:
- **Superuser history load.** Almost every guard exempts a superuser's insert (born in any status). Scenarios should assume the app role (`tally_app`).
- **READ COMMITTED.** Every status move on payments and credits, every void, period close, period withdrawal and dispute event refuses any other isolation level (error 25000). Each is a cheap refusal scenario.
- **"Cause row".** Payments, credits and disputes carry `status_cause_id` and `status_recorded_at`. The cause row is the one behind the last move; the database stamps the time. Both change only together with the status (refused otherwise).

---

## 1. invoices

**Live values** (CHECK 1692, never altered): `draft, pending, held, sent, paid, partial, overdue, void, write_off`.
- Not yet issued: `draft`, `held` (`is_invoice_issued`, 13300). Every other value counts as issued.
- `amount_paid` and `balance` were dropped in v5.4.2-23 (44656). What is open on a bill is now derived by `invoice_position_as_of` (44597) and `invoice_line_position_as_of` (44575). **So `paid`, `partial` and `overdue` are stored labels that no code sets and no position backs** (see gaps).

**Guards** (the live functions):
- `enforce_invoice_immutable` (38574), on BEFORE INSERT/UPDATE/DELETE.
  - Only a draft may be deleted, and only if no billed charge or locked read is attached.
  - Only `void_invoice` (running as `tally_void`) may set `void`.
  - Draft and held bills are freely editable.
  - `void` is terminal: only notes and metadata may change.
  - Issued to `draft` or `held` is refused.
  - The billed content of an issued bill is frozen.
- `enforce_invoice_first_issued` (20610): stamps `first_issued_at` on the first move from draft/held into an issued status other than void. The column is write-once.
- `enforce_invoice_predelivery_gate` (17624): an open `invoice_exceptions` row with `blocks_delivery` refuses:
  - draft/held → `pending`;
  - any → `sent`;
  - setting `sent_at` or `delivery_confirmed_at`.
- `enforce_invoice_hold_metadata` (177; trigger 8518): entering `held` requires `hold_reason` (stamps `held_at`). Leaving `held` clears all three hold columns.
- Deferred checks at commit when a bill enters an issued status (a void excepted):
  - `enforce_invoice_has_snapshot` (21031; comment 21094): exactly one matching calculation snapshot;
  - `enforce_invoice_surcharge_lines_and_bases` (19531);
  - `enforce_invoice_line_arithmetic` (39664);
  - `enforce_invoice_line_class` (45300).
- `enforce_invoice_image_hash` (37510): `pdf_url` and `pdf_sha256` are write-once once issued.
- `void_invoice()` (43410, SECURITY DEFINER, owner `tally_void`):
  - It refuses a bill whose status is not one of `pending, sent, overdue, partial, paid, held`. So **draft and write_off are not voidable**.
  - It requires `void_reason_code` (CHECK 1692+: `wrong_read, wrong_rate, wrong_customer, duplicate, service_date_error, system_error, other`), and notes when the code is `other`.
  - If the bill was ever issued (`first_issued_at`), there must be a `charge` ledger entry to reverse. If none exists, the void is refused.
  - It reverses what is left of that charge (posting nothing if nothing is left), releases locked reads (`void_released`), and moves billed one-off charges to `pending` or `void_pending_rebill` depending on the reason code.
  - It writes an `invoice_events` row of type `voided`.

| From → To | Allowed? | What it requires, or why it is refused | Line | Scn |
|---|---|---|---|---|
| (insert) → draft/held/any issued | allowed | `first_issued_at` forced NULL on insert. Born `void` refused (app). An insert in an issued status still runs the deferred snapshot and line checks | 38574, 20610 | — |
| draft ↔ held | allowed | `hold_reason` on entering held | 177 | none |
| draft/held → pending | allowed | no open blocking exception; snapshot, lines, bases, class at commit; stamps `first_issued_at` | 17624, 21031 | 0001, 0002, 0073 |
| draft/held → sent | allowed | same as above | 17624 | 0073 |
| draft/held → paid/partial/overdue/write_off | **allowed** | the deferred snapshot and line checks only; **the pre-delivery gate is skipped** | 17624 | none |
| issued → another issued status (e.g. paid → sent, write_off → paid) | **allowed** | no ordering among issued statuses | 38574 | none |
| issued → draft/held | refused | "an issued bill is corrected by void + rebill" | 38574 | none |
| issued (not write_off) → void | allowed, via `void_invoice` only | reason code; READ COMMITTED; a charge entry exists; reversal posted | 43410 | 0002, 0004, 0005, 0029, 0030, 0033, 0089, 0162, 0166, 0174, 0176, 0178 |
| held → void | allowed, via `void_invoice` | posts nothing; `first_issued_at` stays NULL, so the replacement may not name the bill as a correction | 43410, 20610 | 0003 |
| draft → void | **refused** (not voidable) | a draft is deleted instead | 43410 | 0073 (e), see gap G2 |
| write_off → void | refused (not voidable) | — | 43410 | none |
| any → void by direct UPDATE | refused | `void_invoice` only | 38574 | none |
| void → anything | refused (terminal) | — | 38574 | none |
| issued: edit billed content | refused | frozen set | 38574 | 0073 (a–d) |
| delete a draft | allowed if nothing is attached | — | 38574 | 0073 (e) |
| delete a non-draft | refused | — | 38574 | 0073 (d), 0075 |

**History:** `invoice_events` (3252; event types last set at 17591). It is written only by `void_invoice` (`voided`), by the exception logger (`exception_raised/resolved/overridden`) and by the reversal-depth monitor (12082). No row is written for `sent`, `held`, released from hold, paid or overdue, although those event types exist. The rest of the status history is not recorded.

## 2. adhoc_charges (one-off charges)

**Live values** (CHECK 1478): `pending, billed, void, waived, void_pending_rebill`.

Related constraints:
- `adhoc_charges_billed_names_its_bill` (38747): status is `billed` exactly when `billed_on_invoice_id` is set.
- `void_reason` required for `void`, `waive_reason` for `waived` (45297).

**Guards:**
- `enforce_adhoc_charge_immutable` (45168):
  - `void` and `waived` are terminal.
  - `billed` is left only by `tally_void`, to `pending` or `void_pending_rebill`, clearing the three billing pointers and setting `voided_from_invoice_id`.
  - The billing pointers are frozen while billed.
  - The charge's identity and regulatory class are fixed from insert.
- `enforce_attach_to_live_invoice` (38703): the bill named must be visible, of the same tenant, and not void.
- `enforce_adhoc_charge_born_unvoided` (39824).
- `enforce_adhoc_charge_approval_capture` (37481): `requires_approval` and the threshold are write-once.

| From → To | Allowed? | What it requires, or why it is refused | Line | Scn |
|---|---|---|---|---|
| (insert) → any status | allowed | not with `voided_from_invoice_id` | 39824 | — |
| pending → billed | allowed | names a live (non-void) bill of the same tenant; **a draft or held bill is accepted** | 38703, 38747 | 0025, 0084 |
| pending → void | allowed | `void_reason`; `voided_at`/`voided_by` not required | 45297 | none |
| pending → waived | allowed | `waive_reason`; `waived_at`/`waived_by` not required | 45297 | 0140 |
| billed → pending | only within `void_invoice` (codes wrong_read, wrong_rate, service_date_error, system_error) | pointers cleared | 45168, 43410 | 0002 (implied) |
| billed → void_pending_rebill | only within `void_invoice` (other codes) | — | 45168, 43410 | none |
| billed → anything else | refused | — | 45168 | none |
| void_pending_rebill → pending/billed/void/waived | **allowed, no guard** | — | — | none |
| void/waived → anything | refused (terminal) | — | 45168 | none |

**History:** none of its own. Only the invoice's `voided` event counts the released charges in its metadata.

## 3. payments

**Live values** (CHECK 44646): `pending, posted, nsf, reversed, voided`.
- `refunded` was dropped (Ryan, 2026-10-21; decision log line 346).
- `deposit_status` was dropped with its two checks (44649–44653).

Other constraints:
- `effective_date` is required in every status but pending and voided (37104).
- `return_code` is allowed only on nsf/reversed (37106).
- An ACH payment that goes nsf needs a return code (37108).

**Guards:**
- `enforce_cash_birth` (45120): a payment is born `pending` with no cause and no stamp. A payment from a suspense receipt is born `pending` or `voided` (50557 at +94).
- `enforce_payment_immutable` (44720): forward-only moves, READ COMMITTED, the payment's own lock, a cause row named for each move (table below). Before nsf, reversed or voided:
  - its applications must net to 0;
  - its overpayment family must be neither applied nor holding a pending refund.

  A refund that leaves (voided, nsf or reversed) also:
  - takes its source's lock;
  - runs `check_cash_leaving_order`.
- `enforce_payment_effective_date` (37188): `effective_date` and its method are frozen once the payment leaves pending; `return_code` is write-once.
- `enforce_shortfall_source_moves` (48776, AFTER, on nsf/reversed/voided):
  - refused while the payment or its overpayment credit is applied to a bounced payment's shortfall;
  - for a refund that leaves, the repaid cap is rechecked (`check_shortfall_repaid`).
- `enforce_escheated_credit_settled` (46117, deferred): when a refund of an escheated credit comes back, what came back must be carried to a `refund_reissue` credit in the same transaction.
- `enforce_payment_suspense_pledge` (50557), for a receipt's payment:
  - reversed takes no bank code afterwards;
  - before nsf/reversed, no untyped take-back row;
  - nsf is refused if the whole was misposted;
  - reversed takes a bank code only where the named row takes back the whole payment.
- `a_enforce_accounting_freeze` (40947): only `payment_date` and tenant are frozen by a closed period. **A status move on a payment dated in a closed period is not refused.** Its cause ledger row is dated in the open period.

| From → To | Allowed? | What it requires (cause row in `status_cause_id`) | Line | Scn |
|---|---|---|---|---|
| (insert) → pending | allowed | no cause, no stamp | 45120 | all cash scenarios |
| (insert) → anything else | refused (app) | — | 45120 | none |
| pending → posted | allowed | its posting ledger entry: of its own kind (payment, deposit or refund), referencing it, at −amount, nothing under it; `effective_date` set | 44720, 37104 | 0074, 0096, 0102, 0121 |
| pending → voided | allowed | no cause; no ledger row references it; nothing applied | 44720 | 0096 (c) |
| posted → nsf | allowed | an nsf ledger row reversing its posting entry, leaving it at 0; nothing applied; not repaying a shortfall; ACH needs a return code | 44720, 48776, 37108 | 0084, 0085, 0086, 0087, 0097, 0099, 0122 |
| posted → reversed | allowed | a non-nsf ledger reversal leaving the posting entry at 0; same conditions as nsf | 44720 | 0074, 0096 (b), 0101, 0121, 0122 (b) |
| posted → nsf/reversed while applied | refused | undo the applications first | 44720 | 0084, 0096 (b) |
| posted → voided | refused | "it is reversed, not voided" | 44720 | 0096 (c) |
| pending → nsf/reversed | refused | — | 44720 | none |
| nsf/reversed/voided → anything | refused (terminal) | — | 44720 | 0084 (second return), 0096 (c) |
| refund payment pending → voided/nsf/reversed (the refund leaves) | allowed | source lock; leaving order; an escheated source carries the money to a reissue | 44720, 46117 | 0088 |
| status unchanged, cause or stamp changed | refused | — | 44720 | none |

**Derived states:** `payment_position_as_of` (48206) gives received, applied, credited, refunded, remaining and repaid. "Refunded" is now remaining = 0 read from this position. **History:** only the last move's cause and time. Because statuses move forward only, the path is implied, and the ledger rows are the real events.

## 4. customer_credits and customer_credit_approvals

**Live values:**
- `status` (CHECK 44643): `active, escheated, voided`. `fully_applied`, `refunded` and `donated` are gone.
- `escheat_status` (CHECK 2658, never altered): `active, dormancy_approaching, due_diligence_sent, escheated, owner_claimed`.

**Guards on `status`:**
- `enforce_cash_birth` (45120): a credit is born `active`.
- `enforce_customer_credit_immutable` (44906): fields are fixed from insert, `escheated_at` is write-once, and the only moves are `active → escheated | voided`.
- `enforce_shortfall_reissue_rows` (48917): a `shortfall_reissue` credit is never voided.
- `a_enforce_accounting_freeze` (40950): on `issued_date` only.

| From → To | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → active | allowed | overpayment credits need an approval row (FK `customer_credits_approval_fkey`) | 45120 | 0082, 0086 |
| active → voided | allowed | cause: the reversal of its `credit_issued` entry leaving it at 0, or no cause for an overpayment, a `refund_reissue`, or a credit never on the ledger. Also: nothing drawn on it (applied, refunded, donated, escheated); takes the payment's lock first. A `refund_reissue` may be voided only if its source credit is still active and it carries no absorbed share | 44906 | none (0074 states the rule generally) |
| active → voided (`shortfall_reissue`) | refused | nothing goes back to an escheated credit | 48917 | 0100 (implied) |
| active → escheated | allowed | cause: an `escheated_to_state` escheatment event for it; nothing left (position at 9999-12-31 and now); no pending refund; no money of its own covering a shortfall beside it | 44906 | 0103, 0119 (receipts, not credits); 0088 (c) |
| escheated/voided → anything | refused (terminal) | — | 44906 | none |

**`escheat_status`: no guard at all.** No trigger reads or restricts it. Any value can move to any value, and nothing ties it to `status` or to escheatment events (see gap G6).

**Derived:** `customer_credit_position_as_of` (47944), `customer_credit_own_remaining_as_of` (44547). "Refunded" and "donated" read as remaining 0.

**History:** the cause and stamp on the row; `escheatment_events` (2983) for the dormancy, notice and remittance steps.

**customer_credit_approvals** (43873): no status; append-only (43896); an amount > 0 and an approver.

## 5. deposits

**Live values** (CHECK 18126, never altered): `held, partial_applied, applied, refund_pending, refunded, released`.
- `deposits_status_dates_check`: `refunded_on` is set exactly when refunded, `released_on` exactly when released.
- `released` is only for non-cash instruments (18129).

**Guards:**
- `enforce_deposit` (35384):
  - born `held` with no refund or release dates;
  - identity frozen;
  - a direct UPDATE of status or dates refused (only the projection at trigger depth ≥ 2 may write them).
- `enforce_deposit_event` (36305):
  - locks the deposit;
  - nothing after `refunded` or `released`;
  - the per-event rules in the table below.
- `project_deposit_status` (36573): the status follows the events.
- `deposit_events` is append-only (18677). A customer cannot be closed while a deposit is open (17807).

| From → To (by event) | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → held | allowed | rule/tariff citation set; the `posted` event is written by the database | 35384, 35655 | 0007, 0011, 0042 |
| held/partial_applied → partial_applied or applied (`applied_to_balance`) | allowed | 0 < amount ≤ remainder; no refund notice; not inside a period whose interest has already accrued; principal never negative | 36305 | 0009, 0029, 0043, 0044, 0162 |
| applied → partial_applied (`instalment_received`) | allowed | no refund notice; total received ≤ principal | 36305 | none |
| any open status (unchanged) (`principal_returned`, `interest_*`) | allowed | partial return < remainder; interest credited ≤ earned | 36305 | 0012, 0032, 0042, 0043 |
| open → refund_pending (`refund_initiated`) | allowed | amount = remainder; no earlier notice | 36305 | 0044 (zero refund) |
| open/refund_pending → refunded | allowed (cash only) | amount = remainder; all accrued interest credited; dated on/after the notice and every earlier event; legacy deposits need a reason | 36305 | 0007, 0009, 0044 |
| open/refund_pending → released | allowed (non-cash only) | as above | 36305 | none |
| refund_pending → applied_to_balance / principal_returned / instalment | refused | the remainder is committed to the customer | 36305 | none |
| refund_pending → held (cancel a refund) | **refused: no event exists** | — | — | none |
| refunded/released → anything | refused (terminal) | — | 36305 | 0029 ("does not reappear as held") |
| direct UPDATE of status | refused | — | 35384 | none |

**History:** `deposit_events`, complete and append-only. A projection onto `customers.deposit_status` is logged in `customer_attribute_history`.

## 6. billing_runs

**Live values** (CHECK 2367): `pending, in_progress, review, approved, posted, failed, cancelled`.

**Guards:**
- `enforce_dry_run_terminal_status` (12044, BEFORE UPDATE only): `is_dry_run` is immutable, and a dry run may not move to `approved` or `posted`.
- `enforce_billing_run_clock_and_election` (20419): `started_at` is write-once; `run_type` and `correction_rate_mode` are frozen while snapshots exist.
- Nothing else guards the status.

| From → To | Allowed? | Guard | Line | Scn |
|---|---|---|---|---|
| any → any (real run) | **allowed, no guard** | — | — | 0067 (c2: failed → running "accepted today") |
| dry run → approved/posted (UPDATE) | refused | — | 12044 | 0079 |
| dry run **born** approved/posted (INSERT) | **accepted** | the trigger is UPDATE only | 12059 | 0079 (e) "today both are accepted" |
| → cancelled without `cancelled_by`/`cancelled_at` | **accepted** | the column comment says required; no CHECK | 2417 | none |
| posted → pending/in_progress | **accepted** | — | — | none |

**History:** none.

## 7. accounting_periods

**Live values** (CHECK 40775): `open, closed, withdrawn`.
- Stamp checks: `closed_at` is set exactly when closed, `withdrawn_at` exactly when withdrawn.
- `no_overlap` excludes withdrawn periods.

**Guards:**
- `enforce_accounting_period` (40793):
  - an insert is born open, at READ COMMITTED, under the tenant chain lock, starting the day after the latest period;
  - the only UPDATEs are the close (by `tally_close`) and a withdrawal;
  - DELETE and TRUNCATE are refused.
- `close_accounting_period()` (41603, SECURITY DEFINER, owner `tally_close`).
- `enforce_accounting_freeze` (40890): rows dated on or before `closed_through` are refused on account_ledger, payments, customer_credits and shortfall_applications. **Invoices are not on the list**; their ledger charge row is.

| From → To | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → open | allowed | starts the day after the latest; no overlap | 40793 | 0020, 0050, 0051 |
| (insert) → closed/withdrawn | refused | — | 40793 | none |
| open → closed | allowed, via `close_accounting_period` only | supervisor (`app.user_id`); last day has ended everywhere (UTC-12); next in order; no row dated in the period recorded after the close instant; writes the snapshot; moves `closed_through` | 41603 | 0020, 0022 |
| open → closed by direct UPDATE | refused | — | 40793 | none |
| open → withdrawn | allowed | only the tenant's latest period; `app.user_id` required; dates otherwise unchanged | 40793 | 0051 (b) |
| non-latest open → withdrawn | refused | — | 40793 | 0051 (d, against a closed October) |
| closed → anything (reopen) | refused | — | 40793, 41603 | none explicit |
| withdrawn → anything | refused | — | 40793 | none |
| delete | refused | — | 40793 | 0051 (e) |

**History:** `accounting_period_snapshots` and their lines, written at the close; the stamps on the row.

## 8. customer_program_enrollments

**Live values** (CHECK 11773): `pending_application, active, expired, breached, canceled, superseded`.

**Guards. None restrict a status move.** What exists:
- a unique active enrollment per customer and program type (`idx_cpe_one_active_per_type`);
- `enforce_enrollment_attestation` (37632): an active enrollment of a type that requires attestation carries its document and receipt time;
- `enforce_enrollment_customer_immutable` (11809);
- `validate_enrollment_supersedes_chain` (11827): the superseded row must have the same tenant, customer and type;
- `enforce_enrollment_not_agency_pledge` (51439) and `enforce_enrollment_not_pending_dispute` (55230): retired program types;
- `recompute_do_not_disconnect` (11861): projects `customers.do_not_disconnect`;
- the dates check (end ≥ start).

| From → To | Allowed? | Guard | Line | Scn |
|---|---|---|---|---|
| (insert) → active | allowed | attestation when the type requires it; one active per type | 37632 | none |
| pending_application → active | allowed | attestation | 37632 | none |
| active → expired/breached/canceled/superseded | allowed, **no requirement** (no end date, reason or successor) | — | — | none |
| expired/breached/canceled/superseded → active | **allowed** | only the attestation rule and one-active | — | none |
| delete | **allowed** (no `no_hard_delete` trigger) | — | 11879 (handled by the projection) | none |

**History:** none on the enrollment itself. Only the `do_not_disconnect` projection is logged (`customer_attribute_history`, 17864). Scenarios: SCN-0053 mentions a medical hold in passing; **no scenario exercises an enrollment move.**

## 9. disputes and the dispute_* tables

**Live values:**
- `disputes.status` (CHECK 53955): `open, resolved, withdrawn`. `disputes_status_cause_check`: status is open exactly when there is no cause and no stamp.
- `dispute_events.event_type`: `opened, stage_entered, escalated, decided, resolved, withdrawn`.
  - `resolved` needs an `outcome` of `sustained, adjusted` or `waived`.
  - `escalated` names `regulator` or `governing_body`.
  - Exactly one `opened` and at most one closing event (unique indexes).
- `dispute_determinations.outcome`: `sheltered, not_sheltered, no_terms`. This is not a lifecycle: determinations supersede one another (`supersedes_id` unique), and the live one is derived (`dispute_live_determination`).
- The other dispute tables (`dispute_amounts`, `_amount_lines`, `_subjects`, `_blocks`, `_duties`, `_customer_classes`) have no status and are append-only (55780–55787).
- `dispute_rules`, `_tariffs` and `_platform_defaults` follow the dated-row history rules (55809–55814).

**Guards:**
- `enforce_dispute_insert` (54207):
  - born `open` with no cause;
  - the bill must have been issued;
  - received on or after the bill or reading date, and not in the future.
- `dispute_opened_event` writes the `opened` event.
- `enforce_dispute_update` (54316): only the status, cause and stamp may change, only as `tally_dispute`, and only to the type of this dispute's resolved or withdrawn event, at that event's `created_at`.
- `enforce_dispute_event` (54927):
  - the dispute must be open (under its lock);
  - dated between `received_on` and today;
  - an `adjusted` outcome names exactly one correction (an adjustment ledger entry, a `dispute_resolution` credit, or a bill of the same customer), and no other event names one;
  - a stage event must be a stage of the live determination's document, with its decider role and user.
- `dispute_move_status` (55061, AFTER INSERT on resolved/withdrawn, owner `tally_dispute`): moves the status.
- `enforce_dispute_nothing_after_close` (55089): no amount, line, determination or event is recorded after the close.
- `zz_dispute_reading_released` (55506, deferred): a disputed reading must leave `disputed` in the same transaction.

| From → To | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → open | allowed | names an issued bill and/or a reading of the customer's location | 54207 | 0169–0180 |
| (insert) → resolved/withdrawn | refused | — | 54207 | none |
| open → resolved | allowed, only by inserting a `resolved` event | outcome; one correction if adjusted; reading released at commit | 54927, 55061, 55506 | 0172 (b), 0174 (b), 0176, 0178 (a), 0180 (b1, b2) |
| open → withdrawn | allowed, only by inserting a `withdrawn` event | no reason or user required | 54927, 55061 | 0174 (c) |
| open → resolved/withdrawn by direct UPDATE | refused | — | 54316 | none |
| resolved/withdrawn → anything; any row after the close | refused | — | 54927, 55089 | none explicit |
| close one dispute while another open dispute holds the reading | the close is accepted; the reading stays disputed | — | 55470 | 0172 (c) |

**Derived:** the protection is read from the live determination: `dispute_shelter_as_of` (55136) and `dispute_line_shelter_as_of` (55167). **History:** `dispute_events`, append-only and ordered by `record_seq`.

## 10. invoice_exceptions

**Live values** (CHECK 17472): `open, resolved, overridden`. `resolution_consistent_check`: an open row has no resolution; a closed one has a reason code, a resolver and a time.

**Guards:**
- `enforce_invoice_exception` (17499):
  - born open;
  - a blocking exception on an already delivered bill is refused;
  - a closed row is frozen;
  - identity, `blocks_delivery` and `routing_reason` are frozen;
  - a resolution stamps `resolved_at` and checks that `resolved_by` belongs to the tenant.
- No delete except the cascade from deleting a draft bill (17573).
- Its effect on the bill: `enforce_invoice_predelivery_gate` (17624).

| From → To | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → open | allowed | if blocking, the bill is not delivered | 17499 | none |
| open → resolved | allowed | reason code; `resolved_by` of the tenant | 17499, 17472 | none |
| open → overridden | allowed | the same; **no supervisor**, even for critical severity or an escalation target | 17499 | none |
| resolved/overridden → anything | refused (terminal) | — | 17499 | none |

**History:** `invoice_events` (`exception_raised`, `exception_resolved`, `exception_overridden`), written by `log_invoice_exception_event` (17596). **No scenario exercises this table.**

## 11. shortfall_applications

**No status column.** The table is append-only (47734), including no delete or truncate.

What stands is derived: the net of the repayment rows and their undo rows, read through `cash_source_draws` and `payment_position_as_of` (the repaid amount).

The pseudo-moves are inserts, guarded by `enforce_shortfall_application` (48579, comment 48716), `enforce_shortfall_undo_carried` (48907, deferred) and `stamp_shortfall_gave_to_escheated` (47724).

| Pseudo-move | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| repayment row (`customer_pot` or `operator_override`) | allowed | the target is a bill payment that went nsf or reversed (not a refund, not a deposit); recorded after the bounce and after every draw; within the source's caps; an operator override needs a user and a reason | 48579 | 0087, 0099, 0101 |
| undo row | allowed | a user and a reason; names a non-undo row with the same source and target; dated on or after it and no later than today (UTC+14); undos never exceed it | 48579 | 0088 (b), 0100 |
| undo of an undo | refused | — | 48579 | 0119 (receipts, the analogue) |
| undo of a credit's repayment after that credit escheated | allowed only with a `shortfall_reissue` credit carrying it, at commit | — | 48907, 48811 | 0100 |
| update or delete | refused | — | 47734 | none |

## 12. assistance_agencies

**Live values** (CHECK 50046): `active, retired`. `retired_check`: status is retired exactly when `retired_at` and `retired_by` are set, and a retired agency has a reason.

**Guard:** `enforce_assistance_agency_retire` (50057): the only UPDATE is active → retired, with only the retirement columns changing; it stamps `retired_at`. A retired agency takes no new agreement (50126) and no new pledge (51060).

| From → To | Allowed? | What it requires | Line | Scn |
|---|---|---|---|---|
| (insert) → active | allowed | — | — | 0124–0129 |
| (insert) → retired | **accepted** if the stamps are supplied (no insert guard) | — | — | none |
| active → retired | allowed | who and why; the agency lock | 50057 | 0128 (c) |
| retired → active, or any edit | refused | — | 50057 | none |
| a pledge payment from a retired agency's open pledge | allowed (intended: the open pledge stands) | — | — | 0128 (c) |

**History:** stamps only.

---

## Gaps found

- **G1. Invoice statuses `paid`, `partial` and `overdue` are stored labels with no backing and no guard.** Since -23 dropped `amount_paid` and `balance`, what is open on a bill comes from `invoice_position_as_of`. But these three labels are still allowed, no code sets them, and an issued bill can move freely among all issued statuses (paid → sent, write_off → paid).
  - This is the "counter in disguise" that led to `fully_applied` being dropped, and to refunded and donated becoming derived (decision log, 2026-10-21).
  - `void_invoice` still records `had_payment` from these stale labels (43496).
  - Likewise `write_off` is a stored status with optional `write_off_reason` and `write_off_approved_by` and no guard, while the real write-off is a ledger row (-22, -26). A written-off bill cannot then be voided.
  - Candidate for a decision: derive these states, or drop the values.
- **G2. A draft cannot be voided.** `void_invoice` refuses `draft`, and deleting a draft is refused while a read is locked to it. SCN-0073 (e) says the run's draft "is discarded through the void, which posts nothing (SCN-0003)", which is true only for a held bill. As written, the scenario expects a move the schema refuses.
- **G3. The pre-delivery gate checks only `pending` and `sent`.** A draft or held bill moved straight to paid, partial, overdue or write_off skips an open delivery-blocking exception.
- **G4. Voiding a bill leaves its open exceptions and open disputes open.** Nothing links them. SCN-0172 notes a related gap: nothing links a reading's dispute to the bill's.
- **G5. Billing runs: no transition guard.**
  - A posted run can go back to pending.
  - A run can be cancelled without `cancelled_by`, though the column comment says it is required.
  - A dry run can be inserted already approved or posted (SCN-0079 (e) and SCN-0067 record these as "accepted today").
- **G6. `customer_credits.escheat_status` is unguarded and unlinked.** It can read `escheated` while the status is `active`, or move back from escheated to active. `owner_claimed` contradicts "a remittance is not undone on our side" (Ryan, 2026-10-21) unless it means a claim made through the state.
- **G7. Enrollments: no transition guard, no history, hard delete allowed.**
  - Expired, breached, canceled or superseded can move back to active.
  - `superseded` needs no successor, `breached` no date or reason, `expired` no end date.
  - Since the enrollment drives `do_not_disconnect`, this is a disconnection-protection risk.
- **G8. One-off charges.**
  - `void_pending_rebill` can leave to any status unguarded.
  - A charge can be billed onto a draft or held bill.
  - `requires_approval` is never enforced: a pending charge needing approval can be billed with `approved_at` NULL. The index `idx_adhoc_pending_approval` (5809) shows the intent.
  - `voided_at`/`voided_by` and `waived_at`/`waived_by` are not required.
- **G9. Deposits.**
  - `refund_pending` has no cancelling event.
  - `refunded` is final, so a deposit refund check that bounces or is never cashed cannot be recorded. This is the very case that made Ryan drop `refunded` as a payment and credit status (2026-10-21, "a refund check can bounce or go uncashed"). It plausibly needs the same ruling for deposits.
- **G10. Voids and dispute withdrawals do not require a named user.** `void_invoice`'s `p_voided_by` may be NULL. A dispute `withdrawn` event records `created_by` from `app.user_id`, but may be NULL, and carries no reason. Compare the period withdrawal, which requires a user.
- **G11. An agency can be inserted already retired** (no insert guard). It can also be retired with open pledges; SCN-0128 (c) treats this as intended.
- **G12. Payments and credits keep no history table.** The forward-only rule makes the path implied, but the time of an earlier move (e.g. posted, before reversed) survives only in the cause ledger row's `created_at`. This is fine by design (Q1 (a)); noted for scenario writers.
- **G13. Freeze vs status.** A payment dated in a closed period can still move to nsf or reversed, because the freeze is on `payment_date` only. Its cause ledger row must be dated in the open period. SCN-0097 covers this; no gap, only a fact to test.

## Moves with no scenario yet (candidates)

- **Invoices:**
  - issued → held refused;
  - void → anything refused;
  - write_off → void refused;
  - draft → paid skipping the gate (G3);
  - a hold without a reason refused;
  - the pre-delivery gate blocking pending and sent.
- **One-off charges:**
  - pending → void without a reason refused;
  - void/waived → anything refused;
  - billed → void by hand refused;
  - void_pending_rebill re-billed.
- **Payments:** pending → nsf refused; posted → voided by hand refused; ACH nsf without a return code refused.
- **Credits:**
  - a non-overpayment credit voided by its ledger reversal;
  - voided while applied refused;
  - escheated with money left refused;
  - escheated while a refund is pending refused.
- **Deposits:** an instalment turning applied back to partially applied; a non-cash release; refund_pending → applied refused; cash released / non-cash refunded refused.
- **Billing runs:** every move (no guard exists).
- **Periods:** a closed period reopened refused; a non-supervisor close refused; a close out of order refused; a close before the last day has ended everywhere refused.
- **Enrollments:** every move.
- **Disputes:** an event after the close refused; adjusted with no correction or two corrections refused; withdrawn with no user.
- **invoice_exceptions:** all moves.
- **Agencies:** retired → active refused.
