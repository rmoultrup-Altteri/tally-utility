# Review (Fable): the account's life, SCN-0181 – 0192, round 14 (re-review)

Reviewed at commit 1948f15: `scenarios/account-lifecycle.md`, the cast changes, SCN-0073 (e), the SCN-0155 pointer, the README. Read-only; nothing edited but this report. I did not read the other round-14 reports.

**Verdict: not yet, but close.** Every figure and every weekday in the file is right, and nearly all of round 13 is fixed. Two blocking items remain, both new: SCN-0190's whole-deposit refunds rest on bills nobody says are paid, and SCN-0182 (b) issues a final bill on a day when no final reading exists. Nine should-fix items, mostly the two new scenarios and settings the file settles that are Ryan's.

## What was checked and holds

- **Figures, recomputed** (four decimals, half-up per line, tax on the sum of rounded lines): SCN-0181 $98.09 / $51.91 / $14.33; SCN-0182 $115.75 / $134.25 (district working now 0.1624); SCN-0183 $142.65, $42.65, $4.27, $51.19; SCN-0184 $37.26, $48.99; SCN-0185 $6.04, $93.96, $12.00, $11.10; SCN-0186 $30.98, $219.02; SCN-0187 $105.00, $90.00, $44.76, $239.76, interest 122 days at 3% = 2.0055 → $2.01, 74 days at 2.5% = 1.0137 → $1.01, $3.02, left owing $239.76 − $200.00 − $3.02 = $36.74; SCN-0189 $11.97 + $6.22 + $11.24 + $0.84 = $30.27, tax $0.30 + $0.08, $30.65, refund $119.35; SCN-0190 $68.41, $14.75, $64.75; SCN-0192 $12.85 + $9.89 + $15.52 + $1.80 = $40.06, state $2.50, county $0.20, $42.76.
- **Dates:** all 95 weekdays named are right. SCN-0183: due Fri Jan 1, 2027, plus 30 days is Sun Jan 31; penalties Jan 2 and Feb 2. Due dates: Feb 27 (Sat) → Mon Mar 1 (SCN-0181, 0192), Feb 21 (Sun) → Mon Feb 22, Mar 10, Apr 8, Jun 30, Apr 5. Interest day counts match SCN-0168's convention (posting day in, the day of application out).
- **Law** (`tac7-45.txt`): (3)(C)(i) quoted exactly (:230-231); (3)(C)(vi) (:245-247); (4)(E)(i) (:292-293); (3)(A)(ii) and its dispute proviso (:213-217); (4)(F) "unless the customer requests disconnection" (:313-318); (5)(D) (:399-402); (5)(F)(i) (:416-422).
- **Rulings:** answer 15 is one deposit balance per account (GBM `kyle-decisions-2026-11-03-scenario-batch-1.md:29`); R-08 and R-10 as quoted (`kyle-decisions-2026-10-15…md:35`, `:41`).
- **Built claims** (`sql/tu.sql`): the two account guards and "refund pending still blocks the close" (17801-17810, 36585); the history stamped by the server clock (17813-17818); the return evidence reads the UTC date (36146), and UTC midnight is 6 p.m. Central in winter, 7 p.m. in summer; a return for "account closed" accepts closed, final billed or inactive (31557); the billing address beside the premise (2486-2491), not among the logged attributes (17882), where the landlord yes/no is; the order state "field work done, awaiting billing action" (4525, 4540); the estimate reason "seasonal closure" (3578); the utility's go-live date (22085); a bill names its premise unless consolidated (1688).
- **Cast:** the new rows and facts are there (Pecan Flat's referral and no write-off age; Bluebonnet's office hours and untaxed fees; Gulf Plains' penalty; June 2027 $0.40; BB-38, GP-22, GP-23). README: range and next free ID right.
- **Plain language:** no table or column names in scenario text.

## 1. Round-13 findings

Fixed, and checked against the source: Fable 2, 3, 4, 9, 10, 11, 12, 13, 15, 16; Opus B1 – B7, S1 – S6, S8 – S15, S17, N1 – N10; Codex 1 – 6, 8 – 18, 20.

Partly fixed or not:

| Round-13 finding | Now |
|---|---|
| Deposits older than twelve bills (Fable 1, Opus B5) | Fixed for every customer dated. **BB-38 (new) has no posting date** (finding S5). |
| Corrections after a close (Opus S7, Fable 5) | Partly: the table now holds both answers at once (finding S3). |
| SCN-0182 (b) holds the refund without limit (Fable 7, Codex 7) | Partly: the unworked order no longer holds it, but that branch now has no reading (finding B2), and the "field work done, charge not keyed" branch still waits with no bound (finding S8). |
| Moves never exercised (Opus S16) | Collections → active added (SCN-0188 (f)). Final billed → active (a move-out cancelled) is in the table, in no scenario, and not in the "not yet written" list (finding S4). |
| SCN-0184: B's first bill has no due date (Fable nit 14) | Not fixed (nit N1). |
| Missing cases (Codex 19, the gaps lists) | Two added (SCN-0191, 0192). The rest are listed as later; the reason given for the disconnection case (after the collections patch) holds. No reason is given for the landlord's deposit; acceptable as a list. |

## Blocking

**B1. SCN-0190 refunds each deposit whole, but nothing says the customers owe nothing (line 202, 212, 213).**
The provisional result is "$150.00 is refunded" to BB-37 on Mon May 17, "applied to what is owed (nothing; the June bill is not yet issued)", and GP-21's "$200.00, with its interest, is refunded".
- BB-37 is read on the 15th, so its bill for Apr 16 – May 15 was issued Sun May 16 (`cast.md` §6: Bluebonnet issues the day after the reading). It is one day old on May 17. The givens never say BB-37 has paid every bill, and SCN-0181 applies a deposit to a bill not yet due. As written the deposit pays that bill first and the refund is less than $150.00.
- GP-21's April bill was issued Wed May 5 and is due Tue May 25; (5)(F)(i) refunds only what is "in excess of the unpaid bills" (`tac7-45.txt:417-419`). Nothing says it is paid. Its May 1 – 17 gas is not billed until Jun 5.
- GP-21's interest has no figure, the fault round 13 found in SCN-0187. With the cast's rates: Oct 1 – Dec 31, 2026, 92 days, $200.00 × 3% × 92 ÷ 365 = 3.0247, $3.02; Jan 1 – May 16, 2027, 136 days, $200.00 × 2.5% × 136 ÷ 365 = 1.8630, $1.86; **$4.88**.
*Fix:* give both customers "every bill paid, the one issued May 16 (May 5) included, paid on May 17 before the refund" or apply the deposit to a stated bill; state GP-21's $4.88 and the refund date; say when the May 1 – 17 gas is billed and that it is not netted.

**B2. SCN-0182 (b), second branch: a final bill "issued on the usual day" with no final reading (line 73). New error from the round-13 fix.**
The givens (line 67) have one visit: the technician reads the meter (6.3 Mcf) and turns the gas off. In the branch "the technician has not yet been out" there is no reading, so there is no 6.3 Mcf to bill and no final bill to issue, unless the final reading is estimated (SCN-0155) or a separate reading was taken. The Rule line's "an order not yet worked does not hold the final bill or the deposit's refund" (line 65) is true only where the order is not also the final reading.
*Fix:* either give the branch a reading of its own (a move-out reading taken by the route on Feb 5, with the gas-off visit booked for later), or say the final bill is issued on an estimated final reading as SCN-0155 and corrected at the visit, and say which the test asserts.

## Should-fix

**S1. SCN-0191: the evasion exception is stretched over disconnection, and (c) settles a law question (lines 221, 230).**
- The Rule says a previous holder's bill is no ground "to refuse service to the new customer, nor to disconnect it, unless the change of name is made to evade the bill". The exception is in (3)(C)(vi) only (refusal, "another customer at the same address"). (4)(E)(i), disconnection, has no exception (`tac7-45.txt:292-293`), and neither has (3)(C)(i), the previous occupant (:230-231).
- In (c) the partner "lived in the house throughout", so the gas is on. Refusing its application means shutting off an occupied house, which is a disconnection for a previous occupant's bill, barred by (4)(E)(i) without exception. And the partner is both "a previous occupant's" successor under (i), where no exception applies, and "another customer at the same address" under (vi), where it does. Which clause governs a household member, and whether a refusal may end in a shut-off, is law.
- *Fix:* limit the "unless" in the Rule to refusal; mark (c) provisional and add an Open for Kyle (batch 10) that quotes (3)(C)(i), (vi) and (4)(E)(i) side by side. State what the gas does in (c) meanwhile (stays on: fail toward protection).

**S2. Settings and defaults the file settles that are Ryan's to rule.**
- **SCN-0188 (f), line 179:** "a returning customer's unpaid balance must be paid before service", yes or no, default **no**, "settled by rule". It is a utility's own policy with a default, and it decides whether money is collected before service. Ryan rules the setting and its default.
- **SCN-0191, line 231:** the platform default at a city with no rule (a previous holder's debt never blocks a new customer). The same kind: a default for a city's own policy. Say whether a city's tariff may set it otherwise (a setting) and take the default to Ryan. Also say whether the default carries the evasion exception.
- **Status table, line 18:** when an unpaid final balance is sent to collections is "the utility's setting", with Pecan Flat's 30 days invented and no platform default. A setting needs its default (or "none: the utility must set it"), which is Ryan's.
- **SCN-0187 Rule, line 150:** "one proof of death and one proof of the family member's standing" reads R-08's "death certificate, obituary, and a will, conservatorship, or spouse documentation" down to two papers, and (c) passes on it (no obituary). It is a reading of Kyle's ruling that decides whether the changeover goes through: add it to Open (3), or make the list of proofs a utility setting for Ryan.
- None of the file's "Settled by rule (2026-12-01)" items is in `application/DECISION-LOG.md` (its top entry, line 9, still describes SCN-0181 – 0190 and the first proposal). Ryan's standing rule is that a settled decision is recorded with its why.

The other "Settled by rule" items hold: the table's meanings and moves (line 22), the known charge against the unworked order (SCN-0182 (b), bar B2), one review exception at a time (SCN-0187 (b)), search before creating an account (SCN-0188 (d)), a new structure is a new premise (SCN-0189), months off count toward the twelve (SCN-0190). The Opens for Kyle are all money, law or a conflict of rulings, and each can be answered from its own text: SCN-0183 (the $20), SCN-0184 (1) and (2), SCN-0186, SCN-0187 (1) – (3), SCN-0190, and the table's two points (the death point is a conflict with R-08's words, so it is his). One wording slip: line 11 says "Kyle is asked to confirm the table" and line 22 says all but two points are settled; ask him the two points only.

**S3. An estimated final bill: the table says two things (lines 17, 19; SCN-0155 line 544).**
Final billed "means … a correction of an estimated final bill still to come" (the account stays final billed), and final billed also "enters from closed" on "a correction of its final bill, SCN-0155 (b), 0167 (b), 0168 (b)" (the account closed and reopens). Closed's meaning does not list "no estimated final bill awaiting its actual reading". SCN-0155 now carries both: "the account can't close until it is paid" and "had it closed after the Dec 14 refund". A test cannot assert BB-22's status on Dec 15. Round 13 asked for one answer (Opus S7).
*Fix:* choose. Simplest: an account whose final bill rests on an estimated reading stays final billed until the correction (add it to closed's conditions); closed → final billed stays for what could not be foreseen. Then SCN-0167 (b′), where the correction comes on Mar 2, is final billed for eleven weeks: say so there.

**S4. Two moves the table lacks or never walks.**
- **Active → closed.** Active leaves only to final billed, which needs a final bill. An applicant who never takes a holding (BB-34 had it withdrawn on Mar 23), an account created by mistake, and a landlord whose agreement ends while it holds nothing (PF-16 without its own home) have no final bill and can never close. Add active → closed "never held a premise, or holds none and nothing was ever billed", or say what such an account does.
- **Final billed → active** ("a move-out cancelled, or a new holding, before it closes") is in no scenario and not in the later list. Add a line (SCN-0188 is the natural place) or list it.

**S5. SCN-0192: the deposit and the account's class are not pinned down (lines 238, 244; cast BB-38).**
- BB-38's deposit is "$150", the homeowner's. Bluebonnet's commercial deposit is twice the highest monthly bill, at least $300 (`cast.md` §2). With one deposit balance per account (answer 15), what an account with a house and a commercial workshop owes as a deposit is unstated. If the balance was $450, giving up the workshop raises the real question (does the commercial part come back?), which is money and joins SCN-0184 (2). As written the scenario avoids it by an unexplained given.
- No posting date and no "since" date, in the scenario or the cast. The common section (line 26) promises every deposit is under twelve bills old; Bluebonnet's twelve-month route would otherwise have credited it back, and "the deposit stays" would have nothing to act on.
- The account carries one customer class today (built; one value per account), and deposits find their rule by class (`deposits.md:5`). Say which class BB-38's account carries and that the tax on each bill follows the premise's use, not the account's class (as `tax.md` SCN-0111 does), and mark that built or not built. I did not trace how the tax decision reads the class.
- State the workshop's tax places: "recorded in the state and Bluebonnet County only", as `tax.md` line 84 does for its premises outside the city. The transit authority's 0.25% is in force in February 2027 (`cast.md` §2), and a premise is in a place only by its own recorded membership; the bill is right only if the workshop is not in it. Mark the workshop's business use as **invented** (the exemption turns on use).

**S6. The day a holding starts at an empty premise breaks the day convention (lines 7, 101, 106, 223).**
The convention: a reading taken on a day closes that day, and the next holder starts the day after. SCN-0185 follows it (reading Tue Dec 8, PF-17 from Dec 9). SCN-0184 does not: house B's starting reading is taken Tue Mar 16 and GP-18 holds B from Mar 16, billed 16 of 31 days ($7.74); by the convention it would be 15 days from Mar 17, and the two shares would not make $15.00. SCN-0191 does the same (reading Fri Mar 12, service from Mar 12).
*Fix:* add the second exception to the common section ("a starting reading at a vacant premise opens the day it is taken"), or move the readings to the day before. In SCN-0191 say the house is vacant on Thu Mar 11.

**S7. SCN-0187: three facts a test needs (lines 150, 152, 159).**
- GP-19's earlier bills are never said to be paid; "$105.00 + $90.00 + $44.76 = $239.76" assumes it. Add "every earlier bill paid".
- The deposit is used up on Mar 16. SCN-0044's rule is that a deposit used up is settled by a recorded $0.00 refund, and the close is refused until then. SCN-0183 says so; SCN-0187 does not. Add it, with the $3.02 shown beside it.
- "Kyle 10-30, K-11": the 10-30 ruling (GBM `kyle-decisions-2026-10-30-credit-shortfall-after-bounce.md`) has two numbered answers and no "K-11"; the label is not in GBM's ruling files. Cite it by what it says (all of a customer's credits are one pot; none shows as refundable while the customer's net position is owed). It also speaks of credits, not deposit interest: (5)(F)(i)'s "deposit plus accrued interest … in excess of the unpaid bills" is the closer source for netting the interest, and is already to hand.

**S8. SCN-0182 (b), first branch: the wait still has no end (line 73).**
"With the field work done and the charge not yet keyed, the final bill waits for it." If nobody keys the charge, the final bill and the $134.25 wait for ever, against "a refund is never held back". Round 13 asked for a bound (Fable 7); none was added and no reason is given. A bound is a utility setting with a default (Ryan's, with S2), or an exception raised after N days.

**S9. SCN-0190: if the provisional answer stands, the built reasons for a return falling due have no place for it (lines 199, 212, 213).**
The built list (tu.sql 31557-31563) has "the account closed" (which must rest on a status change; BB-37 and GP-21 stay active), "days after a disconnection **for nonpayment**", and "the customer asks for it back". None is a disconnection at the customer's request. I did not check whether a refund can be recorded with no return-due record, so this may be only a missing reason; either way the Status line should carry "**Not built:** a reason for a return at a requested disconnection", and "What this family found" a line.

## Nits

- **N1.** SCN-0184 (a): B's first bill, issued Mon Apr 5, still has no due date: Sun Apr 25, which does not move (`cast.md` §3). SCN-0190's three worked bills have none either (Jun 16 → Thu Jul 1; Oct 16 → Sun Oct 31, moved to Mon Nov 1).
- **N2.** SCN-0182 (c): answer 7 leaves the choice (catch up, or void and rebill) to the operator, recorded with who and why. The scenario fixes the catch-up; say the operator chose it.
- **N3.** SCN-0191's Status line: "**Core:** the refusals below", but (a) and (b) are things not done, and (c) is a flag. "Core: keeping the debt off the new customer; the flag in (c)".
- **N4.** Common section, line 26: under SCN-0190's other reading BB-37's deposit does reach twelve months (Sep 15, 2027) inside the scenario. The Open's last sentence covers it; the common line's "no refund after twelve good bills has fallen due" should except it.
- **N5.** The day convention's exception (the shut-off day ends the holding, SCN-0189) moves one day's customer charge ($0.41). It is stated as a rule with no label; mark it this stream's reading.

## Summary by the brief's checks

1. Round 13: fixed, bar the five rows in the table above; one fix introduced an error (B2).
2. Figures and dates: all right. Two refunds rest on unstated facts (B1), and one interest figure is missing ($4.88, B1).
3. Status table: every scenario's moves fit it. Contradiction: the estimated final bill (S3). Missing: active → closed; final billed → active unwalked (S4).
4. Settled by rule: four items are Ryan's (S2), one bound is missing (S8). Opens for Kyle are sound.
5. SCN-0191: law quoted correctly, exception over-applied, (c) is Kyle's (S1). SCN-0192: the tax is right for a commercial premise in the state and county only; the deposit, class and tax places are not pinned (S5).
6. Plain language: clean.
