# Review: service orders family, round 22 — Fable (2026-12-29)

Under review: `scenarios/service-orders.md` (SCN-0206 – 0212) at 577f33e, with `scenarios/cast.md` rows BB-47 – BB-51 and GP-28. Read-only; nothing in the repo was changed but this file.

**Verdict: not ready.** 1 blocking, 9 should-fix, 9 nits. The built claims are accurate (section 1 below); the trouble is in the proposal for *requires follow-up*, in two fee rules stated as settled, and in the claim that the table cannot collide with the disconnect guards.

---

## 1. What was checked and holds (check 1: "today" and "built" claims against `sql/tu.sql`)

Every built claim in the common section matches the last definition:

| Claim (service-orders.md) | Evidence in `sql/tu.sql` |
|---|---|
| l.7 ten status values | `service_orders_status_check`, l.4525 |
| l.7 the description of *awaiting billing action* / *completed*, the two times and "the gap measures the operator's review backlog" | column comments l.4540 (status), l.4554 (`completed_at`), l.4561 (`billing_applied_at`). The scenario's quotes are plain-language renderings, not the literal text (nit N1) |
| l.7 no guard reads the status of an order that is not a disconnect; no value final; cancel needs no time, person or reason; nothing sets *superseded* | the only triggers on `service_orders` are `set_updated_at` (l.8469), the parent-loop check (l.12437), the AI-flag write-once (l.37409 – 37414), `no_hard_delete` (l.13282 list) and `a_enforce_disconnect_order` (l.57644), whose status rules all sit under `IF NEW.order_type = 'disconnect'` (l.57612). `cancelled_at`, `cancelled_by`, `cancellation_reason` are bare nullable columns (l.4505 – 4507) |
| l.7 an order is never deleted | `service_orders` is in the `no_hard_delete` / `no_truncate` list, l.13282 |
| l.8 what each type must name | `service_orders_check`, `_check1`, `_check2` (l.4520 – 4522); final reading: `service_orders_final_read_referents_check` (l.12298) |
| l.8 a follow-up names its parent, no loop | FK l.10511; `check_service_order_parent_cycle` l.12409 |
| l.8 a meter test names a meter-test order (or failed-test replacement) for the same meter, v5.4.2-12 | `enforce_meter_test_record` l.22805 – 22813, inside the -12 mirror (l.21919 – 23451), defined once |
| l.8, l.128, l.136, l.138 an exception resolved "field order dispatched" names an order for the same meter, whatever its status or type | `enforce_read_validation_exception` l.17179 – 17183 (defined once): it reads only `so.meter_id` |
| l.9 lists of charges and readings unchecked; the two meters checked to exist | `triggered_adhoc_charge_ids uuid[]`, `triggered_reading_ids uuid[]` (l.4509 – 4510, no FK possible); meter FKs l.10527, l.10535 |
| l.9 a one-off charge can say "from a service order" but not which; a reading cannot say it at all | `adhoc_charges_source_check` l.1477 (`'service_order'`), no order column on `adhoc_charges` or `meter_readings` (the only later additions are `collections_decision_id` l.56942 and CHECKs) |
| l.10 the disconnect order's rules | `enforce_disconnect_order` l.57571 – 57639: cites its decision [A1] l.57579; never born completed [F4e] l.57591; written-once fields [F4a] l.57603 – 57610; stays completed [F4c] l.57621; once executed only completed [F4d] l.57627; completed only with an executed visit [F4b] l.57632 |
| l.3 "(…the door hanger and final reading)" | `enforce_visit_notice_and_read` l.60220 – 60291 (-34) |
| l.111, l.118 16 TAC §7.45(4)(D)(iv) | `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` l.272 – 287: "(D) Utility service may be disconnected for any of the following reasons: … (iv) without notice where a known dangerous condition exists for as long as the condition exists". The quote is exact; Gulf Plains is the utility the rule binds |

Dates: Tue Jun 1, Wed Jun 2, Thu Jun 3, Fri Jun 4, Mon Jun 7, Wed Jun 9, 2027 and Fri Apr 16, Mon Apr 19, 2027 are all the weekdays stated; Mon May 31, 2027 is Memorial Day. Arithmetic: $50.00 + $25.00 = $75.00 (l.58); $50.00 twice in SCN-0208 (c). `cast.md` l.242 – 246 and l.250 match the scenarios' Givens. SCN-0207's Monday keying is inside `account-lifecycle.md` SCN-0182 (b)'s "next workday at most".

---

## 2. Blocking

### B1. Reading "needs follow-up" from an open child loses the need whenever no child is entered — in the scenario where the gas is off (check 2)

*Where:* service-orders.md l.24 ("**Requires follow-up** is not stored … 'needs follow-up' is read from an open child"), SCN-0211 l.110, l.119, l.120, schema point 7 (l.150).

*What is right.* By the rule (a state a later event can undo is read, not stored) and by the precedent in the meters-and-readings decision (*under review* is read from an open exception), reading it is the consistent choice, and it removes a label nobody keeps true.

*What is wrong.* The thing being read does not exist until someone enters the child. SCN-0211 (b) is exactly that case: the clerk "enters nothing else". Its proposed outcome (l.119) is only "*requires follow-up* is not a status a person sets". So under the proposal the clerk completes the leak check (the table at l.19 lets a leak check go straight to *completed*) and enters no child: accepted, and now **nothing at all** shows that work is owed. Today's label, however weak, at least puts the order on a worklist (`idx_service_orders_followup`, tu.sql l.7951). The proposal fixes "(b) nothing shows what follow-up is owed" by removing the only trace. And here the owed work is restoring gas to an active account that the technician shut off (l.115, l.118): the failure is against the customer, the direction the standing rules say never to fail in.

Two more holes in the same reading:
- "Open child" is undefined when the child is *cancelled* or *superseded* (both allowed from *open*/*scheduled* by the table, l.16 – 17). Cancel the restore order and the leak check stops reading "needs follow-up" while the gas is still off.
- The shut-off itself is recorded nowhere. l.120 says the leak check "brought no charge, reading or meter", yet the technician closed the meter. The only record that GP-28's gas is off is the child order's free-text description. (`account-lifecycle.md` l.201 already lists "a route record that a meter is off" as not built.) The restore order then brings "a reading naming it" with no shut-off reading to pair with.

*What the family needs before it goes to money.* The **finding** is a once-and-in-order fact, so it is stored: when field work is finished, the order records whether it found more work (yes/no, what). A "yes" is closed only by a child order entered in the same step or by a recorded reason why none is needed; "needs follow-up" is then read as "found more work, and no child of it has been completed" (a cancelled child does not satisfy it). And a leak check that shuts the gas off has brought something: either a shut-off reading naming the order (so it goes through *awaiting billing action*, not straight to *completed*), or the scenario states the gap as a schema point. SCN-0211 (b) needs a Then that a test can assert (refused, or accepted-and-listed), which it lacks today.

---

## 3. Should-fix

### S1. The after-hours surcharge is tied to the recorded finish time, and charged when the utility arrived late: a money rule nobody settled (check 4)

*Where:* SCN-0207 l.55, l.58 – 59 ("the core computes what the recorded finish time calls for; completing with less is refused"); schema point 2 (l.145 "its type and recorded times call for").

The tariff as recorded says only "$50, plus $25 after hours" (`cast.md` l.72). BB-48 asked for "a final reading and the gas off on Fri Jun 4" (l.53), not for an after-hours visit; the order was sent out at 3:30 p.m. and the technician reached the house at 5:20. The scenario charges BB-48 $25.00 for the utility's own lateness and calls it what "the tariff calls for". Three readings are open and the scenario picks one silently: the time the customer asked for, the time work started, the time it finished. With a 5:20 arrival, start and finish agree, so the scenario does not even exercise its stated rule (a 4:50 start with a 5:10 finish is the case where they differ). `account-lifecycle.md` SCN-0182 charged a 6:30 p.m. turn-off the same way, but never made it a rule the core computes and enforces by refusing completion.

*Fix:* mark it. Either an open question for Kyle ("is the after-hours charge owed when the customer asked for the visit after hours, or whenever the work happens after hours, even through the utility's delay?") with the customer-protecting default meanwhile (no surcharge unless the customer asked for the after-hours visit), or a utility setting stated before go-live (which time decides). Add the diverging case.

### S2. SCN-0206 narrates a relight and bills only $50.00; the tariff has a relight fee the family never mentions (checks 3, 4)

*Where:* l.28 (the common fee paragraph lists only the turn-on/off fee and what the tariff lacks), l.41 ("turns the gas on and relights the appliances"), l.45 ("the **$50.00** turn-on charge … applied"), l.46.

`cast.md` l.74: "Pilot relight | $15, or $30 after hours | Brenham". Under the family's own rule in SCN-0207 (an order is not completed until every charge the tariff calls for names it), SCN-0206 (d) either owes $65.00 or rests on an unstated rule that a relight at a turn-on is included in the $50.00. Neither is settled anywhere I can find (`periods-and-aging.md` l.159 bills a relight on its own). *Fix:* take the relight out of the narration, or keep it and put the question to Kyle with a provisional answer marked as such; add the relight row to l.28.

### S3. "This table adds nothing that contradicts them" is not true for a disconnect order executed before it was sent out (check 2)

*Where:* l.10, l.24 (last two sentences), schema point 9 (l.152).

Built: a field visit may execute a disconnect order in **any** status but *completed*, *cancelled* or *superseded* (`enforce_field_visit` [F1b], tu.sql l.57726 – 57730), so also *open*, *scheduled*, *on hold*; and once executed "it can only be completed" ([F4d], l.57627). -26's own description says "Dispatch moves before execution are free" (l.57642). The proposed table gives *open* only → scheduled, cancelled, superseded (l.16) and *scheduled* / *on hold* no move to *completed* (l.17, l.20). The carve-out written (l.24: "a disconnect order skips *awaiting billing action*") covers only *in progress* → *completed*. So an executed disconnect order sitting at *open*, *scheduled* or *on hold* has no legal move under both rule sets together. Schema point 2 (l.145: straight to *completed* "only for an order whose type brings nothing") also reads against a disconnect, which brings its final reading (-34, l.60267 – 60283).

*Fix:* one explicit row: "a disconnect order: from any status not final → *completed*, only by its executed visit (built); the rest of the table applies to it before execution" (or say the table does not govern disconnect orders at all), and note for the collections stream that the table narrows -26's "free" moves before execution, which -26's battery may exercise.

### S4. *Awaiting billing action* has no way out when what the type "requires" can never be brought (check 2; bears on whether refusing *cancelled* after field work is right)

*Where:* table l.21 – 22, l.24; SCN-0208 (c) l.77; schema points 2 and 4.

Refusing *cancelled* in SCN-0208 (c) is right: the gas is physically on, and cancelling would erase the only record of that and the charge with it. But the table then makes *completed* the only exit, and only when "the order brought every one its type requires". Cases with no exit: the technician worked the wrong house; a final-reading order where the meter is gone or unreadable; a turn-on done with no reading taken. The built disconnect rule already recognises this: an executed disconnect cites its final reading **or the supervisor's no-evidence approval** (tu.sql l.60284 – 60288, Kyle D9-1). The general table is stricter than the guard it says it does not contradict.

*Fix:* a supervisor's "completed without [the reading / the charge], with a reason" (the same shape as SCN-0207's waiver at l.59), and a scenario for work done at the wrong premise (applied nowhere, reversed by an order of its own, as the rule at l.68 already says).

### S5. The surcharge now hangs on the field times, and the proposal does not say they are fixed (check 2)

*Where:* l.7 ("the times of dispatch, start, finish and cancellation are plain values with no history behind them"), l.44, schema point 1 (l.144).

The proposal records each **move** (who, when, why). It does not say the field times themselves (start 10:05, finish 5:35 p.m.) are written once or that a change to them is recorded. They are business times keyed later by a clerk (`account-lifecycle.md` l.10 draws the same line: the history keeps when a change was keyed, not the business date). If SCN-0207's refusal stands, editing the finish time from 5:35 to 4:55 is the way round it. *Fix:* a schema point: the field work's times are entered with the move, separate from the keyed time, and changed only by a recorded correction with a reason. Also say in whose clock "after hours" is read: the built field-visit rules use the UTC date (l.57662, l.60258), while office hours are the utility's local time and its workday calendar.

### S6. SCN-0208 (c) leaves out what happens to BB-49's account, and SCN-0208 (a) does not cite the withdrawn-applicant rule (check 3)

*Where:* l.75, l.77.

In (c) the turn-on "is applied (its reading, its $50.00 charge…)". By `account-lifecycle.md` l.7 a reading that starts a holding at a premise no one holds opens its day: BB-49 holds the house from Jun 2 until the turn-off's reading, so it owes a part-month customer charge and whatever gas passes, has a deposit to settle ($250, renter, `cast.md` §2), and gets a final bill. The scenario states only the two $50.00 fees, which reads as if $100.00 were the whole of it. In (a), "nothing is billed" should point to `account-lifecycle.md` l.15 (an applicant who withdraws: closed once any deposit is settled). *Fix:* state the holding and the final bill in (c), or say plainly it is `account-lifecycle.md`'s and name the scenario owed; cite l.15 in (a). The sentence "Whether BB-49 owes both is the tariff's … a utility may waive one" is fine as provisional, but mark it provisional.

### S7. An exception's "field order dispatched" can be kept while the order is cancelled afterwards (check 2, check 5)

*Where:* SCN-0212 (c) l.138, schema point 8 (l.151).

The proposal requires the order to be live **when named**. The resolution is then frozen (tu.sql l.17195 comment: "resolved rows are frozen"), and it has already done its work: the held reading is released and billed (`meters-and-readings.md` SCN-0200 (d)), and for the estimate cap a "field order dispatched" resolution is what lets an over-cap estimate be billed (`enforce_read_exception_gate`, tu.sql l.17294 – 17300). Cancel the order the next day (allowed from *open*/*scheduled*, l.16 – 17, with any reason) and the bill went out on a field visit that never happens. *Fix:* cancelling or superseding an order that an exception's resolution names is refused unless a replacing order takes its place (superseded carries the link forward), or raises the exception anew; add the case to SCN-0212. Also say what the Apr 19 reading does: SCN-0212 (b) gives it no value and no effect, though by SCN-0200 (d) the Apr 15 reading may already be billed.

### S8. Gulf Plains' fees for SCN-0211 are invented only in part and not in the cast (standing rule on fees)

*Where:* l.113 ("states no leak-check charge (**invented**: none)"), l.120 ("No charge: the tariff states none").

l.120 covers the restore visit too, which l.113 did not invent; a restore after a customer-side repair is a visit a regulated tariff commonly prices. And `cast.md` §3 (l.83 – 89) records no service fees for Gulf Plains at all, while the brief's rule is that fees follow the tariff "as recorded in `scenarios/cast.md`". *Fix:* mark both as invented and add the line to `cast.md` §3 ("until drafted: no charge for a leak check or for restoring service after a safety shut-off").

### S9. Coverage: the paths that matter most and are missing (check 5)

Ranked; the "Not yet written" list (l.156) has some but ranks none:
1. **A meter change-out.** It is the one consequence the status description itself names ("the meter swap"), the table's requirement row depends on it (l.21), and the two meter pointers are the only checked links on the order. The proposal removes the lists of charges and readings (schema point 3) and says nothing about what becomes of the two meter pointers. One scenario, with the money stream's answer on those pointers, belongs in this family rather than "later".
2. **An order whose charge depends on its result:** Pecan Flat's re-read, "free once a calendar year, otherwise $5, waived if the city's read was wrong" (`cast.md` l.33). The family tests re-reads only at Bluebonnet, whose tariff is silent (SCN-0209, 0212), so "which charges an order's work brings" (l.50) is never tested on the one tariff where it is hard.
3. **Work done that cannot be applied** (wrong premise, no reading): S4.
4. **A disconnect order through the general table** (an aborted visit, then cancelled because the customer paid; an execution from *scheduled*): the family claims no collision (l.24) and tests none: S3.
5. **An order named by an exception and then cancelled:** S7.
6. **After hours by the calendar, not the clock:** a visit at 10 a.m. on a Saturday or on Memorial Day. The family avoids May 31 on purpose (l.28); "workdays" is half of the invented office-hours rule and is the half no scenario touches.
7. **A turn-on whose reading fails review** (an exception on the order's own reading, `meters-and-readings.md` SCN-0200): the order waits in *awaiting billing action*; how long, and does the charge wait with it?

---

## 4. Nits

- **N1.** l.7 puts the scenario's plain-language rendering inside quotation marks ("one-off charges, the meter swap, the transition readings"); the schema's words are "adhoc charges, swap workflow, transition reads" (tu.sql l.4540). Drop the quote marks or say "in plain words".
- **N2.** l.8 leaves out two built rules: a tamper-response or damage-repair order names its premise (`service_orders_incident_location_check`, tu.sql l.12305), and a complaint, adjustment or "other" order need name nothing. It matters at l.138, where "tamper response" is listed as an order "that reads or works the meter" though it need not name one.
- **N3.** l.9 "the meters are checked to exist": true, but not that they are the same utility's or the order's own (FK to `meters(id)` alone, l.10527, l.10535); the parent link is the same (FK to `service_orders(id)` alone, l.10511, with no tenant in the key). Since the proposal leans on the parent link and adds a "replaces" link, add a schema point: both links stay inside one utility (and say whether a child must be at the parent's premise).
- **N4.** l.9 and schema point 3: for a disconnect the built link already runs the other way (the visit names its final reading, tu.sql l.60144). Say the "one direction" rule sits beside it, or the money patch will meet two directions for one fact.
- **N5.** Why *on hold* is stored while *requires follow-up* is read is not said. A hold is undone by its release, so the rule at l.11 read alone would make it read too. The answer is the *disputed* precedent in the meters-and-readings decision (a person's act with an open record, guarded both ways); one sentence at l.24.
- **N6.** The table (l.16 – 20) has no *open* → *on hold* (a customer asks to wait before any date is set), no *in progress* → *cancelled* (the customer turns the technician away at the door; reachable only through *on hold*), and no *open* → *dispatched*: SCN-0211 (a) "sent out at once" works only if the order is entered already *scheduled* for today. Say so in SCN-0211, or the test will be written against a move the table refuses. l.21's list of what a type requires omits the re-read's reading that SCN-0209 (c) and 0212 (b) rely on.
- **N7.** SCN-0210: a transfer order names one premise (built, `service_orders_check` l.4520) but its work is at two houses with two readings. Say which house the order names and how the other house's reading names the order; `account-lifecycle.md` SCN-0184 has an open Kyle question on Bluebonnet's deposit at a move that SCN-0210 should point to rather than leave unmentioned.
- **N8.** SCN-0211 (c) l.120: the restore order "scheduled, worked Jun 3, the gas restored with a reading naming it, and completed" skips *awaiting billing action*, which an order bringing a reading must pass (l.19). Its order type is not named (the built types offer "reconnect" or "new connect"; neither is a restore after a safety shut-off). SCN-0212 (b) replaces the meter glass on a *re-read* order; that is repair work.
- **N9.** SCN-0207 l.59: "a supervisor waives it … as a waiver of its own" should say the charge is keyed and then waived (built: a waived charge needs a reason, tu.sql l.45261), not left unkeyed. `cast.md` l.240 (BB-45) does not yet cite SCN-0212. The family says "Settled by rule (2026-12-29)" at l.11 but has no DECISION-LOG entry yet; owed when the review rounds close, as for the two earlier families.

---

## 5. Answers to the brief's direct questions

- *Is any move missing that a scenario needs, or allowed that a scenario refuses?* Every move the seven scenarios make is in the table, with two conditions: SCN-0211 (a) needs the order entered already *scheduled* (N6), and SCN-0211 (c)'s straight-to-*completed* is allowed only on the claim that a leak check that shut the gas off "brought nothing" (B1). No move a scenario refuses is allowed by the table.
- *Does it contradict -26 or -34?* Not in intent; yes on one path as written (S3), and it is stricter than -34's no-evidence approval (S4).
- *Is "requires follow-up" as read-not-stored coherent?* Consistent with the rule and its precedents, but incomplete: the finding that makes a follow-up owed must itself be stored, or the reading has nothing to read (B1).
- *Is refusing "cancelled" after field work right, given SCN-0208 (c)?* Yes. It needs the exit in S4 and the account consequences in S6.
- *Unsettled money or law asserted:* S1 (which time makes a visit after hours, and whose delay), S2 (relight at a turn-on), S8 (Gulf Plains' restore visit), and the provisional two-fee result in SCN-0208 (c) (S6). The law citation in SCN-0211 is exact.

**Verdict: not ready** — B1 to be resolved, and S1 and S2 at least marked open, before the board note goes to the money stream.
