# Fable review: account's life SCN-0220 – 0225, round 30 (2026-12-29)

Reviewed: `scenarios/account-lifecycle.md` lines 349 – 466 (SCN-0220 – 0225, findings 17 – 19, the "Not yet written" line) and `scenarios/cast.md` (BB-55, BB-56, PF-22 – 24, GP-32 – 34, Pecan Flat's "Deposit refund" row), commit c78610d. Read against the family's earlier scenarios (0183, 0186, 0191, 0214, 0215, 0218), `disputes.md` (0174, 0176, 0178, the common section), `cash.md` SCN-0084, and the last definitions in `sql/tu.sql`.

**Verdict: not ready.** 2 blocking, 9 should-fix, 8 nits.

What checked out is listed at the end.

---

## Blocking

### B1. SCN-0222 (b): the reading that ends the seller's holding is taken the day before anyone asks for it

`account-lifecycle.md:393` has GP-32 agree **on Thu Jun 10** to end its service on **Wed Jun 9**. `:397` then says "the final-reading order is moved to Jun 9 and the reading taken that day closes GP-32's day". On Jun 10 nobody can take a reading on Jun 9, so the main outcome can never happen, and only the fallback sentence ("If the Jun 9 reading cannot be had, the June period is shared by days ... with Kyle") could ever run. A test written from this has no reachable expected result.

The family's own day convention gives a clean fix (`:7` of the common section: "A reading that starts a holding at a premise no one holds that day opens its day"): GP-32's holding is amended to end Jun 9, the house is then held by no one on Jun 10, and the reading taken **Jun 10** opens GP-33's day and is the boundary. Either state that, or move GP-32's written agreement to Jun 9 or earlier. Also say whether an end date may be set in the past at all (the rule at `:389` says only "brought forward"), since this case does exactly that.

### B2. SCN-0223: the "Built" claim stops at v5.4.2-33, and the later built payment-plan rules decide two of its outcomes

The scenario and the section intro (`:351`, `:401`) describe payment plans "as built (v5.4.2-33)". `sql/tu.sql` also carries v5.4.2-35, mirrored:

- A plan that is not a history load is activated only if it cites its plan law row and the utility's plan tariff row (`require_payment_plan_rules`, `sql/tu.sql:64261`, check R5b at `:64291`).
- The utility's plan tariff row states what breaks a plan (how many missed installments, new arrears, late current bills), the days of grace, and **whether the whole balance falls due on a break** (`on_breach.full_balance_due`, `sql/tu.sql:62741 – 62770`; table comment `:63129`: "The core records a break only once the grace has run").

Against that:

1. `:411` says "the plan's written terms say nothing, **invented**". GP-34's plan (Mar 1, 2027, not a load) cannot exist without Gulf Plains' plan tariff row, and that row must say whether the whole balance falls due on a break. Gulf Plains' row is not in `cast.md`. The cast rule ("If a scenario needs a fact the cast doesn't have, add it here first") applies.
2. `:410` says "a missed installment breaches the plan ... and what was left of it then follows the final balance". Whether one missed installment breaks it, after how many days of grace, and whether the rest then falls due are the tariff row's terms, not a given. The dates of the break in (b) cannot be tested without them.
3. `:410` lets the final bill go unpaid, take its penalty on Jul 7 and go to collections on Sep 4 while "the plan stays active". The plan requires current bills to be paid (the Given, `:404`; §7.45(2)(D)(i); `payment_plan_terms.current_bills_required`, `sql/tu.sql:58260`). An unpaid final bill is a current bill unpaid, which is one of the built break causes (`new_arrears`, `late_payments`; `sql/tu.sql:58608 – 58640`). The scenario should say whether the unpaid final bill breaks the plan, and it cannot both stay "kept" and sit beside a bill in collections without saying why.

The Open for Kyle (`:411`) is still a real question (may the rest fall due at a move-out with no break), but it should be asked knowing the tariff row already has a "whole balance falls due on a break" term, and the provisional outcome should be worked from a stated Gulf Plains row.

---

## Should-fix

### S1. SCN-0220: whether the deposit pays a disputed amount under the platform default is a money question, and the scenario's own family says the default does not stop it

The rule (`:356`) is labelled "settled by rule" and says the disputed $40.00 "is not due" so the deposit does not pay it. Three things cut against treating that as bookkeeping:

- The platform default stops three acts only: the late fee, ordering a disconnection, carrying one out; "not notices, collections referral or credit reporting" (`disputes.md:7`). Applying a deposit is not on the list.
- This family's own preamble says a dispute's determination "shelters its amount from the acts its rule lists, and only those" (`account-lifecycle.md:254`), and SCN-0218 leaves this very case unwritten: "Where a dispute rule shelters the amount from collection (a rule that stops the deposit's use ...), the deposit's share is that rule's: not written here" (`:332`).
- A protected amount is still payable: an ordinary payment reaches it in the second tier (`disputes.md` SCN-0174 (d), SCN-0180).

So the outcome decides where $40.00 sits (with the city, or with a customer who has left and may not be found), under a default that is Ryan's ruling. The outcome chosen protects the customer and is the right provisional one; the label should be **Open (Ryan: the default is his)** with "the deposit does not pay it" as the provisional reading, and "The other reading" (`:368`) kept as the alternative.

### S2. The three scenarios do not share one rule for what a deposit pays at a move-out

- SCN-0220 (`:356`): "the deposit pays what is owed and due"; an amount not yet due is not paid; the other reading is rejected because "it uses the customer's money for an amount the rule says is not yet owed" (`:368`).
- SCN-0220 (a) (`:364`) and SCN-0224 (a) (`:424`): the deposit pays the final bill on the day it is issued, though it is due Jul 1.
- SCN-0223 (a) (`:409`): the deposit pays three installments due Jul 1, Aug 1 and Sep 1.
- `cast.md:28` (Pecan Flat): "the final bill and whatever else is owed and due".

"Due" is therefore not the test in two of three. State the principle precisely once (for example: everything billed, whether or not its due date has come, except an amount a dispute rule protects), and add the case that separates the readings: a dispute decided against the customer **before** the move-out, with the amount waiting for "the next regular bill" (owed, no longer protected, not yet due) when the deposit is settled.

### S3. SCN-0223 (a): paying installments that are not yet due out of the deposit is a reading of law, and should be Open with Kyle beside (b)

`:402` reads §7.45(5)(F)(i)'s "unpaid bills for service furnished" to include installments not yet due (*this stream's reading*), and (a) (`:409`) is then stated as the outcome with no provisional mark. It is the same question as the Open in (b) (`:411`): may a move-out bring the rest of the plan forward. If Kyle answers "the schedule must be kept", (a) falls with it: the customer would be owed $161.60 plus interest, and the plan would go on. It also sits against the standing rule that a refund is never held back. Mark (a) provisional, add it to the question, and give the other reading's figures ($200.00 − $38.40 = $161.60 refunded, plus interest; plan kept).

### S4. SCN-0223 (c): at Gulf Plains a medical hold does not exist "instead of a plan"

`:406` sets (c) as "instead of a plan, GP-34 has a medical hold in force". Where §7.45 binds, the hold is for a **delinquent** residential customer, lasts **20 days** from the utility's receipt of the request and the doctor's statement, and "the customer who makes such request shall sign an installment agreement" (§7.45(4)(H); `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:321 – 334`). The schema has the link built: a medical hold may name its installment agreement, a payment plan of the same customer (`sql/tu.sql:58248`, check P6a at `:58429`). So (c) needs: the delinquent bill, the day the request was received (to show the hold is inside its 20 days on Jun 15), and the installment agreement, which then meets (a) or (b). As written, (c)'s "its final bill follows the ordinary path" skips the agreement the law requires.

### S5. SCN-0224 (b) and finding 19: the execution is not "checked only against the premise's current customer"

`:425` and `:464` say that today the execution passes because the premise still names PF-23. That check exists (`enforce_field_visit`, F2g, `sql/tu.sql:57732 – 57741`), but it is not the only one. An execution must also cite its own "carry out the disconnection" decision, recorded by the core, eligible, live, and covering the day of the visit (`:57681 – 57686`; `collections_act_check`, `:56583`, checks A3, A4, A6), and is refused if any live decision for the order at that location has since turned blocked (F2h, `:57704 – 57711`).

So today there is already a built way to stop the crew: when PF-23's move-out is recorded, the core records a blocked decision for the order (and writes no eligible decision to carry it out), and the database refuses the visit. The scenario should say:

- (a): besides cancelling the order, the core records the blocked decision (so a visit keyed against a stale order is refused).
- (b): "accepted today" only if the core still writes an eligible decision on Jun 10; the gap is that the core is not made to look at the move-out, and that the premise check cannot see it. Finding 19 should be reworded to that.

Also `:425` "with the $20.00 charge likely to follow" is not testable. Say whether it is charged (it is the Open with Kyle from SCN-0183, so: provisionally not).

### S6. SCN-0222 (a): who pays for the buyer's first six days is the question SCN-0186 sends to Kyle, here settled by rule

`:396`: GP-33 owns and lives in the house from Jun 10, is refused a holding until Jun 16, and GP-32 "is billed through Jun 15 for whatever is burned in the house meanwhile". SCN-0186 has the same shape (a newcomer in the house before the old holding ends) and asks Kyle "Who pays for Mar 20 – 23?" (`:147`), using "the customer of record" only until he answers. SCN-0222's rule (`:389`) is labelled "settled by rule" with no mention of that Open. Billing one person for gas another burned is a money question; the no-overlap rule is bookkeeping, the bill is not. Mark the billing of Jun 10 – 15 provisional under SCN-0186's Open. Gulf Plains is also where §7.45(3) lists the grounds for refusing an applicant; "the last customer's notice has not run out" is not obviously one, which is a reason to ask rather than settle.

### S7. SCN-0221 (c): states as settled a point this family has open with Kyle, and drops SCN-0191's supervisor flag

`:382`: BB-56 "is served without paying it, and is not asked to (§552.0025(a)); its having lived there does not change that". SCN-0191 asks Kyle exactly this: "whether 'another customer' reaches a household member who stays in the house" (`:233`, batch 10, question 12). Cite the Open and mark the sentence provisional.

SCN-0191 (c) (`:232`) also has the core flag an application for a supervisor when "the applicant shared the household (an earlier joint holder or a contact on the old account)". BB-56 is a contact on the old account. SCN-0221 should say whether the flag is raised at a city (where the answer is "served whatever the supervisor finds") or not; a test of (a) and (c) needs one or the other.

### S8. SCN-0225: the ordinary penalty of Jul 2 is missing, and the amount sent to collections is not stated

PF-24 "pays nothing more" (`:434`). The May bill's $64.30 is owed again from Jun 14 and unpaid on Thu Jul 1, so Pecan Flat's monthly penalty posts Fri Jul 2 (`cast.md:24`; SCN-0183 (b)): at least 10% × $64.30 = **$6.43**, more if the fees are in the base (SCN-0084's Open). That is not SCN-0215's open question (1), which is about the penalty for the 1st the check was thought to have paid (here Jun 2). `:439` then sends "it" to collections on Jul 31 with no figure. State the Jul 2 penalty and the total sent, as SCN-0215 (b) does for Aug 2.

Smaller, same scenario: the $20.00 late fee "after the 10th" (`:437`) is itself *this stream's reading* with an Open for Kyle (`cash.md:100`); the header (`:429`) lists only the 10% penalty as open. Mark the $20.00 provisional too.

### S9. SCN-0220 (d): "as (b)" brings in a close that the proposal forbids

`:367` says the $40.00 falls due Aug 1 "as (b) ... while the dispute stays open". (b) ends "Paid by Aug 1: the account closes that day" (`:365`). In (d) the dispute is still open, and the proposal is "closed only with no open dispute" (`:355`, finding 16). State (d)'s own ending: paid, the account stays final billed until the dispute is decided; unpaid, say whether it is sent to collections on Aug 31 with the dispute open (the default does not stop a referral, `disputes.md:7`, so it is; say so, since it is the harshest thing in the scenario).

---

## Nits

- **N1. SCN-0221 (d)** (`:383`) gives no dated result. With BB-55 silent, when does its holding end, on which reading, and is the bill the same $46.15? Under SCN-0186's rule the holding ends at the reading that starts BB-56's; say which day that is.
- **N2. SCN-0221 rule** (`:373`): "and owes nothing on it" is a statement about liability, while the gap line (`:384`) says joint liability "is not asked here". Soften to "the platform records no debt of the contact's".
- **N3. SCN-0222 rule** (`:389`): a move-out date is changed "only by the holder, in writing", while notice itself is taken by phone in SCN-0224 (`:419`). Say why the amendment needs writing, or drop it.
- **N4. SCN-0223 Given** (`:404`): say that the bill issued Jun 5 for May (due Jun 25) was already paid on Jun 16; otherwise it is unpaid that day and the $188.40 is short. The Jul 7 penalty in (b) is not worked: 5% × $38.40 = $1.92. The deposit interest is "not worked here": a test of (a) needs the figure.
- **N5. SCN-0223 (a), (c)**: a plan's or a hold's end is dated by the server's UTC day (`sql/tu.sql:58511`, check S5a at `:58576`), so a supervisor keying it after 7:00 p.m. Central in June records Jun 17. The same trap as finding 14; worth one line.
- **N6. SCN-0223 citation**: the quoted words are §7.45(2)(D)(i), not (2)(D).
- **N7. SCN-0224 Given** (`:419`): the April bill was unpaid on May 10, Pecan Flat's cut-off day, yet the order is for Jun 10. Add a word on why (the notices), or a reader will think a cut-off and its $20.00 were missed. In (a) (`:424`) say which debts the $100.00 pays first: the Jul 2 penalty base (bills, never penalties) depends on it.
- **N8. "Not yet written"** (`:466`): the old line listed "two applicants or roommates". Roommates are SCN-0221; two applicants for the same vacant house on the same day is neither written nor carried forward. Also missing and worth listing: a check that comes back after the move-out but before the refund is recorded as paid (the refund started, not paid: may it be stopped?), and a dispute raised on the final bill itself after the deposit paid it.

---

## What checked out

- **Weekdays:** every date in the six scenarios is the weekday stated (2027: May 20 Thu, May 25 Tue, May 28 Fri, Jun 1 Tue, Jun 2 Wed, Jun 7 Mon … Jul 18 Sun, Jul 20 Tue, Jul 31 Sat, Aug 1 Sun, Aug 2 Mon, Aug 31 Tue, Sep 1 Wed, Sep 4 Sat; Oct 1, 2026 Thu; Mar 1, 2027 Mon).
- **SCN-0220:** day 60 from May 20 is Jul 18; the next bill after it is Jul 20, due Aug 1; $100 − $30 = $70; 10% × $40 = $4.00; Aug 31 is 30 days after Aug 1; the other reading's $70 / $30 / $40.
- **SCN-0221:** BB-56's first bill: 12.80 × 5 ÷ 31 = 2.0645, $2.06 (with $10.74, $12.80); 3.2560, $3.26; 5.8850, $5.89; $0.44; base $11.65; city 0.1165, $0.12; district 0.0291, $0.03; **$11.80**; due Jul 1. $250 − $46.15 = $203.85; Jun 26 moves to Mon Jun 28.
- **SCN-0223:** $150.00 + $38.40 = $188.40; $11.60; Jul 6 is 20 days after Jun 16; Sep 4 is 60 days after Jul 6.
- **SCN-0224:** $8.50, $14.50 (on $145.00, never the May penalty), $168.00, $190.00, $90.00; Jul 31.
- **SCN-0225:** $68.60; $64.30 + $25 + $7 + $20 = $116.30; Jul 31.
- **Built claims that hold:** the status guard is still -06's (`sql/tu.sql:17783`: a reason, closed reopens only to active, no close with a deposit held, applied or awaiting refund; nothing about disputes, so "today it could close" is right); a contact's "may make changes" is one yes/no column with no defined reach (`:2796`); a premise names one customer, required, undated; a disconnect order's moves before execution are free and "cancelled" is a status (`:57571`); a plan's breach for a missed installment names the installment (`:58608`); ending a payment plan or a medical hold as completed or cancelled is a supervisor's act with evidence (both program types are protective; `:58649 – 58662`), and a cancel needs no lapse notice (`:60336`).
- **Cast:** the eight customer rows match their scenarios; Pecan Flat's "Deposit refund" row is marked invented and points at SCN-0220 and 0224 (but see S2 for its wording).
