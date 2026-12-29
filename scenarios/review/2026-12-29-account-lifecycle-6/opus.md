# Review: account's life SCN-0226 – 0230 (round 34), Opus

Reviewed: `scenarios/account-lifecycle.md` lines 444 – 551 (section intro, SCN-0226 – 0230, findings 20 – 23, the "Not yet written" line); `scenarios/cast.md` rows BB-57 – BB-62, PF-25, and the settings rows at lines 30, 73, 74. Commit 4fff580.

How I checked: I grepped `sql/tu.sql` (66,121 lines) and read the last definition of each function involved:
- `enforce_deposit_event`, the -15 reissue at 36305: the last definition, superseding 18404;
- `project_deposit_status` at 36575;
- `enforce_deposit_return_due_record` at ~35920 – 36020;
- `enforce_deposit_return_due_evidence` at 36080;
- the return reasons seed at 31553;
- `enforce_customer_lifecycle` at 17783. It is the only definition, and its trigger is at 18781;
- `enforce_invoice_application` at ~45850;
- `disputes` at 53930.

I recomputed every weekday with Python and every money figure by hand, and read the cited scenarios: SCN-0182, 0185, 0186, 0190, 0214 – 0219, 0223 – 0225, `deposits.md` SCN-0007, 0009 and 0044, `cash.md` SCN-0084, 0088 and 0089, `disputes.md` SCN-0178, and `gas-cost-zones-and-reads.md` SCN-0140. I also read the §7.45 text at `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`, `law/deposit/examples/deposit.delegated.yaml` and `law/deposit/deposit.v1.schema.json`.

## What checks out

- **Deposit refunds in the built schema**, in `enforce_deposit_event` (36305 – 36563):
  - A refund is two events. *refund_initiated* puts the deposit into "refund pending", and *refunded* is the payment.
  - While a refund is pending, an application is refused with the exact message quoted at line 446 ("the remainder is committed to the customer", at 36417). An instalment and a partial return are refused too, and a second refund start is refused.
  - No event withdraws a pending refund. Nothing follows *refunded* or *released* (36339).
  - A $0.00 refund is allowed (`amount >= 0`, 18166; the amount must equal the remainder, 36508 and 36537).
  - Line 446 and the "Built" lines of SCN-0226 and 0228 describe this accurately.
- **The account status guard** (17783 – 17826) is unchanged since -06:
  - closed reopens only to active;
  - closing is refused only while a deposit is held, partly applied, applied or refund pending;
  - every other move is free.
  - So the "today" claims hold: closed → final billed is refused (SCN-0229); final billed → active and closed → active are accepted (SCN-0226); an account can close owing money once its refund is recorded paid (SCN-0228 (b)).
- **Disputes and voids.** A dispute names a bill or a reading (`disputes_target_check`, 53956). Nothing in the dispute tables reads the account's status, so a dispute can sit on a closed account. A void releases its reading (`void_released`, 55282). The outcome "sustained" means the bill stands (54099), used as in SCN-0178.
- **Arithmetic is right throughout:**
  - SCN-0226: $150.00 − $46.15 = $103.85; $57.94 − $46.15 = $11.79.
  - SCN-0228 (a): $68.60 pays $64.30, then $4.30 of the returned-check charge, leaving $20.70 + $7.00 = $27.70 owed.
  - SCN-0228 (b): $116.30, plus a $6.43 penalty, makes $122.73.
  - SCN-0228 (c): $47.70.
  - SCN-0229's rebill on 5.3 Mcf:

    | Line | Working | Billed |
    |---|---|---|
    | Distribution | 15.6880 | $15.69 |
    | Commodity | 28.3550, rounded half-up | $28.36 |
    | Gas cost | 3.2860 | $3.29 |
    | Taxable base | | $56.01 |
    | City tax | 0.5601 | $0.56 |
    | District tax | 0.140025 | $0.14 |
    | Total | | **$106.71** |

    The credit is $115.75 − $106.71 = $9.04.
  - SCN-0230's count of five bills is right: two for the Mar 6 – 19 spell, because it crosses the Mar 15 reading, and one each for the Jul 16, Oct 16 and Dec 16 bills.
- **Bluebonnet due dates:** 15 days after issue, moved off a weekend (`cast.md` §2):
  - Jun 11 + 15 = Sat Jun 26, moved to Mon Jun 28;
  - Feb 6 + 15 = Sun Feb 21, moved to Mon Feb 22;
  - Jul 16 + 15 = Sat Jul 31, moved to Mon Aug 2;
  - Dec 16 + 15 = Fri Dec 31.
  - Pecan Flat sends to collections on Sat Jul 31, 30 days after Jul 1.
- **Every other weekday is correct**, apart from the one in finding 3.
- **The §7.45(5)(F)(i) quotation** in SCN-0226's rule matches the text.

---

## Blocking

### 1. "Recorded paid" means the cheque was cashed here, but the cheque issued in earlier scenarios

The family has already used *refunded* ("recorded as paid") to mean the refund cheque was **issued**. SCN-0226 and 0228 now use it to mean the cheque was **cashed**.

**Where:**
- `account-lifecycle.md:455`: SCN-0226 (a), "recorded paid when it clears, Thu Jun 17".
- `account-lifecycle.md:483`: SCN-0228's Given, "recorded paid when it is cashed, Wed Jun 16".
- Against these: `account-lifecycle.md:144` (SCN-0186): "If the check comes back undelivered, nothing can record it today: a deposit's refund is final once recorded as paid".
- Finding 9 (`:132`).
- `cash.md` SCN-0088: a credit's refund is recorded and later found never cashed.
- SCN-0182 (a), 0185 (a) and 0225 (`:435`): each records "paid" one or two days after the final bill, which only fits "paid" meaning issued.

**Why it matters:**
- SCN-0228 (b) rests entirely on a five-day gap. The refund is started Jun 11 and cashed Jun 16, and the check comes back inside that gap.
- If *refunded* is written when the cheque is issued (the model SCN-0186 and finding 9 assume), PF-25's refund was paid on Jun 11. Case (b) is then SCN-0225's case, not a new one.
- If *refunded* is written when the cheque is cashed:
  - every account with an uncashed refund cheque stays final billed indefinitely;
  - SCN-0186's undelivered cheque, and item 9's finding, stop being gaps, because a cheque that comes back undelivered was never "paid";
  - an uncashed deposit refund never reaches the unclaimed-property path that SCN-0088 gives a credit.
- A C# test has to write one of the two dates. As written, two scenarios encode opposite meanings for the same built event.

**Fix:** settle which act *refunded* records, by rule (it is bookkeeping), and make SCN-0186, item 9, SCN-0226 (a) and SCN-0228 agree.
- If "issued" (my suggestion: it matches SCN-0186, SCN-0088 and the deposit guard's word "payment"), SCN-0228 (b) becomes "after the refund was started and before the cheque is issued". Pecan Flat's Friday mailing then supplies that gap.
- If "cashed", say so in the common section (`:9`) and withdraw finding 9.

### 2. "May a started refund be stopped?" is treated as a utility setting, but it is a money question for Kyle

**Where:**
- `account-lifecycle.md:481`: SCN-0228's rule, "Once the refund is started, whether it may be stopped is the utility's own policy, a setting stated before go-live with no default".
- `:490`: case (c).
- `:546`: finding 20, "Whether a refund started may be stopped is each utility's setting".
- `cast.md:30` and `:73`.

**Why it matters:** the question decides where money ends up. Either a refund already promised to the customer is paid, or it is clawed back to settle a debt found later. Two things stand against settling it as a utility setting:
- **It conflicts with a standing rule.** "A refund is never held back" applies, and stopping a refund the utility has already started is holding it back.
- **Law speaks where §7.45 binds.** At Gulf Plains, §7.45(5)(F)(i) says "promptly and automatically refund ... in excess of the unpaid bills **for service furnished**". A returned-cheque charge, certified mail and a late fee are not bills for service furnished. So at a regulated utility the rule itself both limits what the deposit may pay and requires the refund to go out. A setting with "no default" that a regulated utility could set to "stop" is exactly the conflict the standing rules send to Kyle.

The provisional outcome for the cast is already protective: both stated settings say "goes out". So the fix is a relabel, not a change of figures:
- mark it **Open (Kyle)**, with the provisional customer-protective answer "a refund once started goes out";
- note that at a utility bound by §7.45 the rule's words apply;
- keep (c) as the case that answers it if Kyle says a city may stop one;
- reword finding 20 so it no longer records the question as decided.

---

## Should-fix

### 3. SCN-0226's Given puts the deposit on "Wed Sep 15, 2026"; that day is a Tuesday

`account-lifecycle.md:453`. SCN-0229 (`:497`) gets the same date right ("Tue Sep 15, 2026"). `cast.md` BB-57 gives no weekday, so it is fine.

### 4. SCN-0226 settles by rule a question SCN-0190 left open with Kyle: may a deposit be asked again?

**Where:**
- `account-lifecycle.md:451`: "*By the tariff's words:* no new deposit is asked of the seller ... Bluebonnet asks a deposit of new service (SCN-0190)".
- `:458`: "From Jun 17 BB-57 holds no deposit, and none is asked of it".
- SCN-0190's open question (2) (`:216`): "If it is refunded, may a deposit be asked again at the turn-on, of a customer who held the premise throughout? ... Bluebonnet's tariff states deposits for new service only."

**Why it matters:** these are the same facts — a customer who never stopped holding the premise, whose deposit has gone back. SCN-0190 sends the question to Kyle; SCN-0226 answers it. The §7.45 sentence quoted in support ("no additional deposit may be demanded unless permitted by these rules") is, in the rule, about a **transfer between premises**, not a cancelled move-out.

**Fix:** mark SCN-0226's "no new deposit" as provisional, pending SCN-0190's question (2). The outcome is protective, so no figure changes. Also cite the §7.45 sentence for what it is: an analogy.

### 5. At a city no "return fell due" record can be written at all; three claims assume one can

**Where:**
- `account-lifecycle.md:519`: SCN-0230 (c), "the deposits' evidence accepts the move as an account closing (item 5), so a return could be recorded on Mar 22 that the tariff does not allow".
- `:509`: SCN-0230's status.
- `:461`: SCN-0226, "Whether the deposits' built list of reasons for a return has one that fits (an account closed from active)".
- `:547`: finding 21.

**What the schema does:**
- **A city's deposit cites only its delegation row.** At a city, the deposit's law row is "a city's delegation row" (comment at 35795). `law/deposit/examples/deposit.delegated.yaml` has only `governs`, `citation` and `note`, with no `return` rules. The `return` array belongs to the `law` variant of `deposit.v1.schema.json` (1791 – 1838).
- **That row has no return rule, so the record is refused.** `enforce_deposit_return_due_record` refuses a "fell due" record whose law row has no return rule for the instrument (35966 – 35971: "nothing makes its return mandatory").
- **The deposit tariff schema has none either** (`deposit_tariff.v1.schema.json`: no return or refund rules).
- **Result:** at Bluebonnet the inactive status is never accepted as evidence, because there is no record for it to support.
- **No refund needs that record anyway.** The refund events themselves (36504 – 36540) never require one (`return_due_id` is optional). So the real "today" at a city is broader: a refund can be recorded at any time and nothing checks it.
- **"An account closed from active" can never serve as evidence, at any utility.** Closing is refused while the deposit is held (17807). A "fell due" record is refused once a refund has started (35988 and 36041). So a close can only follow the refund, never precede it as the reason for it.

**Fix:**
- In SCN-0230 (c), "today" should say: at a city, nothing checks a deposit refund against any reason; the inactive move is the error to catch, but it is not what lets a wrong return through.
- In SCN-0226 and finding 21, drop "an account closed from active" as a candidate reason. Say instead that a city has no "fell due" record at all. At a §7.45 utility, "the customer asks for it back" is the nearest fit.

### 6. SCN-0228 (a) pays fees that are not yet billed or due from the deposit; that is the pending question for Kyle on amounts not yet due

**Where:**
- `account-lifecycle.md:481`: the rule, "until its refund is started, a deposit settled at a move-out pays everything the account owes, oldest first, whenever it came to be owed ... (Kyle 10-30, answer 1)", labelled *settled by rule*.
- `:488`: the deposit pays "$4.30 of the returned-check charge".

**Why it matters:**
- The $25 and $7 posted on Jun 9 are one-off charges. They are pending until billed (SCN-0182's built fact), so they are not yet due.
- Whether the deposit at a move-out pays amounts owed but not yet due is the question pending with Kyle. SCN-0223 (`:413`) treats Kyle 10-30, answer 1 as only the *provisional* basis for it.
- Labelling the same reading "settled by rule" here contradicts SCN-0223.

**Fix:** mark the fee part provisional on that pending question (same answer, provisionally yes). Also say how the fees reach a bill. `enforce_invoice_application` (45886) applies money only to an issued, unvoided bill's positive line. So the $4.30 waits as a credit until a bill carries the charge, presumably a post-closure bill as in SCN-0182 (c).

### 7. Pecan Flat's collections day depends on the due date of the bill carrying the fees; SCN-0228 never names it

**Where:**
- `cast.md:25`: the collections setting, "30 days after the final bill's due date, **or after the due date of the bill carrying the amount if that is later**".
- `account-lifecycle.md:488`: SCN-0228 (a) sends the $27.70 of fees on Sat Jul 31, counted from the final bill's due date alone.

**Fix:** name the bill that carries the fees (issued in June, due Thu Jul 1, if that is the intent), so Jul 31 follows from the cast and a test can assert it. The same applies to (b)'s $20.00, $25.00 and $7.00.

### 8. "Pecan Flat mails refund cheques on Fridays" is new, and it contradicts SCN-0225

**Where:**
- `account-lifecycle.md:483`: SCN-0228's Given, "Pecan Flat mails its refund checks on Fridays (**invented**)".
- `:435`: SCN-0225, the same move-out (Tue Jun 8), with PF-24's refund "recorded as paid Thu Jun 10".
- `cast.md` §1 does not record the practice.

**Why it matters:** as a fact about the utility, it makes SCN-0225's Thursday payment impossible.

**Fix:** either state it as PF-25's case only ("this refund was mailed on Fri Jun 11"), or put it in the cast and re-date SCN-0225. Tie this to the decision in finding 1.

### 9. In SCN-0230 (b) the account goes to final billed with no final bill; the status table's entry rule isn't met

**Where:** `account-lifecycle.md:518`, "the core moves it **active → final billed** (reason: the landlord's agreement ended), citing that bill". "That bill" is the ordinary Oct 16 bill for the Oct 2 – 15 spell.

**Why it matters:**
- The status table (`:17`) defines final billed as "its last premise's final bill has been issued".
- active → closed is allowed only "for an account that never held a premise" (`:15`).

**Fix:** say whether the end of a landlord's agreement with no holding open issues a $0.00 final bill, or extends the table so that final billed may cite the last spell's bill. Either is bookkeeping, settled by rule, but the table should carry it.

### 10. A dispute after the close is a new way into final billed; the status table doesn't list it

**Where:**
- `account-lifecycle.md:495` and `:502`: SCN-0229, closed → final billed "(reason: dispute of the final bill received)".
- The table's "enters from closed" list (`:17`) covers only "anything that makes a closed account owe or be owed again".

**Why it matters:** on Feb 17 nothing is owed or owing yet. Only in (a) does a credit appear, and only on Feb 25.

**Fix:** add "a dispute of its final bill received" to the table's list. It is consistent with the "closed" definition at `:19` ("no open dispute").

### 11. Gap: SCN-0230 avoids the case a test most needs, an agreement that ends while the landlord holds a house

**Where:** `account-lifecycle.md:514` and `:518`. (b) deliberately removes the Nov 20 – 30 spell.

**What's missing:** the case where the agreement ends mid-spell (say notice ends it on Dec 1 while the Nov 20 spell runs to Dec 5, or the agreement ends on Nov 25). A test needs to know:
- whether the holding ends with the agreement;
- what reading closes it, and whether the house turns vacant before a tenant arrives;
- whether a final bill is issued for the part-spell;
- whether the deposit pays that bill before the rest is refunded.

That is the ordinary end for a landlord. Add a (d), or name it in the "Not yet written" line.

---

## Nits

### 12. SCN-0226 (c) calls BB-58's holding "recorded ahead of its start, that never began" (`:451`, `:460`, finding 21 at `:547`)

The holding was recorded from Jun 11 and withdrawn on Jun 14, so its start date had already passed. What did not happen is the buyer's possession, not the date. A test of "withdraw a holding before its start" and one of "withdraw a holding whose start has passed but that never took effect" are different. Say which one this is: the second. Finding 21 should cover it.

### 13. SCN-0229 cites SCN-0140 for "a re-read that finds the city's reading wrong costs nothing" (`:495`)

SCN-0140 is Pecan Flat's re-read fee (`cast.md:34`, Stinnett). Bluebonnet's cast has no re-read fee at all. Cite the absence of a fee in Bluebonnet's tariff. Keep SCN-0140 for the "void and rebill, never left to catch up" point, which it does settle (Kyle 11-03, answer 8).

### 14. SCN-0229 cites `cash.md` SCN-0088 for "refunded as any credit" (`:495`)

SCN-0088 covers a refund cheque that comes back. A credit refunded is SCN-0083.

### 15. SCN-0229 (c): the dispute is raised on Feb 5, before the final bill exists (`:503`)

Say that the dispute names the move-out reading. The built table needs a bill or a reading (53956).

### 16. SCN-0227 (b): the holding starts "Fri Jun 25, the day after the owner's word" (`:474`)

The owner's word came on Thu Jun 24, a workday. Say whether BB-60 asked for Jun 25, or why not Jun 24 itself, so the start day isn't read as a rule.

### 17. SCN-0227 (c): under the setting, the first keyed move-in is also the core's error, not only the second (`:475`)

Neither applicant should be set up until the owner names one. The database's proposed overlap refusal catches only the second.

### 18. SCN-0227: BB-60's $250 was paid by card; the scenario doesn't say how it goes back (`:468`, `:473`)

Name the route — back to the card, or by cheque — or say it is not under test.

### 19. Shorthand without its meaning

`:505` and `:551` use "K-27" as a bare code ("K-27's question with Kyle"; "(K-27, SCN-0229)"). Say what it is in the sentence: whether the deposit at a move-out pays an amount owed but not yet due, or one a dispute rule shelters.

### 20. Settings with no default are stated for only some of the three cast utilities

- "A refund once started" is stated for Pecan Flat and Bluebonnet but not for Gulf Plains.
- "Two applicants for one house" is stated only for Bluebonnet.

Finding 20 says "the cast's two" while the cast has three utilities. Either state each setting for each utility, or say the scenarios at the others don't reach it yet.

### 21. SCN-0228 (a) and (b) are silent on the penalty for Jun 2

SCN-0225 (`:440`) states that no Jun 2 penalty is charged, as SCN-0215's open question (1) leaves it. (a) and (b) here leave it implicit. Since that question is listed as Open in the status line (`:480`), say "no penalty for Jun 2, provisionally" in the figures, as SCN-0225 does.

### 22. SCN-0226 (a): "From Jun 17 BB-57 holds no deposit" (`:458`)

From Jun 11 the money is already committed to the refund and can pay nothing (the guard at 36415). "Holds no deposit that can pay anything from Jun 11" is the accurate reading.

---

## Gaps a test would need (beyond finding 11)

- **SCN-0229**: a re-read that finds the move-out reading keyed too **low**. The rebill is then higher and the closed account owes again, which is SCN-0182 (c)'s post-closure path, reached through a dispute.
- **SCN-0228**: the check comes back after the 10th but before the refund is started (the $20.00 late fee plus the deposit still able to pay). It is the combination of (a) and (b), and the figures differ: the deposit's $68.60 pays $64.30 and $4.30, leaving $20.70 + $7.00 + $20.00 = $47.70. This is the same as (c), which could simply say so.

---

## Verdict

**Not ready.** Two things block:
- SCN-0226 and 0228 give "recorded paid" a meaning that contradicts SCN-0186, item 9, SCN-0088 and SCN-0225, and SCN-0228 (b)'s premise depends on it.
- Whether a started refund may be stopped is a money question that also conflicts with a standing rule and with §7.45's words. It should be Open for Kyle with the provisional "goes out", not settled as a utility setting.

Both fixes are small. With them and the should-fix items (the weekday, the deposit-again conflict with SCN-0190, the city "fell due" record that can't exist, the pending question on amounts not yet due, the collections date, the Friday mailing, and two status-table entries), the section would be ready.
