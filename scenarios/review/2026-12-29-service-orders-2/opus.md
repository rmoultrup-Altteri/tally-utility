# Round 23 review: service orders family (SCN-0206 – 0213), reviewer Opus

Under review: `scenarios/service-orders.md` at b0fce76 (186 lines), with `scenarios/cast.md` (the Gulf Plains field-work line, BB-45, BB-51 and PF-20 rows) and the DECISION-LOG entry "2026-12-29 (scenarios, service orders)". I checked it against the last definitions in `sql/tu.sql`, `gas-cost-zones-and-reads.md` SCN-0140, `meters-and-readings.md` SCN-0200, `disputes.md` and `account-lifecycle.md` SCN-0182. Read-only: this file is the only one written.

## 1. Round 22's findings

### Opus (round 22)

| Finding | State | Evidence |
|---|---|---|
| B1 "requires follow-up" read from an open child loses the need | **fixed** | l.24: the finding is stored at finish, its child entered in the same step, "needs follow-up" read as a finding and no child completed, a child cancelled only with another in its place. SCN-0211 (b) – (d) l.132 – 134; item 7 l.178. (One gap remains: S2 below.) |
| S1 the table against -26/-34 (completing a disconnect; link direction) | **fixed** | l.3, l.10 ("The table below does not govern disconnect orders: their moves and links stay -26's and -34's"), l.11, item 1 l.172. |
| S2 which time decides the after-hours surcharge | **fixed** | l.35: a utility setting with no platform default; Bluebonnet's (invented) is the customer's requested time. SCN-0207 (a), (c), (d). |
| S3 waiving a tariff fee settled | **fixed** | l.36 open for Kyle; bookkeeping (keyed, then waived with a reason) settled. |
| S4 relight not billed | **fixed** | l.47 "no standing pilots, so there is no relight"; the relight fee added at l.35. |
| S5 order types not named | **fixed** | new connect (l.44), final reading (l.60, l.89), re-read, meter test, leak check, restore as the nearest built type with the gap noted (l.133); item 10 l.181 lists the missing types. |
| S6 transfer names one premise and meter | **fixed** (deferred) | SCN-0210 recast; the transfer is in "Not yet written" with both shapes named (l.185). |
| S7 a resolved exception naming a dead order | **fixed** | l.29, SCN-0212 (d) l.153, item 4 l.175; "sent out" defined (l.152). |
| S8 "applied" undefined for a reading | **fixed** | l.25 "A reading is applied once it is entered naming the order; its review is its own … a reading that later replaces it names the order too." |
| S9 the reading link is rates' | **fixed** | l.3, l.33, heading l.170. |
| S10 SCN-0207 (b)'s "final bill carries both" | **partial** | The wording is in (l.69), but under the new one-step application it no longer holds: S1 below. |
| S11 SCN-0208 (c)'s money | **fixed** (deferred) | time stated (3:30 p.m.), the account side is `account-lifecycle.md`'s "(not yet written there)" (l.89, l.185). |
| S12 in progress → cancelled; open → dispatched | **fixed** | table l.16, l.19. |
| N1 – N10 | **fixed** | N1 l.9 "two single pointers"; N2 l.8; N3 l.10; N4 the lists are gone; N5 l.35 (dates, "untaxed (invented)"); N6 purposes named (l.53, l.103, l.151); N7 l.96, l.103; N8 SCN-0212's title; N9 the glass repair removed (l.151); N10 cast §3 line added, the turn-off reading now required (l.25, l.132). |

### Fable (round 22)

| Finding | State | Evidence |
|---|---|---|
| B1 follow-up | **fixed** | as Opus B1. Fable's "or a recorded reason why none is needed" was not taken: S2 below. |
| S1 finish-time surcharge | **fixed** | l.35, SCN-0207 (c) is the diverging case. |
| S2 relight | **fixed** | l.35, l.47. |
| S3 disconnect executed before dispatch | **fixed** | l.10: the table does not govern disconnects. |
| S4 no exit from *awaiting billing action* | **fixed** | l.21 supervisor completes without a consequence that cannot be brought, naming which and why; item 2 l.173; wrong premise in "Not yet written". |
| S5 field times | **fixed** | l.26 (local time, apart from the time keyed, corrected only with a reason); item 5. |
| S6 SCN-0208's account | **fixed** (deferred) | l.87 cites `account-lifecycle.md`; l.89 defers (c). |
| S7 exception order cancelled later | **fixed** | l.29, SCN-0212 (d). |
| S8 Gulf Plains' fees | **fixed** | `cast.md` §3 new line; l.126 marked invented. |
| S9 coverage | **fixed** | Pecan Flat's re-read added (SCN-0213, but see S4 below); Saturday (SCN-0207 (d)); change-out, wrong premise, a turn-on's reading failing review in "Not yet written" (l.185); the disconnect path is out of scope. |
| N1 – N9 | **fixed** | N1 l.7 "in plain words"; N2 l.8; N3 l.9, l.30, item 9 (whether a child must be at its parent's premise is still unsaid: nit N5); N4 l.10; N5 l.31; N6 table rows; N7 transfer deferred; N8 the restore passes *awaiting billing action* (l.133); N9 l.36, cast BB-45, DECISION-LOG entry present. |

### Codex (round 22)

| Finding | State | Evidence |
|---|---|---|
| 1 resolution before dispatch | **fixed** | SCN-0212 (a) dispatches at 7:30 a.m. then resolves; (c) refuses an order not sent out; item 8. |
| 2 "superseded cannot be set today" false | **fixed** | SCN-0210 l.109 "superseded can be set on any order as a bare label". |
| 3 the disconnect description overstated | **fixed** | l.10 now matches `enforce_disconnect_order` (tu.sql:57571 – 57642). One clause is still wrong: S3 below. |
| 4 the link does not establish ownership | **fixed** | l.25 ("The charge's customer is the order's … the reading's meter is the order's"), SCN-0206 (g). |
| 5 finish time asserted | **fixed** | l.35. |
| 6 superseded child loses the parent | **fixed** | l.24 "a superseded child's replacement names the same parent"; l.28. |
| 7 hold/release skips steps | **fixed** | l.20; SCN-0209 (e). (The "same visit" wording: nit N1.) |
| 8 partial application and retry | **fixed** | l.25 one step; SCN-0206 (f). |
| 9, 10 tax and date scope | **fixed** | l.35. |

## 2. Findings

### Blocking

None.

### Should-fix

**S1. With the consequences applied in one step, a missing charge holds back the final reading too. SCN-0207 (b) then says the final bill can go out without the charge, and that cannot happen.** Lines 25, 55, 69; item 2 (l.173).

- l.25: "Applying the consequences and completing the order are one step." SCN-0206 (f), l.55: "the refused charge takes the reading with it and the order stays *awaiting billing action*". So under the proposal no reading is entered until every charge is entered with it.
- SCN-0207 (b), l.69: completion is "refused until the $25.00 is keyed naming the order". By the one-step rule, the final reading 5:40 p.m. is then not entered either. The same line goes on: "The final bill carries both charges if the surcharge is keyed by Mon Jun 7; otherwise as `account-lifecycle.md` SCN-0182 (b) – (c)." SCN-0182 (b) issues the final bill without the late-found charge. Here there would be no final reading to bill from, so the final bill could not issue at all. The two rules contradict each other.
- The same wording problem shows on a smaller scale in SCN-0213 (b), l.166 ("$5.00, keyed naming the order, then completed") and SCN-0207 (b) ("keyed naming the order" before completing). Both describe two steps.

**Fix (pick one and state it):**
- (a) A reading is entered naming the order as soon as it exists. It goes through its own review, and its billing does not wait on the order. Only the order's *completion* waits until every consequence is there, and the charges are applied with the completion in one step. SCN-0206 (f) then becomes "the refused charge leaves the order *awaiting billing action*; the reading is already entered, once".
- (b) Keep one step for everything, and say in SCN-0207 (b) that the final bill waits on the order, which changes SCN-0182 (b)'s "next workday at most" and needs `account-lifecycle.md` to agree.

(a) fits SCN-0182 and the meters-and-readings review path. Either way, reword 0207 (b) and 0213 (b) to match.

**S2. A finding of more work has no way to end except by a completed child, and nothing ties the finding to the safety shut-off.** Lines 24, 25, 132, 134; item 7 (l.178).

1. **No way to end it.** l.24 lets a child be cancelled only when another child naming the same parent is entered in the same step. Suppose GP-28 never repairs the connector, sells the house and closes the account, or the meter is pulled. The restore order can then be neither worked nor cancelled. The leak check reads "needs follow-up" for ever, and the worklist fills with needs that ended long ago. Fable proposed in round 22 that a need can also end with "a recorded reason why none is needed", and that was not adopted.
   **Fix:** a child the finding needs may be cancelled without a replacement, with a supervisor's recorded reason that the need has ended (the account closed, the meter removed, the customer declined). "Needs follow-up" is then read as: a finding of more work, with no child completed and no recorded end of the need.
2. **The finding is not tied to the shut-off.** l.25 requires a leak check that shuts the gas off to bring its turn-off reading, but the finding itself is free. A clerk could record the turn-off reading with the finding "no more work". That is accepted, and the round-22 failure is back: the gas is off and nothing shows it is owed back.
   **Fix:** a safety turn-off reading on a leak check requires a finding of more work (the restore). Add it to item 7 and as a refusal in SCN-0211 (b).
3. **Several children.** Smaller: "no child of the order completed" (l.24) clears the need when *any* child completes. Where a finding needs two pieces of work, it should read "until every child the finding needs is completed or replaced".

**S3. Line 10 says a disconnect's "charges cite the collections decision". That is false in the built schema: only a late fee or penalty may cite one.** Line 10.

`enforce_adhoc_charge_decision` (tu.sql:57158, defined once), line 57175: `IF (NEW.charge_type IN ('late_fee', 'penalty')) <> (NEW.collections_decision_id IS NOT NULL) THEN RAISE … 'only a late fee or penalty cites a collections decision' [A1]`. The column comment (tu.sql:56947) says: "Required for a late fee or penalty …, absent otherwise". So a disconnect order's own charges (a disconnection or reconnection fee) are *refused* if they cite the decision.

The error came from my round-22 S1, which cited `adhoc_charges.collections_decision_id` as the disconnect's charge link. That was wrong.

**Fix:** drop the sentence, or say what is built: a disconnect's charges have no link to the order or the decision, and only a late fee cites a decision. If the disconnect's charges need a link, that belongs to the collections family, not this one.

**S4. SCN-0213 repeats a rule already written and already with Kyle (SCN-0140), cites neither, and settles its own reading of "the city's read was wrong".** Lines 155 – 166.

`gas-cost-zones-and-reads.md` SCN-0140 (l.249 – 265) is Pecan Flat's re-read fee: free once a calendar year, $5.00 after, waived when the city's read was wrong. It was sent to Kyle in batch 7 (K-20) on 2026-11-26, and its two by-rule settlements are recorded there. One of them is that a request that finds the city wrong does not use up the free one.

SCN-0213 restates the tariff without citing SCN-0140 or its open status. It then adds a further money rule as "this stream's reading": a re-read that cannot show the old read wrong bears the fee (l.166). That reading may well be right. It decides who pays $5.00, though, which is a money point, and its source family already has it with Kyle.

There is also a smaller inconsistency. SCN-0140 calls a customer's re-read reading "dispute recheck", while SCN-0209 (l.103) calls the same kind of reading "special request" and SCN-0213 names no purpose.

**Fix:**
- Cite SCN-0140 in SCN-0213's Rule and Sources.
- Mark the reading of "wrong" in (b) as provisional, to go to Kyle with K-20's follow-up (or as a by-rule settlement recorded beside SCN-0140's two).
- Use one purpose for a customer-requested re-read across 0140, 0209 and 0213.

### Nits

**N1. "The same visit" (l.20, l.105) has no record behind it outside disconnects.** A field visit can be recorded only for a disconnect order: `enforce_field_visit` [F1a], tu.sql:57674 ("field verification records visits to disconnect orders"). Say it plainly: "resumes *in progress* only on the day it was held, with no new dispatch in between".

**N2. *In progress* → *cancelled* "only before any work was done" (l.19) is a person's word, not a recorded fact.** Nothing is stored about work until the finish. Say the cancel records "turned away; no work done" as its reason, a person's attestation like the hold's. Also say that an order held from *in progress* and then cancelled or superseded (the table allows both from *on hold*, l.20) meets the same condition.

**N3. Bluebonnet's invented after-hours setting charges a request even if the work is done in office hours.** l.35: the surcharge "is owed when the customer asks for a visit outside office hours". If BB-48 asked for 5:30 p.m. and the technician came at 4:30 p.m., this charges $25.00 for an in-hours visit. The setting is invented by this stream, so the customer-protecting form fits better: "asked for, and worked, outside office hours". An (e) case in SCN-0207 would show it.

**N4. SCN-0213 (a)'s reading is lower than the billed one, on a meter with a rollover point.** `cast.md` l.157: Pecan Flat's four-dial Ccf meters roll over at 9,999. Under `gas-cost-zones-and-reads.md`'s rollover rule (l.309), a reading of 4,498 after 4,512 is first weighed as a rollover (about 9,986 Ccf of usage) and held by the high check. Say that the re-read's purpose keeps it off that path, or that the review clears it as "the earlier read was too high". Also, (a)'s "the clerk records 'city's read wrong'" (a judgement, l.157) and (b)'s "'wrong' is shown by the record" (l.166) describe different mechanisms. Pick one.

**N5. Whether a follow-up must be at its parent's premise is still unsaid** (Fable round 22, N3). l.30 and item 9 keep links inside one utility only.

**N6. "The reading's meter is the order's" (l.25) cannot hold for a change-out's installation reading.** That reading is on the new meter. Note that the change-out (deferred, l.185) will need its own rule. Also, a charge on a premise-only order (a seasonal turn-off, a leak check) has no order customer to match. Say whose customer it is: the premise's current holder.

## 3. New and recast parts checked, with no finding

- **The table** (l.13 – 22) against every scenario's moves: SCN-0206 (a) – (c), 0208 (a), 0209 (a) – (c), 0210 (a), 0211 (a), (c) and 0212 (a), (b) are all allowed. Every refusal (0206 (e), 0208 (b), 0209 (d), (e), 0210 (b), (c), 0211 (b), (d), 0212 (c), (d)) is refused by the table or the rules under it.
- **The hold-release rule** (l.20) holds against SCN-0209 (b) and (e), and closes Codex's scheduled → on hold → in progress path.
- **The exception-order rules** (l.29, item 8; SCN-0212). The built claim "names an order for the same meter, whatever its status or type" matches `enforce_read_validation_exception` (tu.sql:17179 – 17183), and the resolution is frozen (round 22). Dispatch at 7:30 a.m. before the resolution matches SCN-0200 (d)'s "dispatched".
- **The reading purposes** named (`turn_on`, `special_request`, `audit`, `turn_off`) exist: `meter_readings_reading_purpose_check`, tu.sql:3582.
- **SCN-0210**: the meter-test link to a meter-test order for the same meter is built (v5.4.2-12, tu.sql:22805 – 22813). The re-read and the test are on the same meter (M-5106), as the supersede rule (l.28) needs.
- **SCN-0211**: the §7.45(4)(D)(iv) quotation is exact (round 22). Gulf Plains is bound by it. The new `cast.md` §3 line backs "no charge".
- **SCN-0213's arithmetic and dates**:
  - 4,512 − 4,431 = 81 Ccf = 8.1 Mcf;
  - 4,560 − 4,512 = 48 Ccf over a month;
  - Tue Mar 16, Mon May 17 (the 15th a Saturday), Wed Jun 16, 2027 are the stated weekdays.
- **SCN-0207 (d)**: Sat Jun 5, 2027 is a Saturday.
- **The DECISION-LOG entry** (l.9 – 11) matches the file.
- **Money or law still asserted without authority**: only S4 (the reading of "wrong"), and S3's false built claim. The after-hours time, forgiving a fee, the relight and Gulf Plains' fees are now settings, open questions or marked invented. SCN-0208 (c)'s $100.00 is marked provisional.

## Verdict

**Ready** (no blocking finding), with S1 – S4 applied before the board note goes to money and rates. S1 and S2 change items 2 and 7 of the note. S3 corrects a built claim. S4 joins SCN-0213 to SCN-0140's open question with Kyle. None of them needs another full round; a check of the four edits is enough.

Counts: 0 blocking, 4 should-fix, 6 nits.
