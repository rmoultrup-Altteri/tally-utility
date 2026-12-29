# A service order's life

How a field order (a turn-on, a move-out reading, a meter change, a re-read, a leak check) moves from requested to scheduled, sent out, worked, and finished, and how what the field work brings (a reading, a charge, a meter set or pulled) reaches the account; how an order is put on hold, cancelled, or replaced by another; and how a follow-up order hangs from the one that found the need. Disconnect orders for non-payment are guarded separately since v5.4.2-26 and v5.4.2-34 (a decision cited, an executed field visit, the door hanger and final reading); they are the collections family's, and appear here only where the general rules must not contradict them. Invariants: CI-122 (a move's order, reading and account status agree), CI-124 (no charge from finished field work is dropped), CI-112 (a field order resolving a reading's exception). The account's moves are `account-lifecycle.md`'s; readings are `meters-and-readings.md`'s. Service orders are the money stream's table (board).

**Common to every scenario here.**

- **An order's status** (built). Ten values: *open*, *scheduled*, *dispatched*, *in progress*, *on hold*, *awaiting billing action*, *completed*, *requires follow-up*, *cancelled*, *superseded*. The schema's own description: *awaiting billing action* is "the critical state: field work is done but the operator must explicitly trigger the billing consequences (one-off charges, the meter swap, the transition readings)"; *completed* "means the consequences are applied and the time they were applied is set"; the field work's finish and the consequences' application are separate times, "the gap measures the operator's review backlog". **For every order but a disconnect, no guard reads the status:** every move is free (*completed* → *open*, *cancelled* → *in progress*), no value is final, *completed* needs no time of application, *cancelled* needs no time, person or reason, nothing sets *superseded*, and the times of dispatch, start, finish and cancellation are plain values with no history behind them. An order is never deleted.
- **What an order must name** (built). A turn-on, reconnection, disconnection or transfer names its customer and premise; a meter order (install, replace, change-out, test, re-read, a failed test's replacement) names its meter; a premise order (leak check, pressure test, inspection, seasonal turn-on or turn-off) names its premise; a final-reading order names its customer, premise and meter. A follow-up names its parent order (no loop). A meter test recorded against an order must be a meter-test order (or a failed test's replacement) for the same meter (v5.4.2-12). An exception on a reading resolved "field order dispatched" names an order for the same meter (CI-112), whatever its status.
- **What the order's work brings** (built, loosely). The order keeps lists of the one-off charges and readings it brought and the meters it set and pulled. The meters are checked to exist; the charges and readings are not (a list may name a charge that does not exist, or another account's). A one-off charge can say it came "from a service order", but not which one; a reading cannot say it came from one at all. Completing an order changes nothing else: no account status, reading or meter (CI-122: "the core orchestrates").
- **A disconnect order** (built, -26, -34): cites its collections decision; is never entered completed; is completed only by an executed field visit, and once executed can only be completed; stays completed; its type, customer, premise, meter and decision are written once. It goes from its visit straight to *completed*, with no *awaiting billing action*: what it costs is the collections family's.
- **The proposed table.** *Settled by rule (2026-12-29),* as the bills (2026-12-17) and meters-and-readings (2026-12-29) families: a step that happens once and in order is stored, guarded and recorded (who, when, why); a state a later event can undo is read from the records (Ryan 2026-10-21). Applied to orders:

  | From | May move to | Requirement |
  |---|---|---|
  | (entered) | *open*, *scheduled* | never further on (a history load aside); its customer, premise and meter as the type needs (built) |
  | open | scheduled, cancelled, superseded | *scheduled*: a date |
  | scheduled | dispatched, scheduled (a new date), on hold, cancelled, superseded | a new date or a hold with a reason; each change recorded |
  | dispatched | in progress, scheduled (sent back unworked), on hold, cancelled, superseded | sent back or held with a reason |
  | in progress | awaiting billing action, completed, on hold | *completed* directly only for an order whose type brings nothing to the account (a leak check, an inspection, a pressure test) and has brought nothing; otherwise *awaiting billing action*, with the field work's finish time |
  | on hold | scheduled, dispatched, in progress, cancelled, superseded | a hold has a reason and is released with one |
  | awaiting billing action | completed | the consequences applied, with their time: each charge and reading the work brought names the order (one direction: the charge or reading names its order, not lists on the order), and the order brought every one its type requires (a turn-on or move-out: its reading; a meter change: the pulled meter's removal and the new meter's installation, with their readings) |
  | completed, cancelled, superseded | — | final |

  *Cancelled* needs who, when and why, and is refused once the field work is done (*awaiting billing action* or later): work done is billed or reversed by an order of its own, never cancelled away. *Superseded* only when a later order names it as the one it replaces (a new link, one direction), and only before the field work is done. **Requires follow-up** is not stored: an order needing more work is completed (or awaiting billing action) and a follow-up order names it as its parent; "needs follow-up" is read from an open child. A disconnect order keeps its own rules (-26, -34); this table adds nothing that contradicts them (a disconnect order skips *awaiting billing action* as built).

  Which of these the database enforces and which the core does is for the money stream's patch. **Migration cost:** additive for the history and guards; changed contracts where today's schema allows a path the proposal refuses (free moves, completed with nothing applied, a cancel with no reason); meaning-changing for *requires follow-up* (no longer stored) and the order's lists of charges and readings (replaced by a link on each charge and reading). Settled now while no order is live.

- **Bluebonnet's field work** (every scenario here but SCN-0211): turn on or off at the customer's request $50.00, plus $25.00 after office hours (8:00 a.m. – 5:00 p.m. on workdays), untaxed (`cast.md` §2, Brenham's tariff, office hours **invented**). Its tariff names no trip charge, no charge for a missed appointment and no re-read fee, so none is billed (follow the tariff; the platform adds none where it is silent). Dates are June 2027; Mon May 31, 2027 is Memorial Day and is avoided.

---

## The ordinary path

### SCN-0206 — A turn-on for a new customer: requested, scheduled, sent out, worked, its charge and reading applied, completed

*Status:* draft (2026-12-29). **Built:** the order names its customer and premise; the charge is pending until billed. **Today:** every move below is accepted and so is every refusal in (e); nothing links the charge or the reading to the order. **Proposed:** each move recorded; the charge and the reading name the order; *completed* only with both.
*Rule:* an order moves forward one step at a time, each step recorded; field work that brings a charge or a reading goes to *awaiting billing action*, and the order is completed only when what it brought is on the account and names it. Sources: the schema's description of the statuses; CI-122, CI-124; Bluebonnet's tariff (`cast.md` §2).

**Given** Bluebonnet. BB-47 (R-U, renter, inside the city, west of Main, **invented**) applies on Tue Jun 1, 2027 for gas at a vacant house (**invented**: its meter M-5105 in place, the gas off since the last customer's move-out, last reading 3,118.4).

**When** (a) the order is entered Tue Jun 1; (b) scheduled for Thu Jun 3; (c) on Jun 3 at 9:10 a.m. sent to the technician, who starts at 10:05 and turns the gas on and relights the appliances at 10:40, reading 3,118.4; (d) on Fri Jun 4 the clerk applies what the work brought; (e) instead of (d), the clerk (i) marks the order *completed* on Jun 3 with nothing applied; (ii) then moves it back to *open*; (iii) lists on it a charge number that belongs to another customer.

**Then**
- **(a) – (c)** *open* → *scheduled* (Jun 3) → *dispatched* (9:10) → *in progress* (10:05) → **awaiting billing action** (field work finished 10:40). Each step proposed recorded with who and when; today only the plain times.
- **(d)** The turn-on reading 3,118.4 (an initial reading, `meters-and-readings.md` SCN-0199's review path) and the **$50.00** turn-on charge (in office hours, so no surcharge; pending until BB-47's first bill) are applied, each naming the order (proposed); → **completed**, with the time applied (Jun 4). The gap Jun 3 – Jun 4 is the clerk's review time.
- **(e)** **Today** all three accepted: completed with no charge and no reading (the $50.00 is never billed unless someone keys it; CI-124's drop); completed → open; a list naming another account's charge. **Proposed:** (i) refused: *completed* only from *awaiting billing action* with its consequences applied (a turn-on brings its reading and, under Bluebonnet's tariff, its charge); (ii) refused: completed is final; (iii) refused: a charge names its own order, and an order lists nothing.

### SCN-0207 — A move-out reading after hours: the surcharge found missing at review

*Status:* draft (2026-12-29). **Built:** a final-reading order names customer, premise and meter. **Today:** the order can be completed with the surcharge missing; nothing checks the charges against the tariff. **Core:** which charges an order's work brings, from the tariff and the times recorded. **Proposed:** the order stays *awaiting billing action* until every charge its recorded times call for names it.
*Rule:* the charges an order's field work brings follow from the tariff and the work's recorded times; the order is not completed until each is applied. Sources: CI-124; `account-lifecycle.md` SCN-0182 (the same surcharge found two weeks late); Bluebonnet's tariff.

**Given** Bluebonnet. BB-48 (R-U, homeowner inside the city, west of Main, **invented**) sells its house and asks for a final reading and the gas off on Fri Jun 4, 2027; no buyer has applied yet.

**When** (a) the order is scheduled for Jun 4, sent out at 3:30 p.m.; the technician arrives at 5:20 p.m., reads the meter and turns the gas off at 5:35 p.m., field work finished 5:35 p.m.; (b) on Mon Jun 7 the clerk applies the final reading and the $50.00 charge and marks the order completed.

**Then**
- **(a)** *awaiting billing action*, finished 5:35 p.m., after office hours: the tariff calls for **$50.00 + $25.00 = $75.00**.
- **(b)** **Today** accepted with $50.00: the $25.00 is dropped, as `account-lifecycle.md` SCN-0182 (c) found two weeks later. **Proposed:** the core computes what the recorded finish time calls for; completing with less is refused until the $25.00 surcharge is keyed naming the order (or a supervisor waives it, with a reason, as a waiver of its own). The final bill carries both (SCN-0182 (a), (b): it waits for a known charge until the next workday at most).

---

## Orders that do not finish

### SCN-0208 — A turn-on cancelled before the visit, and one the customer calls off after the gas is on

*Status:* draft (2026-12-29). **Today:** (a) accepted with no reason; (b) and (c) accepted. **Proposed:** (a) needs who, when and why; (b) refused; (c) refused, the work reversed by an order of its own.
*Rule:* an order is cancelled only before its field work is done, with who, when and why; once done, the work is billed or reversed by another order, never cancelled away. Sources: the schema's description (cancellation's time, person and reason exist but are not required); CI-124; Bluebonnet's tariff.

**Given** Bluebonnet. BB-49 (R-U, renter, inside the city, west of Main, **invented**) applies Tue Jun 1, 2027; a turn-on order is scheduled for Wed Jun 2.

**When** (a) on Jun 1 at 4:00 p.m. BB-49 calls: it took another house; the clerk cancels the order; (b) later, the clerk moves the cancelled order to *in progress*; (c) instead, the technician turns the gas on Jun 2 at 11:00 a.m. (order *awaiting billing action*), and at 2:00 p.m. BB-49 calls to say it is not moving in after all; the clerk tries to cancel the order.

**Then**
- **(a)** **Today** *scheduled* → *cancelled* accepted with no time, person or reason. **Proposed:** allowed, recording the clerk, Jun 1 4:00 p.m., and "customer withdrew the application"; nothing is billed (the tariff has no cancellation charge).
- **(b)** **Today** accepted. **Proposed:** refused: cancelled is final; a new request is a new order.
- **(c)** **Today** accepted, and the $50.00 turn-on is never billed. **Proposed:** refused: the work was done. The turn-on is applied (its reading, its $50.00 charge naming the order, the order completed), and turning the gas off again is a new turn-off order at BB-49's request, billed by the tariff ($50.00 more, in office hours). Whether BB-49 owes both is the tariff's (two visits at the customer's request); a utility may waive one with a reason.

### SCN-0209 — No access: the order is put on hold, rescheduled, and worked

*Status:* draft (2026-12-29). **Today:** (a) – (c) accepted with nothing recorded but the current status and dates. **Proposed:** each hold, release and new date recorded with its reason.
*Rule:* an order that cannot be worked is held or sent back with a reason, and each new date is recorded; the history shows every attempt. Sources: the schema's statuses; Bluebonnet's tariff (no missed-appointment charge).

**Given** Bluebonnet. BB-50 (R-U, homeowner inside the city, west of Main, **invented**) asks on Tue Jun 1, 2027 for a meter re-read (it doubts its May bill); the order is scheduled for Thu Jun 3.

**When** (a) on Jun 3 the technician finds the side gate locked and a dog in the yard: the order goes *in progress* → *on hold*, "no access: locked gate and dog"; (b) on Mon Jun 7 BB-50 calls to say the gate will be open Wed Jun 9: the order is released and rescheduled; (c) on Jun 9 the meter is read (the reading goes through the review path, `meters-and-readings.md` SCN-0199) and the order is completed; (d) instead of (a), the clerk moves it to *on hold* with no reason.

**Then**
- **(a)** **Today** accepted; **proposed** recorded with the reason and time. No charge: the tariff has none for a missed visit.
- **(b)** *on hold* → *scheduled* (Jun 9), the release's reason recorded ("customer will leave the gate open").
- **(c)** *scheduled* → *dispatched* → *in progress* → *awaiting billing action* → **completed**, the re-read naming the order. No re-read fee: Bluebonnet's tariff names none. **Proposed:** the history shows two attempts, the hold and the new date; today it shows only the last dates.
- **(d)** **Today** accepted. **Proposed:** refused without a reason.

### SCN-0210 — An order replaced by another: a turn-on that becomes a transfer

*Status:* draft (2026-12-29). **Today:** nothing sets *superseded*; (a) can be done only by cancelling, which records nothing, or by leaving both orders open. **Proposed:** the new order names the one it replaces, which becomes *superseded*, before any field work.
*Rule:* an order replaced before its work is done is superseded by the order that names it; both are kept. Sources: the schema's status list; `account-lifecycle.md` SCN-0184 (a move to another house on the same account).

**Given** Bluebonnet. BB-51 (R-U, homeowner, **invented**) is moving from one Bluebonnet house to another. On Tue Jun 1, 2027 a turn-on order for the new house is entered, scheduled Thu Jun 3. On Jun 2 the clerk sees BB-51 is an existing customer moving within the territory: the work is a transfer (the old house's final reading and the new house's turn-on, one account, as `account-lifecycle.md` SCN-0184 at Gulf Plains).

**When** (a) on Jun 2 a transfer order is entered naming the turn-on order as the one it replaces; (b) instead, the clerk enters the transfer and leaves the turn-on open; (c) instead, on Jun 3 after the turn-on's field work is done, the clerk tries to mark it superseded.

**Then**
- **(a)** **Proposed:** the turn-on order is **superseded** by the transfer, in the same step; it keeps its history; the transfer is scheduled for Jun 3. **Today** no step does this.
- **(b)** **Today** both open; a technician could work both. **Proposed:** the core offers the replacement; two open orders for the same premise and work are allowed by the database (a second visit can be real) but flagged.
- **(c)** **Proposed:** refused: work done is applied, not superseded.

### SCN-0211 — Gulf Plains: a leak check finds a leak; the gas is shut off for safety; a follow-up order for the repair

*Status:* draft (2026-12-29). **Built:** a follow-up names its parent, with no loop. **Today:** the leak check can be set *requires follow-up* with no follow-up order, and left there. **Proposed:** *requires follow-up* is not stored; the leak check is completed, and the follow-up order names it as its parent; "needs follow-up" is read from an open child.
*Rule:* an order that finds more work is finished, and the further work is an order of its own naming it; whether work is outstanding is read from the open orders. Sources: the schema's parent link; 16 TAC §7.45(4)(D)(iv) (service may be discontinued "without notice where a known dangerous condition exists for as long as the condition exists").

**Given** Gulf Plains. GP-28 (residential, unincorporated, **invented**) reports a smell of gas on Tue Jun 1, 2027. Gulf Plains' tariff (until drafted) states no leak-check charge (**invented**: none).

**When** (a) a leak check is sent out at once; the technician finds a leaking water-heater connector at 2:15 p.m. and shuts the gas off at the meter for safety; (b) the clerk sets the leak check *requires follow-up* and enters nothing else; (c) instead, the leak check is completed and a follow-up order "restore service after the customer's repair" is entered naming it as its parent; GP-28's plumber fixes the connector Thu Jun 3, and the follow-up is worked that afternoon.

**Then**
- **(a)** The shut-off for a dangerous condition needs no notice (§7.45(4)(D)(iv)), and it is not a disconnection for non-payment: no collections decision, no disconnect order (-26's rules do not apply). The account stays active.
- **(b)** **Today** accepted, and nothing shows what follow-up is owed. **Proposed:** *requires follow-up* is not a status a person sets.
- **(c)** The leak check goes **completed** directly (it brought no charge, reading or meter: a leak check's type brings nothing). The follow-up, a child of the leak check, is scheduled, worked Jun 3, the gas restored with a reading naming it, and completed. While it was open, the leak check read "needs follow-up". No charge: the tariff states none.

---

## A field order for a reading

### SCN-0212 — A re-read order that resolves a reading's exception: the order, the exception and the new reading name each other once

*Status:* draft (2026-12-29). **Built:** an exception resolved "field order dispatched" names an order for the same meter, whatever its status; a meter test names a meter-test order for its meter. **Today:** the new reading cannot name the order; the exception may name a cancelled order or a turn-on order. **Proposed:** the exception names a re-read (or meter) order not cancelled or superseded; the reading the order brings names it.
*Rule:* a field order sent to settle a reading's exception is the kind that can settle it, is live when named, and the reading it brings names it. Sources: CI-112; `meters-and-readings.md` SCN-0200 (d).

**Given** Bluebonnet. BB-45's April reading (`meters-and-readings.md` SCN-0200 (d)) has an open tamper exception (meter glass cracked).

**When** (a) on Fri Apr 16, 2027 a meter re-read order is entered for BB-45's meter and the exception resolved "field order dispatched" naming it; (b) the order is worked Mon Apr 19: the glass is replaced, the meter read, the new reading entered; (c) instead of (a), the exception is resolved naming an order for the same meter that was cancelled in March, or a turn-on order for that meter.

**Then**
- **(a)** Allowed (built): the order is for the same meter.
- **(b)** The re-read's reading names the order (proposed; today it cannot), goes through review, and the order goes *awaiting billing action* → **completed** with it applied. No charge (the tariff has no re-read fee; the utility asked for it).
- **(c)** **Today** both accepted: the database checks only the meter. **Proposed:** refused: the order must be live (not cancelled, superseded or completed before the exception) and of a kind that reads or works the meter (re-read, test, change-out, replace, tamper response).

---

## For the schema (board note to money)

1. **An order's statuses move only as the proposed table says**, each move recorded (who, when, why); *completed*, *cancelled* and *superseded* final (SCN-0206 (e), 0208 (b)).
2. ***Completed* only with the consequences applied**: from *awaiting billing action*, with the time applied, and with every charge and reading its type and recorded times call for; directly from *in progress* only for an order whose type brings nothing (SCN-0206, 0207, 0211).
3. **A charge and a reading name the order that brought them** (one direction); the order's lists of charges and readings go (SCN-0206 (e)(iii), 0212 (b)).
4. ***Cancelled* needs who, when and why, and is refused once the field work is done** (SCN-0208).
5. **A hold and its release need a reason; each new date is recorded** (SCN-0209).
6. ***Superseded* only when a later order names the one it replaces**, before field work (a new link, one direction) (SCN-0210).
7. ***Requires follow-up* is read from an open child order**, not stored (SCN-0211).
8. **An exception resolved "field order dispatched" names a live order of a kind that reads or works the meter** (SCN-0212 (c)).
9. Disconnect orders keep -26's and -34's rules; nothing here changes them.

## Not yet written here (later)

A reconnection after a disconnection for non-payment, and its timing (the collections family); a meter change-out order bringing the removal and installation (`gas-cost-zones-and-reads.md` SCN-0144 is the readings side); an order loaded from the utility's old field system; an order entered by the AI suggestion path; two orders for one premise on one day both worked; a turn-on refused at the door (an unsafe appliance); an order whose customer moves out before it is worked; an order at a premise a demolition closed (`account-lifecycle.md` SCN-0189: only an inspection).
