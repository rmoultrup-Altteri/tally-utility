# A reading's and a meter's life

How a meter reading moves from captured to reviewed, approved, released to billing and locked by the bill that used it, and back when that bill is voided; what a reading's second status (*active*, *disputed*, *under review*, *replaced*, *voided*) means; how a meter moves between in service, out for testing, failed and removed, and what its installation record keeps; and how a month's read cycle moves from planned to billed. No money moves in this family: its scenarios assert statuses, refusals and records, not dollar figures (a bill appears only as the thing that locks a reading). Invariants: CI-025, CI-031 (a billed reading is frozen), CI-112 (a reading's exceptions resolved before billing), CI-113 (the estimate cap), CI-030 (a re-read supersedes), CI-027 (a reading belongs to the meter and premise it was taken at), CI-024 (a meter change inside a period), CI-090 (Texas read cadence and estimates marked). The readings' arithmetic (estimates, rollovers, factors, a meter changed mid-period) is `gas-cost-zones-and-reads.md`'s; a reading's dispute is `disputes.md`'s. The meter, reading and read-cycle tables are the rates stream's (board).

**Common to every scenario here.**

- **A reading's review status** (built). Eight values. What the schema does with them (the last definition of each guard in `sql/tu.sql`; v5.4.2-19, -20, -25):

  | From | May move to | Requirement |
  |---|---|---|
  | (inserted) | *pending review*, *reviewed clean*, *reviewed with exception*, *approved*, *released to billing*, *excluded* | never *locked* or *void released* (only a history load may insert a consumed reading); *reviewed clean* and the three billable values need no open exception; *reviewed with exception* needs an exception row |
  | pending review | reviewed clean, reviewed with exception, approved, excluded | *reviewed clean*: no open exception; *reviewed with exception*: at least one exception row; *approved*: no open exception |
  | reviewed clean | approved, excluded | *approved*: no open exception |
  | reviewed with exception | approved, excluded, pending review | *approved*: every exception resolved |
  | approved | released to billing, excluded, pending review | *released*: no open exception |
  | released to billing | locked | by a billing run (not a dry run): the run and the lock flag set, the lock time the database's; no open exception |
  | locked | void released | only by the void of the bill that locked it; nothing else ever |
  | void released | released to billing | the correction run then locks it again |
  | excluded | pending review | — |

  A reading a billing run has consumed (*locked*, and *void released* after it) keeps every value: only its follow-up fields (notes, a tamper investigation, a follow-up assignment, the pointer to the reading that replaced it) and its second status may change. **Today:** a move to *excluded* needs no reason; a reading may be **inserted** already *approved* or *released to billing*, skipping review whatever the utility's setting (SCN-0201); a new exception on a reading already *approved* or *released* leaves it there, and only its next step is refused (SCN-0200). The utility's setting "approve clean reads automatically" (default on) is described as moving a reading with no exception from *pending review* to *approved*; no guard reads it.

- **A reading's second status** (built: v5.4.2-25 for *disputed*). Five values: *active*, *disputed*, *under review*, *replaced*, *voided*. *Disputed* is entered only with an open dispute naming the reading, and left only when the transaction that closes its last open dispute moves it out (`disputes.md`). **Every other move is free**, a billed reading's included (its second status is one of the fields that stays editable), and nothing in the schema sets *under review*, *replaced* or *voided*. Three pointers can name a replaced or replacing reading; nothing ties *replaced* to any of them (CI-030 PARTIAL; Kyle 08-18, D-5 and D-6: one pointer and a reason from his list, `gas-cost-zones-and-reads.md`'s common section).

- **A reading's exceptions** (built: CI-112). An exception is raised open, on a reading not yet consumed, one open row per reading and rule; it is resolved once, with a disposition and a reason code, by a named person, and never changed after. A disposition "field order dispatched" names a service order for the same meter; "manual read entered" and "read corrected" name a different reading of the same meter; an over-the-estimate-cap exception is resolved only by an override or a field order (`gas-cost-zones-and-reads.md` SCN-0142, 0151).

- **A meter's status** (built). Five values: *active*, *inactive*, *testing*, *failed*, *removed*. Its installation record (a deployment: the premise, the day and read it went in, the day, read and reason it came out) is kept by one trigger on the meter:
  - a meter inserted *active* at a premise opens its first deployment; inserted in any other status, none;
  - *active* → any other status closes the open deployment: the day is the meter's removal date or today, the read is the meter's stored last read value (which nothing in the schema keeps current), the reason *testing required* for *testing*, *hardware failure* for *failed*, none for *inactive* or *removed*;
  - *inactive*, *testing* or *failed* → *active* opens a new deployment at the meter's current premise;
  - *removed* → *active* is refused under the utility's redeployment policy "a new record"; under "reuse the record" or "either" (the default) it is **allowed and opens no deployment**;
  - any move between two non-active statuses, and an active meter's premise changed by editing it, are free: no deployment closes or opens (`gas-cost-zones-and-reads.md` SCN-0145 (d)).

  A deployment is never deleted; one meter never has two overlapping; for the application, one is never inserted already closed, its meter, premise and install day are frozen, and its removal day and reason are written once. **No history of a meter's status** exists beyond its deployments. Nothing refuses an active meter with no open deployment, or a removed one with an open deployment.

- **A read cycle** (built: nothing). A month's cycle has six values (*draft*, *issued*, *reading*, *reads complete*, *billed*, *cancelled*), each meter in it seven (*pending*, *reading*, *captured*, *validated*, *approved*, *skipped*, *can't read*). The schema's own description gives the order (draft → issued → reading → reads complete → billed, cancelled to abandon) and says the meter set is locked at issue. **No guard enforces any of it**: every move is free, a skipped meter needs no reason, a captured meter need not name its reading, a meter can be deleted from an issued cycle, and nothing moves a cycle to *billed* when its run bills it.

- **The proposed tables.** *Settled by rule (2026-12-29), as the bills family (`bills.md`, 2026-12-17):* a state that a later event can undo is read from the records, not stored as a label (Ryan 2026-10-21); a step that happens once and in order is stored, guarded and recorded. Applied here:

  | Record | Stored, and guarded | Read, not stored |
  |---|---|---|
  | a reading's review | the eight values and their moves as built, plus: inserted only *pending review* (a history load aside); *excluded* only with a reason, and only by a person or by an exception resolved "excluded" (the reading follows that disposition in the same transaction); an exception raised on an *approved* or *released* reading returns it to *pending review* in the same transaction | — |
  | a reading's second status | *disputed* as built; *voided*: a reading entered in error (the wrong meter, a test entry), with a reason, by a named person, only before any run consumed it, final | *replaced*: a later reading names it as the one it replaces (one pointer, Kyle 08-18 D-6), so it is read, and the two other pointers go; *under review*: an open exception on it, read from the exceptions |
  | a meter | the five values, with each move recorded (who, when, why) as a history, and each into or out of *active* opening or closing a deployment, *removed* → *active* included under "reuse the record"; a premise changed only by a removal and an installation | whether a meter is in service on a day: its deployments |
  | a read cycle | its six values, forward only (cancelled from any value before *billed*); the meter set frozen at *issued*; a meter *skipped* or *can't read* only with a reason; *captured* only naming its reading; *billed* only by the run that billed it | its counts (meters read, skipped, estimated) |

  Which of these the database enforces and which the core does is for the rates stream's patch. **Migration cost:** additive for the guards and histories; meaning-changing for the second status (*replaced* and *under review* stop being stored), settled now while no reading is live.

- **Bluebonnet's April 2027 reads** (every scenario here but SCN-0201 (c), at Pecan Flat, and SCN-0205, at Gulf Plains): read Thu Apr 15 for Mar 16 – Apr 15, the run posting Fri Apr 16 (`cast.md` §6: read on the 15th, billed the next day). Bluebonnet approves clean reads automatically (the platform's default, **invented** as its choice) and keeps the redeployment policy "either" (the default, **invented** as its choice). Its high-read check: a read more than twice the customer's average of its last three months raises an exception on the reading (**invented**; the bill-level check of `bills.md` is a separate one on the bill).

---

## A reading's path

### SCN-0199 — A clean reading is approved, released and locked by its bill; the void releases it; the correction run locks it again

*Status:* draft (2026-12-29). **Built:** every move and refusal below. **Proposed:** the reading is inserted *pending review* and approved by the setting's step, never inserted approved (SCN-0201).
*Rule:* a reading reaches a bill only through review, approval and release, and a bill that uses it locks it; once locked it changes only by the void of that bill, which releases it for the correction run. Sources: CI-025, CI-031, CI-112 (v5.4.2-19, -20); the schema's description of "approve clean reads automatically".

**Given** Bluebonnet. BB-43 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**); last three months' average 7.0 Mcf. The Apr 15 read shows 7.6 Mcf used: no exception.

**When** (a) the reading is entered Apr 15; (b) the April run posts on Fri Apr 16 and issues BB-43's bill; (c) on Apr 19 an operator tries to set the locked reading back to *approved*, and separately to change its value; (d) on Tue Apr 20 the bill is voided (wrong rate class) and the correction run rebills it the same day; (e) instead of (d), an operator tries to set the locked reading to *void released* directly.

**Then**
- **(a)** Entered *pending review*; with no exception and the setting on, moved to **approved** the same day, its first validation stamped by the database. Released to billing when the run gathers it.
- **(b)** The run moves it **released to billing → locked**, naming the run and the bill, the lock time the database's. From then on its value, date, meter and method are frozen.
- **(c)** Both refused: a locked reading is terminal but for the void; a correction is a new reading that replaces it (`gas-cost-zones-and-reads.md` SCN-0139).
- **(d)** The void moves it **locked → void released**, clearing the bill that locked it and recording the bill it was released from. The correction run moves it **void released → released to billing → locked** again, naming its own run and the new bill. Its value never changed.
- **(e)** Refused: only the void of the bill that locked it may release it.

### SCN-0200 — A reading with an exception: held from billing until resolved; and an exception raised after it was approved

*Status:* draft (2026-12-29). **Built:** (a) – (c); in (d), the release refused. **Gap (today):** in (d) the reading stays *approved* with an open exception. **Proposed:** (d) returns it to *pending review*.
*Rule:* a reading with an open exception may not be approved, released or locked; the exception is resolved once, by a named person, with a disposition and a reason; an exception found after approval sends the reading back to review. Sources: CI-112 (v5.4.2-05 and later); Kyle 08-18, D-5 (a re-read supersedes); Bluebonnet's high-read check (common section, **invented**).

**Given** Bluebonnet. BB-44 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**); average 6.0 Mcf. The Apr 15 read is keyed as **15.2 Mcf** used, over twice the average: the high-read check raises an exception on it.

**When** (a) the reading is entered Apr 15 and the exception raised; an operator tries to mark it *reviewed clean*, then to approve it; (b) the operator marks it *reviewed with exception* and orders a re-read; (c) on Fri Apr 16 the re-read finds **6.8 Mcf** used: the first was misread; the operator resolves the exception as "manual read entered", naming the re-read; (d) instead, BB-45 (R-U, west of Main, read on the 15th, **invented**; average 6.5 Mcf) has a clean Apr 15 read of 6.9 Mcf, approved automatically; on Apr 15, before the run, the meter reader's note "meter glass cracked" raises a tamper exception on it.

**Then**
- **(a)** Both refused while the exception is open (*reviewed clean* with an open exception; *approved* with one).
- **(b)** Allowed: **reviewed with exception** needs the exception row, which exists.
- **(c)** The re-read is a new reading of the same meter, naming the one it replaces with the reason "re-read for high or low usage" (`gas-cost-zones-and-reads.md` SCN-0139; the pointer and reason are not yet built). The resolution names the re-read, a different reading of the same meter, and is frozen once made. The re-read is reviewed and approved and goes to the run; the misread one is not approved: it is moved to *excluded* (today no reason is asked; **proposed**: the exception's disposition carries the reading to *excluded* in the same transaction, SCN-0201) and is **replaced** (today a free label; **proposed**: read from the re-read's pointer). Both readings are kept.
- **(d)** **Today:** the exception is accepted and the reading stays **approved**; when the run tries to release it, the release is refused while the exception is open, and BB-45's bill waits. **Proposed:** raising the exception moves the reading back to **pending review** in the same transaction, so its status says what is true. In both, the run never bills it with the exception open, and it goes on only when the exception is resolved (here, a field order dispatched to the meter, naming that order).

### SCN-0201 — A reading excluded from billing, and a reading entered already approved

*Status:* draft (2026-12-29). **Built:** *excluded* reached from *pending review*, *reviewed*, or *approved*, and back to *pending review*; an insert as *locked* refused. **Gap (today):** (a) needs no reason; (c) is accepted whatever the setting. **Proposed:** (a) needs a reason; (c) refused, the core inserting *pending review* and approving by the setting's step.
*Rule:* a reading leaves billing only with a reason, and enters billing only through review (the utility's automatic approval being a recorded step of that review). Sources: CI-112; the schema's description of the setting; the go-live rule (Ryan 2026-11-25: a utility states its settings before go-live).

**Given** Bluebonnet. BB-46 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**). On Apr 15 the reader enters two readings for BB-46's meter a minute apart, the second a duplicate of the first.

**When** (a) an operator moves the duplicate to *excluded* without a reason; (b) later the operator moves it back to *pending review*; (c) instead, at Pecan Flat, whose "approve clean reads automatically" setting is **off** (**invented** as its choice for this case), a batch import from the handheld inserts PF-19's Nov 15 reading (residential, **invented**) directly as *approved*; (d) a history load before go-live inserts a reading already *locked*, and the application tries the same after go-live.

**Then**
- **(a)** **Today** allowed with no reason. **Proposed:** refused without a reason ("duplicate entry"); the duplicate is better **voided** (entered in error, before any run consumed it, with a reason: the proposed second status), which is final.
- **(b)** Allowed (built and proposed): an excluded reading may return to review.
- **(c)** **Today** accepted: nothing reads the setting, so a reading the utility asked to review by hand is billable at once. **Proposed:** refused; a reading is inserted *pending review*, and only the setting's step (on) or a person (off) approves it.
- **(d)** The history load's insert is accepted (only a load may insert a consumed reading); the application's is refused: a reading is born unconsumed.

### SCN-0202 — A billed reading's second status: replaced, voided and under review are free labels today

*Status:* draft (2026-12-29). **Built:** *disputed* (`disputes.md`); a billed reading's value frozen. **Gap (today):** (a) – (c) accepted. **Proposed:** (a) and (b) refused, (c) not a stored value.
*Rule:* a reading's second status says only what its records support: *replaced* by a reading naming it, *voided* only before billing and with a reason, *under review* while an exception is open. Sources: CI-030 PARTIAL; Kyle 08-18, D-5 and D-6; Ryan 2026-10-21 (a state a later event can undo is read).

**Given** BB-43's April reading, locked by its bill (SCN-0199 (b)), with no replacement, no exception and no dispute.

**When** an operator (a) sets its second status to *replaced*; (b) sets it to *voided*; (c) sets it to *under review*; (d) sets it to *disputed*.

**Then**
- **(a)** **Today** allowed: no reading names it, and none need. **Proposed:** not a value a person sets; it is read as replaced once a later reading names it, and here none does.
- **(b)** **Today** allowed, on a reading a bill still stands on. **Proposed:** refused: a reading consumed by a run is corrected by a replacement and a rebill (SCN-0199 (c)), never voided under its bill.
- **(c)** **Today** allowed, with no exception behind it. **Proposed:** not stored; read from an open exception, and here there is none.
- **(d)** Refused (built): *disputed* needs an open dispute naming the reading (`disputes.md` SCN-0172).

---

## A meter's path

### SCN-0203 — A meter taken out for testing and put back; a failed meter removed; a removed meter brought back

*Status:* draft (2026-12-29). **Built:** (a), (b), (d)'s refusal under "a new record". **Gap (today):** (c) opens no deployment; no move is recorded but by its deployment, and none of (b)'s second step. **Proposed:** (c) opens a new deployment; every status move recorded.
*Rule:* a meter is in service at a premise only through an open deployment, opened and closed with its moves into and out of service; every move of its status is recorded. Sources: CI-024, CI-027; the schema's description of the redeployment policy (reuse the record: the same meter row comes back into service); the deployment history guard (removal day and reason written once).

**Given** Bluebonnet (redeployment policy "either"). Meter M-5101 (**invented**) has been active at BB-43's house since its deployment no. 1 on Jun 1, 2024. Meter M-5102 (**invented**) is active at another house (BB-46's) since deployment no. 1 on Jun 1, 2024.

**When** (a) on Mon May 3, 2027 M-5101 is taken out for an accuracy test: *active* → *testing*, a spare set in its place (the spare's own installation is `gas-cost-zones-and-reads.md` SCN-0144's); (b) on Wed May 5 it fails the test: *testing* → *failed*, then *failed* → *removed*; (c) on Mon May 17 M-5102 is pulled at BB-46's request (*active* → *removed*) and then, the same day, put back in service at the same house by an operator setting it *active* again; (d) the same as (c) at a utility whose policy is "a new record" (**invented**).

**Then**
- **(a)** Deployment no. 1 closes May 3, with M-5101's last read value as its removal read and the reason **testing required**. No deployment is open while it is tested.
- **(b)** *testing* → *failed* → *removed*: both allowed, and neither touches a deployment (none is open). **Today** neither move is recorded anywhere: that it failed on May 5 survives only in the status. **Proposed:** each move recorded (who, when, why: "accuracy test failed").
- **(c)** *active* → *removed* closes deployment no. 1 (May 17, no reason recorded today: *removed* carries none; **proposed**, the person states one: "customer request" is a reason the deployment accepts). *removed* → *active* is **allowed today and opens no deployment**: M-5102 is active with no open deployment, so nothing places it at BB-46's house for the readings that follow. **Proposed:** it opens deployment no. 2 at the house, from May 17, as *testing* → *active* does.
- **(d)** Refused: under "a new record" a removed meter returns only as a new meter row, naming the one it replaces.

### SCN-0204 — A meter moved to another premise by editing it, and a removal with a stale read

*Status:* draft (2026-12-29). **Built:** none of the refusals proposed. **Gap (today):** (a) and (b) accepted. **Proposed:** (a) refused; (b) the removal names a removal reading taken that day, or one marked estimated with its reason.
*Rule:* a meter leaves a premise only by a removal with its read, and arrives only by an installation with its read; a reading taken after a move belongs to the new premise. Sources: CI-024, CI-027; AC-7; `gas-cost-zones-and-reads.md` SCN-0145 (d) (a move by editing, to be refused) and SCN-0150 (a destroyed meter with no removal reading).

**Given** Bluebonnet. Meter M-5103 (**invented**) is active at a house, deployment no. 1 open since Jun 1, 2024. Its last reading in the system is the Mar 15 read, 1,402.0; the Apr 15 read, 1,409.1, was taken but not yet keyed.

**When** (a) on Mon Apr 19 an operator moves M-5103 to another premise by changing its premise on the meter, leaving it *active*; (b) instead, on Apr 19 the meter is pulled (*active* → *removed*) with no removal reading entered.

**Then**
- **(a)** **Today** allowed: deployment no. 1 stays open at the first house, and readings taken after the edit are attributed to the second house by the meter's premise while its installation record says the first. **Proposed:** refused; a move is a removal at the first premise and an installation at the second, each with its read (SCN-0145).
- **(b)** **Today** deployment no. 1 closes Apr 19 with **1,402.0** as its removal read: the meter's stored last read value, which no guard keeps current, here a month stale, though 7.1 Mcf more passed through it by Apr 15 alone. The final period's usage would be understated. **Proposed:** the removal names a removal reading taken that day (or an estimate, marked so, with its reason, when none can be taken: SCN-0150); the Apr 15 read is keyed before it, in date order.

---

## A read cycle's path

### SCN-0205 — Gulf Plains' May read cycle: planned, issued, read, completed, billed; the moves nothing stops today

*Status:* draft (2026-12-29). **Built:** nothing on the cycle's statuses (deletion of a cycle refused). **Gap (today):** every move in (e) accepted. **Proposed:** each refused as the common section's table says.
*Rule:* a read cycle moves forward only, its meter set frozen when issued, each meter's outcome stated with its reading or its reason, and it is billed only by the run that bills it. Sources: the schema's description of the cycle (its order; the meter set locked at issue); CI-090 and 16 TAC §7.45 (an actual reading at least every six months where §7.45 binds, so a skip's reason is evidence); `cast.md` §3 (Gulf Plains reads on the 1st, bills on the 5th).

**Given** Gulf Plains. Its May 2027 cycle covers 3 meters (**invented**, a short route for the example): GP-24's, GP-25's and GP-26's (residential, unincorporated, **invented**). Read day Sat May 1; the run Wed May 5.

**When** (a) the cycle is drafted Apr 26 and issued Apr 30; (b) on May 1 GP-24's and GP-25's meters are read; GP-26's is behind a locked gate; (c) on Mon May 3 the route is marked reads complete; (d) the May 5 run bills the cycle; (e) instead, an operator (i) adds a fourth meter to the cycle on May 3, after issue; (ii) marks GP-26's meter *skipped* with no reason; (iii) marks GP-25's *captured* naming no reading; (iv) deletes GP-26's meter from the cycle; (v) moves the billed cycle back to *draft*; (vi) marks the cycle *billed* on May 3, before any run.

**Then**
- **(a)** *draft* → *issued*: the meter set is fixed (proposed; described today, not enforced).
- **(b)** *issued* → *reading*. GP-24's and GP-25's meters: *pending* → *captured*, each naming its reading, which then goes through review (SCN-0199). GP-26's: **can't read**, reason **locked gate**; its reading is the estimate's (`gas-cost-zones-and-reads.md` SCN-0142, which also says what Gulf Plains must do in the next month).
- **(c)** *reading* → **reads complete**: every meter in the set has an outcome.
- **(d)** **billed**, by the run that billed it, which names the cycle.
- **(e)** **Today** all six are accepted: no guard reads the cycle's or a meter's status. **Proposed:** (i) refused, the set fixed at issue (a meter added late is read in a cycle of its own); (ii) refused without a reason; (iii) refused without its reading; (iv) refused: a cycle's meters are never deleted (a mistake is marked *skipped* with the reason "other" and a note); (v) refused, forward only; (vi) refused, only the run sets *billed*.

---

## For the schema (board note to rates)

1. **A reading is inserted only as *pending review*** (a history load aside), and the utility's "approve clean reads automatically" is the core's recorded step: today a reading can be born *approved* or *released to billing*, whatever the setting (SCN-0201 (c)).
2. **A move to *excluded* needs a reason**; an exception resolved "excluded" carries its reading to *excluded* in the same transaction (SCN-0200 (c), 0201 (a)).
3. **An exception raised on an *approved* or *released* reading returns it to *pending review*** (SCN-0200 (d)); today only its next step is refused.
4. **The second status:** *replaced* is read from one replacement pointer (Kyle 08-18, D-6; the other two pointers go) and *under review* from an open exception, neither stored; *voided* only before a run consumed the reading, with a reason, final; a billed reading's second status is not freely editable (SCN-0202).
5. **A meter's status moves are recorded** (who, when, why), and *removed* → *active* under "reuse the record" opens a deployment (SCN-0203 (c)); a removal with no reason today records none.
6. **A meter changes premise only by a removal and an installation** (SCN-0204 (a); AC-7; SCN-0145 (d)); **a removal names its removal reading** or a marked estimate, not the meter's last read value (SCN-0204 (b)).
7. **A read cycle's statuses are guarded:** forward only, the meter set fixed at issue, a skip or can't-read with a reason, a capture naming its reading, the cycle's meters never deleted, *billed* only by its run (SCN-0205 (e)).

## Not yet written here (later)

A meter in *inactive* status (a summer shut-off leaves the meter in place: `account-lifecycle.md` SCN-0190 says what the account does; what the meter's status is, here); two meters active at one premise at once (nothing refuses it; whether a premise may have two is not stated); a meter active at a demolished premise (`account-lifecycle.md` SCN-0189); a reading on a meter's second register; a smart-meter (AMR, AMI) read failing and retried; a reading entered for a day after the meter's removal; a read cycle cancelled after some meters were read; a reading voided after it was approved but before release; the consecutive-estimate count when a reading is excluded or voided.
