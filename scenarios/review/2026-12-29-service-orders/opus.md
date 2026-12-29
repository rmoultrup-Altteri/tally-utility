# Round 22 review: service orders family (SCN-0206 – 0212), reviewer Opus

Under review: `scenarios/service-orders.md` at 577f33e, with `scenarios/cast.md` BB-47 – BB-51 and GP-28. Checked against the last definitions in `sql/tu.sql` (65,384 lines), `account-lifecycle.md` SCN-0182 and 0184, `meters-and-readings.md` SCN-0199 and 0200, the DECISION-LOG entry "2026-12-29 (scenarios, meters and readings)", the board (`HANDOFF.md`), and the §7.45 text at `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`.

## Check 1: the "today" and "built" claims hold

Every built and today claim I checked matches the last definition:

- Ten statuses: `service_orders_status_check`, tu.sql:4525. The schema's descriptions quoted on line 7 match tu.sql:4540 (status), 4554 (`completed_at`) and 4561 (`billing_applied_at`).
- No guard reads the status of any order but a disconnect. The triggers on `service_orders` are `set_updated_at` (8469), `service_order_parent_cycle` (12437), `no_hard_delete` and `no_truncate` (13282 loop), `enforce_ai_provenance_write_once` (37416) and `a_enforce_disconnect_order` (57644). Only the last reads `status`, and only for `order_type = 'disconnect'` (57611).
- An order is never deleted: tu.sql:13282 adds `service_orders` to the list protected from hard delete, and `DELETE` is revoked from the app.
- What an order must name: tu.sql:4520 – 4522 and 12298 (a final read names customer, premise and meter). The meter-test link is at tu.sql:22805 – 22813 (v5.4.2-12). The CI-112 meter match is at tu.sql:17179 – 17183. It checks only `so.meter_id`, never the order's status or type, so SCN-0212 (c)'s "today both accepted" is right.
- The parent link with no loop: tu.sql:12409 – 12438.
- One-off charges: `source = 'service_order'` is allowed (1477), and nothing on `adhoc_charges` (1432 – 1475) names an order. The order's `triggered_adhoc_charge_ids` and `triggered_reading_ids` are `uuid[]` with no foreign key. `triggered_new_meter_id` and `triggered_replaced_meter_id` do have foreign keys (10527, 10535).
- The disconnect rules on line 10 match `enforce_disconnect_order` at tu.sql:57571 – 57640. The rule names are F4a (written once, `created_at` included), F4b, F4c, F4d and F4e. The comment at 57642 says "Dispatch moves before execution are free".

The wording is loose in four places. Each is listed below as a nit (N1 – N4).

## Blocking

**B1. A *requires follow-up* that is read, not stored, does not stop the failure SCN-0211 (b) shows. It also misapplies the family's own rule.** Lines 24, 110, 119 and 150.

Under the proposal, "needs follow-up" is read from an open child order. Nothing then stops the clerk in (b) from completing the leak check and entering no child at all. The leak check reads "nothing owed", exactly as today's (b) does ("nothing shows what follow-up is owed"). In this case that means a customer left with the gas shut off for safety and no record that service must be restored. §7.45(4)(D)(iv) allows the shut-off only "for as long as the condition exists", so restoring service is owed.

A cancelled or superseded child would also make the need disappear silently. The proposal moves the gap; it does not close it.

The rule the family cites (Ryan 2026-10-21) separates two things:
- **A fact that happens once.** "This visit found a condition that needs more work" happens once and is not undone, so the rule says store it: the order's outcome, recorded at completion with who and why.
- **A state a later event can undo.** "Work is still outstanding" can be undone by later events, so it is the one to read.

**Fix:**
- At completion, an order records whether its finding needs further work. Where it does, completion requires a child naming it, in the same step.
- "Needs follow-up" is read as: a finding recorded and no child completed.
- A child is cancelled or superseded only when another child names the same parent, so a recorded need never drops to nothing.

Update SCN-0211 (b) and (c), line 24 and "For the schema" item 7 to match.

## Should-fix

**S1. The proposed table conflicts with the disconnect rules (-26, -34) in two places, though line 24 says it adds nothing that contradicts them.** Lines 19, 21, 24, 146 and 152.

1. **Completing a disconnect.** -26 lets a disconnect order go to *completed* from whatever status it holds once an executed visit exists (F4b and F4d, tu.sql:57626 – 57637). The table allows *completed* only from *awaiting billing action*, or from *in progress* for "an order whose type brings nothing". A disconnect brings a final reading (-34, below), so the table refuses a move -26 requires. The only exemption written is "skips *awaiting billing action*".
2. **The link direction.** "For the schema" item 3 says a reading and a charge name their order, in one direction, and the order's lists go. For a disconnect, -34 already links the final reading from the visit side: `service_order_field_visits.final_reading_id`, tu.sql:60144, checked at 60270 – 60284. The disconnect's charges cite the collections decision (`adhoc_charges.collections_decision_id`, 56942). Applied to disconnects, item 3 would add a second link to the same reading, from the reading to the order, and the two could disagree.

**Fix:** say outright that the table and items 2 – 3 do not govern disconnect orders. Their moves and links stay -26's and -34's. Alternatively, add the disconnect rows explicitly.

**S2. "Which time decides the after-hours surcharge" is a money rule presented as settled.** Lines 50, 51, 58 and 59.

The core "computes what the recorded finish time calls for." In SCN-0207 the order was dispatched in office hours (3:30 p.m.), for a turn-off the customer asked for during the day. The utility's technician arrived at 5:20. The tariff says "$50, plus $25 after hours" and does not say whose lateness pays, or which time counts: the request, the scheduled time, the arrival or the finish.

Failing toward the customer argues that a visit the utility itself pushed past 5:00 p.m. should carry no surcharge. SCN-0182 used a 6:30 p.m. turn-off but never stated a rule. This family states one.

**Fix:** make it an open question for Kyle, or a Bluebonnet setting stated before go-live ("the surcharge applies when ..."). Keep $75.00 only as the scenario's provisional reading under that setting.

**S3. Waiving a tariff charge is presented as settled.** Line 59 ("a supervisor waives it, with a reason") and line 77 ("a utility may waive one with a reason").

Whether a utility may forgive a charge its tariff fixes is a law and money question nobody has settled. For an investor-owned utility, the open point is equal treatment under its tariff. For a city system, the open point is whether forgiving a fee owed is allowed at all. The schema has the mechanism (`adhoc_charges.waived_at`, `waived_by` and `waive_reason`, tu.sql:1466 – 1468), but not the permission.

**Fix:** mark both as open questions for Kyle. Settle only the bookkeeping: a waiver is keyed as the charge, then waived with who and why.

**S4. SCN-0206 relights the appliances, but bills only the $50.00 turn-on.** Lines 41 and 45.

Bluebonnet's tariff has a separate line, "Pilot relight $15, or $30 after hours" (`cast.md`:74). `cast.md`:73 lists relight among the service fees. Whether a relight done during a turn-on is part of the turn-on or a separate $15 charge is a tariff reading, and the scenario asserts the answer silently.

**Fix:** either drop "relights the appliances", or state the reading and add it to the tariff questions in `cast.md` ("Questions the real tariffs raise").

**S5. The family never names which order type each of its orders is, and a customer-requested turn-off has no clean type.** Lines 8, 53, 77, 115 and 156.

Since -26, an order of type `disconnect` must cite a collections decision, and no other order may cite one (A1, tu.sql:57579 – 57584). So SCN-0208 (c)'s "new turn-off order at BB-49's request" cannot be a `disconnect`. Neither can SCN-0207's gas-off. Only these remain:
- `final_read`: customer, premise and meter;
- `seasonal_turn_off`: premise only;
- `other`.

Line 8 still lists "disconnection" among the customer-request orders as if it were open to them.

**Fix:**
- Name the built type for each order in the scenarios: `new_connect`, `final_read`, `meter_reread`, `transfer`, `leak_check`, `reconnect` (or `other`) for the restore.
- State that a turn-off at the customer's request without a move-out has no type of its own today. That is a point for the money stream's list.

**S6. A transfer order can name only one premise and one meter, but SCN-0210 needs two.** Lines 99 and 21.

The transfer in SCN-0210, like SCN-0184's "one transfer order", covers the old house's final reading and the new house's turn-on. `service_orders` has a single `location_id` and a single `meter_id` (tu.sql:4492 – 4494). The proposed completion rule ("the order brought every [reading] its type requires") would need two readings, on two meters, at two premises, under one order that can name only one of each.

**Fix:** settle by rule one of two shapes, and add it to "For the schema":
- a transfer is two child orders, a final read and a turn-on, under a parent; or
- the transfer names both premises.

Also, SCN-0210 states no Bluebonnet charges for the transfer: one $50 or two. It should either state them or cite SCN-0184's open question (2) (whether a move at Bluebonnet is a "disconnection" for the deposit).

**S7. A resolved exception can end up naming a dead order.** Lines 128, 138 and 151.

The proposal checks that the order is live only when the exception is resolved. Resolved exceptions are frozen (tu.sql:17130). Resolving "field order dispatched" frees the questioned reading for approval and billing: `meters-and-readings.md` SCN-0200 (d) bills BB-45's April reading once it is resolved. If the re-read order is then cancelled or superseded, the tamper sign is never checked, and nothing shows it.

**Fix:** refuse to cancel an order a resolved exception names, unless a replacement order names it (supersede). Alternatively, treat a cancelled order as reopening the need, read from the records.

Separately, SCN-0212 (a) resolves the exception at the moment the order is entered, not dispatched. Say whether *open* or *scheduled* is "live" enough for the disposition "field order dispatched".

**S8. "Applied" is undefined for a reading, so an order can stick in *awaiting billing action*.** Lines 21, 45, 86 and 137.

Completion requires "each charge and reading the work brought names the order". SCN-0206 (d), 0209 (c) and 0212 (b) all send the reading through review. If the reading gets an exception and is excluded, or is replaced by a re-read (`meters-and-readings.md` SCN-0200 (c)), the order either completes on a reading that never bills or cannot complete. The table has no move out of *awaiting billing action* but *completed*.

**Fix:** define "applied" for a reading as entered and naming the order, or as approved. Say what happens when the reading the order brought is replaced or excluded: the replacement names the order too, or the order completes and a child re-read is opened.

**S9. The reading link belongs to the rates stream, not money.** Lines 3, 142 and 146.

"For the schema" is addressed to money, but item 3 puts a link to the order on `meter_readings`. The board (`HANDOFF.md`:10) lists `meter_readings` as the rates stream's table. Item 8 also touches `read_validation_exceptions` (CI-112, v5.4.2-05), whose owner is not named.

**Fix:** address items 3 (the reading half) and 8 to rates as well, as `meters-and-readings.md` did for its tables.

**S10. SCN-0207 (b)'s "the final bill carries both" holds only if the $25.00 is keyed by Mon Jun 7.** Line 59.

Under `account-lifecycle.md` SCN-0182 (b), the final bill waits for a known charge until the next workday at most, then issues without it, and the missing charge goes on a post-closure bill (SCN-0182 (c)). An order held in *awaiting billing action* does not hold the final bill.

**Fix:** "carries both if the surcharge is keyed by Mon Jun 7; otherwise as SCN-0182 (b) – (c)."

**S11. The money side of SCN-0208 (c) is left unsaid.** Line 77.

BB-49 had gas from 11:00 a.m. Jun 2 until the turn-off, so its account was opened. The scenario does not say:
- whether a bill follows, with a day's customer charge;
- what happens to the renter's $250 deposit (`cast.md`:69).

The turn-off's day and time are never given, yet the scenario asserts "in office hours".

**Fix:** state the turn-off's time. Then either work through the account's money or cite `account-lifecycle.md` and mark it open.

**S12. The table has no move from *in progress* to *cancelled*, though the text allows a cancel until the field work is done.** Lines 19, 24 and 147.

Line 24 refuses a cancel "once the field work is done (*awaiting billing action* or later)", which implies a cancel from *in progress* is allowed. The table has no *in progress* → *cancelled* row, so a technician who starts and is called off at the door must route through *on hold*.

The table also has no *open* → *dispatched* move, yet SCN-0211 (a) sends an emergency leak check "at once" (`priority = 'emergency'` exists, tu.sql:4524). Under the table, an emergency must first be *scheduled* with a date.

**Fix:** add both moves, or say why each must route through another status.

## Nits

**N1. The meters an order "sets and pulls" are not lists.** Line 9 says "lists of ... the meters it set and pulled". They are two single columns (`triggered_new_meter_id`, `triggered_replaced_meter_id`).

**N2. Line 8's list of premise orders is incomplete.** It omits `backflow_test`, and `tamper_response` and `damage_repair`, which also must name a premise (tu.sql:12305, v5.4.1-01).

**N3. "Completed only by an executed field visit" is loose.** On line 10: the status change is a person's update, and -26 refuses it unless an executed visit exists. Say "completed only once an executed field visit exists".

**N4. A charge is listed by id, not number.** SCN-0206 (e)(iii), line 41, says "lists on it a charge number". The array holds charge ids, not `charge_number`.

**N5. Line 28's dates and tax wording.** It says "Dates are June 2027", but SCN-0212 runs in April 2027. "Untaxed" is itself invented and open with the tax advisor (`cast.md`:73), but only the office hours are marked **invented**.

**N6. Name the reading's purpose.** The schema has both `turn_on` and `initial_read` (tu.sql:3582). SCN-0206 (d) calls the reading "an initial reading"; SCN-0209's re-read would be `dispute_recheck`. Name the value.

**N7. SCN-0209 does not say whether BB-50's request is a dispute.** BB-50 "doubts its May bill". Say whether that request is a dispute (`disputes.md`; Bluebonnet's rule needs a written request) or only a re-read. Also say what a Jun 9 reading can show about a mid-May reading: only whether the dial is now below the billed index.

**N8. SCN-0212's title overstates the links.** "Name each other once" is not what happens. The exception names the order, and the reading names the order. The exception never names the new reading: with "field order dispatched", the schema stores no replacement reading on it (tu.sql:17109).

**N9. A re-read order does repair work.** In SCN-0212 (b), the glass is replaced under a re-read order. Either make it a `tamper_response` or `damage_repair` order with a meter, or drop the repair. Item 8's list includes "tamper response", but that type need not name a meter, so it passes the built check only when it does.

**N10. SCN-0211 invents tariff facts the cast says to draft first.** It invents "no leak-check or restore charge" for Gulf Plains. `cast.md` §3 says that tariff "will be modelled on a real Railroad Commission tariff when the first scenario needs it". Marking the facts **invented** is acceptable, but note the deferral. The shut-off in (a) also brings no turn-off reading while the restore in (c) brings one; say why.

## Check 3: arithmetic and dates

- Every weekday is right: Tue Jun 1, Wed Jun 2, Thu Jun 3, Fri Jun 4, Mon Jun 7 and Wed Jun 9, 2027; Fri Apr 16 and Mon Apr 19, 2027. Memorial Day, Mon May 31, is avoided.
- $50 + $25 = $75.00 is correct.
- The turn-on reading 3,118.4 equals the last reading, which is consistent with the gas being off.
- The §7.45(4)(D)(iv) quotation matches the source text (tac7-45.txt:285 – 287).

## Verdict

**Not ready.** One blocking finding (B1: a *requires follow-up* that is read, not stored, does not record that follow-up is owed). Twelve should-fix and ten nits.
