# Review (Fable): "a bill's life", SCN-0193 – 0198, round 16 (confirmation)

Read-only review of `scenarios/bills.md` and `scenarios/cast.md` at commit ddde37d, against the three round-15 reports, `sql/tu.sql` (58,223 lines, last definitions), the earlier scenarios the brief names, the §7.45 text and Kyle's 11-03 and 11-05 answers. Line numbers for `bills.md` are the file's; `tu.sql:N` is the schema.

**Verdict: not ready, narrowly.** Round 15's findings are almost all fixed, and every figure, weekday and "built / today / core" claim in the new text checks out. Two things remain that a test would get wrong: the new "delinquent occasion" reading is said to be what Bluebonnet's deposit refund counts, which is not what Kyle ruled (finding 1); and after the $40.00 recovery the bill's readings contradict the readings table unless the payment is applied to the bill, which the scenario does not say (finding 2). Both are a sentence or two; neither needs a new round, only a check of the diff.

---

## Blocking

### 1. The readings table (line 36) and SCN-0194 (b) (line 95): Bluebonnet's deposit refund does not count "delinquent occasions"

Line 36 says the delinquent occasion "is what the deposit rules count (Bluebonnet's route (a); §7.45(5)(F)(ii))". Line 95 says BB-40's occasion is "counted by Bluebonnet's deposit-refund route (a)".

That is right for §7.45(5)(F)(ii) ("without having more than two occasions in which a bill was delinquent", `tac7-45.txt:422 – 426`). It is not what Bluebonnet's route (a) does:

- Route (a) has four conditions: no returned checks, no disconnect notice, no more than two **late penalties** in a rolling twelve months, and no bill past due (`cast.md:70`).
- Kyle ruled "no bill is past due" a condition read on the day, the counterpart of §7.45's "not delinquent in the payment of the current bills" (Kyle 11-03, answer 13; GBM `kyle-decisions-2026-11-03-scenario-batch-1.md:27`). `deposits.md` SCN-0007 applies it that way: "Had a bill been past due on Jan 5, 2027, no due record is written that day; the check runs again daily" (`deposits.md:26`).
- What route (a) counts over time is the penalty, and a reversed penalty never counts (Kyle 11-05, answer 5; `periods-and-aging.md:68`). That answer is about penalties; it is cited at line 36 for occasions.

So a test built from line 95 would count BB-40's April spell against the refund as an occasion. Under the rulings it counts as one late penalty (if it posted and stands), and the bill blocks the refund only on the days it is past due.

Fix: in line 36, say which rule reads which reading. §7.45(5)(F)(ii) (Gulf Plains) counts delinquent occasions. Bluebonnet's route (a) counts late penalties that stand, and reads "past due" on the decision day. In line 95, replace "counted by Bluebonnet's deposit-refund route (a)" with what happens there: the penalty posted Apr 1 is one of the two allowed, and no refund falls due while the bill is past due (Apr 1 – 4, and again from Apr 12).

---

## Should fix

### 2. SCN-0198 (b), line 164: after the recovery the readings table makes the bill $40.00 collectible, unless the $40.00 is applied to the bill

The table (line 31) defines collectible as the total, less the applications, less what is written off and not recovered. After the recovery:

- If the $40.00 payment is **not** applied to the bill (SCN-0026 (a) only nets a payment and a recovery on the ledger, `periods-and-aging.md:181`): $226.40 − $100.00 − $86.40 = **$40.00 collectible**. The bill would read part paid and past due, and the account would not "owe nothing collectible".
- If it **is** applied: $226.40 − $140.00 − $86.40 = **$0.00**, which is what line 164 asserts.

The scenario does not say which. Round 15 asked this (Fable 7, second bullet; Opus 6) and it is the one part of that finding left open. The application is possible today: the built position ignores the write-off, so $126.40 is still open on the bill's lines (`tu.sql:44575 – 44613`).

Fix: say the $40.00 is applied to the bill's lines the day it is received, and add to the table's "collectible" row that a recovery's payment is applied to the bill it recovers.

Same line, smaller: "the bill reads written off $126.40, recovered $40.00, and $86.40 remains written off" gives two figures for one reading. By line 35 the reading is the net: **written off $86.40**. And "the older of the two" write-offs: both are dated Sep 7; say "the write-off of the older debt (the bill, Mar 10, before the fee, Mar 31)".

### 3. The "collectible" row (line 31) leaves out a reversal filed beneath the charge

Round 15 (Fable 7, third bullet) asked what is left on SCN-0004's bill: a $10.00 courtesy reversal names the charge, so the charge has $55.83 left while the applications show $65.83 open. The new definition subtracts applications and write-offs only, so that bill still reads $65.83 collectible. Line 11 already groups the two ("a courtesy reversal, SCN-0004; a write-off that names it"). Fix: "less what is filed beneath its charge and not restored (a courtesy reversal, a write-off less its recoveries)".

### 4. SCN-0198 (a), line 163: the late fee is proposed for write-off on Sep 6, when by its own date it is 159 days old

Gulf Plains' threshold is 180 days "for any receivable ... counted from the bill's date" (`cast.md:89`). The built aging ages each entry from its own date (`periods-and-aging.md:123`, SCN-0024's status line). The fee posted Mar 31, so on its own date it reaches 180 days on Mon Sep 27, not Sep 6. A test of the proposal would propose the bill alone.

Fix: state the rule the scenario uses, as invented or settled by rule: a late fee is proposed for write-off with the bill it was assessed on. Or split (a): the bill on Sep 6 – 7, the fee on Sep 27, and the account closes then.

### 5. SCN-0198 (c), the question for Kyle (line 165): two of its three parts are already settled

The framing is now right: the figures are all in the question, the money differs between the answers, and the provisional handling protects the customer. But:

- Part (2), first half, "is the late fee re-assessed on the lower amount": Kyle answered it (11-05, answer 1, as SCN-0033 states its rule, `cancel-rebill.md:264`). Only "and is that written off too" is new, and it follows from part (1).
- Part (3), "is the amount placed with a collection agency corrected to match": the provisional rule already says no recovery is accepted beyond $111.40 and $5.57 and anything beyond is refunded. A utility cannot leave an agency collecting $15.00 it knows is not owed. That is settled by rule (fail toward protection; a refund is never held back), not a question.

Fix: ask Kyle part (1) only, with the fee as its consequence, and mark (3) "Settled by rule".

Also say what the core does provisionally in records, since line 165 and "For the schema" 6 (line 176) differ: line 165 says the amounts "stay written off"; line 176 says the core "does not void ... without recording the correction first". State one: for example, the bill is not voided until Kyle answers, the correction is recorded as an exception on it, and the core's limit on recoveries ($111.40, $5.57) is **Core** (the built cap stays $126.40, SCN-0026). Say also that GP-22's account stays closed meanwhile (`account-lifecycle.md`'s table reopens a closed account for a correction of its final bill).

### 6. SCN-0196 (d), line 131: the provisional rule changes two readings and says so for one

Until Kyle answers, the bill "is not past due" before the end of Mon Apr 5, though its printed due date is Mar 31. The readings table (line 34) defines past due by the due date, so a test needs the exception stated for each reading it touches. "Past due" is covered. "On time" and "delinquent occasion" are not: is a payment with a customer date of Apr 3 on time? By the same protection it should be. Add: "a payment counted by Apr 5 is on time, and the spell before it is no delinquent occasion".

---

## Nits

7. Line 11: "the void reverses the charge in full of it" does not parse; "whatever was applied" says it. Also, "the charge less what was already filed beneath it" is the net: a recovery beneath a write-off raises it again (after SCN-0198 (b), a void would reverse $226.40 − $126.40 + $40.00 = $140.00). One clause would cover it.
8. SCN-0197, line 139: "No money moves", but (d) voids BB-39's paid $79.89 bill: the void reverses the whole charge and the payment's application has to be moved to the rebill (SCN-0089). Say "(d) aside", or use an unpaid bill in the Given.
9. SCN-0198 (a), line 160: Mon Sep 6, 2027 is Labor Day. The reading is the core's own run, and the supervisor acts the next workday, so nothing breaks; say so, since Gulf Plains has no holiday calendar in the cast either (line 182 notes it only for Bluebonnet).
10. Line 13 and "For the schema" 6: "only a late fee's write-off must name its charge". What -26 enforces is narrower: a ledger row that names a late-fee charge must sit beneath that charge's posting (`tu.sql:57557`, the function's description). A write-off that names nothing at all is still accepted. I read the description, not every branch; worth one check by the money stream before the patch relies on it.
11. SCN-0196 (b), line 129: the re-read is taken Wed Mar 17 for a period ending Mar 15. Say that 13.1 Mcf is the corrected usage to Mar 15 (the Mar 15 reading re-keyed), not usage to Mar 17.
12. "For the schema" 7, line 177: "a $60.00 bill with a −$10.00 credit line, paid its $50.00 total": say "$60.00 of charges". No scenario here exercises the credit-line reading; the example is the only test material for it.
13. `cast.md:89`: "and its write-off threshold" sits inside the "final balance left unpaid" paragraph, where "its" reads as the final balance's. Give the threshold its own sentence ("Gulf Plains' write-off threshold, for any receivable, ...").
14. `cast.md:233 – 235`: BB-40, 41 and 42 cite bare SCN numbers; BB-39 and GP-22 cite `bills.md`. Use one form.
15. The "later" list (line 182) omits a deposit or connection bill issued before service starts (Opus 16, last bullet).

---

## Check 1: round 15's findings

All fixed except where a finding above is named. Lines are `bills.md`'s.

| Round-15 finding | Status | Where |
|---|---|---|
| The $1.00 pipeline safety fee missing (Fable 1, Codex 1) | fixed | 40, 66 – 67, 88 – 89, 91, 116, 129 |
| The void's "today" in SCN-0198 (c) (Fable 2, Opus 1, Codex 2) | fixed, with invented gross figures | 11, 158, 165 |
| A write-off need not name the bill (Fable 3, Opus 5) | fixed | 13, 155, 176; nit 10 |
| The account "stays in collections" (Fable 4, Opus 14, Codex 9) | fixed: the fee is written off, the account closes Sep 7 | 160, 163; see finding 4 |
| One reader of the labels (Fable 5, Opus 2, Codex 6) | fixed: three readers and the index | 13, 171 |
| History types, no *issued* (Fable 6, Opus 17, Codex 5) | fixed | 14, 38, 174 |
| Issue checks on every issued move (Codex 4) | fixed | 10, 12 |
| "Left" undefined (Fable 7, Opus 6, Codex 7) | partly: write-off, credit line and the two coordinates done; the recovery and the courtesy reversal not | findings 2, 3 |
| On time but posted late (Fable 8, Opus 7) | fixed: SCN-0193 (c) | 53, 71; but finding 1 |
| A bounce after the due date; returned check as a strike (Fable 9, Opus 8) | fixed by pointer to the open question in SCN-0084 | 36, 97 |
| Online payment's arrival (Fable 10, Opus 9, Codex 8) | fixed | 91 |
| Where the $40.00 goes (Fable 11, Opus 13) | fixed: two entries, both debts written off | 164; finding 2 |
| The SCN-0198 (c) question and its provisional (Fable 12, Opus 11, Codex 10) | mostly | finding 5 |
| "The run posts without it"; held bill and its run (Fable 13, Opus 3, 4, Codex 3) | fixed, marked Core | 105, 115, 120, 128 |
| The SCN-0196 (d) question (Fable 14, Opus 10) | fixed | 121, 131, 175; finding 6 |
| Table incoherences (Fable 15, Opus 12, Codex 11) | fixed | 7, 19 – 25, 38, 173, 178 |
| SCN-0195: no bill worked; the leak sentence (Fable 16) | fixed; $119.10 | 116, 182 |
| High-usage threshold (Opus 15) | fixed: more than twice the three-month average, invented | 40, 108, 123; `cast.md:151` |
| Nits (dates, supervisor, Good Friday, period, cast row, "the void's role", "K-22", clock) | all fixed | 51, 78, 91, 142, 158; `cast.md:230` |

Departures from a reviewer's fix, all sound:

- Opus 7 proposed redefining "past due" to ignore a late-arriving on-time payment. The author kept "past due" by arrival and added a separate "delinquent occasion". That agrees with SCN-0102 and SCN-0034, where the penalty posts in the gap and is then reversed.
- Opus 11 wanted the database to refuse the void of a written-off bill until Kyle answers. The author made it the core's conduct (line 176). Sound: a database rule that exists only until an answer arrives is not a permanent design.
- Fable 4 offered two ways out; the author wrote the fee off. Sound, but see finding 4.

## Check 2: new figures, weekdays and claims

**Figures, all recomputed.** 7.4 Mcf: base $77.92, taxes $0.78 and $0.19, fee $1.00, **$79.89**. 10.0 Mcf: base $100.80, $1.01 and $0.25, **$103.06**; $53.06 after $50.00; $50.00 after the bounce. 11.8 Mcf: $34.93, $63.13, $5.78, base $116.64, $1.17 and $0.29, **$119.10**. 13.1 Mcf: $38.78, $70.09, $6.42, base $128.09, $1.28 and $0.32, **$130.69**. Gulf Plains: $226.40 − $100.00 = $126.40; 5% = $6.32; 2.0 × $7.50 = $15.00; $211.40; $111.40; 5% = 5.5700, $5.57; $86.40. The void: $226.40 − $126.40 = $100.00; the ledger then nets to $111.40 owed. Had the write-off named nothing: $15.00 in credit. Thresholds: 2 × 8.0 = 16.0; 11.8 and 13.1 under, 31.0 over.

**Weekdays and counts, all right.** Mar 10 Wed, 15 Mon, 16 Tue, 17 Wed, 18 Thu, 19 Fri, 25 Thu, 29 Mon, 30 Tue, 31 Wed; Apr 1 Thu, 2 Fri, 3 Sat, 5 Mon, 12 Mon; May 29 Sat; Sep 6 Mon, 7 Tue; Oct 12 Tue; Nov 16 Tue. Mar 16 + 15 = Mar 31; Mar 17 + 15 = Apr 1; Mar 18 + 15 = Apr 2; Mar 19 + 15 = Sat Apr 3, moved to Mon Apr 5; Mar 10 + 20 = Mar 30; Mar 30 + 60 = May 29; Mar 10 + 180 = Sep 6 (counted as SCN-0052 counts). No date falls on Good Friday (Mar 26). Sep 6 is Labor Day (nit 9).

**Claims verified in `tu.sql`.**

| Claim | Verdict | Evidence |
|---|---|---|
| The void reverses the charge less the net of the entries filed beneath it by the reversal link | right | `tu.sql:43537 – 43553`, `42957 – 42968` |
| An application is never beneath the charge: only a void's reversal, a returned payment, a recovery, an adjustment or a write-off may name an entry | right | `tu.sql:42895 – 42897` |
| A voided bill keeps its applications until the core moves them | right | `tu.sql:44615` |
| The void acts on pending, sent, overdue, partial, paid, held; not on a draft or *write off*; its note reads *paid* and *partial* | right | `tu.sql:43476`, `43496` |
| A never-issued bill voids with no ledger entry | right | `tu.sql:43519 – 43528` |
| A hold needs a reason; a hold with no person is allowed; leaving clears reason, person and time | right | `tu.sql:182 – 198` |
| The pre-delivery check: entering pending from draft or held, sent from anything; an error, not a skip | right | `tu.sql:17633 – 17649` |
| The issue checks run only on the first move into an issued status, not on issued-to-issued moves or a void | right, all five | `tu.sql:16594 – 16604`, `19541 – 19548`, `21041 – 21050`, `39675 – 39682`, `45309 – 45316`; deferred to commit (`16642`, `39715`) |
| The first-issue day is stamped once from the database's clock | right | `tu.sql:20629 – 20634` |
| Three readers of the labels, and the due-date index keys on *overdue* | right; no fourth (the old deposit function is dropped, `36603`) | `tu.sql:43476`, `43496`, `17522 – 17523`, `6943` |
| A blocking exception may be raised on a pending bill; resolving one on a voided bill is allowed | right | `tu.sql:17522 – 17527`, `17538 – 17558` |
| History types: sent, held, released from hold; none for issued; only voids, exceptions and a deep chain are written | right | `tu.sql:17591 – 17594`, `12070 – 12091` |
| Issued statuses unordered; no move back to draft or held; void final; only a draft is deleted | right | `tu.sql:38582 – 38645` |
| The day sent is not frozen | right: not in the frozen set | `tu.sql:38647 – 38682` |
| Only a recovery may name a write-off | right | `tu.sql:43148` |
| The position counts open amounts on positive lines only, and knows no write-off | right | `tu.sql:44575 – 44613` |
| The collections stage's *written off* step needs no act behind it | right | `tu.sql:56972`, `56999` |

## Check 3: the readings

| Reading | Assertable from the text? |
|---|---|
| Collectible, with a write-off | yes before a recovery (SCN-0198 (a)); not after one (finding 2); not with a courtesy reversal (finding 3) |
| Collectible, with a credit line | yes, from the total (line 31); no worked leg (nit 12) |
| Paid in full, on time | yes: SCN-0193 (b), (c); a credit or deposit counts the day applied |
| Part paid, past due | yes: SCN-0194 (a) – (d), with both coordinates |
| Written off | yes, as the net (the wording in line 164 aside) |
| Delinquent occasion | yes as defined; wrongly attributed (finding 1) |

Against the earlier scenarios: no conflict with SCN-0024 (age kept), 0026 (recovery names the write-off, capped), 0033 (re-assessment on the lower amount), 0034 and 0102 (on time by the customer's date; a penalty in the gap reversed), 0052 (how the 180 days are counted), 0084 (the bill reopens at its own age; the bounce-after-due question left open there), 0089 (applications stay on the voided bill), 0098 (the customer date's method), 0183 (a recovery posts to a closed account). The one conflict is with SCN-0007 and Kyle's answer 13 (finding 1).

## Check 4: the two questions for Kyle

- **SCN-0196 (d)** (does the 15 days count from posting or sending): law and money, answerable alone, the ruling that does not settle it is named, and the provisional handling protects the customer. One addition (finding 6).
- **SCN-0198 (c)**: part (1) is truly Kyle's and is answerable alone. Parts (2) and (3) are largely settled already (finding 5).
- Nothing marked "settled by rule" is really Kyle's. The order of a recovery between the bill and its fee (oldest first, line 164) is a standing rule.

## Check 5: plain language

No table or column names and no shorthand codes in the scenario text. Status values appear only as the words a clerk would see.
