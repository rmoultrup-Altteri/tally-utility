# Review: "the account's life" (SCN-0181 – 0192), round 14, Opus

Reviewer: Opus, 2026-12-01. Read-only. Reviewed at commit 1948f15: `scenarios/account-lifecycle.md` (264 lines), the cast rows and facts it added, SCN-0073 (e), SCN-0155's added sentence. Checked against `sql/tu.sql` (last definition wins), GBM rulings (10-15 R-08 / R-10; 10-30; 11-03 answers 4, 7, 13, 15), the §7.45 text (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`), and the three round-13 reports. GBM `origin/main` has nothing new.

**Verdict: nearly ready. No blocking findings, 11 should-fix, 8 nits.** Every new figure and every weekday is right. Every round-13 blocking finding from all three reviewers is fixed, and no fix introduced a wrong figure. What remains:
- the day rule in the common section does not cover a reading that *starts* a holding, or Gulf Plains' route reading;
- SCN-0190's provisional deposit refunds have no built reason to rest on, and Bluebonnet's ignores a charge already known;
- SCN-0192's deposit contradicts Bluebonnet's commercial deposit rule;
- SCN-0191 (c) settles a question of law by itself;
- three utility settings are settled in the file when they should go to Ryan.

---

## 1. Round-13 findings: status

All three reports, every blocking and should-fix item, plus the nits that changed text.

| Round-13 finding | Status | Where now |
|---|---|---|
| Wrong Kyle answer for "one deposit balance" (Opus B1, Fable 4, Codex 15) | Fixed (answer 15, and "does not decide this") | :99, :110, :236 |
| The refund-due view no longer exists (Opus B2, Fable 2, Codex 1) | Fixed: now the built list of return reasons | :109, :257 |
| Active and inactive overlap at the gap (Opus B3, Fable 5, Codex 9) | Fixed: the gap stays active; the core does not use inactive | :15 – 16, :109 |
| SCN-0186: the Mar 16 bill not said to be paid (Opus B4, Codex 8) | Fixed (paid Mar 18; nothing else owed) | :136 |
| Gulf Plains and Bluebonnet deposits would already have been refunded (Opus B5, Fable 1) | Fixed for every customer except BB-38, the new one (see S6) | :26; cast rows |
| "No forwarding address can be recorded" (Opus B6, Fable 3, Codex 4) | Fixed | :24, :74, :136, :260 |
| SCN-0187 interest unworked (Opus B7, Fable 6, Codex 14) | Fixed: $3.02, used to pay down the balance; $36.74 still owed (recomputed, §2) | :159 |
| SCN-0183 zero refund (Opus S1, Codex 2, Fable 11) | Fixed | :87 |
| A refund counts only once recorded as paid (Opus S2) | Fixed | :9 |
| Status history keeps keying time, not business date (Opus S3, Fable 12) | Fixed, including the UTC edge (6 p.m. CST / 7 p.m. CDT = midnight UTC, correct) | :10, :256 |
| No place for a death in the table (Opus S4, Fable 5, Codex 16) | Fixed: a dated fact beside the status, asked of Kyle | :21 – 22, :157 |
| "Collections" clashes with the collections acts (Opus S5) | Fixed: means "sent to collections" | :18 |
| SCN-0188 (b) flips when the patch lands (Opus S6, Fable 5) | Fixed | :175 |
| Corrections after a close (Opus S7, Fable 5) | **Partly fixed:** the table now says both things (S8 below) | :17, gas-cost-zones :544 |
| Gulf Plains exempted from holding the final bill (Opus S8, Fable 7, Codex 7) | Fixed: a known charge holds it, an order not yet worked does not, at both utilities. The wait for a known but unkeyed charge still has no limit (nit N2) | :65, :73 |
| Answer 7; a bill on a closed account (Opus S9) | Fixed | :65, :74 |
| SCN-0185 "Settled by rule" rested on Kyle questions (Opus S10, Codex 12) | Fixed: marked provisional | :115, :127 |
| Bills in the deceased's name; "changed over" (Opus S11, Fable 6, 16) | Fixed (to "the estate of"; Open (3)) | :157, :162 |
| SCN-0187 Open (4) not Kyle's (Opus S12, Fable 6, Codex 17) | Fixed: settled by rule | :158 |
| SCN-0190 law wording; "off" record unmarked (Opus S13, Fable 8) | Fixed | :199 – 200, :211 |
| SCN-0189 no figures; day rule broken (Opus S14, Fable 13, Codex 11, 18) | Fixed: worked, with a stated exception to the day rule | :7, :191 |
| GP-19's account after the changeover (Opus S15, Fable 6) | Fixed: final billed; the hold kept while it owes | :159 – 160 |
| Table missing moves (Opus S16, Fable 5, Codex 19) | Mostly fixed: collections → active added. Final billed → active still has no scenario; active → closed is still missing (S9 below) | :15 – 19 |
| Cast facts missing (Opus S17) | Fixed (office hours, untaxed fees, the Gulf Plains penalty) | cast §2, §3 |
| SCN-0185 minimum wrongly marked built (Codex 3) | Fixed | :114 |
| SCN-0073 (e) "or deleted once its read is released" (Fable 9, Codex 5) | Fixed | date-tracking :104 |
| SCN-0190 (b) keeps the deposit by analogy to a transfer (Codex 6) | Fixed: the provisional answer now refunds (but see S3, S4) | :213 |
| SCN-0190 June bill both with and without usage (Codex 13, Fable 8) | Fixed: billed by period | :208 – 210 |
| A departure waiting for its final bill had no state (Codex 10) | Fixed (active) | :15 |
| SCN-0185 switch with no move has no dates (Codex 11) | Fixed | :127 |
| PF-16's status rested on an unstated fact (Fable 10) | Fixed (lives in its own house) | :117, :125 |
| SCN-0183 $20 cut-off charge; penalty every month; write-off age (Fable 11) | Fixed (an Open, (c), and the cast) | :89 – 92 |
| Uncovered cases (Codex 19, Opus and Fable gaps) | Two added (SCN-0191, 0192). Four deferred with reasons (:264) | — |
| Nits: Opus N1 – N10, Fable 14 – 16, Codex 20 | All fixed except Fable 14 (house B's first bill still has no due date: N5 below) | — |

**Items deliberately not taken** (:264). Three are deferred:
- a non-payment disconnection followed by a move-out, until the collections patch;
- roommates;
- a move-out while a dispute or a protection is open.

The reasons hold. Two have weaker reasons:
- **A landlord's own deposit.** It can be written today from the cast (Bluebonnet's $300 landlord deposit).
- **An account loaded at go-live already closed.** It is the one exception the proposed table itself makes (:21), so a test of it belongs with the table.

Neither blocks.

---

## 2. Figures and dates, recomputed

Working is four decimals, rounded half-up to the cent on each line; a tax line's base is the sum of the rounded lines.

- **SCN-0187 interest.**
  - Sep 1 – Dec 31, 2026 is 122 days, both ends counted (as SCN-0168's 147 days). $200 × 3% × 122/365 = 2.0055, so **$2.01**.
  - Jan 1 – Mar 15, 2027 is 74 days: 1.0137, so **$1.01**. Together **$3.02**.
  - Owed: $239.76 − $200.00 − $3.02 = **$36.74**.
  - Interest running "to the day before" matches SCN-0044. Netting the interest against what is owed matches the built Texas law row, whose interest is "credited at refund" (tu.sql 34518), and §7.45(5)(F)(i) ("plus accrued interest … in excess of the unpaid bills"). Correct.
- **SCN-0189.**
  - May 16 – Jun 13 is 29 days.
  - Lines: 12.80 × 29/31 = 11.9742, $11.97; 2.1 × $2.96 = $6.22; 2.1 × $5.35 = 11.2350, $11.24; 2.1 × $0.40 = $0.84. Taxable base $30.27.
  - Tax: 1% = $0.30; 0.25% = 0.0757, $0.08.
  - Total **$30.65**; refund $150 − $30.65 = **$119.35**. Due Jun 15 + 15 = Wed Jun 30. Correct.
- **SCN-0190 (Bluebonnet R-R, untaxed).**
  - 14.75 + (0.4 × 3.41 = 1.3640, $1.36) + $2.14 + $0.16 + $50.00 = **$68.41**.
  - Three months of **$14.75** with no usage.
  - $14.75 + $50.00 = **$64.75**. Correct.
- **SCN-0192.**
  - Jan 16 – Feb 11 is 27 days.
  - Lines: 14.75 × 27/31 = 12.8468, $12.85; 2.9 × 3.41 = 9.8890, $9.89; 2.9 × 5.35 = 15.5150, $15.52; 2.9 × 0.62 = 1.7980, $1.80. Base $40.06.
  - State 6.25% = 2.5038, $2.50; county 0.5% = 0.2003, $0.20.
  - Total **$42.76**. Due Feb 12 + 15 = Sat Feb 27, moved to Mon Mar 1. Correct.
  - The tax treatment matches `tax.md` SCN-0106 (b) (commercial gas outside the city: state and county, no city tax) and cast §2's tax rows (the district tax is citywide; transit is east of Main only).
- **SCN-0183 dates.**
  - Due Fri Jan 1, 2027, which does not move (cast §1, new row).
  - Penalty Sat Jan 2; 30 days after the due date is **Sun Jan 31**; second penalty Feb 2.
  - $42.65 + $4.27 × 2 = **$51.19**, paid Wed Feb 10. Correct.
- **Weekdays.** Every named weekday in the file was checked by script against 2026 / 2027 (about 70 dates): all are right.
  - Due dates are right at all three utilities: Bluebonnet +15 days with the weekend move, Gulf Plains +20, Pecan Flat the 1st.
  - Day counts are right throughout: 27, 4, 21, 25, 15/16, 5 + 18 + 7, 8, 29, 27.
- **Deposit postings vs the twelve-bill refund.** Each deposit is posted fewer than twelve bills before its scenario:
  - GP-18 (Aug 17): 7 bills. GP-19 (Sep 1): 6. GP-21 (Oct 1): 7.
  - Bluebonnet's anniversaries all fall after the scenario dates: BB-30 Jul 1, BB-32 Sep 15, BB-33 and BB-36 Oct 15, BB-37 Sep 15.
  - BB-38 has no posting date (S6).

---

## 3. Findings

### Should-fix

**S1. The day rule does not cover a reading that starts a holding, or Gulf Plains' route reading. SCN-0184 (a) and SCN-0191 depend on it.**
- The common section says, without exception: "A reading taken on a day closes that day", and the next holder starts the day after (:7).
- Three cases break it:
  - **SCN-0184 (a):** house B's starting reading is taken Tue Mar 16, and GP-18 holds B from Mar 16. B's first bill counts 16 days (Mar 16 – 31, $7.74, **$48.99**, :106). By the rule as written, the Mar 16 reading closes Mar 16, the holding starts Mar 17, and the bill is 15 days, $7.26, $48.51.
  - **SCN-0191:** GP-23 "takes service from Fri Mar 12 at the reading taken that day" (:223).
  - **Gulf Plains' route reading of the 1st opens its day.** The billing period is the calendar month read (cast §3), so the Mar 1 reading begins March (SCN-0184 :101, SCN-0187 :154, SCN-0168).
- *Fix:* state the rule for both kinds of reading. A reading that ends a holding closes its day. A reading that starts a holding at a premise with no holder that day opens its day, and so does Gulf Plains' route reading of the 1st. The figures then stand as written.

**S2. SCN-0182 (b): with the technician not yet out, there is no final reading to bill from.**
- The second branch (:69, :73) says "the final bill is issued on the usual day without it and the deposit settled".
- But the 6.3 Mcf reading in the Given (:67) is the technician's. If the technician has not been out, no reading was taken on Feb 5, and the gas is still on at an empty house.
- *Fix:* either say the final reading is estimated (SCN-0155 / 0167, with the correction to follow), or say the move-out reading was taken separately from the turn-off order.

**S3. SCN-0190 (a): the deposit is refunded whole while a charge is already known to be pending.**
- The provisional answer (:212) applies the deposit "to what is owed (nothing; the June bill is not yet issued)" and refunds **$150.00** on May 17.
- But on May 17 two amounts are already known:
  - the $50.00 turn-off fee, keyed as pending when the order's field work is done (SCN-0182's own rule, :65, :73);
  - the gas used May 16 – 17.
- The tariff's route (b) applies the deposit to what is owed at disconnection (cast §2). SCN-0182's rule says a known charge is never left off.
- As written, BB-37 receives $150 and is then billed $68.41 on Jun 16. If SCN-0182's rule is applied, about $53.66 is owed (the $50.00 fee plus $1.36 + $2.14 + $0.16 for the gas used), before deciding how the period's customer charge is shared.
- *Fix:* apply the deposit to the known pending charges (state the figures), or say why a seasonal turn-off differs from SCN-0182.

**S4. SCN-0190: the provisional refunds have no built reason to be recorded under, and GP-21's refund cannot be tested.**
- The built list of reasons a deposit falls due (tu.sql 31555 – 31563) has no reason that fits an account that stays **active**:
  - "account closed" needs a move to closed, final billed or inactive;
  - "days after disconnection" is a disconnection for non-payment;
  - "customer demand" needs the customer to ask.
- The built Texas law row returns a cash deposit only on twelve clean bills or "account closed" (34524 – 34526).
- The schema also already tells a seasonal turn-off apart from a disconnection: they are separate order types (4523).
- So the provisional refunds for GP-21 (:213) and BB-37 (:212) could be recorded today only by moving the account to inactive, which the proposal rules out (:16).
- GP-21's case also gives:
  - no refund date or interest figure. Refunded May 17, the interest would be Oct 1 – Dec 31, 92 days, $1.51, plus Jan 1 – May 16, 136 days, $1.86: $3.37.
  - nothing on what GP-21 owes for May 1 – 17;
  - nothing on whether Gulf Plains' $15.00 monthly customer charge runs while the gas is off.
- *Fix:*
  - Mark it **not built**: a return reason for a turn-off at the customer's request while the account keeps its premise, and the Texas law row's (5)(F)(i) return on it.
  - Add both to "What this family found".
  - Work GP-21's refund, interest and May charges.

**S5. SCN-0192's provisional reading contradicts SCN-0190's, and its Open is not SCN-0184's question.**
- SCN-0190 follows the tariff's words: Bluebonnet's "at disconnection" refunds the deposit when one service is turned off (:212).
- SCN-0192 turns the gas off for good at one of Bluebonnet's two services, and reads it as *not* a disconnection, so the deposit stays (:246).
- It defers to SCN-0184 (2) (:235, :246). But that question is about a move to another house, where §7.45's transfer clause gives an analogy. Giving up one premise of two with no new one has no such analogy.
- *Fix:*
  - Either make SCN-0192 follow the words as SCN-0190 does: the share of the deposit held for the workshop is refunded at its disconnection (which needs S6 settled first).
  - Or say why the two differ.
  - Then give Kyle the case as its own question: "a customer ends one of its two services: is that a disconnection under a tariff that refunds at disconnection?"

**S6. SCN-0192: BB-38's $150 deposit contradicts Bluebonnet's commercial deposit, and has no posting date.**
- BB-38 holds a small-commercial workshop (SC-R). Bluebonnet's tariff requires a commercial deposit of "twice the highest monthly bill, at least $300" (cast.md §2, Deposit row). The scenario and the cast row give only a homeowner's $150 (:238; cast BB-38).
- Under answer 15 the account holds one balance, so it should be $150 + at least $300 (topped up when the workshop was taken), or the file must say why no commercial deposit was asked.
- No posting date is given. The common section promises every deposit is posted fewer than twelve bills before its scenario (:26), and Bluebonnet's twelve-month route would otherwise have refunded it.
- *Fix:* give the deposit's make-up and its posting dates, in the scenario and in `cast.md`. This also decides what S5's refund would be.

**S7. SCN-0191 (c) settles a question of law as "this stream's reading", and leaves the partner's gas unstated.**
- The partner has lived in the house throughout, so the gas is on. "Refuse service until the balance is settled" (:230) would therefore mean disconnecting a household that is already served.
- §7.45(3)(C)(vi)'s evasion exception lifts a bar on *refusing an applicant*. The grounds for *disconnection* are the closed list in (4)(D), which has no evasion ground. (4)(E)(i) bars disconnection for a previous occupant's debt.
- Whether a utility may disconnect, or only decline a new account while the gas stays on, is law. The core's rule (flag the application when the applicant shared the household) is bookkeeping and can stay.
- *Fix:*
  - Make it an Open for Kyle: "may Gulf Plains cut off a partner who stayed in the house and applies in its own name, or only decline the new account? Does the gas stay on meanwhile?"
  - Use as the provisional answer the protective one: the gas stays on, and the application waits for the supervisor's decision.
  - Also state GP-22's account status (final billed, then collections) so (b) can be walked against the table.

**S8. The table says two different things about a closed account whose final bill was estimated** (round-13 Opus S7, partly fixed).
- *Final billed* includes "a correction of an estimated final bill still to come" (:17). Read with *closed* ("nothing left to act on", :19), an account with an estimated final bill never closes until the correction.
- But *closed → final billed* also lists "a correction of its final bill, SCN-0155 (b), 0167 (b), 0168 (b)".
- SCN-0155's new sentence ("Had it closed after the Dec 14 refund…", gas-cost-zones-and-reads.md:544) describes a close that the final-billed meaning forbids.
- SCN-0167 (b′) shows the cost of the first reading: the account sits final billed for three months waiting for a locked yard.
- *Fix:* pick one:
  - (i) an estimated final bill keeps the account final billed until the actual reading arrives (drop SCN-0155 / 0167 / 0168 from the reopening list, and SCN-0155's sentence); or
  - (ii) the account closes when the refund is recorded as paid, and a correction reopens it (drop "a correction … still to come" from final billed).

**S9. The table has no way to close an account that never held a premise.**
- *Active* includes an applicant awaiting its first holding (:15), and active leaves only to final billed. An account goes final billed when "its last premise's final bill has been issued" (:17).
- So an applicant who withdraws, or is refused, before its first holding, and has no final bill, has no path to closed. The case:
  - BB-34 in SCN-0186 before Mar 24;
  - an applicant refused under (3)(A)(ii) after its deposit was taken;
  - §7.45(5)(F)(i)'s "if service is not connected … refund the deposit".
- *Fix:* add active → closed "for an account that never held a premise, once its deposit is settled". Under the proposal the database would still refuse it while a deposit is held. Give it one line in SCN-0188 or SCN-0186.

**S10. Three utility settings are settled in the file. By Ryan's standing practice, Ryan rules each one's default.**
- **SCN-0188 (f)** (:179): the setting "a returning customer's unpaid balance must be paid before service", default **no**, marked "settled by rule". It is a utility's own policy, so it becomes a setting with a default, and Ryan rules the default. The default "no" also cuts against what §7.45(3)(A)(ii) allows Gulf Plains. *Fix:* propose the setting and default, and mark it "for Ryan".
- **SCN-0191** (:231): "at a city with no rule on it, the platform default is the same as §7.45's". A platform default for a city's own policy is a utility setting. *Fix:* name the setting (refuse an applicant for a previous holder's debt, yes or no; default no) and mark it for Ryan.
- **The status table's collections timing** (:18): "when, is the utility's setting (Pecan Flat: 30 days after the due date, invented)". The platform default is not given at all. *Fix:* propose one (for example: never automatic, the operator sends) and mark it for Ryan.
- The other "Settled by rule" items are truly bookkeeping:
  - :22, the meanings and moves, apart from the setting above;
  - :73, a refund is never held back for an unworked order;
  - :158, one review exception at a time;
  - :177, search before creating an account;
  - :195, a new structure is a new premise;
  - :214, the months off count toward the refund.

**S11. SCN-0190's turn-on deposit and SCN-0187's GP-20 deposit call a current customer "an applicant".**
- (:212) "At the turn-on, a deposit may be asked as of any applicant". But BB-37 is not an applicant: it holds the premise throughout (:207).
- Bluebonnet's deposit rows give amounts for new service only. Whether it may ask a continuing customer for a new deposit is the tariff's question. Taking money from a customer who keeps its premise is money.
- *Fix:* make it part of the SCN-0190 Open ("if the deposit is refunded at the turn-off, may one be asked again at the turn-on?"), not a stated answer.
- GP-20 (:161) truly is an applicant (a new account), so that one stands.

### Nits

- **N1.** SCN-0187 cites "Kyle 10-30, K-11" (:150). In GBM, K-11 is the question's label; the ruling file has answers 1 and 2 (`kyle-decisions-2026-10-30-credit-shortfall-after-bounce.md`:11 – 12). Cite "Kyle 10-30, answer 1". §7.45(5)(F)(i) ("in excess of the unpaid bills") is the more direct source for netting the interest. Also note that this departs from SCN-0044's "paid out separately" because the account still owes.
- **N2.** SCN-0182 (b): the final bill "waits" for a known but unkeyed charge, with no limit (:73). By the "refund is never held back" rule, give it a limit (for example, the next workday) or make it a utility setting.
- **N3.** SCN-0182 (c) (:74): answer 7 gives the **operator** the choice between catching up and rebilling. The scenario states the catch-up as the outcome. Say "the operator chooses the catch-up (answer 7 (a)); a rebill of the final bill is the alternative". Applying answer 7, a misread meter, to a fee never keyed is this stream's reading; label it.
- **N4.** The table (:17) and SCN-0183 (c) (:90) say "a recovery that leaves a credit, SCN-0026 (c)". In SCN-0026 (c) the credit comes from *reversing* a recovery entered in error. Reword.
- **N5.** SCN-0184 (a): house B's first bill (issued Apr 5) still has no due date: Sun Apr 25, which does not move under the new cast row (round-13 Fable 14). SCN-0190's bills also have no due dates.
- **N6.** SCN-0183's status line (:79) does not say "Open (Kyle, batch 10)" for the $20 cut-off charge, as the other scenarios' status lines do.
- **N7.** Outside the family, found while walking the table: `cash.md` SCN-0088 (a) has BB-01's service pass to a new customer in Nov 2026 and its deposit paid back whole. `deposits.md` SCN-0009 (which the family points at) has BB-01 holding its $150 deposit and moving out on Apr 2, 2027. These are conflicting cast facts. SCN-0088 (a) also gives BB-01 no final bill, so under the table its account is "active, awaiting the final bill" indefinitely. Give BB-01's account a final bill and a status there, or use another customer.
- **N8.** Final billed → active (a move-out cancelled before the close) is still allowed by the table with no scenario. A one-line branch in SCN-0181 would test it.

---

## 4. The status table, walked

Each scenario's moves were checked against :15 – 19 and :21.

| Scenario | Moves | Fits? |
|---|---|---|
| SCN-0181 | active → final billed (Feb 12) → closed (Feb 15) | Yes |
| SCN-0182 | (a) active → final billed → closed; (c) closed → final billed (proposed) → closed | Yes |
| SCN-0183 | final billed (Dec 10) → collections (Jan 31) → closed (Feb 10); (c) closed → final billed after a credit | Yes (wording, N4) |
| SCN-0184 | active throughout, gap included | Yes |
| SCN-0185 | PF-15 final billed → closed; PF-16 active (own home and agreement); PF-17 active | Yes |
| SCN-0186 | BB-33 final billed → closed; BB-34 active, awaiting its first holding; a returned refund check → final billed (proposed) | Yes; BB-34 has no exit if it withdraws (S9) |
| SCN-0187 | GP-19 active (a death beside the status) → final billed, held there while owing; GP-20 new, active | Yes |
| SCN-0188 | closed → active; (b) refused; (f) collections → active | Yes |
| SCN-0189 | active → final billed → closed | Yes |
| SCN-0190 | active throughout | Yes, but the refund has no built reason (S4) |
| SCN-0191 | GP-22 not walked; GP-23 active | Walk GP-22 (S7) |
| SCN-0192 | active throughout | Yes |
| SCN-0155 / 0167 / 0168 | final billed until the correction, or closed then reopened | Contradictory (S8) |
| `cash.md` SCN-0088 | (a) has no final bill; (c) closed → final billed when the check returns | (c) fits; (a) N7 |
| `periods-and-aging.md` SCN-0026 | closed at the write-off; (c) closed → final billed for the credit | Fits (wording, N4) |

The built claims that changed were checked against tu.sql:
- the billing address fields (2486 – 2491) and the list of attributes whose changes are logged, which includes "landlord responsible" and not the address (17890 – 17891);
- the return-reason list (31555 – 31563) and the Texas law row (34518 – 34526);
- the order types, with seasonal turn-off apart from disconnect (4523);
- the estimate reason "seasonal closure" (3578);
- no record of a death (no match).

---

## 5. Kyle's Opens (batch 10): triage

| Open | Truly Kyle's? | Can he answer from the scenario alone? |
|---|---|---|
| Common: whether inactive is needed | Yes: it decides whether a move to inactive can return a deposit | Yes |
| Common: a death as a status or a fact beside it | Yes: the file's design departs from R-08's words (a rule conflict) | Yes |
| SCN-0183: the $20 cut-off charge after a move-out | Yes: money, the tariff's words | Yes |
| SCN-0184 (1): a gap still a transfer | Yes: law | Yes |
| SCN-0184 (2): a move at a city that refunds "at disconnection" | Yes | Yes |
| SCN-0186: who pays Mar 20 – 23 | Yes: money | Yes |
| SCN-0187 (1) the balance, (2) the late penalty, (3) "changed over" | Yes: money, law, rule conflict | Yes; (1) and (3) are linked, and could be asked together |
| SCN-0190: a turn-off at the customer's request as a disconnection | Yes: law and tariff words | Yes; add the turn-on deposit (S11) |
| SCN-0192: joins SCN-0184 (2) | Yes, but it is a different question | No: needs its own wording (S5) |
| **Missing:** SCN-0191 (c), cutting off or declining a partner who stayed | Yes: law | Add it (S7) |
| SCN-0182: tax on the turn-off fee | Tax advisor, correctly not Kyle | Yes |

For Ryan, not Kyle: the three setting defaults in S10.

---

## 6. SCN-0191 and 0192 (check 5)

- **Law.**
  - §7.45(3)(C)(i) is quoted exactly (tac7-45.txt:230 – 231).
  - (3)(C)(vi) is paraphrased correctly (:245 – 247).
  - (4)(E)(i) is right (:290 – 293).
  - (c)'s use of (3)(C)(vi) to justify cutting off a household that is already served goes beyond the text (S7).
- **Built claims.**
  - SCN-0191 claims only the boundary reading as built, and puts the refusals in the core: correct. Nothing in the schema ties a debt to a premise.
  - SCN-0192's "a bill per premise; a final bill on an account that stays active" matches the bill check round 13 verified.
- **Tax on the workshop.** Correct (§2 above), as `tax.md` SCN-0106 (b) does.
- **Cast.** BB-38's deposit conflicts with the commercial deposit rule (S6). GP-22 and GP-23 are consistent with the cast.

## 7. Plain language

No table or column names appear in the scenario text. Codes (R-10, CI-n, answer numbers) follow their plain meaning. "K-11" is the one label the reader cannot look up as written (N1).
