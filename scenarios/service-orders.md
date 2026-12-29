# A service order's life

How a field order (a turn-on, a move-out reading, a re-read, a meter test, a leak check) moves from requested to scheduled, sent out, worked, and finished; how what the field work brings (a reading, a charge) reaches the account; how an order is held, cancelled, or replaced by another; and how an order that finds more work leaves a follow-up order behind it. Disconnect orders for non-payment are guarded separately since v5.4.2-26 and v5.4.2-34; they are the collections family's, and the proposal here does not govern them. Invariants: CI-122 (a move's order, reading and account status agree), CI-124 (no charge from finished field work is dropped), CI-112 (a field order resolving a reading's exception). The account's moves are `account-lifecycle.md`'s; readings are `meters-and-readings.md`'s. Service orders are the money stream's table; meter readings and reading exceptions are the rates stream's (board).

**Common to every scenario here.**

- **An order's status** (built). Ten values: *open*, *scheduled*, *dispatched*, *in progress*, *on hold*, *awaiting billing action*, *completed*, *requires follow-up*, *cancelled*, *superseded*. The schema's own description, in plain words: *awaiting billing action* is the critical state, the field work done and the operator still to apply its billing consequences (one-off charges, the meter swap, the readings at the change); *completed* means those consequences are applied and the time they were applied is set; the field work's finish and the consequences' application are separate times, the gap between them the operator's review backlog. **For every order but a disconnect, no guard reads the status:** every move is free (*completed* → *open*, *cancelled* → *in progress*, any status → *superseded* as a bare label), no value is final, *completed* needs no time of application, *cancelled* needs no time, person or reason, nothing records what replaced a superseded order, and the times of dispatch, start, finish and cancellation are plain values with no history behind them. An order is never deleted.
- **What an order must name** (built). A turn-on (new connect), reconnection, disconnection or transfer names its customer and premise; a meter order (install, replace, change-out, test, re-read, a failed test's replacement) names its meter; a premise order (leak check, pressure test, backflow test, inspection, seasonal turn-on or turn-off) names its premise, and so does a tamper-response or damage-repair order (v5.4.1-01); a final-reading order names its customer, premise and meter; a complaint, adjustment or "other" order need name nothing. A follow-up names its parent order (no loop). A meter test recorded against an order must be a meter-test order (or a failed test's replacement) for the same meter (v5.4.2-12). An exception on a reading resolved "field order dispatched" names an order for the same meter (CI-112), whatever the order's status or type.
- **What the order's work brings** (built, loosely). The order keeps lists of the one-off charges and readings it brought (by id), and two single pointers to the meter it set and the meter it pulled. The two meters are checked to exist (not that they are the same utility's or the order's); the lists are not checked at all (a list may name a charge that does not exist, or another account's). A one-off charge can say it came "from a service order", but not which one; a reading cannot say it came from one at all. Completing an order changes nothing else: no account status, reading or meter (CI-122: "the core orchestrates").
- **A disconnect order** (built, -26, -34), outside the proposal: it cites its collections decision, and no other order cites one; it is never entered completed; a field visit may execute it in any status but *completed*, *cancelled* or *superseded*; it is completed only once an executed field visit exists, and once one exists any status change must be to *completed*; it stays completed; its type, customer, premise, meter, recorded time and decision are written once; its moves before execution are free. The executed visit names its final reading (or a supervisor's no-evidence approval) and the door hanger where the utility requires one. Its charges cite the collections decision. **The table below does not govern disconnect orders**: their moves and links stay -26's and -34's.
- **The proposed table** (for every order but a disconnect). *Settled by rule (2026-12-29),* as the bills (2026-12-17) and meters-and-readings (2026-12-29) families: a step that happens once and in order is stored, guarded and recorded (who, when, why); a state a later event can undo is read from the records (Ryan 2026-10-21).

  | From | May move to | Requirement |
  |---|---|---|
  | (entered) | *open*, *scheduled* | never further on (a history load aside); its customer, premise and meter as the type needs (built) |
  | open | scheduled, dispatched, on hold, cancelled, superseded | *scheduled*: a date; *dispatched* straight from *open*: an order sent out at once (an emergency) |
  | scheduled | dispatched, scheduled (a new date), on hold, cancelled, superseded | each new date recorded |
  | dispatched | in progress, scheduled (sent back unworked), on hold, cancelled, superseded | sent back with a reason |
  | in progress | awaiting billing action, completed, on hold, cancelled | the field work's finish time and its **finding** (below); *completed* directly only for an order whose type brings nothing to the account and that brought nothing; *cancelled* only before any work was done (turned away at the door), with a reason |
  | on hold | the status it interrupted, or an earlier one; cancelled; superseded | a hold and its release each have a reason; a release never skips a step: it returns to the status the hold interrupted or an earlier one, except that work held on site resumes (*in progress*) only on the same visit, the same day; otherwise the order is sent out again |
  | awaiting billing action | completed | the consequences applied, with their time, in one step (below); or a supervisor completes it without a consequence that cannot be brought, naming which and why |
  | completed, cancelled, superseded | — | final |

  - **The finding.** When the field work finishes, the order records whether it found more work to do (a once-only fact: stored). Where it did, the follow-up order naming it as its parent is entered in the same step. "Needs follow-up" is read: a finding of more work, and no child of the order completed. A child is cancelled only when another child naming the same parent is entered in the same step; a superseded child's replacement names the same parent. **Requires follow-up** is not stored.
  - **The consequences.** Each charge and each reading the work brought names the order (one link, on the charge or reading; the order's lists go). The charge's customer is the order's (and its premise and meter, where the order names them); the reading's meter is the order's. A reading is applied once it is entered naming the order; its review is its own (`meters-and-readings.md`), and a reading that later replaces it names the order too. The order brought every consequence its type requires: a turn-on, its turn-on reading; a final reading, its reading; a re-read, its reading; a leak check that shuts the gas off, its turn-off reading. Applying the consequences and completing the order are one step: a retry of a completed order brings nothing again, and of two clerks applying at once, the second is refused.
  - **The field times** (dispatch, start, finish) are entered with their move, in the utility's local time, apart from the time keyed; changed only by a recorded correction with a reason.
  - ***Cancelled*** needs who, when and why. Work done is billed or reversed by an order of its own, never cancelled away.
  - ***Superseded*** only when a later order names the one it replaces (a new link, one direction), for the same premise or meter, before field work. The replacement takes over the parent link and any exception resolution naming the replaced order.
  - **An order named by an exception's resolution** ("field order dispatched") is not cancelled while the resolution names it; it may be superseded (the replacement takes the link over).
  - **Every link** (parent, replacement, consequence, the two meter pointers) stays inside one utility.
  - ***On hold* is stored**, though a release undoes it: a hold is a person's act with a reason, guarded both ways, as *disputed* is on a reading (`meters-and-readings.md`). *Requires follow-up* is not a person's act but a consequence of a finding and its children, so it is read.

  Which of these the database enforces and which the core does is for the money stream's patch (the reading half of the consequences link and the exception rule also for the rates stream). **Migration cost:** additive for the history, the finding, the replacement link and the guards; changed contracts where today's schema allows a path the proposal refuses (free moves, completed with nothing applied, a cancel with no reason); meaning-changing for *requires follow-up* (no longer stored) and the order's lists of charges and readings (replaced by a link on each charge and reading). Settled now while no order is live.

- **Bluebonnet's field work** (SCN-0206 – 0210, 0212): turn on or off at the customer's request $50.00, plus $25.00 after office hours (8:00 a.m. – 5:00 p.m. on workdays; `cast.md` §2, Brenham's tariff, office hours **invented**); pilot relight $15.00, or $30.00 after hours (Brenham's). Its tariff names no trip charge, no charge for a missed appointment, no re-read fee and no meter-test fee, so none is billed (follow the tariff; the platform adds none where it is silent). Its service fees are untaxed (**invented**, open with the tax advisor, `cast.md` §2, SCN-0182). **When "after hours" applies is the utility's own policy**, a setting it states before go-live, with no platform default (Ryan's go-live rule, 2026-11-25): the tariff says "after hours" but not whether that is the time the customer asked for, the arrival or the finish. **Bluebonnet's setting (invented):** the surcharge is owed when the customer asks for a visit outside office hours; a visit the utility makes late on its own account carries none. Dates are June 2027 (SCN-0212 continues `meters-and-readings.md`'s April; SCN-0213 is Pecan Flat's); Mon May 31, 2027 is Memorial Day and is avoided.
- **Open (Kyle):** whether a utility may forgive a fee its tariff fixes (a city's own fee; an investor-owned utility's equal treatment under its tariff). The bookkeeping is settled: a forgiven fee is keyed as the charge, then waived with who and why (built: a waiver needs a reason).

---

## The ordinary path

### SCN-0206 — A turn-on for a new customer: requested, scheduled, sent out, worked, its charge and reading applied, completed

*Status:* draft (2026-12-29). **Built:** the order (a new connect) names its customer and premise; the charge is pending until billed. **Today:** every move below is accepted and so is every refusal in (e) – (g); nothing links the charge or the reading to the order. **Proposed:** each move recorded; the charge and the reading name the order; *completed* only with both, in one step.
*Rule:* an order moves forward one step at a time, each step recorded; field work that brings a charge or a reading goes to *awaiting billing action*, and the order is completed only when what it brought is on the account, names it, and belongs to its customer and meter. Sources: the schema's description of the statuses; CI-122, CI-124; Bluebonnet's tariff (`cast.md` §2).

**Given** Bluebonnet. BB-47 (R-U, renter, inside the city, west of Main, **invented**) applies on Tue Jun 1, 2027 for gas at a vacant house (**invented**: its meter M-5105 in place, the gas off since the last customer's move-out, last reading 3,118.4; its appliances have no standing pilots, so there is no relight).

**When** (a) the order is entered Tue Jun 1; (b) scheduled for Thu Jun 3; (c) on Jun 3 at 9:10 a.m. sent to the technician, who starts at 10:05 and turns the gas on at 10:40, reading 3,118.4; (d) on Fri Jun 4 the clerk applies what the work brought; (e) instead of (d), the clerk (i) marks the order *completed* on Jun 3 with nothing applied; (ii) then moves it back to *open*; (f) in (d), the reading is entered and the charge refused for a keying error; the clerk tries again; separately, a second clerk applies the same order at the same moment; (g) in (d), the clerk applies a $50.00 charge keyed against another customer, or a reading of another meter, naming this order.

**Then**
- **(a) – (c)** *open* → *scheduled* (Jun 3) → *dispatched* (9:10) → *in progress* (10:05) → **awaiting billing action** (field work finished 10:40; its finding: no more work). Each step proposed recorded with who and when; today only the plain times.
- **(d)** The turn-on reading 3,118.4 (purpose *turn on*, `meters-and-readings.md` SCN-0199's review path) and the **$50.00** turn-on charge (in office hours, so no surcharge; pending until BB-47's first bill) are applied, each naming the order (proposed); → **completed**, with the time applied (Jun 4). The gap Jun 3 – Jun 4 is the clerk's review time.
- **(e)** **Today** both accepted: completed with no charge and no reading (the $50.00 is never billed unless someone keys it; CI-124's drop); completed → open. **Proposed:** (i) refused: *completed* only from *awaiting billing action* with its consequences applied; (ii) refused: completed is final.
- **(f)** **Proposed:** the application is one step, so the refused charge takes the reading with it and the order stays *awaiting billing action*; the retry applies both, once. The second clerk is refused (the order is already completed): one charge, one reading.
- **(g)** **Today** the order's list may name any charge id, and nothing else is checked. **Proposed:** refused: a charge naming the order must be for the order's customer, and a reading for its meter.

### SCN-0207 — A move-out reading after hours: the surcharge owed by the customer's own request, missed at review

*Status:* draft (2026-12-29). **Built:** a final-reading order names customer, premise and meter. **Today:** the order can be completed with the surcharge missing; nothing checks the charges against the tariff, and the field times can be edited freely. **Core:** which charges an order's work brings, from the tariff, the utility's after-hours setting and the recorded facts. **Proposed:** the order stays *awaiting billing action* until every charge its recorded facts call for names it; the field times change only by a recorded correction.
*Rule:* the charges an order's field work brings follow from the tariff, the utility's settings and the work's recorded facts; the order is not completed until each is applied (or keyed and waived, if forgiving is allowed). Sources: CI-124; `account-lifecycle.md` SCN-0182 (the same surcharge found two weeks late); Bluebonnet's tariff and its after-hours setting (common section).

**Given** Bluebonnet. BB-48 (R-U, homeowner inside the city, west of Main, **invented**) sells its house and asks for a final reading and the gas off on Fri Jun 4, 2027, **at 5:30 p.m., after it gets home from work**; no buyer has applied yet.

**When** (a) the final-reading order is scheduled for Jun 4, sent out at 4:45 p.m.; the technician arrives at 5:30 p.m., reads the meter and turns the gas off at 5:40 p.m.; (b) on Mon Jun 7 the clerk applies the final reading and the $50.00 charge only, and tries to complete the order; then tries to change the finish time to 4:55 p.m.; (c) instead, BB-48 asked for "any time Jun 4"; the order was sent out at 3:30 p.m., and the technician, held up at another job, arrived at 5:20 p.m.; (d) instead, BB-48 asks for Sat Jun 5 at 10:00 a.m.

**Then**
- **(a)** *awaiting billing action*, finished 5:40 p.m., at a time BB-48 asked for outside office hours: **$50.00 + $25.00 = $75.00**.
- **(b)** **Today** completion accepted with $50.00, and the $25.00 is dropped, as `account-lifecycle.md` SCN-0182 (c) found two weeks later; the finish time is edited without trace. **Proposed:** completion refused until the $25.00 is keyed naming the order (or keyed and waived with a reason, if the utility may forgive it: open, common section). The time change is refused without a recorded correction and its reason; and the surcharge turns on BB-48's request, not on the finish time, so the change would not remove it. The final bill carries both charges if the surcharge is keyed by Mon Jun 7; otherwise as `account-lifecycle.md` SCN-0182 (b) – (c).
- **(c)** **$50.00** only: the visit ran late on Bluebonnet's account, not at BB-48's request (Bluebonnet's setting). A utility whose setting charges by the finish time would bill $75.00; that is its stated choice.
- **(d)** **$75.00**: a Saturday is outside office hours (workdays only).

---

## Orders that do not finish

### SCN-0208 — A turn-on cancelled before the visit, and one the customer calls off after the gas is on

*Status:* draft (2026-12-29). **Today:** (a) accepted with no reason; (b) and (c) accepted. **Proposed:** (a) needs who, when and why; (b) refused; (c) refused, the work applied and reversed by an order of its own.
*Rule:* an order is cancelled only before any field work is done, with who, when and why; once done, the work is billed or reversed by another order, never cancelled away. Sources: the schema's description (cancellation's time, person and reason exist but are not required); CI-124; Bluebonnet's tariff; `account-lifecycle.md` (an applicant who withdraws before service).

**Given** Bluebonnet. BB-49 (R-U, renter, inside the city, west of Main, **invented**) applies Tue Jun 1, 2027; a turn-on order is scheduled for Wed Jun 2.

**When** (a) on Jun 1 at 4:00 p.m. BB-49 calls: it took another house; the clerk cancels the order; (b) later, the clerk moves the cancelled order to *in progress*; (c) instead, the technician turns the gas on Jun 2 at 11:00 a.m. (order *awaiting billing action*), and at 2:00 p.m. BB-49 calls to say it is not moving in after all; the clerk tries to cancel the order.

**Then**
- **(a)** **Today** *scheduled* → *cancelled* accepted with no time, person or reason. **Proposed:** allowed, recording the clerk, Jun 1 4:00 p.m., and "customer withdrew the application"; nothing is billed (the tariff has no cancellation charge). The account is an applicant's that withdrew before service (`account-lifecycle.md`).
- **(b)** **Today** accepted. **Proposed:** refused: cancelled is final; a new request is a new order.
- **(c)** **Today** accepted, and the $50.00 turn-on is never billed. **Proposed:** refused: the work was done. The turn-on is applied (its reading, its $50.00 charge naming the order, the order completed), and turning the gas off again is a final-reading order at BB-49's request, worked Jun 2 at 3:30 p.m., in office hours: $50.00. Provisionally **$100.00** in fees (two visits at the customer's request, by the tariff), unless forgiven (open, common section). BB-49 held the house from 11:00 a.m. to 3:30 p.m. Jun 2: the part-day customer charge, its final bill and its deposit are `account-lifecycle.md`'s (not yet written there).

### SCN-0209 — No access: the order is put on hold, rescheduled, and worked

*Status:* draft (2026-12-29). **Today:** (a) – (c) accepted with nothing recorded but the current status and dates; (d) and (e) accepted. **Proposed:** each hold, release and new date recorded with its reason; a release never skips a step.
*Rule:* an order that cannot be worked is held or sent back with a reason, and each new date is recorded; the history shows every attempt. Sources: the schema's statuses; Bluebonnet's tariff (no missed-appointment charge, no re-read fee).

**Given** Bluebonnet. BB-50 (R-U, homeowner inside the city, west of Main, **invented**) asks on Tue Jun 1, 2027 for its meter to be re-read: it thinks its May 15 reading was too high. It makes no written dispute (`disputes.md`: Bluebonnet's dispute needs a written request), so this is a re-read order only. The order is scheduled for Thu Jun 3.

**When** (a) on Jun 3 the technician finds the side gate locked and a dog in the yard: the order goes *in progress* → *on hold*, "no access: locked gate and dog"; (b) on Mon Jun 7 BB-50 calls to say the gate will be open Wed Jun 9: the order is released and rescheduled; (c) on Jun 9 the meter is read and the order is completed; (d) instead of (a), the clerk moves it to *on hold* with no reason; (e) instead of (b), the clerk releases the hold straight to *in progress* on Jun 9.

**Then**
- **(a)** **Today** accepted; **proposed** recorded with the reason and time. No charge: the tariff has none for a missed visit.
- **(b)** *on hold* → *scheduled* (Jun 9), the release's reason recorded ("customer will leave the gate open").
- **(c)** *scheduled* → *dispatched* → *in progress* → *awaiting billing action* → **completed**, the re-read (purpose *special request*) naming the order and going through review (`meters-and-readings.md` SCN-0199). What a Jun 9 reading can show about May 15: only whether the dial is now below the billed index (then the May reading was too high). No re-read fee: Bluebonnet's tariff names none. **Proposed:** the history shows two attempts, the hold and the new date; today it shows only the last dates.
- **(d)** **Today** accepted. **Proposed:** refused without a reason.
- **(e)** **Today** accepted. **Proposed:** refused: work held on Jun 3 resumes only on that visit; a later visit is sent out (*dispatched*) before it is worked.

### SCN-0210 — An order replaced by another: a re-read that becomes a meter test

*Status:* draft (2026-12-29). **Today:** *superseded* can be set on any order as a bare label, with nothing naming what replaced it; or both orders are left open. **Proposed:** the new order names the one it replaces, which becomes *superseded* in the same step, before any field work.
*Rule:* an order replaced before its work is done is superseded by the order that names it; both are kept. Sources: the schema's status list.

**Given** Bluebonnet. BB-51 (R-U, homeowner inside the city, west of Main, **invented**; meter M-5106, **invented**) asks on Tue Jun 1, 2027 for its meter to be re-read; the re-read order is scheduled for Thu Jun 3. On Wed Jun 2 it calls again: it thinks the meter runs fast and asks for it to be tested.

**When** (a) on Jun 2 a meter-test order for M-5106 is entered naming the re-read order as the one it replaces, scheduled Thu Jun 3; (b) instead, the clerk enters the test and leaves the re-read open; or sets the re-read *superseded* with nothing naming it; (c) instead, on Jun 3 after the re-read's field work is done, the clerk tries to mark it superseded by the test.

**Then**
- **(a)** **Proposed:** the re-read order is **superseded** by the test, in the same step; it keeps its history. The test is worked as a meter test (its outcome recorded against this order, v5.4.2-12). No charge: Bluebonnet's tariff names no meter-test fee. **Today** no step links the two.
- **(b)** **Today** both accepted: two open orders, and a technician could work both; or a superseded label with no successor. **Proposed:** the bare label refused; two open orders for the same meter are allowed by the database (a second visit can be real), the core offering the replacement.
- **(c)** **Proposed:** refused: work done is applied, not superseded. The test is its own order, and names the re-read as its parent if the re-read's finding was "test the meter".

### SCN-0211 — Gulf Plains: a leak check finds a leak; the gas is shut off for safety; the restore follows the repair

*Status:* draft (2026-12-29). **Built:** a follow-up names its parent, with no loop. **Today:** the leak check can be completed with no follow-up order, or set *requires follow-up* and left there; nothing records that the gas is off. **Proposed:** the leak check records its finding and its turn-off reading; the follow-up is entered in the same step; "needs follow-up" is read.
*Rule:* an order that finds more work records the finding, and the further work is an order of its own naming it, entered in the same step; whether work is outstanding is read from that finding and its children. Sources: the schema's parent link; 16 TAC §7.45(4)(D)(iv) (service may be discontinued "without notice where a known dangerous condition exists for as long as the condition exists"); standing rule (fail toward protecting the customer).

**Given** Gulf Plains. GP-28 (residential, unincorporated area, **invented**) reports a smell of gas on Tue Jun 1, 2027. Gulf Plains' tariff, until drafted (`cast.md` §3), charges nothing for a leak check or for restoring service after a safety shut-off (**invented**).

**When** (a) a leak check (emergency) is entered and sent out at once; the technician finds a leaking water-heater connector at 2:15 p.m., shuts the gas off at the meter for safety, and reads it; (b) the clerk completes the leak check and enters nothing else; or sets it *requires follow-up*; (c) instead, the leak check's finding is recorded ("restore service after the customer's repair") with a restore order naming it as its parent, and the turn-off reading applied; GP-28's plumber fixes the connector Thu Jun 3, and the restore is worked that afternoon; (d) as (c), on Jun 2 the clerk cancels the restore order with no other in its place.

**Then**
- **(a)** *open* → *dispatched* (sent out at once, a proposed move) → *in progress*. The shut-off for a dangerous condition needs no notice (§7.45(4)(D)(iv)), and it is not a disconnection for non-payment: no collections decision, no disconnect order (-26's rules do not apply). The account stays active.
- **(b)** **Today** both accepted, and nothing shows that the gas must be restored. **Proposed:** refused: the leak check shut the gas off, so it brought a turn-off reading (it goes to *awaiting billing action*, not straight to *completed*), and its finding of more work needs its follow-up entered in the same step. *Requires follow-up* is not a status a person sets.
- **(c)** The leak check → *awaiting billing action* (finding and restore order recorded together) → **completed** with the turn-off reading naming it. The restore (built type: the nearest is a reconnection; whether a restore after a safety shut-off is one is a point for the money stream) is scheduled, worked Jun 3, brings its turn-on reading naming it, → *awaiting billing action* → **completed**. From Jun 1 until then, the leak check reads "needs follow-up"; once the restore is completed, it does not. No charge (invented, above).
- **(d)** **Proposed:** refused: a child that a finding needs is cancelled only with another child naming the same parent entered in the same step. **Today** accepted, and the gas stays off with nothing to show it.

---

## Field orders for a reading

### SCN-0212 — A re-read order that resolves a reading's exception: sent out before it is named, and not cancelled while named

*Status:* draft (2026-12-29). **Built:** an exception resolved "field order dispatched" names an order for the same meter, whatever its status or type; the resolution is frozen. **Today:** the new reading cannot name the order; the exception may name an order not yet sent out, a cancelled order or a turn-on order; the order may be cancelled after the resolution names it. **Proposed:** the exception names a re-read or meter order already sent out; that order is not cancelled while named; the reading it brings names it.
*Rule:* a field order named to settle a reading's exception is the kind that can settle it and has been sent out; it stays live; the reading it brings names it. Sources: CI-112; `meters-and-readings.md` SCN-0200 (d).

**Given** Bluebonnet. BB-45's April reading (`meters-and-readings.md` SCN-0200 (d)) has an open tamper exception (meter glass cracked); the Apr 16 run left it out and BB-45's bill waits.

**When** (a) on Fri Apr 16, 2027 a meter re-read order is entered for BB-45's meter, scheduled Mon Apr 19; on Apr 19 at 7:30 a.m. it is sent out, and the exception is resolved "field order dispatched" naming it; (b) the order is worked Apr 19 at 10:00 a.m.: the crack is in the glass only, the index and seal intact; the technician reads the meter; (c) instead of (a), on Apr 16 the exception is resolved naming the order just entered (not yet sent out), or an order for the same meter cancelled in March, or a turn-on order for that meter; (d) as (a), on Apr 19 at 8:00 a.m., before the visit, the clerk cancels the re-read order.

**Then**
- **(a)** Allowed (built and proposed): the order is for the same meter, of a kind that reads it, and sent out. The April reading is then approved by a person and billed (`meters-and-readings.md` SCN-0200 (d)).
- **(b)** The reading (purpose *audit*, a check, not billed) names the order, goes through review, and the order goes *awaiting billing action* → **completed** with it applied. It confirms the April reading (the dial past it by four days' use). No charge (the tariff has no re-read fee; the utility asked for it). Had it shown tampering, that is `meters-and-readings.md`'s and the collections family's (not yet written).
- **(c)** **Today** all three accepted: the database checks only the meter. **Proposed:** refused: the order must be sent out (or further on, but not completed before the exception, cancelled or superseded) and of a kind that reads or works the meter, naming it (re-read, test, change-out, replace; a tamper-response order only when it names the meter).
- **(d)** **Today** accepted, and the reading the resolution freed is billed on a visit that never happens. **Proposed:** refused while the resolution names it; a replacing order may supersede it and takes the link over.

### SCN-0213 — Pecan Flat: a re-read whose fee depends on what it finds

*Status:* draft (2026-12-29). **Today:** nothing ties the fee to the order or to the re-read's result. **Core:** the fee from the tariff, the count of the customer's re-reads in the calendar year, and the clerk's recorded judgement. **Proposed:** the order stays *awaiting billing action* until the fee, or the tariff condition that removes it, is recorded.
*Rule:* where the tariff makes a fee depend on the work's result, the order records the result and the condition that applied, and the fee follows. Sources: Pecan Flat's tariff (`cast.md` §1: "Meter re-read: free once a calendar year, otherwise $5, waived if the city's read was wrong", Stinnett); this stream's reading of "the city's read was wrong" (below).

**Given** Pecan Flat. PF-20 (residential, **invented**; read around the 15th, a four-dial Ccf meter) had a re-read on Tue Mar 16, 2027, its first of the year: free. Its May reading, taken Mon May 17, 2027, was keyed **4,512** Ccf (April 4,431: 81 Ccf, 8.1 Mcf billed).

**When** PF-20 asks for another re-read, worked Wed Jun 16, 2027, and the dial reads (a) **4,498** Ccf; (b) **4,560** Ccf.

**Then**
- **(a)** The dial is below the May reading: the May read was wrong (too high). The clerk records "city's read wrong" with the reason; **no fee**; the May bill's correction is `meters-and-readings.md`'s and `bills.md` SCN-0196's (a replacement reading). Order → **completed** with the re-read naming it.
- **(b)** Nothing shows the May read wrong; the second re-read of 2027: **$5.00**, keyed naming the order, then completed. *This stream's reading:* "wrong" is shown by the record (a later reading below the billed one, or a misread found); a re-read that cannot show the old read wrong bears the fee. A customer who disputes that is `disputes.md`'s.

---

## For the schema (board note to money; items 3 and 8 also to rates)

1. **An order's statuses move only as the proposed table says**, each move recorded (who, when, why); *completed*, *cancelled* and *superseded* final; a release from hold never skips a step (SCN-0206 (e), 0208 (b), 0209 (e)). Disconnect orders keep -26's and -34's rules.
2. ***Completed* only with the consequences applied in one step**, from *awaiting billing action*, with the time applied and every consequence its type, the tariff, the utility's settings and the recorded facts call for; directly from *in progress* only for an order whose type brings nothing and that brought nothing; a supervisor may complete it without a consequence that cannot be brought, naming which and why (SCN-0206, 0207, 0211, 0213).
3. **A charge and a reading name the order that brought them** (one direction), for the order's customer and meter; the order's lists of charges and readings go (SCN-0206 (g), 0212 (b)).
4. ***Cancelled* needs who, when and why, and is refused once any field work is done**, and while an exception's resolution names the order (SCN-0208, 0212 (d)).
5. **A hold and its release need a reason; each new date is recorded; the field times are entered with their move and corrected only with a reason** (SCN-0207 (b), 0209).
6. ***Superseded* only when a later order names the one it replaces**, before field work; the replacement takes over the parent link and any exception resolution (SCN-0210).
7. **The finding is stored at the field work's finish; a finding of more work enters its child in the same step; *requires follow-up* is read, not stored**; a needed child is cancelled only with another in its place (SCN-0211).
8. **An exception resolved "field order dispatched" names an order already sent out, of a kind that reads or works the meter, naming it** (SCN-0212 (c)).
9. **Links stay inside one utility** (parent, replacement, the two meter pointers).
10. **Order types the scenarios found missing:** a turn-off at the customer's request with no move-out (a *disconnect* needs a collections decision since -26); a restore after a safety shut-off (SCN-0211). And what becomes of the set and pulled meter pointers when a change-out's consequences are linked from the readings and the installation records (not yet written).

## Not yet written here (later)

A meter change-out order bringing the removal and installation (`gas-cost-zones-and-reads.md` SCN-0144 is the readings side; the two meter pointers, item 10); a transfer to another house, whose order names one premise while its work is at two (child orders under a parent, or an order naming both: for the money stream); work done at the wrong premise (applied nowhere, reversed by an order of its own); a turn-on whose own reading fails review (how long the order and its charge wait); a disconnect order's aborted visit and its cancellation after payment (the collections family); a reconnection after a disconnection for non-payment, and its timing; an order loaded from the utility's old field system; an order entered by the AI suggestion path; a turn-on refused at the door (an unsafe appliance); an order whose customer moves out before it is worked; an order at a premise a demolition closed (`account-lifecycle.md` SCN-0189: only an inspection); BB-49's day of service (SCN-0208 (c)), on the account's side.
