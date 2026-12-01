# Review (Fable): the account's life, SCN-0181 – 0190, round 13

Reviewed at commit 7d0ecea: `scenarios/account-lifecycle.md`, the new cast rows and the February 2027 gas cost figure, SCN-0073 (e), the SCN-0009 pointer. Read-only; nothing in the repo was edited except this report. I did not read the other reviewers' reports.

**Verdict: not yet.** Every dollar figure and every weekday is right. Four claims are wrong (three about what is built or cited, one a set of givens that contradicts the deposits family), and the proposed status table does not yet fit four of its own scenarios.

## What was checked and holds

- **Arithmetic** (recomputed with half-up rounding per line, tax on the sum of rounded lines): SCN-0181 $98.09 / refund $51.91 / BB-31 $14.33; SCN-0182 $115.75 / refund $134.25; SCN-0183 $142.65, $42.65 left, penalty $4.27 twice, $51.19; SCN-0184 $37.26 and $48.99 (shares $7.26 + $7.74 = $15.00); SCN-0185 $6.04 / refund $93.96, $12.00 (adjustment $4.07), $11.10, minimum shares $3.33 + $12.00 + $4.67 = $20.00; SCN-0186 $30.98 / refund $219.02, the 1.6 / 1.5 Mcf split; SCN-0187 $105.00, $90.00, $44.76, $239.76, $5.25. All correct.
- **Dates:** all 43 weekdays named are right; every due date (15 days with the weekend shift at Bluebonnet, 20 days at Gulf Plains, the 1st at Pecan Flat) and every day count (27/31, 4/31, 21/31, 8/31, 25/30, 5 + 18 + 7 = 30, 15/31 and 16/31) is right. Gulf Plains' day convention (the reading of the 1st opens the calendar month) matches SCN-0168.
- **Law text:** §7.45(5)(F)(i) is quoted exactly (`tac7-45.txt:416-422`); (3)(C)(vi) says what SCN-0187 says (`:245-247`).
- **Rulings:** R-10's three holder states and "the account stays open while the customer moves" are R-10's words (GBM `kyle-decisions-2026-10-15…md:41`). R-08's hold names shutoff and collections only, as Open (2) of SCN-0187 says (`:35`).
- **Built guards** (`sql/tu.sql`, one live definition of `enforce_customer_lifecycle`, 17783-17828): five values; a reason on every change; the database writes the history itself; closed reopens only to active (17801); no close while a deposit is held, partly applied, applied or awaiting refund (17806); nothing checked on insert, so an account can be born closed (17788-17794). The bill names its premise unless consolidated (1688). The boundary reading flag (3545, 3593). The part-month setting (4605, 4214). Seasonal order types (4523). Removal of a meter ends its installation (841-907). The two summary views filter on active and final billed (compliance 11917-11956, payment health 3916-3976), so a collections account drops out: SCN-0183's gap is right, and the old move-out workflow's opposite claim (its Alt 4) was the wrong one.
- **SCN-0073 (e)**: the void refuses a draft and accepts a held bill (43476), and a bill voided from held posts nothing (43532-43536). Correct, except the last clause (finding 9).
- **Plain language:** no table or column names in the scenario text.

## Blocking

**1. Gulf Plains' deposits would already have been refunded (SCN-0184, 0187; cast GP-18, GP-19; likely SCN-0190 GP-21 and SCN-0181 BB-30).**
GP-18 and GP-19 each hold "a $200.00 cash deposit posted Jan 15, 2026". Where §7.45 binds, the deposit is refunded automatically once twelve consecutive bills are paid with no more than two late (§7.45(5)(F)(ii), `tac7-45.txt:423-429`; `deposits.md` SCN-0057). Gulf Plains bills on the 5th: the twelfth bill is Jan 5, 2027. SCN-0184 says GP-18 "has paid its February bill" (its fourteenth); SCN-0187's first unpaid bill is the thirteenth. So in March 2027 neither would hold a deposit, and SCN-0184's whole point (the deposit stays through a transfer) and SCN-0187's application of the deposit have nothing to act on. GP-21's deposit has no date at all. The same at Bluebonnet for BB-30, "held its house since 2025" with a $150 deposit in February 2027: Bluebonnet's twelve-month route credits it back automatically (SCN-0007).
*Fix:* post each deposit less than twelve bills before the scenario (for example service taken and deposit posted Aug 14, 2026), in the scenario and in `cast.md`; give GP-21 and every Bluebonnet customer here a posting date. Then SCN-0187's interest can be worked (finding 6).

**2. SCN-0184 (b) and "What this family found" item 4 misstate what is built for an inactive account's deposit.**
The text says "the built deposit-refund check counts an inactive account … so it would list GP-18's deposit as owed back on Mar 16". The check that listed deposits (the refund-due view, tu.sql 18315) was dropped by the deposits rewrite (36602-36603). What survives is one row of vocabulary (31557): a return that falls due "because the account closed" may rest on a status change to closed, final billed or inactive. Nothing lists or raises anything by itself; the core decides and writes the due record. The risk is real (the Texas return rule names that reason, 34526, so a core following the vocabulary would treat a move to inactive as an account closing), but the sentence describes a mechanism that no longer exists. The brief repeats the stale pointer.
*Fix:* "the database accepts a move to inactive as grounds for a return falling due (whether inactive belongs is Kyle's open question from the deposits work); the core must not treat a gap in a transfer as one". Same rewording in item 4.

**3. "No forwarding address can be recorded today" (SCN-0182 (c), SCN-0186, found item 7) is not so.**
The customer's record carries its own mailing address, separate from the premise's (tu.sql 2486-2491). An operator can put the forwarding address there today. What is missing is narrower: the change is not dated or logged (the logged attributes at 17882 do not include the address), nothing marks it as a forwarding address, and the move-out does not ask for one.
*Fix:* say that; and in SCN-0186 make "the only address on file is the house" a given (BB-33 left none), not a schema limit.

**4. SCN-0184 cites the wrong answer of Kyle's.**
"Kyle 11-03, answer 4 (one deposit balance per account)", in Sources and in Open (2). Answer 4 is city sales tax on residential gas. One deposit balance per account is answer 15 (GBM `kyle-decisions-2026-11-03-scenario-batch-1.md:29`), which also quotes the very clause SCN-0184 rests on ("no additional deposit may be demanded unless permitted by these rules"). The brief has the same slip.
*Fix:* answer 15, both places.

## Should-fix

**5. The proposed status table does not fit four scenarios.**
- *Inactive* is defined as "owes and is owed nothing", but in SCN-0184 (b) GP-18 goes inactive on Mar 16, the day house A's $37.26 final bill is issued (due Apr 5), holding a $200 deposit. Fix the meaning: "holds no premise; its last premise's final bill may be unpaid and not yet due; its deposit is kept".
- *Inactive* leaves only to active or closed. If GP-18 never moves into B, or never pays A's bill, the deposit must be applied and the balance chased: the table needs inactive → final billed.
- *Closed → final billed* is proposed only "for a post-closure bill". The same move is needed for anything that makes a closed account owe or be owed again, and three are already written: a final payment that comes back after the close; a refund check that comes back (SCN-0186, `cash.md` SCN-0088 (a) leaves a closed account with a $14.17 credit); a final bill corrected after the close (SCN-0155 (b) and (b′), 0167, 0168 (b′): under this table those accounts closed when the refund was recorded, weeks before the correction). Either widen the reason, or say an account whose final bill rests on an estimated reading stays final billed until the correction.
- SCN-0188 (b) says closed → final billed is "Refused (built)" with no qualifier, while SCN-0182 (c) proposes to allow it. A test cannot hold both. Say: refused today; under the proposal refused here because no post-closure charge exists.
- *Collections* leaves only to closed. A customer in collections who returns under a payment agreement (§7.45(5)(B) allows service on a deferred payment agreement) has no move back to active.
- *Active* means "holds at least one premise, or is between two". An applicant between applying and its first holding (BB-34, Mar 22 – 23) fits neither; add it.
- A death (SCN-0187) appears nowhere in the table. R-08 calls it "a customer status with a date"; the scenario records the account "deceased" while it keeps billing. Say whether it is a sixth value or a dated marker beside the five (the scenario implies the second).
- The table is offered to Kyle whole. Most of it is bookkeeping that Ryan's standing rule settles without him. What is his: when an unpaid final balance becomes "collections" (the day after the due date, as here, or later), and whether inactive is grounds for returning a deposit.

**6. SCN-0187 cannot be built as a test, and three of its choices are unlabelled readings.**
- No figure for the deposit's interest, for what is left owing, or for who gets what. With the dates as written: Jan 15 – Dec 31, 2026 at 3% is 351 days, $5.77; Jan 1 – Mar 15, 2027 at 2.5% is 74 days, $1.01; $6.78 in all (rates from SCN-0043). Whether the interest is netted against the $39.76 still owed or paid out separately (SCN-0044 pays it out separately) is unstated. Rework after finding 1.
- GP-19's account status after Mar 16 is never stated (final billed; then what, with a balance owed by a dead customer?). The scenario ends the hold on Mar 15 while GP-19's account still owes. R-08 holds "until the account is changed over to a family member"; here it is not changed over, GP-20 gets a new account, and the debt stays behind. Ending the hold lets collections start against the estate. Keep the hold on the deceased's account (fail toward protection) or add it to Open (1).
- A new account for the spouse, not the same account renamed, is this stream's choice (R-08's words lean the other way; CI-085 leaves it to the utility). It decides where the balance and deposit sit, so label it and tie it to Open (1) and (3).
- "A death certificate or obituary, and a will, conservatorship or spouse's documents" is one reading of R-08's "death certificate, obituary, and a will, conservatorship, or spouse documentation". Label it as a reading.
- The $5.25 penalty is "not posted while the hold stands". Say whether it posts once the hold ends, since the January bill is still unpaid then.
- Open (3) asks about a deposit larger than the balance, which is not this scenario's case; Open (4) (is the review raised again each month) is not money or law. Settle (4) by rule: one exception that stays open until resolved.
- "A month" for the review: say calendar month (Feb 9 → Mar 9, raised Mar 10).

**7. SCN-0182 (b) settles a law question and a rule conflict without marking either.**
At Bluebonnet the deposit refund "waits" for an open order with no limit of time, against the standing rule that a refund is never held back; give it a bound (an order open more than a few days stops holding the bill). At Gulf Plains the scenario says the core issues the final bill without waiting, because the refund must be prompt. That reads §7.45(5)(F)(i) against the rule that a final bill waits for pending charges: a conflict of rules resting on a reading of law. Mark it "this stream's reading" and put it in batch 10.

**8. SCN-0190: the same deposit question exists at Bluebonnet, and three claims need marking.**
- Bluebonnet's tariff calls a summer shut-off "disconnected" and refunds the deposit "at disconnection" (`cast.md` §2). By the tariff's own words BB-37's deposit may fall due on May 17; (a) says "untouched" with no flag. Extend the Open to both utilities, as SCN-0184's Open (2) does for a transfer.
- For Kyle's question, add two pieces of the rule that bear on it: §7.45(5)(D) lets a utility take a deposit for "temporary or seasonal service" (`tac7-45.txt:399-402`), and (4)(F) uses "disconnection" of one the customer requests (`:313-318`), which cuts against the stream's reading.
- "The route records it as off, not as an estimate": the route's skip reasons have no such value (tu.sql 11493: no access, locked gate, dog, hazard, damaged, refused, weather, other). Mark not built.
- "The June – September bills": by issue date the four bills with no usage are July – October (Jul 16 to Oct 16); the bill issued Jun 16 carries May 16 – 17. Name each bill by its period, say which carries each $50.00, and give BB-37's read day.
- "The months off still count" toward the refund is called a reading; it decides when money goes back. "A refund is never held back" settles it: label it settled by rule.

**9. SCN-0073 (e): the last clause names a path that does not exist.**
"…or deleted once its read is released". A locked reading can leave "locked" only inside the void (tu.sql 55282-55298), and the void leaves the bill void, which cannot be deleted (38583). So hold-then-void is the only way. Drop the clause.

**10. SCN-0185: PF-16's status rests on a fact not given.**
"PF-16's account does not change status: it holds other premises." The givens say PF-16 owns three houses and takes the gas *between tenants*; nothing says it holds one now. If all three are let, PF-16 holds nothing: inactive by the table, or final billed each time a gap ends. State that a landlord's account with a standing agreement stays active while the agreement is in force, and add it to the table's meaning of active.
Also: "today a single undated yes or no on the tenant's account" is half right. The tenant's account also names the landlord's account (tu.sql 2493), and changes to the yes/no are logged with their time (17882). What is missing is the premises, the dates of each held period and the agreement. PF-15's status moves, the refund's date and the date the agreement ends in (c) are not given.

**11. SCN-0183: three things a test needs.**
- When the $0.00 deposit refund is recorded (the deposit is used up on Dec 10; the close on Feb 10 is refused until it is: SCN-0044).
- Whether Pecan Flat's $20.00 charge of the 10th (`cast.md` §1, "a $20 service charge is added and service is cut off") is added on Jan 10 to an account with no service. That is money and the tariff's own words: one line to Kyle, or a stated reading.
- In (c), that the $4.27 keeps posting every month until a write-off (Pecan Flat charges every month an amount stays unpaid). And "Pecan Flat has set no write-off age" belongs in `cast.md`.

**12. Status "on a past date" (SCN-0181 (d), SCN-0188 (a), the common section).**
The history stamps the server's clock when the change is keyed (17813), not a business date. "Its value on a past date can be read back" is true only for the day it was keyed: a move-out keyed late (SCN-0186, a death learned six days on) reads back on the keying day. And a test cannot produce "final billed on Feb 12, 2027" through the database, because the stamp cannot be set. Say the history is by recording time, and add the missing business date to the findings.

**13. SCN-0189: no figures, and one unbuilt record unmarked.**
No usage and no final bill are given (May 16 – Jun 13 is 29 of 31 days), so "a final bill from the removal reading and the deposit settled as SCN-0181" asserts nothing; work it or say it is out of scope, and say whether a fire-damaged meter's reading is trusted (SCN-0150 covers a destroyed meter). "Recorded with the date and the reason": a premise's status has no history today, and that is not among the "refusals" the Status line calls not built. Say the street shut-off carries no $50.00 fee (not at the customer's request).

## Nits

14. SCN-0184: B's first bill has no due date (Apr 25 is a Sunday; Gulf Plains has no weekend rule in the cast). SCN-0186: no refund date.
15. SCN-0181 (d): "on Feb 12" depends on the time of day; say "at the end of".
16. SCN-0187: bills "keep coming in GP-19's name" to the widow; CI-085 warns about customer-directed notices to a deceased customer. Say which papers stop.

## Gaps (within the cast)

- A disconnection for non-payment followed by a move-out or abandonment (an active account in arrears, gas cut, never reconnected: when does it become final billed, and does Pecan Flat's extra deposit rule count it).
- A move-in at a premise whose previous holder left a balance: §7.45(3)(C)(i) and (4)(E)(i) bar refusing or cutting off the new customer; nothing here tests it.
- A customer with two premises closing one (the account stays active, one final bill, the deposit kept): SCN-0184 (a) is close but is a move.
- A deposit on a landlord's account across many short held periods.
- A no-notice departure where no applicant ever arrives.
- A move-out while a dispute or a protection is open (the table forbids closing with an open dispute; nothing shows it).
- A final payment that bounces after the close (finding 5).
