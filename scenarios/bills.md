# A bill's life

How a bill moves from computed to issued, sent, paid, past due, written off or voided, and what each of those words means when nothing stores it. Invariants: CI-012 (an issued bill is never edited), CI-013 (what is open on a bill is a position, not a stored counter), CI-100 (the billing pipeline runs in stages), CI-115 (the pre-delivery check), CI-076 (a write-off and its recovery), CI-017 (a void and its rebill). The second state a bill carries, its collections stage (reminder, late fee, shut-off warning and so on, moved by recorded steps since v5.4.2-26), is the collections family's, written later; here it appears only where a bill's reading feeds it.

**Common to every scenario here.**

- **What the bill's status records** (built). Nine values: *draft*, *held*, *pending*, *sent*, *paid*, *partial*, *overdue*, *void*, *write off*. A bill is **issued** in any status but draft and held (void aside: a held bill voided was never issued). What the schema does with them:
  - A draft or held bill may still be changed. An issued bill's content (its lines, amounts, dates, due date included) is frozen; it is corrected only by a void and a rebill (SCN-0002, 0073).
  - Entering *held* needs a reason (a person's, or the system's when a policy holds it); leaving it clears the reason, who held it and when, and nothing keeps them.
  - Entering *pending* from draft or held, or *sent* from anything, is refused while the bill has an open exception that blocks delivery (the pre-delivery check, CI-115). The refusal is an error: it does not skip the bill. When a bill first becomes issued, the issue checks run: exactly one calculation snapshot, the line arithmetic, the bases, each line's class. The first issue stamps the day once, from the database's clock.
  - *Void* is set only by the void, which needs a reason code and reverses what is left of the bill's charge on the ledger: the charge, net of everything filed beneath it (a courtesy reversal, SCN-0004, and a write-off naming it lower it; a recovery beneath that write-off raises it again). Money applied to the bill (a payment, a credit, a deposit) is never filed beneath the charge, so the void reverses the charge whatever was applied, and the applications stay on the voided bill until the core moves them (SCN-0089). A held bill voids with nothing posted (SCN-0003). A draft and a bill set to *write off* cannot be voided. Void is final.
  - Nothing else is ordered: an issued bill may move to any other issued status, back from *sent* to *pending*, from *write off* to *paid*, and these moves run no issue check.
  - **Since v5.4.2-23 the bill stores no amount paid or balance.** What is open on a bill, and on each of its lines, is read as a position at a money date and a recorded instant, from the applications to it (CI-013). **So *paid*, *partial* and *overdue* are labels that nothing sets and nothing backs.** Three places still read them: the void's list of what it will act on, the void's "had a payment" note (true only when someone hand-set *paid* or *partial*, whatever was applied), and the guard that refuses a delivery-blocking exception on a bill already *sent*, *paid*, *partial*, *overdue* or *write off*. *Write off* is likewise a label: the write-off itself is a ledger entry (v5.4.2-22, -26), which may name the bill's charge but need not (v5.4.2-26: a write-off naming a late fee must sit beneath that fee's posting; one naming nothing is still allowed), and the label is neither required by it nor checked against it. The bill's own write-off reason and approver are as unbacked. The collections stage has a *written off* step of its own, also with no write-off behind it.
  - The bill's history records a void, the exceptions raised, resolved or overridden, and a correction chain deeper than three. Its issue, sending, hold and release are not recorded. The history has types for *sent*, *held* and *released from hold*; none for *issued* (only a generic "status changed").
- **The proposed status table.** *Settled by rule (2026-12-17):* a state that a later event can undo is read from the records, not stored as a label (Ryan 2026-10-21: payments and credits lost *refunded* and *donated* because a refund check can bounce; *escheated* stayed because nothing undoes it). A payment on a bill can bounce, a write-off can be recovered or corrected, so *paid*, *partial*, *overdue* and *write off* become **readings**; the stored status keeps only the steps that happen once and in order. Agency pledges already read *paid* and *overdue* this way (`unmatched-cash-and-pledges.md`).

  | Stored status | Means | May be reached from | Moves on to |
  |---|---|---|---|
  | draft | computed by a run, or started by hand (SCN-0073); not issued; may be changed, or held and voided (a draft is never voided directly, SCN-0073 (e)), or deleted when nothing is attached | (created) | held, pending |
  | held | taken out of the run for review, with a reason, by an operator or by the core (SCN-0196 (a)); not issued | draft | pending, void (nothing posts, SCN-0003) |
  | pending | issued: posted, owed (Ryan 2026-10-14: "the line is posting, not mailing"), its content and due date frozen, not yet sent; a bill never delivered by design (a credit memo, which is not sent by default) stays here | draft, held | sent, void |
  | sent | delivery attempted (mailed, emailed or posted to the portal); whether the vendor confirmed delivery, and a resend, are separate facts | pending | void |
  | void | voided, by the void only | held, pending, sent | — |

  A bill from the utility's old system, loaded before go-live, may arrive in any issued status or void (as the account loads, `account-lifecycle.md`); it is not written here yet.

  Read, never stored, at a money date and a recorded instant (a test states both; "as of D" below means the money date D, recorded by the end of D in the utility's local time, Central, unless a scenario says otherwise):

  | Reading | When it holds |
  |---|---|
  | collectible | for an issued, unvoided bill: what is left of its charge on the ledger: the same reversal tree the void reads, its entries counted as dated and recorded by the reading's two coordinates (the charge, net of everything filed beneath it: a courtesy reversal and a write-off lower it, a recovery raises it again, a recovery's reversal lowers it again), less the applications to the bill. Below nothing, it is a credit owed to the customer. *Settled by rule (bookkeeping):* a payment recovering a written-off bill is applied to that bill the day it is received. *This stream's reading for a credit line:* the bill's charge is its total, so a credit line (a gas cost credit, an adjustment) lowers what is collectible, though the built position counts open amounts on positive lines only (For the schema, 7) |
  | paid in full | collectible is nothing, and nothing is written off. *On time* if, counting only the payments whose customer date is on or before the date past due counts from (the past-due row; customer dates by the utility's method: `cast.md`, SCN-0098), with the credits and deposits applied by then, nothing was collectible |
  | part paid | something applied, something collectible |
  | past due | something collectible after the due date: the printed one, or, while SCN-0196 (d) is open with Kyle, the later of it and the end of the utility's period counted from the day the bill was first sent, moved as the tariff moves a due date (delinquent from the day after it: 16 TAC §7.45(4)(A) where it binds; a city's own tariff otherwise, read the same way, fail toward protection, as `disputes.md` SCN-0169) |
  | written off | the net of the write-offs naming the bill's charge, less their recoveries, plus any recovery reversed (SCN-0026, 0052): one figure; that amount is not collectible and not past due |
  | delinquent occasion | the bill was past due on some day, counting payments by their customer date: a past-due spell that a payment with an on-time customer date clears is not one. *Settled by rule (fail toward protection):* the customer's date decides, as it does for penalties (CI-058; SCN-0034); §7.45 is silent on when a mailed payment counts (SCN-0098). It is what §7.45(5)(F)(ii) counts ("more than two occasions in which a bill was delinquent"; Gulf Plains). Bluebonnet's deposit-refund route (a) counts something else: the late penalties that stand (a reversed one never counts, Kyle 11-05 answer 5), and it reads "no bill past due" on the day it decides (Kyle 11-03 answer 13; `deposits.md` SCN-0007). Neither needs a stored *overdue*. A check that paid on time and bounced after the due date: **Open (Kyle)** in `cash.md` SCN-0084 |

  Under the proposal the database would also refuse: *sent* back to *pending*; *sent* from draft or held (allowed today), so a run that posts and mails in one step still issues first; *held* back to *draft* (allowed today; the schema's own description has a held bill released to pending or voided); the four labels as stored values. And it would record each move (issued, sent, held with its reason, released) in the bill's history, as it records a void; *issued* needs a type of its own. The history's *payment applied* and *written off* types would stay unused by the same rule: the application and the ledger entry are the record. Which of these the database enforces and which the core does is for the schema patch (board; the money stream owns bills).
- **A bill's due date** is set when it is issued and frozen with it. Bluebonnet: 15 days after issue, a weekend or holiday due date moving to the next workday (`cast.md` §2). Gulf Plains: 20 days after issue, not moved (`cast.md` §3). Whether "issue" means the day the bill is posted or the day it is sent matters only when the two differ (SCN-0196 (d), **Open (Kyle)**).
- **Bluebonnet's March 2027 bills** (all scenarios here but SCN-0198): read Mon Mar 15 for Feb 16 – Mar 15, issued Tue Mar 16, gas cost adjustment $0.49 (the figure for bills issued in March, `cast.md` §6); residential inside the city, west of Main: customer charge $12.80, distribution $2.96, commodity $5.35 per Mcf, city sales tax 1% and the crime-control district 0.25% on the gas lines (`cast.md` §2; the transit authority is east of Main only); the year's **$1.00 pipeline safety fee** on the March bill, outside every tax base (`cast.md` §2; `tax.md`). Due Wed Mar 31. High usage: the core raises a delivery-blocking exception when a read is more than twice the customer's average of its last three months (**invented**: Bluebonnet's setting; `cast.md` §6).

---

## The ordinary path

### SCN-0193 — A bill is drafted, issued, sent and paid on time, once with the check arriving after the due date; nothing stores "paid"

*Status:* draft (2026-12-17). **Built:** draft → pending → sent; the issue checks; the frozen content; the position at a date; the customer's date kept with a payment (SCN-0098). **Proposed:** the stored status stays *sent* and "paid in full" is read; each step recorded in the bill's history. **Today:** the status also stays *sent* (nothing sets *paid*), but a test or report that asks for *paid* finds none.
*Rule:* a bill's stored status records only the steps of its issue; whether it is paid, and whether it was ever delinquent, is read from what has been applied to it and each payment's customer date. Sources: CI-013 and v5.4.2-23 (positions, no stored balance); Ryan 2026-10-21 (a state that can be undone is read, not stored); CI-058 and SCN-0034 (on time is judged by the customer's date); Kyle 11-05 answer 5 (a reversed penalty never counts); Bluebonnet's tariff (`cast.md` §2: due 15 days after issue; a mailed payment counts on its postmark).

**Given** Bluebonnet. BB-39 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) uses **7.4 Mcf** from Feb 16 to Mar 15, 2027. A test runs on a controlled clock (the first-issue day is the database's).

**When** (a) the March run computes BB-39's bill on Tue Mar 16, the run posts, and the bill is mailed that afternoon; (b) BB-39 mails a check for the full amount, postmarked Mon Mar 29, which arrives and is posted Wed Mar 31; (c) instead, the check is postmarked Wed Mar 31 and arrives and is posted Mon Apr 5.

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
  | Pipeline safety fee | once a year, untaxed | $1.00 |
  | **Total** | | **$79.89** |

  When the run posts, the bill moves draft → **pending**: the issue checks pass at commit, the first-issue day is stamped Mar 16, the due date Wed Mar 31 is frozen with the rest. Mailed, it moves pending → **sent**. Its history (proposed) shows *created*, *issued* Mar 16, *sent* Mar 16.
- **(b)** The $79.89 is applied on Mar 31, its customer date Mar 29 (the postmark). As of Mar 30: **collectible $79.89**, not past due. As of Mar 31 and after: **paid in full, on time**. The stored status stays **sent**; nothing else on the bill changes.
- **(c)** As of Apr 1 – 4: **past due**, $79.89 collectible: the money has not arrived, and money that has not arrived pays nothing (SCN-0102). As of Apr 5: **paid in full, on time** (customer date Mar 31, the due date). It is **not a delinquent occasion**: the payment's customer date clears the spell. Bluebonnet's late penalty, if the core posted one on Apr 1, is reversed and never counts toward the deposit refund's two (SCN-0034); on Apr 1 – 4 a bill is past due, so no refund falls due on those days; a collections step taken in the spell is the collections family's.

### SCN-0194 — A bill part paid, past due, paid in full, then part paid again when a check bounces

*Status:* draft (2026-12-17). **Built:** the position at a date; a returned check reverses its payment and opens again the bills it was paying, which keep their own age (`cash.md` SCN-0084); money that has not arrived pays nothing (SCN-0102). **Proposed:** every reading below is read, none stored. **Today:** a stored *paid* set by hand on Apr 5 would stay *paid* after the bounce, the very case that made Ryan drop *refunded* (2026-10-21). **Collections family (later):** the late penalty and any collections step this bill takes.
*Rule:* a bill's paid, part-paid and past-due readings move with the payments applied to it and their reversals, both ways, so none can be a stored label. Sources: as SCN-0193; `cash.md` SCN-0084; Bluebonnet's tariff (a payment at the counter counts the day received, an electronic payment the day sent; the deposit-refund route (a) asks for no returned checks, no disconnect notice, no bill past due on the day it decides and no more than two late penalties in a rolling twelve months: Kyle 11-03, answers 13 and 14).

**Given** Bluebonnet. BB-40 (R-U, renter inside the city, west of Main, read on the 15th, **invented**) uses **10.0 Mcf** from Feb 16 to Mar 15, 2027. Its March bill is issued and sent Tue Mar 16, due Wed Mar 31:

| Line | Arithmetic | Amount |
|---|---|---|
| Customer charge | | $12.80 |
| Distribution | 10.0 × $2.96 = 29.6000 | $29.60 |
| Commodity | 10.0 × $5.35 = 53.5000 | $53.50 |
| Gas cost adjustment | 10.0 × $0.49 = 4.9000 | $4.90 |
| City sales tax 1% | on $100.80: 1.0080 | $1.01 |
| Crime-control district 0.25% | on $100.80: 0.2520 | $0.25 |
| Pipeline safety fee | once a year, untaxed | $1.00 |
| **Total** | | **$103.06** |

**When** (a) BB-40 pays **$50.00** by check at the counter on Thu Mar 25; (b) nothing more by Mar 31; (c) BB-40 pays **$53.06** by card online on Mon Apr 5, settled that day; (d) the bank returns the Mar 25 check unpaid on Mon Apr 12; the return and the undoing of its application are dated and recorded Apr 12.

**Then**
- **(a)** From Mar 25: **part paid**, $53.06 collectible, not past due.
- **(b)** From Thu Apr 1: **past due**, $53.06 collectible: a **delinquent occasion** (no on-time payment clears it). For Bluebonnet's deposit refund, route (a), no refund falls due while the bill is past due (Apr 1 – 4, and again from Apr 12), and the late penalty posted Apr 1, if it stands, is one of the two allowed in twelve months. The penalty, a charge of its own since v5.4.2-26, is the collections family's and is not part of this bill's position.
- **(c)** From Apr 5: **paid in full, late** (the payment that cleared it counts from Apr 5, after the due date).
- **(d)** From Apr 12: the $50.00 application is undone with its payment; the bill is **part paid** and **past due** again, $50.00 collectible, keeping its own age (SCN-0084). A reading for Apr 8, recorded at any time, still says paid in full: the undo is dated Apr 12. The returned check is also a strike of its own under route (a) ("no returned checks"). The stored status is **sent** throughout. Any returned-check fee is a charge of its own (`cash.md`), not part of this bill. Whether a check that bounces after the due date makes the bill delinquent back to the due date (and takes the penalty then) is open with Kyle in SCN-0084; here the check paid only part, and the bill was already delinquent from Apr 1.

---

## Before a bill goes out

### SCN-0195 — A bill held for review: a reason is required, it is not issued while held, and its due date counts from its own issue

*Status:* draft (2026-12-17). **Built:** a hold needs a reason; leaving it clears the reason, who held it and when, and nothing keeps them; a held bill is editable and not issued; held → pending. **Core:** leaving a held bill out when the run posts (the schema's description says so; no guard enforces it); setting the due date at release. **Proposed:** the hold, its reason and the release recorded in the bill's history.
*Rule:* an operator may take a bill out of its run for review, giving a reason; it is not issued while held, and when released it is issued on that day, with its due date counted from that day. Sources: the schema's description of the hold (a review detour, released to pending or voided); Bluebonnet's tariff (due 15 days after issue).

**Given** Bluebonnet. BB-41 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) called on Mar 10, 2027 about a smell of gas. Its March read is **11.8 Mcf**, against an average of 8.0 over the last three months: under the high-usage threshold (16.0), so no exception is raised.

**When** (a) on Tue Mar 16, before the run posts, an operator holds BB-41's bill with the reason "gas smell reported Mar 10, confirm the reading"; (b) instead, the operator holds it with no reason; (c) the run posts; (d) on Thu Mar 18 a field check confirms the reading and the operator releases the bill, which is mailed that day.

**Then**
- **(a)** Allowed: draft → **held**, the reason and the time recorded.
- **(b)** Refused: a hold needs a reason.
- **(c)** Every other bill in the run is issued. The core leaves BB-41's out: it stays held, not issued, no due date fixed, nothing posted to its account.
- **(d)** Released: held → **pending**, issued Thu Mar 18 and sent the same day: **sent**. The hold's reason is cleared from the bill: **today** it is lost; **proposed**, kept in its history. Its due date is counted from Mar 18: **Fri Apr 2**, not the run's Mar 31. The bill: customer charge $12.80; distribution 11.8 × $2.96 = 34.9280, $34.93; commodity 11.8 × $5.35 = 63.1300, $63.13; gas cost 11.8 × $0.49 = 5.7820, $5.78; city 1% on $116.64 = 1.1664, $1.17; district 0.25% = 0.2916, $0.29; pipeline safety fee $1.00: **$119.10**. Had the reading been wrong, the held bill would be voided with nothing posted, and a new one computed from the corrected reading (SCN-0003, 0073 (e)).

### SCN-0196 — A bill with an open pre-delivery exception cannot go out; the paths that skip that check today; and a bill posted but sent late

*Status:* draft (2026-12-17). **Built:** the pre-delivery check on entering pending and sent (CI-115), an error, not a skip; a blocking exception can be raised on a bill issued but not yet sent; a draft is held, then voided, to free its reading (SCN-0073 (e)). **Core:** holding a bill with an open blocking exception before the run posts. **Gap (today):** a draft or held bill set straight to *paid*, *partial*, *overdue* or *write off* is issued without the check, and a pending bill with a blocking exception can be set to any of them. **Proposed:** those four are not stored statuses, so no path skips it. **Open (Kyle):** (d).
*Rule:* while a bill has an open exception that blocks delivery, it may not be issued or sent. Sources: CI-115 and v5.4.2-05 (the pre-delivery check; its own description: the hold is the workflow's write, and the check makes it non-optional); Bluebonnet's high-usage setting (common section, **invented**); Bluebonnet's tariff; 16 TAC §7.45(4)(A) where it binds; Ryan 2026-10-14 (posting, not mailing, makes a bill owed).

**Given** Bluebonnet. BB-42 (R-U, homeowner inside the city, west of Main, read on the 15th, **invented**) averaged 8.0 Mcf over the last three months. The Mar 15 read is keyed as **31.0 Mcf**, over the threshold (16.0), and the core raises a high-usage exception on the March draft that blocks delivery.

**When** (a) the run posts on Tue Mar 16 with the exception open; (b) on Wed Mar 17 a re-read finds **13.1 Mcf**: the first was misread; (c) instead of (b), an operator sets the draft's status straight to *overdue*, or *paid*; (d) instead, the read is 13.1 Mcf from the start, so the bill ($130.69, as in (b)) has no exception when the run posts on Mar 16 and is issued that day, due Wed Mar 31; before it is mailed, an operator raises a blocking exception on it (a wrong mailing address); the address is corrected and the bill mailed on Fri Mar 19.

**Then**
- **(a)** Before posting, the core holds BB-42's draft, the exception as its reason, and the run posts without it. Had the core tried to move it to *pending*, the database would have refused with an error, and the run's posting with it if done in one transaction. On Mar 16 the bill is **held**.
- **(b)** The held bill is voided, nothing posted, its reading released (SCN-0073 (e)); the Mar 15 reading is corrected to **13.1 Mcf** for the period to Mar 15 (the re-read on Mar 17 shows the misread; 13.1 is under the threshold), the exception resolved with it, and a new bill computed and issued **Wed Mar 17**, due **Thu Apr 1**: customer charge $12.80; distribution 13.1 × $2.96 = 38.7760, $38.78; commodity 13.1 × $5.35 = 70.0850, $70.09; gas cost 13.1 × $0.49 = 6.4190, $6.42; city 1% on $128.09 = 1.2809, $1.28; district 0.25% = 0.3202, $0.32; pipeline safety fee $1.00: **$130.69**.
- **(c)** **Today** both are accepted: the check guards only *pending* and *sent*, so a bill with an open blocking exception becomes issued (its first-issue day stamped, its content frozen) without passing it. **Proposed:** refused, because neither is a status a bill can be given.
- **(d)** The bill went *pending* on Mar 16, due Mar 31, frozen: from that day it is owed (Ryan 2026-10-14). Sending it is refused while the exception is open (Mar 16 – 19); it is sent Fri Mar 19. BB-42 then has 12 days, not the tariff's 15. The common case is wider: a print or mail vendor that sends a whole run days late. **Open (Kyle):** does "not less than 15 days after issuance" (§7.45(4)(A), binding Gulf Plains) count from the day the bill is posted or the day it is sent? At a city outside §7.45, what its own tariff's "after the bill is issued" means is its own policy: a utility setting stated before go-live (the go-live rule, Ryan 2026-11-25), defaulting to Kyle's reading of §7.45, and Bluebonnet takes the default. Ryan's ruling that posting makes a bill owed does not answer it: it rules when the customer owes the bill and when it freezes, not when the 15 days start. *Settled by rule (fail toward protection), whatever the answer:* the core sends a bill the day it posts it, or holds it; and until Kyle answers, the bill is not past due, takes no late penalty and no collections step, before the full period counted from the day it was first sent: here, to the end of Mon Apr 5 (15 days from Mar 19 is Sat Apr 3, moved to the next workday). A payment whose customer date is by Apr 5 is on time, and the days before it are no delinquent occasion. The printed due date stays.

---

## The moves that end a bill

### SCN-0197 — The moves the database refuses, and those it allows today that the proposal refuses

*Status:* draft (2026-12-17). **Built:** every refusal in (a) – (d). **Proposed:** (e) and (f) refused. No money moves, (d)'s void aside: it reverses the whole charge, and the payment's application is moved to the rebill (SCN-0089).
*Rule:* an issued bill never goes back to draft or held; a void is the void's alone and final; the issue steps go only forward. Sources: CI-012 (v5.4.2-01, -02, -20); the status table above.

**Given** BB-39's March bill (SCN-0193), sent Mar 16 and paid. Only the void may set a bill to *void*.

**When** an operator, through the application, tries to (a) move it back to *draft* to correct a line; (b) move it to *held*; (c) set it to *void* directly, without the void; (d) after it is voided (reason: wrong read) and rebilled, move the voided bill to *sent*; (e) move it from *sent* back to *pending*; (f) set it to *write off*.

**Then**
- **(a)**, **(b)** Refused: an issued bill is corrected by a void and a rebill, never by reopening it.
- **(c)** Refused: only the void sets *void*, with a reason code, reversing what is left of the charge and recording the void.
- **(d)** Refused: void is final.
- **(e)** **Today** allowed: nothing orders the issued statuses. **Proposed:** refused: a bill once sent stays sent; a resend is a delivery fact, not a step back.
- **(f)** **Today** allowed, with no write-off behind it, and afterwards the bill can no longer be voided. **Proposed:** refused: "written off" is read from a write-off entry naming the bill's charge (SCN-0198).

### SCN-0198 — Gulf Plains: a final bill left unpaid is written off; it reads "written off" from the write-off, not from a label; and a correction found afterwards

*Status:* draft (2026-12-17). **Built:** a write-off is a ledger entry; it may name the bill's charge (not required); a recovery names the write-off and never exceeds it (SCN-0026); a write-off dated in a closed period is refused (SCN-0052). **Core:** proposing the write-off at the utility's age; naming the charge. **Today:** the bill's status is not touched by the write-off; a hand-set *write off* status needs no write-off and blocks a later void. **Open (Kyle):** (c).
*Rule:* a bill's written-off reading comes from the write-off entries naming its charge, less their recoveries; a written-off amount is not collectible and not past due. Sources: CI-076; v5.4.2-22 (the write-off, its recovery, the threshold with no assumed default); v5.4.2-26 (a late fee is a charge of its own); SCN-0026, 0052, 0033 (a penalty on a corrected bill is re-assessed on the lower amount), 0183 (a recovery posts to a closed account).

**Given** Gulf Plains. GP-22 left its house on Wed Mar 10, 2027 (SCN-0191). Its final bill, issued **Wed Mar 10**, due **Tue Mar 30**, is **$226.40**; GP-22's deposit with its interest pays **$100.00** of it that day, and the deposit's $0.00 refund is recorded (SCN-0044); **$126.40** is left (**invented**: SCN-0191 does not work the bill). Gulf Plains' settings (**invented**, stated before go-live; `cast.md` §3): a final balance is sent to collections 60 days after its due date; the write-off threshold, for any receivable, is 180 days from its own date (as SCN-0052, and as the aging ages each entry, SCN-0024), the core proposing and a supervisor approving (also invented: no ruling says a write-off needs one). Its 5% late penalty (`cast.md` §3) posted on Wed Mar 31 as a charge of its own: 5% × $126.40 = **$6.32**. The core proposes on its daily run, holidays included; a supervisor acts on a workday.

**When** (a) the core's run on Mon Sep 6, 2027 (Labor Day) finds the bill 180 days old, and a supervisor approves the proposal on Tue Sep 7; its run on Mon Sep 27 finds the late fee 180 days old, and the supervisor approves that day; (b) GP-22 pays **$40.00** on Tue Nov 16, 2027; (c) instead of (b), on Tue Oct 12, 2027, Gulf Plains finds the final reading was keyed 2.0 Mcf too high.

**Then**
- **(a)** A write-off of **−$126.40** naming the bill's charge is entered, dated Sep 7. From Sep 7 the bill reads **written off $126.40**, collectible nothing, not past due; its stored status stays **sent**. GP-22's account, in collections since Sat May 29 (60 days after Mar 30), stays there while the $6.32 fee is owed. On Sep 27 a write-off of **−$6.32** naming the fee is entered, and the account **closes** that day: nothing is left to collect, the deposit settled (`account-lifecycle.md`, the status table). **Today** the bill's collections stage may also be moved to *written off* by a recorded step that needs no write-off behind it (the collections family's).
- **(b)** The $40.00 is received and applied to the final bill's lines on Nov 16 (settled by rule, the readings table), and a recovery of +$40.00 is entered naming the bill's write-off: it recovers the older debt first (the bill, Mar 10, before the fee, Mar 31; oldest first). The bill reads **written off $86.40**, collectible nothing (the charge's $100.00 left plus the $40.00 recovery, less $140.00 applied), neither paid in full nor part paid. The money posts to the closed account (SCN-0183 (c)), which stays closed: it owes nothing collectible.
- **(c)** The corrected final bill is lower by 2.0 × ($4.10 + $3.40) = **$15.00**: **$211.40**, of which **$111.40** is unpaid after the deposit's $100.00. The late fee re-assessed on the lower amount is 5% × $111.40 = 5.5700, **$5.57** (SCN-0033's rule, Kyle 11-05 answers 1 and 2: not a question). **Today**, voiding the bill reverses its charge net of the $126.40 write-off filed beneath it, that is **$100.00** (the deposit's share, which is an application, not filed beneath the charge); the deposit's application stays on the voided bill until the core moves it to the rebill; the rebill charges $211.40. GP-22's account then owes **$111.40** again, and the rebill reads $111.40 collectible once the core moves the deposit's application to it, while the **$126.40** write-off still stands beneath the voided charge: the same debt both live and written off. (Had the write-off named nothing, the void would reverse the whole $226.40 and leave GP-22 **$15.00** in credit, with $126.40 still written off.) The account stays **closed** while it owes, since a closed account reopens only to active (the defect `account-lifecycle.md` SCN-0182 (c) records). The full reversal of the fee that SCN-0033 makes before re-assessing is refused: nothing is left of it, and a reversal never exceeds what is left. A new $5.57 fee could be charged, but it would stand beside the unreversed $6.32 write-off. So the correction of a written-off bill cannot be completed today (For the schema, 6). How the records are reshaped is bookkeeping, the stream's once the money is ruled (as `cash.md` SCN-0089, settled 2026-11-25). *Settled by rule (fail toward protection):* the amount placed with a collection agency is corrected to the lower figures; a utility never pursues more than is owed. **Open (Kyle):** a Gulf Plains final bill of $226.40 had $100.00 paid by the deposit; the $126.40 left was written off at 180 days, and its $6.32 late fee at its own 180 days. A month later the final reading is found 2.0 Mcf too high: the bill should have been $211.40, leaving $111.40 unpaid, and the fee $5.57. Are the $111.40 and the $5.57 still written off, or a live debt again, collectible at the bill's own age (SCN-0024)? What differs: whether Gulf Plains' own collection acts and its aging resume on the $116.97, or only the agency pursues it, and whether bad-debt figures already reported are restated. For the fee, this is the question already with Kyle, unanswered (sent 2026-11-28 by the money stream: may a written-off late fee be charged again, or does it come back only by its recovery?), in a new setting; send this one as its follow-up. What is built for the fee (only by its recovery) agrees with the provisional below. *Provisional (fail toward protection), until he answers:* the core does not void the bill; it raises a non-delivery-blocking exception on it recording the corrected amount ($211.40, the fee $5.57) and the reason; the amounts stay written off, and the core accepts no recovery beyond **$111.40** on the bill's write-off or **$5.57** on the fee's (the built cap is the $126.40 written off, SCN-0026), refunding anything beyond (a refund is never held back); and it gives the collections step the corrected figures. The account stays closed.

---

## For the schema (board note to money)

1. **Four stored labels with nothing behind them** (*paid*, *partial*, *overdue*, *write off*), with the bill's own write-off reason and approver: drop them as values and read them (the table above). Three places read them and change with them: the void's list of what it acts on, its "had a payment" note (read it from the applications), and the guard that refuses a delivery-blocking exception on a bill already delivered (key it on the stored *sent* and the delivery facts). The due-date index keys on *overdue*.
2. **The pre-delivery check skips four statuses** (SCN-0196 (c)): closed by (1).
3. **The issue steps are unordered** (SCN-0197 (e)): *sent* back to *pending*, and *held* back to *draft*, are allowed.
4. **The bill's history records only voids, exceptions and a deep correction chain**: its issue, sending, hold (with the reason, today lost at release) and release go unrecorded; *issued* has no type.
5. **The day a bill is first sent is not frozen** (it may be changed or cleared, and a bill can be *sent* with none): if Kyle counts the due date from sending (SCN-0196 (d)), the first sending must be write-once.
6. **A write-off need not name what it gives up**: a write-off of a bill's debt should name the bill's charge, refused otherwise. And a correction that lowers a written-off bill has no record: only a recovery may name a write-off, and the full reversal SCN-0033 makes of a late fee before re-assessing it is refused when the fee is written off, nothing being left of it, while a new fee would stand beside the old write-off (SCN-0198 (c)). Until Kyle answers, the core does not void such a bill and records the correction as an exception on it.
7. **A bill with a credit line**: the position counts open amounts on positive lines only, so a bill of $60.00 in charges with a −$10.00 credit line, paid its $50.00 total, reads $10.00 open. No scenario here works one yet. Say how a credit line offsets, or read "collectible" from the bill's total.
8. **The collections stage's *written off*** (and *resolved*) are moved by recorded steps that need no act behind them: the same rule may apply there (the collections family's).

## Not yet written here (later)

A bill whose delivery fails (an email that bounces, mail returned) and is sent again, and which sending starts the count (SCN-0196 (d)); a hold that crosses a month end (the billing month is the month of issue, so the gas cost figure changes, `cast.md` §6); a consolidated bill and its children; a correction bill's own life, with an increase due on its own date (SCN-0089); a bill for a past period loaded before go-live; a bill with nothing to pay, or a credit memo; a deposit or connection bill issued before service starts; a voided bill that still has open exceptions or an open dispute (nothing closes them); a voided part-paid bill before the core moves its applications; a disputed bill's past-due reading (the protected amount, `disputes.md`); a bill under a payment plan; a dry run's bills (SCN-0079); the collections stage and its readings (the collections family). Bluebonnet has no holiday calendar in the cast, though its due dates move for holidays.
