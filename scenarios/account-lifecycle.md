# The account's life

How an account starts, moves, ends and comes back, and who holds a premise on each day: moving out, a sale, a final bill, a deposit settled, an account closed, a final balance owed, a move between premises, a landlord between tenants, a departure with no notice, a death, a returning customer, a premise destroyed, a summer shut-off. Invariants: CI-120 (a premise outlives its occupants), CI-121 (the account's statuses and their moves), CI-122 (a move-in and a move-out produce their billing events), CI-124 (no final bill until pending charges are settled), CI-085 (a deceased customer's hold). A meter change at one premise (CI-123) is `gas-cost-zones-and-reads.md`'s (SCN-0144). Written **ahead of the schema** for who holds a premise and for a death (Ryan 2026-12-01: "start with the account's life"), as the gas family was: these scenarios are the specification for those records.

**Common to every scenario here.**
- **Who holds a premise** (Kyle 10-15, R-10; **not built**). A premise never changes. Who holds it is its own dated record: on any day each premise is **vacant**, **held by its owner**, or **held by a customer**, and no two holdings at one premise overlap. The account stays open while its customer moves between premises. Today a premise names exactly one customer, undated, and can never be vacant; a move-in overwrites the last one, so who held a premise on a past date survives only in its readings and bills (CI-120, partial).
- **The day of a move.** The move-out day belongs to the departing customer, and the next holder starts the day after. A reading taken on a day closes that day (as SCN-0146, 0155, 0164). The reading that is one customer's final and the next one's first is recorded once, marked as the boundary between them (built).
- **A bill is per premise** (built: a bill names its premise unless it is a consolidated bill). A move from one premise to another gives the old premise a final bill while the account goes on (SCN-0184).
- **What the account's status records** (built, v5.4.2-06): five values, *active*, *inactive*, *final billed*, *collections*, *closed*. Every change needs a reason, and the database writes the change, its reason, who made it and when into the account's history itself, so the status always agrees with the history and its value on a past date can be read back. Only two moves are refused: a closed account reopens only to active, and an account cannot close while its deposit is held, partly or wholly applied but not settled, or awaiting a refund (the refund, or a $0.00 refund when the deposit was used up, must be recorded first: SCN-0044). Nothing else is checked: an account can be created already closed, can close owing money or with charges pending, and moves freely between the other four. When the log was built (DECISION-LOG 2026-08-28, D-34) the rest of the table of moves was left to Kyle.
- **What the statuses mean, and which moves are allowed: this stream's proposal, Open with Kyle (batch 10).** No source defines the five values; the old move-out workflow called the move from final billed to closed "a trigger nobody has defined". Proposed:

| Status | Means | Enters from | Leaves to |
|---|---|---|---|
| active | the account holds at least one premise, or is between two in a move it asked for | (created), final billed, inactive, closed (built: closed reopens only here) | final billed, inactive |
| inactive | the account holds no premise, owes and is owed nothing, and stays open at the customer's request (a gap between two premises, SCN-0184 (b)) | active | active, closed |
| final billed | its last premise's final bill has been issued, and something may remain: the deposit to settle, a charge still pending, the final balance not yet due | active, closed (a charge found after closing, SCN-0182 (c): **refused today**) | active, collections, closed |
| collections | its final balance is past due and unpaid | final billed | closed |
| closed | nothing outstanding either way: no balance, no deposit, no credit, no charge pending, no open dispute | final billed, collections, inactive | active (built), final billed (proposed, SCN-0182) |

  Under the proposal the database would also refuse: creating an account in any status but active, except an account loaded from the utility's old system at go-live, marked as such (not built: nothing marks a go-live load today); collections from anything but final billed; and closed while anything is outstanding. Which of these the database enforces and which the core does is for the schema patch (the board).
- **The core decides** each move (CI-121: the core decides what is legal; the database checks the two built rules), orders the final reading, issues the final bill, settles the deposit (CI-122), and holds the final bill while a charge is pending (CI-124).
- **Rates and tax.** Bluebonnet's R-U and R-R rates, its gas cost adjustment by billing month (February 2027 **$0.62**, **invented**, added to `cast.md` §6 for this family), the part-month customer charge shared by the days of the billing period (SCN-0146, 0164), and, inside the city, the city's 1% and the crime-control district's 0.25% from Jan 1, 2027, both on residential gas (`cast.md` §2; `tax.md`). Pecan Flat's $9.00 per Mcf, its gas cost by billing month, its $20.00 minimum shared by days, no tax on residential gas. Gulf Plains' $15.00 a month, $4.10 per Mcf and $3.40 gas cost, no tax line, calendar-month periods read on the 1st. Kyle's 10-15 rounding: half-up to the cent on each line.
- **Dates** are 2026 – 2027 as stated. New customers: BB-30 – BB-37, PF-15 – PF-18, GP-18 – GP-21 (`cast.md`). Each scenario stands alone unless it says it continues another.

---

## Moving out

### SCN-0181 — A homeowner sells and moves out: final reading, final bill, deposit settled, account closed; the buyer starts the next day

*Status:* draft (2026-12-01). **Built:** the boundary reading marked between two customers; the part-month customer charge setting; the account's status history and its two guards; the deposit's application and refund (`deposits.md`). **Not built:** who holds the premise (R-10); the final bill itself is the core's (CI-122).
*Rule:* a move-out ends the customer's holding of the premise on the move-out day. A final reading is taken that day, the final bill is issued, and the deposit pays it first, the rest refunded (SCN-0009). The account becomes final billed when its last premise's final bill is issued, and closed when nothing is left outstanding. The premise keeps its zones, tax places and history for the next holder (CI-120). Sources: Kyle 10-15, R-10; Kyle 11-03, answer 13 (the deposit at disconnection); SCN-0009; SCN-0146 (the part-month customer charge); CI-120 – CI-122.

**Given** Bluebonnet. BB-30 (R-U, homeowner, inside the city west of Main, read on the 15th; deposit $150, no interest) has held its house since 2025; its January bill (Dec 16 – Jan 15) is paid. Its period runs Jan 16 – Feb 15, 31 days. It sells the house and moves out on Thu Feb 11, 2027; the final reading that day shows **9.6 Mcf** since Jan 15. BB-31, the buyer, takes service from Fri Feb 12 at that reading, without the gas going off; the Feb 15 route reading shows **1.4 Mcf** more.

**When** (a) the final bill is issued Fri Feb 12, and the deposit's remainder is refunded by check on Mon Feb 15; (b) on Fri Feb 12 an operator tries to close BB-30's account before the refund is recorded; (c) on Fri Feb 12 an operator records BB-31 as holding the house from Thu Feb 11; (d) in June a supervisor asks who held the house and what BB-30's account status was on Feb 1, Feb 12 and Feb 16.

**Then**
- **(a)** February's figure, $0.62. Jan 16 – Feb 11 is 27 of the period's 31 days:

| Line | Arithmetic | Amount |
|---|---|---|
| Customer charge | 12.80 × 27 ÷ 31 = 11.1484 | $11.15 |
| Distribution | 9.6 × $2.96 = 28.4160 | $28.42 |
| Commodity | 9.6 × $5.35 = 51.3600 | $51.36 |
| Gas cost adjustment | 9.6 × $0.62 = 5.9520 | $5.95 |
| City sales tax 1% | on $96.88: 0.9688 | $0.97 |
| Crime-control district 0.25% | on $96.88: 0.2422 | $0.24 |
| **Total** | | **$98.09** |

  Due 15 days after issue, Sat Feb 27, moved to Mon Mar 1. The deposit pays it on Feb 12: **$98.09** applied, **$51.91** refunded on Feb 15. The account becomes **final billed** on Feb 12 (reason: the final bill), and **closed** on Feb 15 once the refund is recorded (reason: settled).
- BB-31's first bill, Feb 12 – 15, issued Tue Feb 16: customer charge 12.80 × 4 ÷ 31 = 1.6516, so $1.65 (the two shares, $11.15 and $1.65, make the month's $12.80); distribution 1.4 × $2.96 = $4.14; commodity 1.4 × $5.35 = $7.49; gas cost 1.4 × $0.62 = $0.87; city 1% on $14.15 = $0.14; district 0.25% = 0.0354, $0.04: **$14.33**, due Wed Mar 3.
- The premise is held by BB-30 through Feb 11 and by BB-31 from Feb 12, with no gap and no overlap. It stays active, with its pressure zone and its tax places (city, county, district) unchanged: nothing is re-entered for BB-31. A gas-off and gas-on fee is not charged: the gas never went off (Bluebonnet charges $50 "at the customer's request").
- **(b)** Refused: the deposit is applied but not settled (built). It passes on Feb 15.
- **(c)** Refused: BB-31's holding would overlap BB-30's on Feb 11 (R-10; **not built**: today the premise simply names BB-31 from whenever the change is keyed, and BB-30's holding leaves no record of its own).
- **(d)** From the records: Feb 1, BB-30 held the house, account active; Feb 12, BB-31 held it, BB-30's account final billed; Feb 16, closed. The status answers come from the built history; who held the house on each day is **not built** (today: read from the boundary reading and the bills).

### SCN-0182 — A final bill waits for the gas-off charge, and a charge found after the account closed is billed, not dropped

*Status:* draft (2026-12-01). **Built:** a one-off charge is pending until billed; a closed account reopens only to active. **Core:** holding the final bill while a charge is pending (CI-124: "no schema guard"). **Not built:** reopening a closed account to final billed (refused today); a forwarding address.
*Rule:* a final bill is issued only after every charge pending for the account has been settled; a charge that surfaces after the final bill is billed on a bill of its own (a post-closure bill), never dropped. Sources: CI-124 ("a corrected final or a separate post-closure invoice, never silently dropped"); Bluebonnet's tariff (turn on or off at the customer's request $50, plus $25 after hours); SCN-0181.

**Given** Bluebonnet. BB-32 (R-U, renter, inside the city west of Main, read on the 15th; deposit $250) moves out on Fri Feb 5, 2027 and no one follows; it asks for the gas off that day. The field technician reads the meter, **6.3 Mcf** since Jan 15, and turns the gas off at 6:30 p.m. The turn-off order is completed that evening and its $50.00 charge is pending. Bluebonnet flags its gas lines taxable, not its service fees (**invented**; Open below). Jan 16 – Feb 5 is 21 of the period's 31 days.

**When** (a) the final bill is issued Sat Feb 6, the deposit is applied, the remainder refunded on Mon Feb 8 and the account closed; (b) instead, the turn-off order is still open on Feb 6; (c) on Mon Feb 22 a supervisor reviewing the order sees the turn-off was after hours, and the $25.00 surcharge was never keyed.

**Then**
- **(a)** Customer charge 12.80 × 21 ÷ 31 = 8.6710, $8.67; distribution 6.3 × $2.96 = 18.6480, $18.65; commodity 6.3 × $5.35 = 33.7050, $33.71; gas cost 6.3 × $0.62 = 3.9060, $3.91; city 1% on $64.94 = $0.65; district 0.25% = 0.16235, $0.16; gas-off at the customer's request $50.00: **$115.75**, due Mon Feb 22. The deposit pays it; **$134.25** is refunded Feb 8; the account goes final billed on Feb 6 and closed on Feb 8. The premise is vacant from Feb 6 (R-10, not built).
- **(b)** The final bill waits: an open move-out order may still bring a charge. It is issued the day after the order is completed, and the deposit's refund waits with it (Bluebonnet is a city system; at Gulf Plains the refund is prompt and automatic, §7.45(5)(F)(i), so the core issues the final bill without waiting and bills a later charge as in (c)).
- **(c)** The $25.00 is billed on a post-closure bill of its own, issued Tue Feb 23, due Wed Mar 10, to BB-32 at the last address on file (the house: no forwarding address can be recorded today, gap). It is not netted against the refund already paid, and the final bill is not voided: it was right for what was known (this stream's reading: an omitted fee is a new charge, not an error in the bill; the cancel-rebill rules are for a wrong bill). The account must leave closed while the $25.00 is owed: **refused today** (closed reopens only to active), so the core would have to record it as active, which misstates it (it holds no premise). Proposed: allow closed → final billed, with a reason naming the post-closure bill; closed again once it is paid.
- **Open (tax advisor, before go-live):** whether a gas-off fee carries the city and district sales tax (as SCN-0163's minimum adjustment).

### SCN-0183 — A final balance left unpaid: final billed, then collections, then closed when paid or written off

*Status:* draft (2026-12-01). **Built:** the penalty is the utility's own rule (Pecan Flat, `cast.md` §1); the write-off and its recovery (`periods-and-aging.md` SCN-0026, 0052). **Core:** the moves to collections and to closed; no late-fee rule is built (CI-054). **In review:** the collections acts (-26).
*Rule (this stream's proposal):* an account whose final balance passes its due date unpaid moves from final billed to collections; it closes when the balance is paid, or when it is written off. Sources: the status proposal above; Pecan Flat's tariff (10% of the amount due if not paid in full by the 1st; charged every month an amount stays unpaid, never on an earlier penalty: Ryan 2026-11-22); SCN-0052.

**Given** Pecan Flat. PF-18 (residential; deposit $100, no interest) has paid its November bill. Its period runs Nov 16 – Dec 15, 30 days. It moves out on Thu Dec 10, 2026; the final reading shows **9.0 Mcf** since Nov 15.

**When** (a) the final bill is issued Thu Dec 10; (b) PF-18 pays nothing by Jan 1 or Feb 1, then pays the whole balance on Wed Feb 10; (c) instead, it never pays.

**Then**
- **(a)** December's figure, $6.85. Nov 16 – Dec 10 is 25 days: the minimum's share is 20.00 × 25 ÷ 30 = 16.6667, $16.67; gas 9.0 × $9.00 = $81.00; gas cost 9.0 × $6.85 = $61.65; $142.65 is above the minimum: **$142.65**, due Fri Jan 1, 2027. The deposit pays **$100.00** of it on Dec 10, leaving **$42.65**. The account goes final billed on Dec 10; it cannot close (the balance; and, built, until the deposit's application is settled).
- **(b)** Unpaid on the 1st: the penalty 10% × $42.65 = 4.2650, **$4.27**, posts Sat Jan 2 and the account moves to **collections** that day (reason: final balance past due). Unpaid on Feb 1: another **$4.27** on Feb 2, on the $42.65 only, never on the January penalty. PF-18 pays **$51.19** on Feb 10; nothing is outstanding and the account **closes** that day.
- **(c)** It stays in collections. Pecan Flat has set no write-off age, so the core proposes no write-off (SCN-0052: no threshold, none proposed). Once one is written off, the account closes; a later recovery names the write-off (SCN-0026) and posts to the closed account without reopening it (this stream's reading: a recovery leaves nothing outstanding the utility must act on).
- **Gap (board):** two built summary views of accounts (compliance and payment health) count only active and final-billed accounts, so PF-18 drops out of both on Jan 2, while it owes. The old move-out workflow found the same for a closed account with a deposit refund owed; under the proposal that cannot happen (no close while anything is outstanding), but collections still drops out.

## Moving within the territory

### SCN-0184 — Gulf Plains: a customer moves to another house; the account and its deposit go on, the old house gets a final bill

*Status:* draft (2026-12-01). **Built:** a bill per premise; a final bill on an account that stays active; deposit interest by period (`deposits.md`). **Not built:** who holds each premise (R-10). **Open (Kyle, batch 10):** (b)'s gap.
*Rule:* the account stays open while its customer moves between premises (R-10). The old premise's last period is billed on a final bill; the new one's first bill is a part month. Where §7.45 binds, a transfer of service within the utility's area is not a disconnection: the deposit is not refunded, and no further deposit may be asked for it. Sources: Kyle 10-15, R-10; 16 TAC §7.45(5)(F)(i) ("The transfer of service from one premise to another within the service area of the utility shall not be deemed a disconnection within the meaning of these rules, and no additional deposit may be demanded unless permitted by these rules"; read 2026-12-01 from `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`); Kyle 11-03, answer 4 (one deposit balance per account).

**Given** Gulf Plains. GP-18 (residential, unincorporated; a $200.00 cash deposit posted Jan 15, 2026, earning interest) holds house A and has paid its February bill. It moves out of A on Mon Mar 15, 2027 (the final reading shows **4.0 Mcf** since Mar 1) and into house B on Tue Mar 16 (a starting reading that day). B's Apr 1 route reading shows **5.5 Mcf**.

**When** (a) A's final bill is issued Tue Mar 16, and B's first bill on Mon Apr 5; (b) instead, B's gas cannot go on until Mon Apr 5 (the house is being repaired), so GP-18 holds no premise from Mar 16 to Apr 4.

**Then**
- **(a)** A's final bill: customer charge 15.00 × 15 ÷ 31 = 7.2581, $7.26; delivery 4.0 × $4.10 = $16.40; gas cost 4.0 × $3.40 = $13.60: **$37.26**, due Mon Apr 5. It is a final bill for house A; the account stays **active** throughout, with no status change. B's first bill, Mar 16 – 31: 15.00 × 16 ÷ 31 = 7.7419, $7.74; delivery 5.5 × $4.10 = $22.55; gas cost 5.5 × $3.40 = $18.70: **$48.99**.
- The deposit is neither applied nor refunded: it stays the account's one deposit, its interest running on without a break. No further deposit is asked for house B. A's final bill is paid like any other bill, not from the deposit.
- House A is vacant from Mar 16 (or held by whoever takes it); house B is held by GP-18 from Mar 16 (R-10, not built).
- **(b)** Under the status proposal the account is **inactive** from Mar 16 to Apr 4 (it holds no premise and owes nothing once A's final bill is paid; it stays open because GP-18 asked for service at B), and **active** again from Apr 5. **Finding:** the built deposit-refund check counts an inactive account as a reason to refund (as it does final billed and closed; whether inactive belongs is Kyle's old question K8), so it would list GP-18's deposit as owed back on Mar 16, while §7.45 says a transfer is not a disconnection. *This stream's reading:* a gap between two premises the customer asked for together is still a transfer, so nothing is refunded (provisional).
- **Open (Kyle):** (1) Is a move with a gap of some weeks between the two premises still a "transfer of service" under §7.45(5)(F)(i), so the deposit stays? Is there a length of gap beyond which it is not? (2) At a city system whose tariff refunds "at disconnection" (Bluebonnet), is a move to another house of the same utility a disconnection for the deposit? We propose not (one deposit per account, Kyle 11-03 answer 4), with the city's own words winning where they say.

### SCN-0185 — Pecan Flat: a landlord takes the gas between tenants, and the next tenant takes it back

*Status:* draft (2026-12-01). **Built:** the boundary reading; the part-month minimum (Pecan Flat's setting, SCN-0164). **Not built:** who holds the premise, by day (R-10); the landlord's agreement to take the gas between tenants (the old "revert to owner" gap: today a single undated yes or no on the tenant's account, with no record of which premises, from when, or under what agreement).
*Rule:* where an owner has agreed in writing to take the gas between tenants, the premise is held by its owner from the day after one tenant leaves until the day before the next starts, and the owner is billed for that time like any holder. Without such an agreement the premise is vacant (SCN-0167). A change of holder with no move needs a reading on the day, as any other. Sources: Kyle 10-15, R-10 ("vacant, held by the owner, or held by a customer"); SCN-0164 (the minimum shared by days, the second and later shares taking the remainder); SCN-0155 (a share by days when no reading was taken on the day).

**Given** Pecan Flat. PF-16, a landlord, owns PF-15's house and two others, and signed Pecan Flat's agreement on Jan 4, 2026 to take the gas at all three between tenants (**invented**). PF-15 (residential, renter; deposit $100) has paid its November bill; its Nov 15 reading is 1,820.0. The period runs Nov 16 – Dec 15, 30 days. PF-15 moves out on Fri Nov 20, 2026; the final reading is **1,820.4**. PF-17 (residential, renter) moves in on Wed Dec 9; the reading taken for it on Tue Dec 8 is **1,820.9** (pilot lights in the empty house). The Dec 15 route reading is **1,821.6**.

**When** (a) PF-15's final bill is issued Fri Nov 20; (b) the December bills are issued Sun Dec 20, PF-16's for the house and PF-17's first; (c) in February, PF-16's agreement for this house ends, and PF-17 moves out on Feb 26 with no new tenant.

**Then**
- **(a)** November's figure, $6.10. Nov 16 – 20 is 5 days: minimum 20.00 × 5 ÷ 30 = 3.3333, $3.33; gas 0.4 × $9.00 = $3.60; gas cost 0.4 × $6.10 = $2.44; $6.04 is above the minimum: **$6.04**, due Tue Dec 1. The deposit pays it and **$93.96** is refunded.
- **(b)** December's figure, $6.85. **PF-16**, Nov 21 – Dec 8, 18 days: minimum 20.00 × 18 ÷ 30 = **$12.00**; gas 0.5 × $9.00 = $4.50; gas cost 0.5 × $6.85 = 3.4250, $3.43; adjustment $12.00 − $7.93 = $4.07: **$12.00**, due Fri Jan 1, 2027, on PF-16's account, for this house. **PF-17**, Dec 9 – 15, 7 days: minimum share the remainder, 20.00 − 3.33 − 12.00 = $4.67; gas 0.7 × $9.00 = $6.30; gas cost 0.7 × $6.85 = 4.7950, $4.80; $11.10 is above it: **$11.10**, due Jan 1. The three minimum shares add to $20.00.
- The house's holders: PF-15 through Nov 20; PF-16 as owner Nov 21 – Dec 8; PF-17 from Dec 9; none overlapping, none missing. At the end of a year the landlord's held periods at each of its houses can be listed, with the agreement each rested on (R-10; **not built**: today only the landlord's bills show them).
- PF-16's account does not change status: it holds other premises (a landlord's account is active while it holds any).
- **(c)** With the agreement ended, the house is **vacant** from Feb 27, not reverted to PF-16, and the gas after PF-17's final reading falls under SCN-0167's question (with Kyle, batch 9).
- **A switch with no move.** Had PF-17 instead lived in the house since November with PF-16 paying, and asked on a Wednesday to take the gas in its own name from that day, the switch is a change of holder like any other: a reading on the day (by the field, or the customer's own read, checked like a self-read card, SCN-0158), or failing one, the period's gas shared by days as SCN-0155 does. **Settled by rule** (2026-12-01): how a period is split is bookkeeping, and SCN-0155's rule already decides it.

## When things go wrong

### SCN-0186 — A tenant leaves without notice and the next applicant arrives first

*Status:* draft (2026-12-01). **Core:** when a holding ends with no notice; the refund to an address that is no longer the customer's. **Not built:** who holds the premise (R-10); a forwarding address. **Open (Kyle, batch 10):** who pays for the days before the new applicant's reading.
*Rule (provisional, this stream's proposal):* a holding with no notice ends at the reading that starts the next one; the departing customer is billed to that reading. A new holding cannot start until the old one is ended, never overlapping it. Sources: Kyle 10-15, R-10; the day convention above.

**Given** Bluebonnet. BB-33 (R-U, renter, inside the city west of Main, read on the 15th; deposit $250) was billed on Tue Mar 16, 2027 for Feb 16 – Mar 15 (it carried the year's $1.00 pipeline safety fee, Bluebonnet's March bill). On Mon Mar 22 BB-34 applies for service at the same house: it says it moved in on Sat Mar 20 and the house was empty when it arrived. Bluebonnet cannot reach BB-33. The field reading for BB-34 is taken Tue Mar 23: **3.1 Mcf** since Mar 15. BB-34 is held by Bluebonnet's usual deposit and application rules (`deposits.md`).

**When** (a) the operator ends BB-33's holding and starts BB-34's; (b) BB-33's final bill is issued Wed Mar 24 and the deposit's remainder refunded; (c) before the reading, an operator tries to start BB-34's holding from Mar 20 while BB-33's is still open.

**Then**
- **(a)** BB-33's holding ends Tue Mar 23 (the reading closes that day), recorded as ended without notice, with the operator's reason; BB-34's starts Wed Mar 24.
- **(b)** March's figure, $0.49. Mar 16 – 23 is 8 of the period's 31 days: customer charge 12.80 × 8 ÷ 31 = 3.3032, $3.30; distribution 3.1 × $2.96 = 9.1760, $9.18; commodity 3.1 × $5.35 = 16.5850, $16.59; gas cost 3.1 × $0.49 = 1.5190, $1.52; city 1% on $30.59 = 0.3059, $0.31; district 0.25% = 0.0765, $0.08: **$30.98**, due Thu Apr 8. The pipeline safety fee is not charged again: once a year per service line, and the March 16 bill carried it. The deposit pays the bill; **$219.02** is refunded by check to the only address on file, the house. If it comes back undelivered, nothing can record it today: a deposit's refund is final once recorded (gap, board). A returned refund of a credit does have a path (`cash.md` SCN-0088: the money comes back to the customer, and in time is reported as unclaimed property); a deposit's should follow it.
- The account goes final billed on Mar 24 and closes when the refund is recorded (built: a recorded refund settles the deposit for the close).
- **(c)** Refused: the two holdings would overlap (R-10; not built). Today the premise is simply re-pointed at BB-34, and BB-33's last days attach to whoever the premise names when the reading is billed.
- **Open (Kyle):** BB-34 says it has lived there since Mar 20. Who pays for Mar 20 – 23? (1) As above: BB-33, the customer of record, until a reading ends its service. (2) BB-34 from the day it says it moved in, the 3.1 Mcf shared by days (4 days of 8 each: BB-33 1.6 Mcf, rounded half-up to the tenth; BB-34 1.5). (1) needs no one's word and is used until Kyle answers; (2) is fairer to the customer who left but rests on the applicant's say-so.

### SCN-0187 — Gulf Plains: a customer dies; the account is held, reviewed after a month, and passed to the surviving spouse

*Status:* draft (2026-12-01). **Not built:** all of it: a death as a status with its date, the hold, the review after a month, the proof (CI-085, a gap graded high). **In review:** the collections acts the hold stops (-26). **Open (Kyle, batch 10):** the deceased's balance and deposit; whether the hold stops the late penalty.
*Rule:* a customer's death is a status with a date. A hold then blocks disconnection and collections until the account is changed over to a family member. Changing it over needs proof: a death certificate or obituary, and a will, conservatorship or spouse's documents. If nothing has been received on a deceased account within a month, a review exception of medium priority is raised, so the account does not sit held for ever. Where §7.45 binds, a customer at the same address may not be refused service for another customer's unpaid bill, unless the change of name is made to evade it. Sources: Kyle 10-15, R-08 and its review reminder (resolved 2026-10-15); CI-085 (the date of death, or the date of notice when it is not known); 16 TAC §7.45(3)(C)(vi) (read 2026-12-01, the copy named in SCN-0184).

**Given** Gulf Plains. GP-19 (residential, unincorporated; a $200.00 cash deposit posted Jan 15, 2026, earning interest) dies on Wed Feb 3, 2027. Its January bill, issued Fri Feb 5, is **$105.00** (12.0 Mcf: $15.00 + $49.20 + $40.80), due Thu Feb 25. On Tue Feb 9 its daughter phones to say GP-19 has died. GP-20, GP-19's spouse, lives in the house. Gulf Plains' late penalty in this family is SCN-0169's: 5% of what is unpaid after the due date, once, the day after (**invented**).

**When** (a) the operator records the death on Feb 9; (b) nothing more is heard by Mar 9, and the February bill, **$90.00** (10.0 Mcf), is issued Fri Mar 5, due Thu Mar 25; (c) on Mon Mar 15 GP-20 brings the death certificate and their marriage certificate and asks for the gas in GP-20's name; a reading is taken that day, **5.0 Mcf** since Mar 1.

**Then**
- **(a)** GP-19's account is recorded deceased, with the date of death, Feb 3, the date of notice, Feb 9, and who told Gulf Plains. The hold starts Feb 9: no disconnection may be ordered or carried out and no collections act taken. The January bill's due date passes unpaid: the late penalty, 5% × $105.00 = **$5.25**, is **not** posted while the hold stands (provisional: Open (2)). The bills keep coming in GP-19's name.
- **(b)** On Wed Mar 10, a month having passed since the notice with nothing received, a review exception of medium priority is raised for the account. It stays held until someone acts.
- **(c)** The changeover, with the two certificates recorded as its proof. GP-19's holding ends Mon Mar 15; GP-20's starts Tue Mar 16, on an account of its own, with no break in the gas. The hold ends Mar 15. GP-19's final bill, Mar 1 – 15, issued Tue Mar 16: 15.00 × 15 ÷ 31 = $7.26; delivery 5.0 × $4.10 = $20.50; gas cost 5.0 × $3.40 = $17.00: **$44.76**, due Mon Apr 5. GP-19 then owes $105.00 + $90.00 + $44.76 = **$239.76**; the deposit, $200.00 with its interest (as SCN-0168), is applied to it on Mar 16, the January bill first.
- Gulf Plains may not refuse GP-20 service for GP-19's unpaid balance (§7.45(3)(C)(vi): the change of name follows a death, not an evasion). GP-20 is an applicant like any other for a deposit (`deposits.md`).
- **Open (Kyle):** (1) Does the deceased's balance stay on the deceased's account, a claim on the estate (provisional, as above), or pass to the spouse's account? Texas is a community property state; which way is a legal question as well as Kyle's. (2) Does the hold also stop the late penalty? R-08 names shutoff and collections; -26 treats the late fee as one of the acts a decision gates, and the hold is a protection like any other, so it is read here as stopping it (fail toward protection). (3) If the deposit is more than the balance, is the rest refunded to the estate (its representative), or to the spouse taking the account? (4) Is a review exception after a month raised again each month while nothing happens?

### SCN-0188 — A former customer returns: the closed account reopens; the moves the database refuses

*Status:* draft (2026-12-01). **Built:** closed reopens only to active; a reason on every move; the history. **Not built:** refusing an account created closed (proposal).
*Rule:* a returning customer's closed account is reopened, not replaced, so its history stays in one place; it takes a new deposit as any applicant would. Sources: the built guards (v5.4.2-06); the status proposal above; `deposits.md` (Bluebonnet's homeowner deposit, $150).

**Given** Bluebonnet. BB-35 (homeowner) moved away and its account closed on Thu Aug 20, 2026, its deposit refunded and nothing owed. On Mon May 17, 2027 it buys another house inside the city, west of Main, and applies for service.

**When** (a) the operator reopens BB-35's account, with the reason "returning customer, new house", and starts its holding of the new house from May 17; (b) instead, the operator tries to move the closed account to final billed; (c) or changes its status with no reason; (d) or creates a second account for BB-35; (e) or keys a new account directly as closed.

**Then**
- **(a)** Allowed: closed → active, logged with the reason, who and when. A new homeowner deposit of **$150.00** is asked and posted on the same account. The 2026 history (its old house, bills, deposit and refund) stays on the account; the account's status on Jan 1, 2027 still reads **closed**.
- **(b)** Refused (built): a closed account reopens only to active.
- **(c)** Refused (built): every status change needs a reason.
- **(d)** Allowed by the database. **Settled by rule (2026-12-01):** the core searches for the customer before creating an account and offers to reopen the one it finds; it does not refuse, because two people can share a name (as BB-16 and BB-01, SCN-0117).
- **(e)** Refused, under the proposal: a new account starts active; only an account loaded from the utility's old system at go-live may arrive closed. **Not built:** accepted today.
- Had BB-35 left owing a written-off balance, whether Bluebonnet may ask for it before serving again is its own rule (its tariff is silent: not in this scenario).

### SCN-0189 — A house burns: the premise is demolished, and nothing more can be done at it

*Status:* draft (2026-12-01). **Built:** a meter's removal ends its installation at the premise. **Not built:** every refusal below: a demolished premise has no guard today, and can even return to active.
*Rule (this stream's proposal):* a demolished premise is final. It takes no new holder, no meter and no service order but an inspection; it is never reactivated. A house later built on the lot is a new premise, its zones and places confirmed afresh. It keeps its history for ever (nothing is deleted, SCN-0075). Sources: Kyle 10-15, R-10 ("service locations never change"); CI-120; SCN-0075.

**Given** Bluebonnet. BB-36 (R-U, homeowner, inside the city; deposit $150) holds a house read on the 15th; its May bill is paid. The house burns on Sun Jun 13, 2027. The gas is shut off at the street that night; the meter, damaged, is removed on Mon Jun 14 with a final reading. The ruins are cleared on Wed Jun 30.

**When** (a) BB-36's holding ends and the premise is marked demolished; (b) later, an operator tries to start a holding, install a meter, open a turn-on order, or set the premise active again; (c) in 2028 a new house is built on the lot.

**Then**
- **(a)** BB-36's holding ends Sun Jun 13 (the day the service ended), with a final bill from the removal reading and the deposit settled as SCN-0181; its account goes final billed and closes when settled (its only premise). The premise is **demolished** from Jun 30, recorded with the date and the reason. Its history (holders, meters, readings, bills) stays.
- **(b)** Each is refused (proposal; **not built**).
- **(c)** The new house is a new premise, its pressure zone and tax places confirmed by a named person before its meter is activated (as SCN-0136), and linked to the old one as built on the same lot (proposal).
- **Settled by rule (2026-12-01):** a new structure is a new premise, because a premise "never changes" (R-10) and the new structure's service line, meter set and zones are confirmed afresh; nothing here moves money.

### SCN-0190 — Gas off for the summer: not a move-out; the account, its holding and its deposit go on

*Status:* draft (2026-12-01). **Built:** seasonal turn-off and turn-on orders. **Open (Kyle, batch 10):** Gulf Plains' deposit.
*Rule:* a customer who has the gas turned off for a season keeps holding the premise: no final bill, no change of status, the deposit kept. What is billed while it is off is the utility's tariff. Sources: Bluebonnet's tariff (the customer charge "for each month of the year, regardless of whether service is disconnected during the summer months"; turn on or off at the customer's request $50); R-10.

**Given** Bluebonnet. BB-37 (R-R, homeowner outside the city; deposit $150) asks for the gas off from Mon May 17, 2027 until autumn, and back on Fri Oct 15. Gulf Plains: GP-21 (residential; $200 cash deposit) asks the same, gas off on Mon May 17.

**When** (a) the gas is turned off on May 17 and on again on Oct 15; (b) GP-21's gas is turned off on May 17.

**Then**
- **(a)** BB-37 holds the house throughout; its account stays active. The turn-off reading ends May's usage and the May 16 – Jun 15 bill carries usage to May 17 only. The June – September bills carry the customer charge, **$14.75** a month, and no usage: outside the city no tax is charged on residential gas. The $50.00 turn-off and $50.00 turn-on are charged at the customer's request. No meter reading is needed while the gas is off (the route records it as off, not as an estimate). The deposit is untouched, and the months off still count toward its twelve-month refund route (this stream's reading: a month billed and paid on time is a month; Kyle 11-03, answers 13, 14, set the route's conditions, not what counts as a month).
- **(b)** GP-21's account stays active and holds the house. **Open (Kyle):** is a disconnection at the customer's own request for a season a "disconnection of service" under §7.45(5)(F)(i), so Gulf Plains must refund the deposit promptly and may ask for it again at the turn-on? *This stream's reading:* no: the customer keeps the premise and asks for the gas back on a set date, like a transfer it is not an end of service (provisional; the deposit is kept).

---

## What this family found

For the board (the streams that build these records):
1. **Who holds a premise** (R-10) is not built: a premise names one customer, undated, never vacant; nothing refuses an overlap; a landlord's agreement to take the gas between tenants has no record (SCN-0181, 0185, 0186).
2. **A death** is not built: no status, date, hold, proof or review (SCN-0187; CI-085).
3. **The account's moves**: only two are refused. The proposed table (above) would refuse a new account created closed, collections from anything but final billed, and a close while anything is outstanding; and would allow closed → final billed for a post-closure bill, which is refused today (SCN-0182, 0183, 0188).
4. **The deposit-refund check counts an inactive account** as a reason to refund, which conflicts with §7.45's transfer clause if inactive means a gap between two premises (SCN-0184 (b); Kyle's old K8).
5. **Two summary views drop a collections account** while it owes (SCN-0183).
6. **A demolished premise** has no guard and can return to active (SCN-0189).
7. **No forwarding address** can be recorded for a departing customer's refund or a post-closure bill (SCN-0182, 0186).
8. **A returned deposit refund** cannot be recorded: the deposit's refunded state is final (SCN-0186; the money stream's inventory found the same).
