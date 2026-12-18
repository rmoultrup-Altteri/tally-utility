# Review: "a bill's life" (SCN-0193 – 0198), round 16 (confirmation) — Opus

Read-only. Checked `scenarios/bills.md` and `scenarios/cast.md` at ddde37d against the three round-15 reports, `sql/tu.sql` (58,223 lines; the last definition of each function used), the §7.45 text, Kyle's answers of 11-03 and 11-05 (GBM), and the earlier scenarios the brief names. Line numbers are `bills.md`'s unless another file is named.

**Verdict: not ready, but close.** Every round-15 finding is fixed or soundly departed from, except two parts of the readings, which are only partly fixed. All the figures and weekdays are right. All the new "built" and "today" claims hold in `tu.sql`. The remaining problems:

- **One blocking finding:** the late fee's write-off is "proposed" on a day when, by the setting the scenario states, the fee is not yet old enough to be proposed.
- **Seven should-fix findings**, most of them about the readings table:
  - the $40.00 recovery makes the bill read $40.00 collectible unless the payment is applied to it;
  - a courtesy reversal against the charge is not subtracted from "collectible";
  - Bluebonnet's refund route does not count delinquent occasions;
  - half of one Kyle question is already ruled;
  - and three smaller points.

---

## 1. Round-15 findings: disposition

| Round-15 finding | Now | Where |
|---|---|---|
| March pipeline safety fee missing (Fable 1, Codex 1) | **Fixed.** $79.89, $103.06, $130.69; SCN-0195 worked at $119.10 | 40, 67, 89, 116, 129 |
| The void's "today" in SCN-0198 (c) (Opus 1, Fable 2, Codex 2) | **Fixed.** It reverses the charge less the write-off filed beneath it ($100.00). Applications are never beneath the charge. Gross figures are invented and stated ($226.40 bill, $100.00 deposit). The no-link variant is worked too ($15.00 credit) | 11, 158, 165 |
| "The one function that reads the labels" (Opus 2, Fable 5, Codex 6) | **Fixed.** Three readers, plus the due-date index; the "had a payment" note is described as unbacked, not as always false | 13, 171 |
| "The run posts without it" / "a held bill does not post with its run" labelled built (Opus 3–4, Fable 13, Codex 3) | **Fixed.** Both are now **Core**. The database's refusal is an error, not a skip | 10, 105, 115, 120, 128 |
| A write-off need not name the bill (Opus 5, Fable 3) | **Fixed** | 13, 155, For the schema 6 |
| The readings overlap with a write-off (Opus 6, Fable 7, Codex 7) | **Partly fixed.** "Collectible" is defined net of what is written off, and a written-off amount is not past due. Two gaps remain: the recovery case (finding 2 below) and a courtesy reversal (finding 3) | 31, 35 |
| A payment on time by its customer date but posted late (Opus 7, Fable 8) | **Fixed.** The postmark is Mar 31 and the check is posted Mon Apr 5. The bill reads past due Apr 1 – 4, then paid in full, on time, and the spell is not a delinquent occasion. This departs from the suggested Apr 2; the departure is sound (it gives a longer spell, same logic) | 71, 36 |
| A bounce after the due date; the returned-check condition (Opus 8, Fable 9) | **Fixed.** The "delinquent occasion" reading is added; the bounce case points to the open question in SCN-0084; the returned-check strike is in SCN-0194's Rule and (d) | 36, 76, 97 |
| An online payment and when it settled (Opus 9, Fable 10) | **Fixed.** A card payment, settled that day | 91 |
| The SCN-0196 (d) question narrowed; Ryan's 10-14 ruling distinguished; the vendor case; the first sending not frozen (Opus 10, Fable 14) | **Fixed** | 131, For the schema 5 |
| SCN-0198 (c): the question, the late fee, a protective provisional (Opus 11, Fable 12, Codex 10) | **Fixed in substance.** The question is narrowed to where the money ends up, $5.57 is given, and recoveries are capped at the corrected amounts. Findings 5 and 6 below cover what is left | 165, For the schema 6 |
| The collections stage's own *written off* (Opus 12, Fable 15) | **Fixed** | 13, 163, For the schema 8 |
| The $40.00 as two entries; where it goes (Opus 13, Fable 11) | **Fixed.** The fork is removed by writing the late fee off | 164 |
| "Stays in collections" (Opus 14, Fable 4, Codex 9) | **Fixed.** The account closes Sep 7 | 163 |
| No high-usage threshold (Opus 15) | **Fixed.** Invented as more than twice the three-month average (`cast.md` §6); 11.8 and 13.1 pass, 31.0 does not | 40, 108, 123 |
| The recorded instant; a credit memo; disputes; payment plans (Opus 16, Fable 7, Codex 8) | **Fixed.** Both coordinates are defined ("as of D"); a credit memo stays pending; the rest are listed as later. A deposit (prebill) bill is not listed (nit) | 21, 27, 182 |
| History types; *issued*; the chain-depth record; the hold reason lost (Opus 17, Fable 6, Codex 5) | **Fixed** (one nit below) | 14, 38, 116 |
| A pending bill with a blocking exception set to a label (Opus 18) | **Fixed** | 120 |
| Good Friday; no holiday calendar (Opus 19, Fable 19) | **Fixed.** The counter payment is now Thu Mar 25; the missing calendar is listed as a gap | 91, 182 |
| Bluebonnet's "unpaid on the due date" wording (Opus 20) | **Fixed.** Delinquent from the day after, fail toward protection | 34 |
| "K-22" shorthand (Opus 21) | **Fixed.** Removed | — |
| The 180-day threshold applies to any receivable (Opus 22) | **Fixed** | `cast.md` §3 |
| The first-issue day comes from the database clock (Opus 23) | **Fixed** | 51 |
| held → draft; a history-load row; "void aside"; the bill's own write-off reason and approver (Fable 15, Codex 11) | **Fixed** | 7, 25, 38, For the schema 1 |
| SCN-0195: the bill worked; the leak sentence; a hold across a month end (Fable 16) | **Fixed.** The bill is worked, the leak sentence is gone, and the month-end hold is listed as later | 116, 182 |
| Mar 10 vs Mar 11; the supervisor marked invented; the billing period; GP-22's row; "the void's role" (Fable 17–22) | **Fixed.** Mar 10 matches `account-lifecycle.md:232` | 51, 142, 158; `cast.md` GP-22 |
| The issue checks run only on the first issue (Codex 4) | **Fixed** | 10, 12 |
| Failed delivery, consolidated bills and a correction's split due date to be written now (Codex 11) | **Departed:** kept as "later". This is sound: none of them changes the stored table, only the readings (which sending starts the count, and a second due date on a correction). The failed-delivery case is already tied to the SCN-0196 (d) question | 182 |

---

## 2. New text: figures, weekdays and claims about what is built

**Figures (all correct).** Each line is worked to four decimals and rounded half-up.

| Bill | Line items | Taxes (1%, 0.25%) | Fee | Total |
|---|---|---|---|---|
| BB-39 | 12.80 + 21.90 + 39.59 + 3.63 = 77.92 | 0.78, 0.19 | 1.00 | **79.89** |
| BB-40 | 12.80 + 29.60 + 53.50 + 4.90 = 100.80 | 1.01, 0.25 | 1.00 | **103.06** |
| BB-41 | 12.80 + 34.93 (34.9280) + 63.13 + 5.78 (5.7820) = 116.64 | 1.17 (1.1664), 0.29 (0.2916) | 1.00 | **119.10** |
| BB-42 | 12.80 + 38.78 (38.7760) + 70.09 (70.0850, half-up) + 6.42 (6.4190) = 128.09 | 1.28, 0.32 (0.320225) | 1.00 | **130.69** |

- BB-40: 103.06 − 50.00 = 53.06. After the bounce, $50.00 is collectible.
- Gulf Plains:
  - 5% × 126.40 = **6.32**.
  - 2.0 × (4.10 + 3.40) = **15.00**.
  - 226.40 − 15.00 = 211.40, and 211.40 − 100.00 = **111.40**.
  - 5% × 111.40 = **5.57**.
  - 126.40 − 40.00 = **86.40**.
- The void today:
  - With the write-off filed beneath the charge: 226.40 − 126.40 = **100.00** reversed. The ledger then reads 226.40 − 100 − 126.40 − 100 + 211.40 = **111.40** owed.
  - With the write-off naming nothing: −226.40 reversed, which leaves a **$15.00** credit.

**Weekdays and day counts (all correct; Jan 1, 2027 is a Friday).**

- March: Mar 10 Wed; Mar 15 Mon; Mar 16 Tue; Mar 17 Wed; Mar 18 Thu; Mar 19 Fri; Mar 25 Thu (not Good Friday); Mar 29 Mon; Mar 30 Tue; Mar 31 Wed.
- April: Apr 1 Thu; Apr 2 Fri; Apr 5 Mon; Apr 12 Mon.
- Bluebonnet's 15-day due dates:
  - Mar 16 + 15 = Wed Mar 31.
  - Mar 17 + 15 = Thu Apr 1.
  - Mar 18 + 15 = Fri Apr 2.
  - Mar 19 + 15 = Sat Apr 3, which moves to Mon Apr 5.
- Gulf Plains:
  - Due date: Mar 10 + 20 = Tue Mar 30. The penalty posts the next day, Wed Mar 31.
  - Sent to collections: Mar 30 + 60 = Sat May 29.
  - Write-off age: Mar 10 + 180 = Mon Sep 6 (Labor Day). This matches SCN-0052's count, where Sep 15 + 120 = Jan 13 is the day the age is reached.
  - Later dates: Sep 7 Tue; Oct 12 Tue; Nov 16 Tue.
- The high-usage threshold: 2 × 8.0 = 16.0.

Reading the receivables on Labor Day is a batch job, and the approval falls on the next workday, so the holiday does no harm.

**"Built", "today" and "core" claims, checked in tu.sql**

| Claim | Holds? | Evidence |
|---|---|---|
| The void reverses the charge less what is filed beneath it by the reversal link; applications never are | Yes | `void_invoice` 43537–43541 reverses −`ledger_entry_remaining`, which is the entry plus its whole tree by the reversal link (42957–42969). Only void reversals, returned payments, recoveries, adjustments and write-offs may name an entry (42895–42897). Applications are a separate table |
| A held bill voids with nothing posted; a draft and a hand-set *write off* cannot be voided | Yes | 43476 (the statuses it accepts); 43519 (the first-issue stamp is empty, so no ledger row) |
| The applications stay on the voided bill until the core moves them | Yes | the position's comment, 44615 |
| A system hold with no person is allowed; a hold needs a reason; release clears the reason, who held it and when | Yes | 180–198; the only definition; trigger 8518 |
| The issue checks run only when a bill first becomes issued | Yes | each returns early when the old status is already issued, or when the move is to void: 16597, 19544, 21044, 39678, 45312–45317. The first-issue stamp is write-once and skips held → void (20620–20634). The line arithmetic and line-class checks run at commit (constraint triggers 39715, 45337) |
| The pre-delivery check guards entering *pending* from draft or held and entering *sent* from anything; it is an error, not a skip | Yes | 17633–17649 (it also guards the two delivery stamps) |
| Three readers of the labels, plus the due-date index | Yes, and complete | void's list 43476; "had a payment" 43496; exception guard 17523; index 6943. No other live code reads *paid*, *partial* or *overdue* on bills: the deposit-refund function that did (18298) was dropped at 36603 |
| The history's types; it records a void, exceptions and a chain deeper than three; there is no *issued* type | Yes | 17591–17594; the inserts are the void (43688), the exceptions (17602–17608) and the chain depth (12082, more than 3). See nit N1 |
| held → draft allowed today; no move from issued back to draft or held | Yes | 38621 (held is not issued, so it is fully editable); 38641 |
| Only a late fee's write-off must name its charge | Yes, roughly | -26's guard ties a ledger row that names a late-fee charge into that charge's posting tree; a general write-off naming nothing is not refused (42880) |
| The position counts open amounts only on positive lines | Yes | 44585 `greatest(l.amount, 0) - applied` |

---

## 3. Findings

### Blocking

**B1. SCN-0198 Given (158) and (a) (163): the core proposes the late fee's write-off on Sep 6, but the fee is only 159 days old that day.**

- **Evidence:**
  - The setting the scenario states (158; `cast.md` §3) proposes a write-off "when a receivable is 180 days old, counted from the bill's date (as SCN-0052)".
  - The late fee is a charge of its own, posted Wed Mar 31 (158; -26). Aging counts each entry from its own date (-22; `periods-and-aging.md` SCN-0024's status line).
  - So on Mon Sep 6 the fee is 159 days old. It reaches 180 days on **Mon Sep 27, 2027**.
  - SCN-0052 (b) says nothing is proposed below the threshold.
- **Why it matters:** the account's closing on Sep 7, and the "older of the two" in (b), both rest on the fee being written off on Sep 7.
- **Fix, one of:**
  - (i) The supervisor also writes the fee off by hand on Sep 7. An operator may write off at any age (SCN-0052 (e)). Say so, and drop "proposes … the late fee's $6.32".
  - (ii) The fee's write-off is proposed Mon Sep 27 and approved Tue Sep 28, and the account closes then. The recovery in (b), dated Nov 16, is unaffected.
  - (iii) State an invented Gulf Plains setting that writes a final account off whole when its oldest receivable reaches the age.
  - Option (i) is the smallest change.

### Should-fix

**S1. SCN-0198 (b) (164): with "collectible" as now defined, the $40.00 recovery makes the bill read $40.00 collectible and past due, unless the $40.00 payment is applied to the bill.**

- **Evidence:**
  - "Collectible" is the bill's total, less the applications to it, less what is written off and not recovered (31).
  - After (b): 226.40 − 100.00 (the deposit) − (126.40 − 40.00) = **$40.00**.
  - The same figure comes from the charge's own ledger tree: 226.40 − 126.40 + 40.00 = 140.00 left, less the $100.00 applied.
  - SCN-0026 (a), which (b) follows, nets the payment against the recovery on the ledger and does not say the payment is applied to the bill.
  - The scenario asserts "it owes nothing collectible".
- **Fix:** add "the $40.00 payment is applied to the final bill's lines". Collectible is then $0.00, the bill reads written off $86.40, and it reads neither paid in full nor part paid. Add the same sentence to the "written off" row of the readings table, so that every recovery is paired with an application.

**S2. Readings table, "collectible" (31): a courtesy reversal or adjustment filed beneath the charge is not subtracted.**

- **Evidence:** SCN-0004 (`cancel-rebill.md:78`). From Nov 18 to Nov 20 the reference bill carries a −$10.00 courtesy reversal naming its charge. The customer owes $55.83, but by line 31 the bill reads $65.83 collectible, and past due after Dec 1 if unpaid. Fable raised this in round 15 (finding 7, third bullet); it was not addressed.
- **Fix:** define collectible as what is left of the bill's charge on the ledger as of D (the charge, plus everything filed beneath it by the reversal link: courtesy reversals, write-offs and their recoveries), less the applications to the bill as of D. This is the quantity the void already reads (live, 42957). It subsumes "less what is written off and not recovered", and with S1 it gives $0.00 in SCN-0198 (b). The credit-line reading (For the schema 7) still applies to the bill's total.

**S3. Readings table, "delinquent occasion" (36), and SCN-0194 (b) (95): Bluebonnet's refund route (a) does not count delinquent occasions.**

- **Evidence:**
  - Route (a) is: after 12 months with no returned checks, no disconnect notice, no more than two late penalties in a rolling 12 months, and no bill past due (`cast.md:70`).
  - Kyle 11-03 answer 13 reads "no bill is past due" as §7.45(5)(F)(ii)'s "not delinquent in the payment of the current bills". That is a state at the refund decision, not a count.
  - Only §7.45(5)(F)(ii) counts "more than two occasions in which a bill was delinquent" (`tac7-45.txt:426–430`). That binds Gulf Plains, not Bluebonnet.
  - §7.45(5)(B)(i) counts something else again: "paid after becoming delinquent" (`tac7-45.txt:343–346`).
- **Fix:**
  - Line 36: say "what §7.45(5)(F)(ii) counts where it binds (and §7.45(5)(B)(i)'s 'paid after becoming delinquent')". For Bluebonnet, say what feeds route (a): its late penalties (a reversed one never counts, Kyle 11-05 answer 5) and whether a bill is past due on the decision date.
  - SCN-0194 (b): replace "counted by Bluebonnet's deposit-refund route (a)" with "a late penalty under the collections family, which route (a) counts; and route (a) is closed while the bill is past due".

**S4. Line 36 cites SCN-0034 and Kyle 11-05 answer 5 for "a past-due spell cleared by an on-time customer date is not a delinquent occasion". Answer 5 does not say that.**

- **Evidence:** answer 5 (GBM `kyle-decisions-2026-11-05-scenario-batch-2.md:18`) says a **reversed penalty** never counts toward the two-penalty limit. It says nothing about §7.45's "occasions in which a bill was delinquent".
- **The question underneath:** whether a check postmarked by the due date and received after it was "unpaid by the due date" (§7.45(4)(A)) is a reading of law. SCN-0098 notes that §7.45 is silent on when a mailed payment counts.
- **Fix:** mark the sentence *Settled by rule (fail toward protection)*. The customer's date decides, as for penalties (by analogy with answer 5, and CI-058). Since it favours the customer, it needs no question.

**S5. SCN-0198 (c), the second part of the Kyle question (165): re-assessing the penalty on the lower amount is already ruled, and today the re-assessment cannot be entered on a written-off fee.**

- **Evidence:**
  - SCN-0033 (`cancel-rebill.md:264`), from Kyle 11-05 answers 1–2: when the utility's error voids a bill, the penalty "is reversed in full … and re-assessed only on the lower of the original and the corrected amount". So $5.57 is the rule, not a question.
  - What is genuinely new is whether the $5.57 stays written off, and that is the same question as part (1).
  - Today the fee's posting has nothing left: +6.32, and the write-off −6.32. Reversing it in full would take the net of its tree below zero, which the cap on reversals refuses (Kyle 10-15, R-02; SCN-0026).
- **Fix:**
  - Drop "is the late fee re-assessed on the lower amount". State the $5.57 as settled by SCN-0033.
  - Fold "and is that written off too?" into part (1).
  - Add to (c)'s "today" sentence: SCN-0033's reversal of the written-off fee is refused (nothing is left of it), so neither the correction nor the re-assessment has a record. That supports For the schema 6.

**S6. For the schema 6 (176): "the core does not void a bill with an unrecovered write-off beneath its charge without recording the correction first". The same item says such a correction has no record but a recovery.**

- **Evidence:** 176 says "a correction that lowers a written-off bill has no record but a recovery". The provisional in 165 keeps the corrected amounts written off and caps recoveries at $111.40 and $5.57. That cap is the core's (the built cap is the $126.40 write-off, SCN-0026). A C# test cannot tell from the text what the core writes, or whether it voids.
- **Fix:** state the provisional records. For example:
  - the core does **not** void while the question is open;
  - it raises a non-blocking exception on the bill recording the corrected amount ($211.40) and its reason;
  - it refuses (in the core) any recovery beyond $111.40 on the bill's write-off, and any beyond $5.57 on the fee's;
  - it tells the collections step the corrected figures.
  - Then the test asserts those.

**S7. The "past due" reading (34) and SCN-0196 (d)'s provisional (131) disagree.**

- **Evidence:** by the readings table, BB-42's bill in (d) (due Mar 31, printed) reads **past due** from Apr 1 if unpaid. The provisional says it "is not past due … before the full period counted from the day it was first sent: to the end of Mon Apr 5".
- **Fix:** in the "past due" row, define the date it counts from. That is the printed due date, or, while SCN-0196 (d) is open, the later of the printed date and the first sending plus the utility's period (moved for a weekend or holiday where the tariff moves it). Say that the day of first sending is today's sent stamp, which is not yet frozen (For the schema 5).

### Nits

- **N1 (14).** "The exceptions raised and resolved": the history also records an exception **overridden** (17608). Say "raised, resolved or overridden".
- **N2 (11).** "the void reverses the charge in full of it" reads oddly. Say "reverses the charge without netting them".
- **N3 (22, 38).** The table makes *sent* reachable only from *pending*, but the list of what the proposal would refuse leaves out draft → sent and held → sent, which today's database allows. Add them, or say a run may post and send in one step (which SCN-0196 (d)'s "the core sends a bill the day it posts it" suggests).
- **N4 (125, 131).** In (d), say which read the bill carries (13.1 Mcf, so $130.69, issued Mar 16, due Mar 31). The Given's 31.0 Mcf read raises the exception that (d) says is absent.
- **N5 (165), part (3) of the question:** "Is the amount placed with a collection agency corrected to match?" is settled by rule (fail toward protection: never pursue more than is owed), and the provisional already does it. Keep parts (1) and (2) for Kyle.
- **N6 (131).** For Bluebonnet, a city outside §7.45, what "after issue" means in its own tariff is the utility's own policy. Under the standing rule that is a utility setting stated before go-live (Ryan 2026-12-17), defaulting to the protective reading. Only §7.45's "issuance" (Gulf Plains) is law for Kyle. Consider asking him only that, and use his answer as the default for the setting.
- **N7 (165).** Today, after the void and rebill, GP-22's account stays **closed** while it owes $111.40, because closed reopens only to active (tu.sql 17802; the same defect `account-lifecycle.md:75` records for SCN-0182 (c)). Say so.
- **N8 (163).** "the deposit settled": say its $0.00 refund is recorded on Mar 10 (SCN-0044), as SCN-0183 (a) does. Closing is refused while a deposit is applied but not settled (tu.sql 17807).
- **N9 (27).** "Recorded by the end of D": say in the utility's local time (Central). The recorded instant is a timestamp, and `account-lifecycle.md` notes the UTC shift after 6 p.m.
- **N10 (164).** "the older of the two": both write-offs are dated Sep 7. Say "the older debt (the bill, Mar 10, before the fee, Mar 31)" and cite the oldest-first rule rather than SCN-0026 (a), which has only one write-off.
- **N11 (182).** A deposit (prebill) bill's readings are not in the "later" list (round-15 Opus 16).

---

## 4. The readings table: can a C# test assert each one?

| Reading | Assertable from the text? | Conflicts |
|---|---|---|
| collectible (with a write-off) | Yes, once the recovery case is fixed (S1) and courtesy reversals are subtracted (S2) | SCN-0004 as written (S2) |
| collectible (with a credit line) | Yes: from the bill's total, marked as this stream's reading, with For the schema 7 | none |
| paid in full, on time | Yes. The customer's date, by the utility's method; a credit or deposit counts on the day applied. "Nothing is written off" should say net of recoveries (minor) | none: SCN-0098, 0102 and 0034 agree |
| past due | Yes, except the SCN-0196 (d) case (S7) | none with SCN-0169 (f) or 0175: delinquent from the day after |
| written off | Yes | SCN-0026 and 0052 agree |
| delinquent occasion | Yes for the on-time-postmark case and SCN-0194. The bounce case is properly left open (SCN-0084) | The citation (S4); which rules count it (S3) |

No reading conflicts with SCN-0024 (a corrected bill keeps its age; it is cited in the Kyle question), SCN-0089 (applications stay on a voided bill), or SCN-0183 (c) (a recovery posts to a closed account).

## 5. The two Kyle questions

- **SCN-0196 (d)** asks whether the due-date count starts from posting or from sending. That is law (§7.45(4)(A)) and money (the penalty). It can be answered from the text alone. Ryan's 10-14 ruling is correctly distinguished. The provisional is protective: no penalty and no collections step before Mon Apr 5, and the core sends a bill the day it posts it. Only N6 remains.
- **SCN-0198 (c)**:
  - Part (1), whether the corrected amount is still written off or is a live debt again, is money and answerable alone.
  - Part (2) is half already ruled (S5).
  - Part (3) is settled by rule (N5).
  - The provisional (stay written off, cap recoveries, refund any excess) fails toward protection, but its records are unstated (S6).
- Nothing marked "settled by rule" is really Kyle's.

## 6. Plain language

The scenario text contains no table or column names. Codes appear only as pointers (CI-, SCN-, §), and "R-U" is a rate code from the cast.
