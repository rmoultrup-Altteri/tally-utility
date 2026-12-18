# A bill's life

How a bill moves from computed to issued, sent, paid, past due, written off or voided, and what each of those words means when nothing stores it. Invariants: CI-012 (an issued bill is never edited), CI-013 (what is open on a bill is a position, not a stored counter), CI-100 (the billing pipeline runs in stages), CI-115 (the pre-delivery check), CI-076 (a write-off and its recovery), CI-017 (a void and its rebill). The second state a bill carries, its collections stage (reminder, late fee, shut-off warning and so on, moved by recorded events since v5.4.2-26), is the collections family's, written later; here it appears only where a bill's reading feeds it.

**Common to every scenario here.**

- **What the bill's status records** (built). Nine values: *draft*, *held*, *pending*, *sent*, *paid*, *partial*, *overdue*, *void*, *write off*. A bill is **issued** in any status but draft and held. What the schema does with them:
  - A draft or held bill may still be changed. An issued bill's content (its lines, amounts, dates, due date included) is frozen; it is corrected only by a void and a rebill (SCN-0002, 0073).
  - Entering *held* needs a reason; leaving it clears the reason. A held bill does not post when its run posts.
  - Entering *pending* (from draft or held) or *sent* (from anything) is refused while the bill has an open exception that blocks delivery (the pre-delivery check, CI-115). Entering any issued status runs the issue checks: exactly one calculation snapshot, the line arithmetic, the bases, each line's class. The first issue stamps the day once.
  - *Void* is set only by the void, which needs a reason code and reverses what is left of the bill's charge (SCN-0002, 0004); a held bill voids with nothing posted (SCN-0003). A draft and a written-off bill cannot be voided. Void is final.
  - Nothing else is ordered: an issued bill may move to any other issued status, back from *sent* to *pending*, from *write off* to *paid*.
  - **Since v5.4.2-23 the bill stores no amount paid or balance.** What is open on a bill, and on each of its lines, is read as a position as of a date, from the payments and credits applied to it and the reversals of those (CI-013). **So *paid*, *partial* and *overdue* are labels that nothing sets and nothing backs**; the one function that reads them (the void's "had a payment" note) reads stale labels. *Write off* is likewise a label: the write-off itself is a ledger entry naming the bill (v5.4.2-22, -26), and the label is neither required by it nor checked against it.
  - The bill's history records only a void and its exceptions. Its issue, sending, hold and release are not recorded, though the history has a type for each.
- **The proposed status table.** *Settled by rule (2026-12-17):* a state that a later event can undo is read from the records, not stored as a label (Ryan 2026-10-21: payments and credits lost *refunded* and *donated* because a refund check can bounce; the same reasoning dropped a stored "fully applied"). A payment on a bill can bounce, a write-off can be recovered or undone, so *paid*, *partial*, *overdue* and *write off* become **readings**; the stored status keeps only the steps that happen once and in order.

  | Stored status | Means | May be reached from | Moves on to |
  |---|---|---|---|
  | draft | computed by a run, not yet issued; may be changed, or held and voided (a draft is never voided directly, SCN-0073 (e)), or deleted when nothing is attached | (created by a run) | held, pending |
  | held | taken out of the run by an operator for review, with a reason; not issued; does not post with the run | draft | draft, pending, void (nothing posts, SCN-0003) |
  | pending | issued: posted, its content and due date frozen, not yet sent | draft, held | sent, void |
  | sent | delivery attempted (mailed, emailed or posted to the portal); whether the vendor confirmed delivery is a separate fact | pending | void |
  | void | voided, by the void only | held, pending, sent | — |

  Read as of any date, from the applications and the ledger (none stored):

  | Reading | When it holds |
  |---|---|
  | open | an issued, unvoided bill with something left on it |
  | paid in full | nothing left on it; *on time* if the last payment that cleared it counts as made by the due date (`cast.md`: when a payment counts as made) |
  | part paid | something applied, something left |
  | past due | something left after the due date: delinquent from the day after it (16 TAC §7.45(4)(A) where it binds; a city's own tariff otherwise; `disputes.md` SCN-0169) |
  | written off | what was left was written off by a ledger entry naming the bill, less any recovery (SCN-0026, 0052) |

  Under the proposal the database would also refuse: *sent* back to *pending*; *pending* or *sent* from anything but the step before; the four labels as stored values (they would leave the list once no row holds them). And it would record each move (issued, sent, held, released) in the bill's history, as it already records a void. Which of these the database enforces and which the core does is for the schema patch (board; the money stream owns bills).
- **A bill's due date** is set when it is issued and frozen with it. Bluebonnet: 15 days after issue, a weekend or holiday due date moving to the next workday (`cast.md` §2). Gulf Plains: 20 days after issue, not moved (`cast.md` §3). Whether "issue" means the day the bill is posted or the day it is sent matters only when the two differ (SCN-0196 (d), **Open (Kyle)**).
- **Bluebonnet's March 2027 bills** (all scenarios here but SCN-0198): read Mon Mar 15, issued Tue Mar 16, gas cost adjustment $0.49 (the figure for bills issued in March, `cast.md` §6); residential inside the city, west of Main: customer charge $12.80, distribution $2.96, commodity $5.35 per Mcf, city sales tax 1% and the crime-control district 0.25% on the gas lines (`cast.md` §2; the transit authority is east of Main only). Due Wed Mar 31.

---

## The ordinary path

### SCN-0193 — A bill is drafted, issued, sent and paid on time; nothing stores "paid"

*Status:* draft (2026-12-17). **Built:** draft → pending → sent; the issue checks; the frozen content; the position as of a date. **Proposed:** the stored status stays *sent* and "paid in full" is read; each step recorded in the bill's history. **Today:** the status also stays *sent* (nothing sets *paid*), but a test or report that asks for *paid* finds none.
*Rule:* a bill's stored status records only the steps of its issue; whether it is paid is read from what has been applied to it, as of a date. Sources: CI-013 and v5.4.2-23 (positions, no stored balance); Ryan 2026-10-21 (a state that can be undone is read, not stored); Bluebonnet's tariff (`cast.md` §2: due 15 days after issue; a mailed payment counts on its postmark).

**Given** Bluebonnet. BB-39 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) uses **7.4 Mcf** from Feb 15 to Mar 15, 2027.

**When** (a) the March run computes BB-39's bill on Tue Mar 16, the run posts, and the bill is mailed that afternoon; (b) BB-39 mails a check for the full amount, postmarked Mon Mar 29, which arrives and is posted Wed Mar 31; (c) the bill is read on Tue Mar 30, and on Thu Apr 1.

**Then**
- **(a)** The bill, drafted Mar 16:

  | Line | Arithmetic | Amount |
  |---|---|---|
  | Customer charge | | $12.80 |
  | Distribution | 7.4 × $2.96 = 21.9040 | $21.90 |
  | Commodity | 7.4 × $5.35 = 39.5900 | $39.59 |
  | Gas cost adjustment | 7.4 × $0.49 = 3.6260 | $3.63 |
  | City sales tax 1% | on $77.92: 0.7792 | $0.78 |
  | Crime-control district 0.25% | on $77.92: 0.1948 | $0.19 |
  | **Total** | | **$78.89** |

  When the run posts, the bill moves draft → **pending**: the issue checks pass at commit, the first-issue day is stamped Mar 16, the due date Wed Mar 31 is frozen with the rest. Mailed, it moves pending → **sent**. Its history (proposed) shows *created*, *issued* Mar 16, *sent* Mar 16.
- **(b)** The $78.89 is applied to the bill on Mar 31, counting as made on Mar 29 (the postmark). The stored status stays **sent**. Nothing else on the bill changes: it is issued, and its content is frozen.
- **(c)** As of Mar 30: **open**, $78.89 left, not past due (the payment takes effect when posted, Mar 31). As of Apr 1: **paid in full, on time**: whether it was on time is judged by the customer's date kept with the payment, Mar 29 by the postmark, not by the posting date (SCN-0098).

### SCN-0194 — A bill part paid, past due, paid in full, then part paid again when a check bounces

*Status:* draft (2026-12-17). **Built:** the position as of a date; a returned check undoes its application (`cash.md`). **Proposed:** every reading below is read, none stored. **Today:** a stored *paid* set by hand on Apr 5 would stay *paid* after the bounce, the very case that made Ryan drop *refunded* (2026-10-21). **Collections family (later):** the late penalty and any collections step this bill takes.
*Rule:* a bill's paid, part-paid and past-due readings move with the payments applied to it and their reversals, both ways, so none can be a stored label. Sources: as SCN-0193; Ryan 2026-10-21; Bluebonnet's tariff (a payment at the counter counts the day received; an electronic payment counts the day sent; the deposit-refund route (a) asks for no bill past due and no more than two late penalties in a rolling twelve months, Kyle 11-03, answers 13 and 14).

**Given** Bluebonnet. BB-40 (R-U, renter inside the city, west of Main, read on the 15th, **invented**) uses **10.0 Mcf** from Feb 15 to Mar 15, 2027. Its March bill is issued and sent Tue Mar 16, due Wed Mar 31:

| Line | Arithmetic | Amount |
|---|---|---|
| Customer charge | | $12.80 |
| Distribution | 10.0 × $2.96 = 29.6000 | $29.60 |
| Commodity | 10.0 × $5.35 = 53.5000 | $53.50 |
| Gas cost adjustment | 10.0 × $0.49 = 4.9000 | $4.90 |
| City sales tax 1% | on $100.80: 1.0080 | $1.01 |
| Crime-control district 0.25% | on $100.80: 0.2520 | $0.25 |
| **Total** | | **$102.06** |

**When** (a) BB-40 pays **$50.00** by check at the counter on Fri Mar 26; (b) nothing more by Mar 31; (c) BB-40 pays **$52.06** online on Mon Apr 5; (d) the bank returns the Mar 26 check unpaid on Mon Apr 12.

**Then**
- **(a)** From Mar 26: **part paid**, $52.06 left, not past due.
- **(b)** From Thu Apr 1: **past due**, $52.06 left. The bill counts as delinquent from Apr 1 for Bluebonnet's deposit-refund route (a). The late penalty, a charge of its own since v5.4.2-26, is the collections family's and is not part of this bill's position.
- **(c)** From Apr 5: **paid in full, late** (the payment that cleared it counted on Apr 5, after the due date).
- **(d)** From Apr 12: the $50.00 application is undone with its payment; the bill is **part paid** and **past due** again, $50.00 left. A reading for Apr 8 still says paid in full: that was so on Apr 8. The stored status is **sent** throughout. Any returned-check fee is a charge of its own (`cash.md`), not part of this bill.

---

## Before a bill goes out

### SCN-0195 — A bill held for review: a reason is required, it does not post with the run, and its due date counts from its own issue

*Status:* draft (2026-12-17). **Built:** a hold needs a reason; leaving it clears the reason; a held bill is editable and does not post with its run; held → pending. **Core:** setting the due date at release. **Proposed:** the hold and the release recorded in the bill's history.
*Rule:* an operator may take a bill out of its run for review, giving a reason; it is not issued while held, and when released it is issued on that day, with its due date counted from that day. Sources: the schema's description of the hold (a review detour, released to pending or voided); Bluebonnet's tariff (due 15 days after issue).

**Given** Bluebonnet. BB-41 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) called on Mar 10, 2027 about a smell of gas; the leak was fixed on the customer's side on Mar 11. Its March read is **11.8 Mcf**, against about 8 in the months before.

**When** (a) on Tue Mar 16, before the run posts, an operator holds BB-41's bill with the reason "leak reported Mar 10, confirm the reading"; (b) instead, the operator holds it with no reason; (c) the run posts; (d) on Thu Mar 18 a field check confirms the reading and the operator releases the bill, which is mailed that day.

**Then**
- **(a)** Allowed: draft → **held**, the reason and the time recorded.
- **(b)** Refused: a hold needs a reason.
- **(c)** Every other bill in the run is issued. BB-41's stays held: not issued, no due date fixed, nothing posted to its account.
- **(d)** Released: held → **pending**, the hold's reason cleared from the bill (kept in its history, proposed), issued Thu Mar 18 and sent the same day: **sent**. Its due date is counted from Mar 18: **Fri Apr 2**, not the run's Mar 31. A leak on the customer's side is the customer's gas; the bill is unchanged in amount. Had the reading been wrong, the held bill would be voided with nothing posted, and a new one computed from the corrected reading (SCN-0003, 0073 (e)).

### SCN-0196 — A bill with an open pre-delivery exception cannot go out; and the paths that skip that check today

*Status:* draft (2026-12-17). **Built:** the pre-delivery check on pending and sent (CI-115); a blocking exception can be raised on a bill issued but not yet sent; a draft is held, then voided, to free its reading (SCN-0073 (e)). **Gap (today):** a draft or held bill set straight to *paid*, *partial*, *overdue* or *write off* is issued without the check. **Proposed:** those four are not stored statuses, so no path skips it. **Open (Kyle):** (d).
*Rule:* while a bill has an open exception that blocks delivery, it may not be issued or sent. Sources: CI-115 and v5.4.2-05 (the pre-delivery check); the estimate and exception rules of the core (`cast.md` §6); Bluebonnet's tariff; 16 TAC §7.45(4)(A) where it binds.

**Given** Bluebonnet. BB-42 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) averaged 8.0 Mcf over the last three months. The Mar 15 read is keyed as **31.0 Mcf**, and the core raises a high-usage exception on the March draft that blocks delivery.

**When** (a) the run posts on Tue Mar 16 with the exception open; (b) on Wed Mar 17 a re-read finds **13.1 Mcf**: the first was misread; (c) instead of (b), an operator sets the draft's status straight to *overdue*, or *paid*; (d) instead, the bill has no exception when the run posts on Mar 16, and before it is mailed an operator raises a blocking exception on it (a wrong mailing address); the address is corrected and the bill mailed on Fri Mar 19.

**Then**
- **(a)** BB-42's draft is not issued: entering *pending* is refused while the exception is open, so the run posts without it.
- **(b)** The draft is held and voided, nothing posted, its reading released (SCN-0073 (e)); the re-read is recorded, the exception resolved with it, and a new bill computed and issued **Wed Mar 17**, due **Thu Apr 1**: customer charge $12.80; distribution 13.1 × $2.96 = 38.7760, $38.78; commodity 13.1 × $5.35 = 70.0850, $70.09; gas cost 13.1 × $0.49 = 6.4190, $6.42; city 1% on $128.09 = 1.2809, $1.28; district 0.25% = 0.3202, $0.32: **$129.69**.
- **(c)** **Today** both are accepted: the check guards only *pending* and *sent*, so a bill with an open blocking exception becomes issued (its first-issue day stamped, its content frozen) without passing it. **Proposed:** refused, because neither is a status a bill can be given.
- **(d)** The bill went *pending* on Mar 16, due Mar 31, frozen. Sending it is refused while the exception is open (Mar 16 – 19); it is sent Fri Mar 19. BB-42 then has 12 days, not the tariff's 15. **Open (Kyle):** does "15 days after the bill is issued" (Bluebonnet) and "after issuance" (§7.45(4)(A), Gulf Plains) count from the day the bill is posted or from the day it is sent? If from sending: should the core not post a bill until it can be sent that day, or treat the bill as delinquent, and charge a penalty, only after the full period from sending, leaving the printed date as it is? *Provisional (fail toward protection):* the bill is not past due, and takes no late penalty or collections step, before the full period counted from the day it was sent: here, until the end of Mon Apr 5 (15 days from Mar 19 is Sat Apr 3, moved to the next workday).

---

## The moves that end a bill

### SCN-0197 — The moves the database refuses, and the one it allows today that the proposal refuses

*Status:* draft (2026-12-17). **Built:** every refusal in (a) – (d). **Proposed:** (e) and (f) refused. No money moves.
*Rule:* an issued bill never goes back to draft or held; a void is the void's alone and final; the issue steps go only forward. Sources: CI-012 (v5.4.2-01, -02, -20); the status table above.

**Given** BB-39's March bill (SCN-0193), sent Mar 16 and paid; the void's role, through which alone a bill is voided.

**When** an operator, through the application, tries to (a) move it back to *draft* to correct a line; (b) move it to *held*; (c) set it to *void* directly, without the void; (d) after it is voided (reason: wrong read) and rebilled, move the voided bill to *sent*; (e) move it from *sent* back to *pending*; (f) set it to *write off*.

**Then**
- **(a)**, **(b)** Refused: an issued bill is corrected by a void and a rebill, never by reopening it.
- **(c)** Refused: only the void sets *void*, with a reason code, reversing what is left of the charge and recording the void.
- **(d)** Refused: void is final.
- **(e)** **Today** allowed: nothing orders the issued statuses. **Proposed:** refused: a bill once sent stays sent; a resend is a delivery fact, not a step back.
- **(f)** **Today** allowed, with no write-off behind it, and afterwards the bill can no longer be voided. **Proposed:** refused: "written off" is read from a write-off entry naming the bill (SCN-0198).

### SCN-0198 — Gulf Plains: a final bill left unpaid is written off; it reads "written off" from the write-off, not from a label

*Status:* draft (2026-12-17). **Built:** a write-off is a ledger entry naming the bill; its recovery names the write-off and never exceeds it (SCN-0026); a write-off dated in a closed period is refused (SCN-0052). **Core:** proposing the write-off at the utility's age. **Today:** the bill's status is not touched by the write-off; a hand-set *write off* status needs no write-off and blocks a later void. **Open (Kyle):** (c).
*Rule:* a bill's written-off reading comes from the write-off entries naming it, less their recoveries, as of a date. Sources: CI-076; v5.4.2-22 (the write-off, its recovery, the threshold with no assumed default); v5.4.2-26 (a late fee is a charge of its own, and a written-off late fee returns only by its recovery until Kyle answers K-22); SCN-0026, 0052.

**Given** Gulf Plains. GP-22 left its house on Wed Mar 10, 2027 (SCN-0191). Its final bill, issued **Thu Mar 11**, due **Wed Mar 31**, left **$126.40** unpaid after its deposit was applied (SCN-0191; **invented**, not worked). Gulf Plains' settings (**invented**, stated before go-live): a final balance is sent to collections 60 days after its due date; the core proposes a write-off when a receivable is 180 days old, counted from the bill's date (as SCN-0052). Its 5% late penalty (`cast.md` §3) posted on Thu Apr 1 as a charge of its own: 5% × $126.40 = **$6.32**.

**When** (a) the receivables are read on Tue Sep 7, 2027, 180 days after Mar 11, and a supervisor approves the proposed write-off that day; (b) GP-22 pays **$40.00** on Tue Nov 16, 2027; (c) instead, on Tue Oct 12, 2027, Gulf Plains finds the final reading was keyed 2.0 Mcf too high.

**Then**
- **(a)** The core proposes the write-off of the final bill's $126.40; the supervisor approves it, and a write-off of −$126.40 dated Sep 7 is entered, naming the bill. From Sep 7 the bill reads **written off, $126.40**; its stored status stays **sent**. The $6.32 late fee is a charge of its own, written off by its own entry if Gulf Plains writes it off (the collections family's; K-22). GP-22's account is in collections from Sun May 30 (60 days after Mar 31) and stays there (`account-lifecycle.md`, the status table).
- **(b)** The $40.00 is a recovery naming the write-off (SCN-0026): the bill reads **written off $126.40, recovered $40.00**, and $86.40 remains written off.
- **(c)** **Today**, the void works on the bill (its status is *sent*) and reverses what is left of its charge, which is nothing: the deposit and the write-off took it (*this stream's reading* of the void, SCN-0004). The corrected final bill then charges GP-22 again in full, less 2.0 × ($4.10 + $3.40) = **$15.00**, while the old write-off stands. Had an operator set the status to *write off*, the void would be refused. **Open (Kyle):** how is a written-off bill corrected? (1) Void and rebill, and the write-off of the voided bill is reversed and a new one entered against the rebill for what is still unpaid ($111.40 here, if no recovery); (2) leave the write-off, and enter the $15.00 as a credit to it (a correction that lowers what was written off); (3) another way. Until he answers, a written-off bill is not voided; a correction found after a write-off is recorded as an exception for a supervisor.

---

## For the schema (board note to money)

1. **Four stored labels with nothing behind them** (*paid*, *partial*, *overdue*, *write off*): drop them as values and read them (the table above), or guard them against the positions. The proposal: drop, as payments and credits did (Ryan 2026-10-21). The void's "had a payment" note reads the stale labels and is always false today; read it from the applications.
2. **The pre-delivery check skips four statuses** (SCN-0196 (c)): closed by (1).
3. **The issue steps are unordered** (SCN-0197 (e)): *sent* back to *pending* is allowed.
4. **The bill's history records only voids and exceptions**: its issue, sending, hold and release go unrecorded, though each has a type.
5. **A bill issued but held from sending keeps its frozen due date** (SCN-0196 (d)): Kyle's answer decides whether the core avoids the case or the due date counts from sending.
6. **A written-off bill's correction** (SCN-0198 (c)): Kyle's answer decides what the void does to the write-off.

## Not yet written here (later)

A bill whose delivery fails (an email that bounces, mail returned) and is sent again; a consolidated bill and its children; a correction bill's own life; a bill for a past period loaded before go-live; a dry run's bills (SCN-0079); the collections stage and its readings (the collections family).
