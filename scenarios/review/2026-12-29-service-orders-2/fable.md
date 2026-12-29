# Review: service orders family, round 23 — Fable (2026-12-29)

Under review: `scenarios/service-orders.md` (SCN-0206 – 0213) at b0fce76, with `scenarios/cast.md` and the DECISION-LOG entry "2026-12-29 (scenarios, service orders)". Read-only; nothing in the repo was changed but this file.

**Verdict: not ready, narrowly.** 1 blocking, 6 should-fix, 8 nits. Round 22's findings are almost all fixed (section 1). What remains is new, and comes from the fixes themselves: the "one step" rule contradicts SCN-0207 (b) and the final-bill rule it cites; Bluebonnet's new after-hours setting contradicts `account-lifecycle.md` SCN-0182; and two new rules (ownership of a reading, the surcharge's deciding fact) rest on values the order does not hold.

---

## 1. Round 22's findings: fixed / partial / missing

### Fable (round 22)

| Finding | Status | Evidence (service-orders.md) |
|---|---|---|
| B1 "needs follow-up" read from an open child loses the need | **fixed** | l.24: the finding is stored; the child is entered in the same step; read as "a finding of more work, and no child completed"; a child is cancelled only with another in its place. SCN-0211 (b) now has an assertable Then (l.132), (d) is new (l.134); the shut-off brings a turn-off reading (l.25, l.133). Residue: S6, N6 below |
| S1 after-hours tied to the finish time | **fixed** | l.35: a utility setting, no platform default; Bluebonnet's marked invented; SCN-0207 (c) is the diverging case (l.70), (d) the Saturday (l.71). New issues: S1, S2 below |
| S2 relight billed nowhere | **fixed** | l.47 "no standing pilots, so there is no relight"; the relight fee is in l.35 |
| S3 the table collides with -26 on an executed disconnect | **fixed** | l.3, l.10 "The table below does not govern disconnect orders", l.11, item 1 |
| S4 no exit from *awaiting billing action* | **fixed** | l.21 supervisor completes without a consequence that cannot be brought; item 2. The wrong-premise scenario is deferred plainly (l.185) |
| S5 field times not fixed; whose clock | **fixed** | l.26, item 5, SCN-0207 (b) l.69 |
| S6 BB-49's account; the withdrawn applicant | **fixed** | l.87 cites `account-lifecycle.md`; l.89 states the holding, "provisionally $100.00", and defers the bill and deposit (l.185) |
| S7 exception's order cancelled afterwards | **fixed** | l.29, SCN-0212 (d) l.153, item 4; the Apr 19 reading is purpose *audit*, not billed (l.151). Residue: S4 below |
| S8 Gulf Plains' fees invented in part, not in cast | **fixed** | l.126; `cast.md` l.89 |
| S9 coverage | **fixed** | SCN-0213 (Pecan Flat), SCN-0207 (d), SCN-0212 (d) written; change-out, wrong premise, disconnect paths, a turn-on reading failing review deferred plainly (l.181 item 10, l.185) |
| N1 – N9 | **fixed** | l.7 "in plain words"; l.8 tamper, damage, complaint orders; l.9 and l.30 links inside one utility; l.10 the visit names its reading; l.31 why *on hold* is stored; l.16, l.19 the three moves; SCN-0210 recast and the transfer deferred (l.185); l.133 the restore passes *awaiting billing action*, type named; l.147 no repair on the re-read; l.36 keyed then waived; `cast.md` l.244; DECISION-LOG l.9 |

### Opus (round 22)

| Finding | Status | Evidence |
|---|---|---|
| B1 follow-up | **fixed** | as above |
| S1 table vs -26/-34 (completion, link direction) | **fixed** | l.10 |
| S2 after-hours time | **fixed** | l.35 |
| S3 waiving a tariff fee asserted | **fixed** | l.36 "Open (Kyle)"; l.69, l.89 conditional on it |
| S4 relight | **fixed** | l.47 |
| S5 order types unnamed; customer turn-off has no type | **fixed** | types named at l.44, l.60, l.89, l.133; item 10 |
| S6 transfer names one premise | **fixed** (deferred plainly) | l.185 |
| S7 resolved exception naming a dead order; is *open* live enough | **fixed** | l.29, SCN-0212 (a), (c), (d) |
| S8 "applied" undefined for a reading | **partial** | l.25 defines it ("applied once it is entered naming the order"), but the same bullet makes application and completion one step: B1 below |
| S9 reading link is the rates stream's | **fixed** | l.3, l.33, l.170 |
| S10 final bill carries both only if keyed by Jun 7 | **partial** | the sentence is there (l.69), but under the one-step rule it no longer follows: B1 below |
| S11 SCN-0208 (c)'s money, the turn-off's time | **fixed** | l.89 |
| S12 *in progress* → *cancelled*, *open* → *dispatched* | **fixed** | l.16, l.19 |
| N1 – N10 | **fixed** | l.9 "two single pointers", "(by id)"; l.8; l.10 "only once an executed field visit exists"; l.35 dates and tax; l.53, l.103 purposes; l.96 not a dispute; l.103 what Jun 9 can show; l.140 title; l.147; l.126 |

### Codex (round 22)

| Finding | Status | Evidence |
|---|---|---|
| 1 (blocking) exception resolved before dispatch | **fixed** | SCN-0212 (a) l.147, (c) l.152, item 8 |
| 2 "today only by cancelling" false | **fixed** | l.109, l.118 |
| 3 built disconnect path overstated | **fixed** | l.10 |
| 4 link direction does not establish ownership | **partial** | l.25, SCN-0206 (g): stated, but against a meter or customer the order need not name: S3 below |
| 5 finish time as a tariff rule | **fixed** | l.35 |
| 6 superseded child loses the parent | **fixed** | l.24, l.28 |
| 7 hold/release bypasses steps | **fixed** | l.20, SCN-0209 (e) |
| 8 partial application and retry | **fixed in SCN-0206 (f)**, but the rule chosen creates B1 below |
| 9, 10 nits | **fixed** | l.35 |

New built claims checked and true: a resolved exception is frozen (tu.sql l.17158 – 17162); a waiver needs a reason (`adhoc_charges_waive_reason_check`, l.45261); a reconnect order names customer and premise and no later guard reads the type (l.4520; no other use of `'reconnect'` in a function); the reading purposes *turn on*, *special request*, *audit*, *turn off* exist (l.3582); a leak check names only a premise (l.4522). Dates: Tue Mar 16, Mon May 17, Wed Jun 16, Sat Jun 5, 2027 are the weekdays stated; 4,512 − 4,431 = 81 Ccf = 8.1 Mcf.

---

## 2. Blocking

### B1. "Applying the consequences and completing the order are one step" contradicts SCN-0207 (b), the sentence before it, and the final-bill rule in `account-lifecycle.md` SCN-0182

*Where:* l.25 (last sentence), l.21, SCN-0206 (f) l.55, SCN-0207 (b) l.65 and l.69, item 2 (l.173).

The rule as written is all-or-nothing: SCN-0206 (f) says so ("the refused charge takes the reading with it and the order stays *awaiting billing action*"). Three things then stop agreeing:

1. **SCN-0207 (b).** The clerk "applies the final reading and the $50.00 charge only, and tries to complete"; completion is refused for the missing $25.00. Under one step, the refusal takes the final reading and the $50.00 with it: nothing is on the account. The Then does not say so, and the next sentence assumes the opposite.
2. **The final bill.** l.69: "The final bill carries both charges if the surcharge is keyed by Mon Jun 7; otherwise as SCN-0182 (b) – (c)". SCN-0182 (b) (`account-lifecycle.md` l.74) issues the final bill "without it" from the move-out reading, with the $50.00 already "keyed as pending" the evening of the work (l.68 there), while the order is still awaiting its billing action. That is: consequences entered one at a time before completion. Under one step, neither the reading nor the $50.00 exists until the $25.00 is right, so the final bill has no reading to issue from, and the deposit's refund (never held back, SCN-0182 (b)) waits on a surcharge.
3. **The same bullet.** l.25 also says "A reading is applied once it is entered naming the order; its review is its own". That is the one-at-a-time reading, two sentences before the all-or-nothing one.

It also bites where it hurts the customer: a turn-on reading opens the holding (`account-lifecycle.md` l.7) and a leak check's turn-off reading is the only stored record that the gas is off; both would wait for a clerk to get every charge right.

*Fix (bookkeeping, settled by rule):* the **completion** is the one step: it checks that every required consequence is present and names the order, stamps the time applied, and is refused if anything is missing. The consequences themselves are entered as they arise while the order is *awaiting billing action*, each naming it. Protection against a retry is "at most one consequence of each required kind per order" (a second $50.00 turn-on charge naming the same order is refused), not all-or-nothing. Then recast SCN-0206 (f) (the reading stands, the charge is retried, no duplicate), state in SCN-0207 (b) that the reading and the $50.00 are on the account while the order waits, and reword item 2.

---

## 3. Should-fix

### S1. Bluebonnet's new after-hours setting contradicts `account-lifecycle.md` SCN-0182, which this family cites as "the same surcharge"

*Where:* l.35 (the setting), l.61, l.69; `account-lifecycle.md` l.68, l.70, l.75; `cast.md` l.72.

The setting: the $25.00 is owed only "when the customer asks for a visit outside office hours; a visit the utility makes late on its own account carries none". SCN-0182: BB-32 "asks for the gas off that day" (Fri Feb 5), and "the field technician turns the gas off at 6:30 p.m., after office hours"; (c) bills the $25.00 on a post-closure bill. BB-32 asked for a day, not an evening, so under the setting no surcharge is owed and SCN-0182 (c) bills $25.00 that Bluebonnet's own stated policy says is not due. It is the same utility in both files, and it is SCN-0207 (c)'s $50.00 case exactly.

Also, the setting is recorded only in this family's common section. `cast.md` l.72 still says only "$50, plus $25 after hours", and the standing rule is that fees follow the tariff as recorded in the cast.

*Fix:* add the setting to `cast.md` §2 (marked invented), and either change SCN-0182's Given by one clause ("asks for the gas off that evening, after work") or note in both files that SCN-0182 is owed that edit. A cross-family edit: flag it on the board if `account-lifecycle.md` is not this session's to change.

### S2. The fact the surcharge now turns on (the time the customer asked for) is not a recorded, guarded value

*Where:* l.35, SCN-0207 l.60 ("every charge its recorded facts call for"), l.63, l.69 ("the surcharge turns on BB-48's request, not on the finish time, so the change would not remove it"), l.26, item 5.

Round 22's worry about the finish time has moved one field over. The built order holds the request as a date only (`requested_date date`, tu.sql l.4498; `scheduled_date date`, l.4499): "5:30 p.m." has nowhere to live. The proposal protects the dispatch, start and finish times (l.26) but says nothing of what the customer asked for. So the core cannot compute SCN-0207 (a) from the record, and the way round the refusal in (b) is now to re-key the request as "any time Jun 4".

*Fix:* a schema point: what the customer asked for (day, and time or "any time") is entered with the order and changed only by a recorded correction with a reason; and the utility's after-hours setting is itself a stated setting with a go-live check (it appears in no item of "For the schema"). Add the edit of the request to SCN-0207 (b).

### S3. "The reading's meter is the order's" and "the charge's customer is the order's" are undefined for orders that name no meter or no customer, including the family's own cases

*Where:* l.25, SCN-0206 l.44 and (g) l.56, SCN-0211 l.133, SCN-0213 l.166, item 3.

Built (l.8, tu.sql l.4520 – 4522): a turn-on (new connect) names customer and premise, not a meter; a leak check names only a premise; a re-read or meter test names only a meter. So:
- SCN-0206 (g) refuses "a reading of another meter", but the order (l.44: "names its customer and premise") has no meter to compare with.
- SCN-0211's turn-off reading names a leak check that has neither meter nor customer.
- SCN-0213's $5.00 fee and SCN-0210's test name orders that need name no customer, so "the charge's customer is the order's" has nothing to hold on to. l.25 allows for a missing premise or meter on the charge side ("where the order names them") but not a missing customer, and not a missing meter on the reading side.

*Fix:* say which: either an order that brings a reading must name its meter and one that brings a charge its customer (a proposed requirement, for the money stream), or the comparison falls back to the record (the reading's meter is one installed at the order's premise on that day; the charge's customer is the one holding the order's premise or meter then). SCN-0206's Given already names M-5105; one sentence saying the order names it would do for that scenario.

### S4. "The replacement takes the link over" cannot be done on a frozen resolution, and an order an exception names can never be closed without work

*Where:* l.28, l.29, SCN-0212 (d) l.153, item 6; SCN-0212's own "the resolution is frozen" (l.142).

Built: a resolved exception row cannot change at all (tu.sql l.17158 – 17162, "a disposition is never edited"). So the exception keeps naming the superseded order for ever; "takes the link over" can only mean "is found by following the replacement link from the order named". Say that, or the rates stream will read it as a request to unfreeze the row. The same wording at l.28 for the parent link is fine (a new order's own column).

And "not cancelled while the resolution names it" is, with the freeze, "never cancelled". The cases where the visit really cannot happen (the meter is removed, the premise is demolished, the customer's account closes before the visit) have only two exits: a replacement order, or *on hold* for ever. *Fix:* give the same exit the table gives *awaiting billing action*: a supervisor cancels with a reason, and the exception's question is raised anew (a new exception on the reading, or a recorded note that the bill went out unchecked).

### S5. SCN-0213 settles who pays Pecan Flat's $5.00 by "this stream's reading" of the tariff: a money rule nobody has settled

*Where:* l.158, l.165 – 166.

The tariff: "waived if the city's read was wrong". The scenario decides that "wrong" means shown wrong by the record, and that "a re-read that cannot show the old read wrong bears the fee". That puts the burden of proof, and the cost of the city's delay, on the customer: a re-read a month later can show only a May reading that was too high by more than a month's use. If May's true index was 4,480 (keyed 4,512, 32 Ccf too high), the Jun 16 dial at 4,560 proves nothing, and PF-20 pays $5.00 on a read that was wrong. The date PF-20 asked is not even given, so the scenario cannot say whose delay it was.

By the standing rules this is either the city's own policy (a setting it states before go-live: what counts as "wrong", and by when a re-read must be made) or a question for Kyle, with the customer-protecting result meanwhile. "This stream's reading" was used in SCN-0182 for a bookkeeping reading; here it decides where money ends up. *Fix:* mark (b)'s $5.00 provisional, put the question in the common section beside the open question on forgiving a fee, and give the date of the request.

A second thing nobody settled in the same scenario, smaller: whether a re-read that proves the city wrong uses up the year's free one. Not needed for (a) or (b) as written, but it is the next case a test will ask about; say it is open.

### S6. A follow-up that turns out not to be needed has no way to close

*Where:* l.24 ("A child is cancelled only when another child naming the same parent is entered in the same step"), SCN-0211 (d) l.134, item 7.

Right for the case written: the gas is off, and the restore must not vanish. But the rule covers every finding. GP-28 sells the house with the connector unrepaired, or its account closes; a re-read's finding "test the meter" (SCN-0210 (c)) and the meter is then changed out on another order. The child cannot be cancelled, cannot be completed without work, and the parent reads "needs follow-up" for ever; the only move left is *on hold* without end, which hides the very thing the rule was written to show. Round 22 (my B1) proposed "or a recorded reason why none is needed"; the author took the stricter half only.

*Fix:* a supervisor may close the need with a recorded reason (who, when, why), which is itself a once-only stored fact; "needs follow-up" then reads "a finding of more work, no child completed, and the need not closed". For a safety shut-off the reason should name what happened to the service (the account closed, the next occupant's turn-on order restores it). l.185 already lists "an order whose customer moves out before it is worked"; point it at this.

---

## 4. Nits

- **N1.** l.35: the setting's words, "owed when the customer asks for a visit outside office hours", charge a customer who asked for 5:30 p.m. and was visited at 3:00 p.m. Say "asks for, and gets".
- **N2.** l.20: *on hold* → *cancelled* or *superseded* carries no condition, while l.19 lets *in progress* be cancelled "only before any work was done" and not superseded at all. A hold that interrupted work on site is a way round both. l.27 and item 4 cover the cancel in general words; put the condition in the row.
- **N3.** SCN-0213 (a) l.165: the May bill was issued and its reading locked, so its correction is a void and rebill on a replacement reading (`meters-and-readings.md` SCN-0199's void path, `gas-cost-zones-and-reads.md` SCN-0139), not `bills.md` SCN-0196, which is a bill held before it goes out. And the Jun 16 dial shows only that May was at most 4,498, not what May was: say the replacement May reading is an estimate.
- **N4.** SCN-0213: Pecan Flat reads around the 15th (`cast.md` l.135), so the June cycle reading (about Tue Jun 15) comes the day before the re-read. In (a) it would already read below May's 4,512 and raise its own exception. Say the re-read is taken with, or is, the June reading, or move the date.
- **N5.** Item 9 (l.180) leaves the consequence link out of its list; l.30 has it. The hold's "status it interrupted" (l.20) must be stored for the release rule to be checked; say so in item 5.
- **N6.** SCN-0211 (b) l.132: the refusal turns on a fact ("the leak check shut the gas off") that the finding as defined at l.24 (more work: yes or no) does not hold. Say the finish record states whether service was shut off, so that "a leak check that shuts the gas off" (l.25) is read from the record.
- **N7.** SCN-0210 (c) l.119: the test order already exists (entered Jun 2), and is then to name the re-read as its parent, while l.24 has the follow-up "entered in the same step" as the finding. Say an existing open order may be named as the follow-up in that step.
- **N8.** A charge found after completion (SCN-0182 (c)'s surcharge, found two weeks later; a supervisor's "completed without" at l.21 that is later brought): *completed* is final, so say a consequence may still name a completed order, or the late charge has no order to name.

---

## 5. The brief's three checks, in short

1. *Round 22's findings:* all fixed or plainly deferred, except three left partial by the new one-step rule and the ownership rule (Opus S8 and S10, Codex 4).
2. *New and recast parts.* The finding and follow-up rules: coherent, missing only a way to close a need (S6, N6, N7). The hold-release rule: coherent and matches SCN-0209 (N2, N5). One-step consequences: contradicts SCN-0207 (b), l.25 itself and SCN-0182 (B1). Exception-order rules: right in intent, at odds with the frozen row in wording, no exit (S4). After-hours setting: a sound move, contradicts SCN-0182 and rests on a value not stored (S1, S2, N1). SCN-0210, 0211, 0212: no contradiction with tu.sql, -26 or -34 found; the table allows every move they make. SCN-0213: arithmetic and dates right; its fee rule is unsettled (S5, N3, N4).
3. *Money or law asserted without authority:* SCN-0213's reading of "the city's read was wrong" (S5). SCN-0182's $25.00 under Bluebonnet's new setting (S1). Everything else is marked invented, provisional, a utility setting, or open with Kyle; the §7.45(4)(D)(iv) quotation is exact.

**Verdict: not ready** — B1 and S1 – S3 are small edits, but each changes what a test would assert or what the board note tells the money stream.
