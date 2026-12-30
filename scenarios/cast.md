# The cast

The utilities, places and customers the scenarios use. Decided 2026-11-02 (DECISION-LOG: the cast is modelled on real small-city gas tariffs, under invented names). The two city systems take their structure and rates from real published Texas tariffs, cited per item from `cast-sources/texas-city-gas-tariffs-2026-11-02.md` (retrieved 2026-11-02). Anything not from a source is marked **(invented)**: a choice made so a scenario has something to test, not a claim about any real city.

A scenario names the cast member and cites only what it changes. If a scenario needs a fact the cast doesn't have, add it here first.

**What the cast does not hold.** The city's gas-cost over/under balance, its supply purchases and its year-end true-up are the city's own books, not platform records (Kyle 10-14). The platform keeps each month's gas-cost figure the city gives it, and every past one. Each utility's tariff values are its own (standing rule: the utility owns regulated values).

---

## 1. Pecan Flat Municipal Gas — the small system

Modelled on **Stinnett** (fee schedule A7.000, ordinance 339-26 of 2/11/2026). About **400 meters (invented)**; the source town has 29 miles of main and about 1,700 people.

| Item | Pecan Flat's tariff | Source |
|---|---|---|
| Classes | one: every customer on the same rate | Stinnett |
| Unit | Mcf | Stinnett |
| Minimum bill | $20.00 a month | Stinnett |
| Rate | $9.00 per Mcf, plus the city's actual gas cost per Mcf | Stinnett |
| Gas cost | the city's purchase price per Mcf, set monthly | Stinnett ("adjusted monthly as necessary") |
| Inside / outside city | same rate | Stinnett (no split) |
| Due | the 1st of the month | Stinnett |
| Late penalty | 10% of the amount due if not paid in full by the 1st: the full amount owed, not the current bill only, because the tariff says so, but never on an earlier penalty, which never compounds (Kyle 11-03, answer 3 and flag 2; Kyle 11-05, answer 4: the utility's full-amount setting; confirmed by Ryan 2026-11-22). Charged every month an amount stays unpaid (except under a payment plan, below), the utility's own setting (Ryan 2026-11-22; **invented** for Pecan Flat, the source says only "10% of the amount due") | Stinnett |
| Cut-off | unpaid at 1:00 p.m. on the 10th: a $20 service charge is added and service is cut off | Stinnett |
| A final balance left unpaid | **sent to collections 30 days after the final bill's due date, or after the due date of the bill carrying the amount if that is later (invented)**; **no write-off age set (invented)**, so the core proposes no write-off (SCN-0052). A due date on a holiday does not move (**invented**; as SCN-0164). Kyle notes that standard practice moves it to the next business day (12-02): that is the default for a utility that states nothing, and Pecan Flat's stated 1st is kept to test one that doesn't | `account-lifecycle.md` SCN-0183 |
| Deposit | residential $100, commercial $200; an extra $125 after a second disconnection for nonpayment, as a top-up of the one deposit balance; the two disconnections are counted over a rolling 12 months; reconnection is not held for it, since the tariff doesn't say so (Kyle 11-03, answer 15) | Stinnett |
| Deposit refund | not stated in the source. **(invented)** At move-out the deposit pays the final bill and whatever else is owed, oldest first (the part matching a disputed charge is held until the dispute is resolved, and a returned check's fees, and provisionally its late penalty, are not taken from it: Kyle 12-30, SCN-0228) (`account-lifecycle.md` SCN-0220, 0224) and the rest is returned; no refund while service continues | — |
| Deposit interest | not stated in the source; **none (invented)**; no state floor binds a city system | — |
| When a payment counts as made | **the day it is received (invented)**, by any channel; the source is silent | — |
| Returned check | $25, plus $7 certified mail; a $20 late fee if the check is not made good by the 10th; the ordinary late penalty as well (Kyle 12-02, batch 4; `cash.md` SCN-0084). Charged by the bank's code: not for the utility's or the bank's own error, nor an unauthorized debit | Stinnett |
| Reconnect | $30 in office hours, $45 after | Stinnett |
| Meter re-read | free once a calendar year, otherwise $5, waived if the city's read was wrong | Stinnett |
| Senior deposit | $40 for a customer aged 65 or over; $100 until a date of birth is on file (Kyle 11-03, answer 16) | borrowed from **Sealy** |
| Local sales tax | **city 1.5%, adopted in 1987 (invented)**, so it may not reach residential gas (Tax Code §321.105(a)); business gas carries it with the state's 6.25% | `scenarios/tax.md` SCN-0111 |
| County sales tax | **none (invented)**: Pecan Flat's county levies no sales tax | `scenarios/tax.md` |
| Payment plans | not stated in the source. **(invented)** One missed installment breaks a plan after 5 days' grace; current bills are not a trigger; the whole balance then falls due; no one-time penalty; only the balance a plan covers is exempt from the late penalty, while the plan is active, and a penalty so skipped is never charged later; a schedule may be changed within the grace (`collections.md` SCN-0239) | — |
| Pipeline safety fee | **not billed (invented)**: the city absorbs it, so it never appears on a bill (Kyle 11-03, answer 2) | 16 TAC §8.201 lets the operator recover it; the source is silent |
| Rate change partway through a period | **not stated in the source**; the city states the method (split by days, by read date, or by cycle) each time it enters a rate change, with no default (Kyle 11-03, answer 1) | — |
| Bill disputes | **not stated in the source**: the platform default applies (Ryan 2026-11-07, 2026-11-22; Kyle 12-02: until a recorded resolution, no 60-day end; `disputes.md`). `disputes.md` SCN-0177 alone supposes an ordinance of its own from Feb 26, 2027 (**invented**) | — |

## 2. Bluebonnet City Gas — the larger system

Modelled on **Brenham** (tariff section 500, effective 10/1/2026). About **5,000 meters**; the source serves "more than 5,100 customers". Rates are Brenham's, rounded to the nearest $0.05 or $0.01.

**Rate schedules** (per month, and per Mcf; inside the city limits is "urban", outside is "rural"):

| Schedule | Class | Who qualifies | Customer charge | Distribution |
|---|---|---|---|---|
| R-U | Residential, urban | load of 350 cubic feet an hour or less | $12.80 | $2.96 |
| SC-U | Small commercial, urban | 350 cubic feet an hour or less | $12.80 | $2.96 |
| LC-U | Large commercial, urban | over 350 cubic feet an hour | $72.10 | $2.01 |
| LI-U | Large industrial, urban | over 36,500 Mcf a year | $70.55 | $1.84 |
| R-R | Residential, rural | outside the city limits | $14.75 | $3.41 |
| SC-R | Small commercial, rural | outside the city limits | $14.75 | $3.41 |
| LC-R | Large commercial, rural | outside the city limits | $82.90 | $2.31 |
| G | Governmental | the school district, the county, the college, the state, the US, city departments | $72.10 | $1.67 |

| Item | Bluebonnet's tariff | Source |
|---|---|---|
| Unit | Mcf | Brenham |
| On the platform | live from **Jan 1, 2026 (invented)**; bills before that stay in its old system, and balances from it were loaded before January 2026 closed (SCN-0050) | — |
| Gas cost | a fixed **commodity charge of $5.35 per Mcf** on every schedule, plus a monthly **gas cost adjustment** per Mcf that can be a charge or a credit; the adjustment is set at month end and applies to the whole billing month, never split, and is fixed once locked (Kyle 11-03, answer 1). **The figure locked at the end of a month applies to the next month's billing runs (invented)** | Brenham sheet 595 |
| Minimum bill | the customer charge, every month, even while service is off for the summer | Brenham |
| Installments offered on a correction | when its hidden extra is over $200 (**invented**) | Kyle 12-02; SCN-0138 |
| Due | 15 days after the bill is issued; a weekend or holiday due date moves to the next workday | Brenham |
| When a payment counts as made | **the postmark for mail, the sent date for electronic payments, the day received for a payment at the counter (invented)**; the source is silent, and the method varies by place (CI-058) | — |
| Late penalty | rates are "net"; the "gross" rate for a late payment is 10% higher, on the current bill only, charged once (the platform default where the tariff doesn't say otherwise; Kyle 11-03, answer 3), on every tariff-priced line (customer charge, distribution, commodity, gas cost adjustment), never on a tax or state fee; as a forfeited prompt-payment discount it is taxed like the gas, so it carries every tax the gas on that bill carries (Kyle 11-05, answers 3a and 3b; `tax.md` SCN-0104 (b); to confirm with Kyle and a tax advisor before go-live). A dispute follows Bluebonnet's own rule (the "Bill disputes" row below), not Kyle's answer 1 (Ryan 2026-11-22) | Brenham |
| Delinquency | an unpaid bill on the due date makes all the customer's city services delinquent | Brenham (the platform bills gas only; see open questions) |
| Bill disputes | a customer may ask in writing for an investigation; **the disputed bill should still be paid**; the city investigates promptly and credits anything shown to have been paid in error; no disconnection and no harm to the customer's credit during the investigation, which ends at resolution. Silent on the late penalty (the gross rate is not said to be waived) | Brenham, rules of service ("Disputed Bills", the Utility Customer Service/Billing page; tariff Sheet 511 in the wave-3 inventory); modelled in `law/dispute/examples/dispute_tariff.brenham.yaml` |
| Deposit | homeowner $150; renter $250; landlord $300; commercial twice the highest monthly bill, at least $300 | Brenham |
| Deposit refund | two routes only (Kyle 11-03, answer 13): (a) after 12 months with no returned checks, no disconnect notice, no more than two late penalties in a rolling 12 months (answer 14) and no bill past due, credited to future bills, or by check if the customer asks; (b) at disconnection, applied to what is owed and the rest refunded, the customer owing any shortfall; a cut-off for non-payment counts (Kyle 12-30). The source's "It is also refunded if no bill is past due" is a condition of route (a), not a third route | Brenham |
| Deposit interest | not stated in the source; **none (invented)**. An applicant never served whose deposit was held over 30 days: Kyle 12-30 adds interest and says his answer goes for Bluebonnet too; whether that reaches a city that pays none, and at what rate, is **Open (Kyle)** | — |
| Two applicants for one house | **(invented)**, stated before go-live with no default: an applicant shows its right to the house (a renter, its lease or the landlord's written word; a buyer, its deed or closing statement). With two who both show one, provisionally (law, with counsel): the first to show one is served, and a holding begun ends only on the holder's word, when it has left, or on a court order such as an eviction (its gas can also be cut off for non-payment or safety, Kyle 12-30) (`account-lifecycle.md` SCN-0227). The time each application is received is kept. Pecan Flat and Gulf Plains state theirs when their scenarios reach it | — |
| Turn on or off at the customer's request | $50, plus $25 after hours; office hours 8:00 a.m. – 5:00 p.m. on workdays (**invented**); the $25 is owed only when the customer asks for, and gets, a visit outside office hours, not when the utility runs late (**invented**: Bluebonnet's setting, stated before go-live; `service-orders.md`) | Brenham |
| A final balance left unpaid | **sent to collections 45 days after the final bill's due date (invented**, stated before go-live as Ryan ruled 2026-12-17; `account-lifecycle.md` SCN-0217, 0218) | — |
| Service fees and tax | Bluebonnet flags its gas lines taxable, not its service fees (turn on or off, relight) (**invented**; whether a fee is taxable is open with the tax advisor before go-live, SCN-0182) | — |
| Pilot relight | $15, or $30 after hours | Brenham |
| Taxes | "all taxes applicable to the sale of natural gas, excluding gross receipts taxes" | Brenham |
| Local sales tax on residential gas | **kept, city rate 1% (invented)**: the city's sales tax predates Oct 1, 1979 and it kept the tax on residential gas (invented); it applies inside the city limits only, on the lines the city flags taxable (Kyle 11-03, answer 4); Bluebonnet flags every gas line (**invented**) | Tax Code §321.105 |
| Tax rows | Bluebonnet's own rows, in stack order, each on the lines it flags taxable and never on another tax: **1 the State of Texas 6.25%** (Tax Code §151.051(b)), not on residential gas (§151.317); **2 Bluebonnet County 0.5% (invented name and rate)**, not on residential gas (34 TAC §3.334(l)(1)); **3 the city 1%**, on residential gas too (the row above); **4 the Bluebonnet Crime Control District 0.25% from Jan 1, 2027 (invented)**, citywide, which taxes residential gas too (§321.1055); **5 the Bluebonnet Area Transit Authority 0.25% (invented)**, east of Main Street only, until Sep 30, 2027, not on residential gas; a quarter percent is the least a Texas transit authority may levy (Transportation Code §451.404(a), §452.401(a), §460.551(a)). No hospital district (removed 2026-11-25: with transit at 0.25% it would pass the 2% limit). Every local tax at a location, a transit authority's included, counts toward the 2% limit (Tax Code §321.101(f)): east of Main the local total is 2.0% in 2027 until Sep 30. Every Bluebonnet premise is in Bluebonnet County (**invented**); a premise is in each place only by its own recorded membership | `scenarios/tax.md` |
| Pipeline safety fee | **billed once a year, $1.00 per service line, on the March bill, not to state agencies (invented timing)**: added only in the month the city passes it on, within §8.201's limits (Kyle 11-03, answer 2) | 16 TAC §8.201 |
| Rate change partway through a period | **not stated in the source**; the city states the method each time it enters a rate change, with no default (Kyle 11-03, answer 1); the 2021 release ties a change to "the October utility billing cycle" | Brenham news release 2021 |

---

## 3. Gulf Plains Gas Company — the regulated contrast

An investor-owned gas utility regulated by the Railroad Commission, serving the unincorporated area around Bluebonnet. It went live on the platform on **Jan 15, 2026 (invented)**; its meter-test history before that date was migrated, and so were two years of each customer's usage by billing period, so §7.45(6)(D)'s two-year average can be read from its first bills (`disputes.md`). It is the case where the Texas customer-service rules (16 TAC §7.45) bind of their own force, and where a city franchise fee would apply in a city it serves. **Its tariff is not yet drafted**: it will be modelled on a real Railroad Commission tariff when the first scenario needs it. Until then (**invented**): meters are read on the 1st and bills issued on the 5th for the month before; a bill is due 20 days after issue (16 TAC §7.45 sets 15 as the least); the billing period is the calendar month read (`unmatched-cash-and-pledges.md` SCN-0124).

**Late penalty (invented, until the tariff is drafted):** 5% of what is unpaid of a bill after its due date, charged once, the day after (first used in `disputes.md`; also `account-lifecycle.md` SCN-0187). A due date on a weekend or a holiday does not move (**invented**; the tariff is not drafted; so SCN-0027's Mon May 25, 2026, Memorial Day, stands).

**Field work (invented, until the tariff is drafted):** no charge for a leak check or for restoring service after a safety shut-off (`service-orders.md` SCN-0211).

**Payment plans (invented, until the tariff is drafted):** Gulf Plains' plan tariff: a plan breaks on one missed installment or on any new arrears (a current bill unpaid after its due date), once 10 days' grace have run; a current bill paid late but within the grace is not a break of its own; on a break the whole balance falls due; no one-time penalty (`account-lifecycle.md` SCN-0223). An installment paid only in part when the grace ends is missed (`collections.md` SCN-0236).

**A final balance left unpaid (invented, stated before go-live as Ryan ruled 2026-12-17):** sent to collections 60 days after the final bill's due date. Gulf Plains' write-off threshold, for any receivable, is 180 days from the receivable's own date (as SCN-0052), the core proposing and a supervisor approving (**invented**; `bills.md` SCN-0198).

## 4. The State of Fremont — a non-Texas set of law rows

An **invented** state, so a scenario can show that a statutory rule is a row for its place and nothing is hard-coded to Texas. Its rows are drafted when the first scenario needs them (for example, a winter disconnect ban or required deposit interest).

**Prairie Line Gas Company (invented)**: an investor-owned gas utility regulated by Fremont's commission, live on the platform from Jan 1, 2026. Its tariff is drafted only as far as a scenario needs.

Fremont's rows so far (all **invented**):

| Rule | Fremont | First used |
|---|---|---|
| Deposit interest | simple interest on a residential cash deposit from the day posted, at the state's yearly rate (2% for 2026), actual days over 365, rounded per accrual; no minimum holding period; a floor for every utility the commission regulates | SCN-0032 |
| Sales tax | Fremont 5%, on residential gas too, charged on the bill including a city's utility users' tax; the City of Lakeview's utility users' tax 3%, first in the stack | SCN-0112 |
| Unclaimed property | a holder may set off a debt the owner owes it on another payment before reporting a credit | SCN-0103 |

---

## 5. Held money and agencies

Used by `unmatched-cash-and-pledges.md`. Every value and agency here is **invented**. The settings are each utility's own, with no platform default (Kyle 10-15, K-07).

| Utility | Service level for held money | Retention before return or report |
|---|---|---|
| Pecan Flat | 10 days | 180 days |
| Bluebonnet | 10 days | 180 days |

| Agency | Utility | Kind | Agreement in force | Days to pay a pledge | Hold while eligibility is checked |
|---|---|---|---|---|---|
| Coastal Prairie Community Action Agency | Gulf Plains | energy assistance (CEAP) | from Jan 1, 2026, the CEAP vendor agreement (an earlier revision, same terms) | 45 | 5 business days |
| St. Brigid's Helping Hands | Gulf Plains | charity | from Jan 1, 2026, a letter agreement | 30 | none |
| Mesquite County Community Action Agency | Pecan Flat | energy assistance (CEAP) | from Jan 1, 2026, the CEAP vendor agreement (an earlier revision, same terms) | 45 | 5 business days |
| Bluebonnet Area Ministries food pantry | Bluebonnet | charity | from Dec 1, 2026, entered Dec 17 (SCN-0128) | 30 | none |

The 45 days and 5 business days are the CEAP vendor agreement's terms (design source VA-26); the charities' are invented. They are contract terms, not law. An agreement also says whether a leftover is held for the customer or refunded to the agency; Coastal Prairie's says nothing (**invented**), so it is refunded (Kyle 12-02; SCN-0127).

## 6. Gas cost, zones and reads

Used by `gas-cost-zones-and-reads.md`. Every value here is **invented** unless a source is named.

**Part-month customer charges.** Bluebonnet keeps the platform default, a share by days (**invented**: its setting; SCN-0146). Gulf Plains uses the platform default until its tariff is drafted (SCN-0161).

**Part-month minimum.** Pecan Flat shares its $20.00 monthly minimum by days for a part month (**invented**: its setting, separate from the customer-charge setting since Pecan Flat has no customer charge; SCN-0164).

**Billing days.** Pecan Flat reads around the 15th and issues bills on the 20th, due the 1st (the 20th is SCN-0053's). Bluebonnet reads most meters on the 15th, weekends included, and issues bills the next day (the reference bill, Nov 16); BB-17, BB-22, BB-23 and BB-27 read on the last day of the month (their scenarios say when they bill). Gulf Plains reads on the 1st and bills on the 5th (§3), or the next workday when the 5th is a holiday (**invented**; SCN-0168).

**Gas cost figures.** Each figure is one per billing month, never split, and fixed once locked (Kyle 11-03, answer 1). A bill's billing month is the month of the billing run it was computed in, whenever it is issued, at all three utilities (Kyle 12-02, batch 7 question 4; the platform default).

| Utility | How the figure is set | Billing month: figure |
|---|---|---|
| Pecan Flat | the city's purchase price per Mcf for the month before, entered when the supplier's invoice comes, by the 15th | November 2026 bills: $6.10; December 2026: $6.85 |
| Bluebonnet | the gas cost adjustment per Mcf, locked at the end of a month for the bills of the next | September 2026 bills: $0.30; October and November: $0.42 (`cancel-rebill.md`); December: $0.58; January 2027: $0.71; February 2027: $0.62; March 2027: $0.49; June 2027: $0.40 (February and June: `account-lifecycle.md`) |
| Gulf Plains | a gas cost factor per Mcf that it files by the last business day of a month for the next month's billing runs, under its own tariff, which carries the factor in effect forward until a new one is filed (16 TAC §7.5519 lets a regulated utility have such a clause but leaves its terms to the Commission in each case) | $3.40 in every month of 2027 used here, until November 2027: $3.90 (SCN-0149) |

**Gulf Plains' rates** (until its tariff is drafted): customer charge $15.00 a month, delivery $4.10 per Mcf (GP-06's figures, `cash.md`), plus the gas cost factor; no tax line.

**Pressure zones (Bluebonnet).** Bluebonnet defines its zones itself (Kyle 10-15, K-02): *Standard delivery*, factor 1.0000; *Industrial Park*, factor 1.0400 (BB-08's, SCN-0055), and 1.0600 from Mar 1, 2027 after the city raises the line pressure there; *Mill Road*, factor 1.0437 (BB-21's, SCN-0154); *Courthouse Square*, BB-03's: 1.0500, and 1.0800 from Mar 1, 2027 (SCN-0078). A zone is assigned to the premise, with dates; each meter set there is confirmed against it by a named person before it is activated.

**Estimates.** Pecan Flat and Bluebonnet: an estimate is the customer's average usage over its last three months billed on actual readings, estimated months skipped (SCN-0159), rounded half-up to the meter's tenth, a cap of 3 estimates in a row (the cap is the platform default; the source tariffs say nothing about estimates). Gulf Plains: the same month last year, read from the readings taken at the address across meters and customers (SCN-0161), the same cap. Under the cap as built, the third estimate in a row raises an exception and is approved only after a supervisor resolves it, by an override or a field order. At Gulf Plains, Texas also requires an actual reading at least every six months (16 TAC §7.45(6)(C)).

**Estimated bills and cut-offs.** Pecan Flat's and Bluebonnet's tariffs say nothing, so each stated its rule before go-live (Ryan 2026-11-25, the go-live rule): an estimated bill may ground a cut-off like any other (**invented**). At Gulf Plains, 16 TAC §7.45(4)(E)(vii) decides.

**High usage (Bluebonnet).** The core raises a delivery-blocking exception on a bill whose read is more than twice the customer's average of its last three months (**invented**: Bluebonnet's setting; `bills.md` SCN-0195, 0196).

**Readings and meters** (`meters-and-readings.md`, **invented** as each utility's choices). Bluebonnet: approves clean readings automatically; a run skips readings not yet approved, their bills waiting; redeployment policy "either"; its reading checks include a reading lower than the last and a tamper sign (its high-usage check is the bill's, above). Pecan Flat: approves no reading automatically; its run setting for readings not yet approved is *block the run* (the default). Gulf Plains: its run setting is *skip* (the bill waits for its reading). Meters M-5101 – M-5104: Bluebonnet, each in service since Jun 1, 2024.

**Meters.** Pecan Flat's residential meters normally have a four-dial index in hundreds of cubic feet (Ccf), which rolls over after 9,999; PF-01's reads in Mcf to a tenth. Bluebonnet's and Gulf Plains' residential meters read in Mcf to a tenth. BB-19's and BB-21's meters have an index multiplier of 10 (BB-21's reads to hundredths).

## 7. Cut-off rules and reconnection

Used by `collections.md`. Each utility states its rule before it goes live (Ryan 2026-11-25), with at least one written notice that says how to dispute the bill (Ryan 2026-12-23). Written against the cut-off rule's design (v5.4.2-37, a standalone patch in review, not mirrored). Every value is **invented** unless a source is named. Gulf Plains' own row restates the Texas row, stated before go-live (its tariff is not drafted), as Kyle read it on 2026-12-30 (GBM `application/kyle-decisions-2026-12-30-cut-offs-and-pledges.md`; `collections.md` SCN-0233). At every utility here, unless its own tariff speaks: a notice counts from its mailing or handing over, and one that comes back before the cut-off does not count; a plan or a medical hold cancels a notice already sent.

| Part | Pecan Flat | Bluebonnet | Gulf Plains |
|---|---|---|---|
| Notice | one, by mail, in English, saying how to dispute the bill, mailed at least 5 calendar days before the day it names, good for 30 days (Stinnett states none) | one, by mail, in English and Spanish, saying how to dispute the bill, mailed at least 10 calendar days before the day it names, good for 30 days (Brenham states none) | the Texas row: a "Termination Notice", mailed or hand-delivered at least 5 working days before the day it names, in English and Spanish (no exemption on file), with its required content and how to dispute the bill (16 TAC §7.45(4)(C)); good for 30 days |
| Earliest day | the 10th, at 1:00 p.m. (Stinnett); read as "on or after the 10th" | none beyond the notice | after 5 working days, counted from the first working day after the day the bill became delinquent (§7.45(4)(C); Kyle 12-30); the notice may run beside them, and Gulf Plains mails it on the first working day the bill is delinquent |
| Closed days | no cut-off on a day the office is closed (Saturday, Sunday, the city's holidays) or the day before one | the same; office 8:00 a.m. – 5:00 p.m. on workdays (§2) | staffed Monday to Friday, closed on Presidents' Day; the Texas rule (§7.45(4)(F)) |
| Weather | the Texas freeze words as its own, all year, but reading the forecast's low (our standard margin, the utility's own rule: Ryan 2026-12-30) | the same | the Texas rule (16 TAC §7.460(b)(1)), the forecast's high (Kyle 12-30); its own row reads the low, our standard margin |
| Medical hold | the Texas words as its own; requests accepted until the gas is off | the same | the Texas rule (§7.45(4)(H)), filed within the same 5 working days as the earliest day; beyond the rule, accepted until the gas is off (Kyle 12-30) |
| Pledge | the Texas words as its own | the Texas words as its own | the Texas rule (§7.460(b)(2)) |
| Floor | none | none | none (the Texas row states none) |
| Debts that cannot ground it | a previous occupant's (Local Gov't Code §552.0025(a), binding); a late penalty alone, its bill paid (a code since -37's second round, `collections.md` finding 9) | the same | the seven of §7.45(4)(E) |
| What stops each act | a notice: a bankruptcy; a senior's later due date not yet passed (Util. Code ch. 182); a medical hold; a plan kept (Kyle 12-30). An order: those, and a pledge, a debt that cannot ground it, a notice sequence not complete, and a dispute (the platform default, `disputes.md`). A cut-off: all of those, and the freeze rule and a closed day (the weather is read for the cut-off, not the order). A bankruptcy, the senior's date and the previous occupant's debt bind; the rest are the city's own. (Since -37's second round the city law row for homes has the senior's date stop the order and the cut-off, not the notice: `collections.md` finding 11.) (A late fee's stops are the late-fee and dispute rules', not this row's.) | the same, a dispute by Bluebonnet's own rule (§2: no disconnection while it is investigated) | the Texas row's list, with a plan kept and a medical hold stopping the notice too (Kyle 12-30) |
| Charge at the cut-off | $20.00 (Stinnett); only with an actual cut-off, not for being unpaid (Kyle 12-02, batch 6; `account-lifecycle.md` SCN-0183) | none | none |
| Reconnection | once everything past due, the $20.00 and the reconnection fee are paid; $30.00 in office hours (8:00 a.m. – 5:00 p.m. on workdays), $45.00 after, judged by the time the customer asks the gas back for (Stinnett's fees) | not yet stated (its turn-on fee is "at the customer's request") | not yet stated (tariff not drafted) |

---

## Customers

| ID | Utility | Who | Schedule | Notes |
|---|---|---|---|---|
| PF-01 | Pecan Flat | homeowner, residential | — | deposit $100 |
| PF-02 | Pecan Flat | renter aged 67 | — | senior deposit $40 |
| BB-01 | Bluebonnet | homeowner inside the city | R-U | deposit $150 |
| BB-02 | Bluebonnet | renter outside the city | R-R | deposit $250 |
| BB-03 | Bluebonnet | the county courthouse, inside the city, west of Main Street | G | a governmental account; no pipeline safety fee if a state agency; a government sales-tax exemption for gas from Jan 1, 2026, verified Jan 9 (`tax.md` SCN-0107) |
| BB-10 | Bluebonnet | a bakery inside the city | SC-U | west of Main Street; taxed by the state, county and city, and from Jan 1, 2027 the crime-control district (`tax.md`) |
| BB-11 | Bluebonnet | homeowner just outside the city, annexed Feb 15, 2027 | R-R, then R-U | `tax.md` SCN-0108 |
| BB-08 | Bluebonnet | large commercial outside the city, at elevated pressure | LC-R | SCN-0055, SCN-0106 |
| BB-12 | Bluebonnet | renter in the city's extraterritorial area, wrongly placed inside on the tax axis | R-R | `tax.md` SCN-0110 |
| BB-13 | Bluebonnet | a hardware store east of Main Street | SC-U | `tax.md` SCN-0115 |
| BB-14 | Bluebonnet | homeowner east of Main Street | R-U | `tax.md` SCN-0115 |
| BB-15 | Bluebonnet | homeowner inside the city, its district membership never recorded | R-U | `tax.md` SCN-0105 |
| PF-03 | Pecan Flat | a café | — | state and city sales tax |
| PF-04 | Pecan Flat | a house rented to visitors by the week | — | taxed: not residential use (`tax.md` SCN-0111) |
| PF-05 | Pecan Flat | a home with a hair salon on the same meter | — | predominant use, Open (`tax.md` SCN-0111) |
| PF-06 | Pecan Flat | a rented house, residential | — | same landlord as PF-07 (`unmatched-cash-and-pledges.md`) |
| PF-07 | Pecan Flat | a rented house, residential | — | same landlord as PF-06 |
| BB-16 | Bluebonnet | homeowner inside the city, named like BB-01 | R-U | `unmatched-cash-and-pledges.md` SCN-0117 |
| GP-01 | Gulf Plains | residential, unincorporated area | — | Texas law binds; rates invented per scenario until the tariff is drafted |
| GP-06 | Gulf Plains | residential, unincorporated area | — | $15.00 a month and $4.10 per Mcf, no tax line (`cash.md`; `unmatched-cash-and-pledges.md`) |
| GP-07 | Gulf Plains | residential | — | `unmatched-cash-and-pledges.md` SCN-0126 |
| BB-09 | Bluebonnet | renter outside the city | R-R | deposit $250 (`cash.md`; `unmatched-cash-and-pledges.md`) |
| BB-17 | Bluebonnet | homeowner inside the city, west of Main, read on the last day of the month | R-U | `gas-cost-zones-and-reads.md` |
| BB-18 | Bluebonnet | a machine shop opening in the Industrial Park, outside the city | LC-R | `gas-cost-zones-and-reads.md` SCN-0136 |
| BB-19 | Bluebonnet | a laundry inside the city, west of Main, on a meter with an index multiplier of 10 | LC-U | `gas-cost-zones-and-reads.md` SCN-0138 |
| GP-08 | Gulf Plains | residential, unincorporated area, a yard with a dog | — | `gas-cost-zones-and-reads.md` SCN-0142 |
| BB-20 | Bluebonnet | homeowner inside the city, taking over BB-17's house from Dec 11 | R-U | `gas-cost-zones-and-reads.md` SCN-0146 |
| BB-21 | Bluebonnet | a dry cleaner on Mill Road, outside the city, on a meter with a multiplier of 10 | LC-R | `gas-cost-zones-and-reads.md` SCN-0154 |
| GP-09 | Gulf Plains | residential, unincorporated area, behind a locked gate the customer keeps closed | — | `gas-cost-zones-and-reads.md` SCN-0148 |
| BB-22 | Bluebonnet | homeowner inside the city, read on the last day of the month; moves out Dec 10 | R-U | deposit $150; `gas-cost-zones-and-reads.md` SCN-0155 |
| BB-23 | Bluebonnet | new owner of BB-22's house from Dec 11, read on the last day of the month | R-U | SCN-0155 |
| BB-24 | Bluebonnet | homeowner outside the city | R-R | SCN-0156 |
| BB-25 | Bluebonnet | homeowner outside the city, behind a gate locked for three months | R-R | SCN-0159 |
| BB-26 | Bluebonnet | homeowner outside the city | R-R | SCN-0160 |
| GP-10 | Gulf Plains | residential, a newly built house from Feb 10, 2027 | — | SCN-0161 |
| GP-11 | Gulf Plains | residential, an existing house from Feb 10, 2027 | — | SCN-0161 |
| PF-08 | Pecan Flat | residential, moves out Nov 30; its meter reads in Mcf to a tenth | — | deposit $100; SCN-0162 |
| PF-09 | Pecan Flat | residential, moves out Nov 25; its meter reads in Mcf to a tenth | — | deposit $100; SCN-0164 |
| PF-10 | Pecan Flat | residential, takes PF-09's house from Nov 26 | — | SCN-0164 |
| BB-27 | Bluebonnet | renter inside the city, read on the last day of the month; moves out Dec 10, no one follows | R-U | deposit $250; SCN-0167 |
| BB-28 | Bluebonnet | homeowner outside the city | R-R | SCN-0166 |
| GP-12 | Gulf Plains | residential, unincorporated, from Jan 15, 2027; moves out Jun 10, 2027 | — | $200 cash deposit at 2.5%; SCN-0168 |
| GP-13 | Gulf Plains | residential, takes GP-12's house from Jun 11, 2027 | — | SCN-0168 |
| GP-14 | Gulf Plains | residential, unincorporated | — | January usage 14.0 Mcf (2025), 16.0 (2026); `disputes.md` SCN-0169, 0170 |
| GP-15 | Gulf Plains | large commercial, unincorporated (**invented** class) | — | `disputes.md` SCN-0169 (e) |
| GP-16 | Gulf Plains | residential, unincorporated | — | February usage 12.0 Mcf (2025), 14.0 (2026); `disputes.md` SCN-0172 |
| GP-17 | Gulf Plains | residential, a newly built house from Mar 1, 2027 | — | `disputes.md` SCN-0171 |
| PF-11 | Pecan Flat | residential | — | `disputes.md` SCN-0174, 0176, 0180 |
| PF-12 | Pecan Flat | residential | — | `disputes.md` SCN-0175 |
| PF-13 | Pecan Flat | residential | — | `disputes.md` SCN-0177 |
| PF-14 | Pecan Flat | residential | — | `disputes.md` SCN-0177 |
| BB-29 | Bluebonnet | homeowner inside the city, receives the reference bill | R-U | `disputes.md` SCN-0178 |
| BB-30 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; bought the house Jul 1, 2026; sells and moves out Feb 11, 2027 | R-U | deposit $150 posted Jul 1, 2026; `account-lifecycle.md` SCN-0181 |
| BB-31 | Bluebonnet | buyer of BB-30's house, from Feb 12, 2027 | R-U | SCN-0181 |
| BB-32 | Bluebonnet | renter inside the city, west of Main, read on the 15th, from Sep 15, 2026; moves out Feb 5, 2027, gas turned off | R-U | deposit $250 posted Sep 15, 2026; SCN-0182 |
| BB-33 | Bluebonnet | renter inside the city, west of Main, read on the 15th, from Oct 15, 2026; leaves without notice in March 2027 | R-U | deposit $250 posted Oct 15, 2026; SCN-0186 |
| BB-34 | Bluebonnet | applies for BB-33's house on Mar 22, 2027 | R-U | SCN-0186 |
| BB-35 | Bluebonnet | homeowner; account closed Aug 20, 2026; returns May 17, 2027 to another house inside the city | R-U | deposit $150 each time; SCN-0188 |
| BB-36 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th, from Oct 15, 2026; the house burns on Jun 13, 2027 | R-U | deposit $150 posted Oct 15, 2026; SCN-0189 |
| BB-37 | Bluebonnet | homeowner outside the city, read on the 15th, from Sep 15, 2026; gas off for the summer of 2027 | R-R | deposit $150 posted Sep 15, 2026; SCN-0190 |
| PF-15 | Pecan Flat | renter in a house PF-16 owns; moves out Nov 20, 2026 | — | deposit $100; SCN-0185 |
| PF-16 | Pecan Flat | landlord: owns PF-15's house and others, and takes the gas between tenants by a written agreement | — | SCN-0185 |
| PF-17 | Pecan Flat | renter, takes PF-15's house from Dec 9, 2026 | — | SCN-0185 |
| PF-18 | Pecan Flat | residential; moves out Dec 10, 2026 owing more than its deposit | — | deposit $100; SCN-0183 |
| GP-18 | Gulf Plains | residential, unincorporated; moves from one house to another on Mar 15 – 16, 2027 | — | $200 cash deposit posted Mon Aug 17, 2026; SCN-0184 |
| GP-19 | Gulf Plains | residential, unincorporated; dies Feb 3, 2027 | — | $200 cash deposit posted Tue Sep 1, 2026; SCN-0187 |
| GP-20 | Gulf Plains | GP-19's surviving spouse, in the same house; takes service from Mar 16, 2027 | — | SCN-0187 |
| GP-21 | Gulf Plains | residential, unincorporated; asks for the gas off for the summer of 2027 | — | $200 cash deposit posted Thu Oct 1, 2026; SCN-0190 |
| BB-38 | Bluebonnet | homeowner inside the city with a workshop on its own meter outside the city, both read on the 15th | R-U (house), SC-R (workshop) | the house since Sep 15, 2026, deposit $150 posted that day; the workshop from Nov 16, 2026, the deposit topped up by $300 that day; SCN-0192 |
| GP-22 | Gulf Plains | residential; leaves a house owing, Mar 2027 | — | SCN-0191, `bills.md` SCN-0198 |
| GP-23 | Gulf Plains | residential, unrelated to GP-22; takes GP-22's house | — | SCN-0191 |
| BB-39 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th | R-U | `bills.md` SCN-0193, 0197 |
| BB-40 | Bluebonnet | renter inside the city, west of Main, read on the 15th | R-U | `bills.md` SCN-0194 |
| BB-41 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; reported a gas smell Mar 10, 2027 | R-U | `bills.md` SCN-0195 |
| BB-42 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; a misread in March 2027 | R-U | `bills.md` SCN-0196 |
| BB-43 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; meter M-5101 | R-U | `meters-and-readings.md` SCN-0199, 0202, 0203 |
| BB-44 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; a misread in April 2027 | R-U | `meters-and-readings.md` SCN-0200 |
| BB-45 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; a cracked meter glass | R-U | `meters-and-readings.md` SCN-0200 (d), `service-orders.md` SCN-0212 |
| BB-46 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; meter M-5102 | R-U | `meters-and-readings.md` SCN-0201, 0203 |
| BB-47 | Bluebonnet | renter inside the city, west of Main; a turn-on Jun 3, 2027 at a vacant house, meter M-5105 | R-U | `service-orders.md` SCN-0206 |
| BB-48 | Bluebonnet | homeowner inside the city, west of Main; sells, final reading and gas off after hours Jun 4, 2027 | R-U | `service-orders.md` SCN-0207 |
| BB-49 | Bluebonnet | renter inside the city, west of Main; withdraws a turn-on, Jun 2027 | R-U | `service-orders.md` SCN-0208 |
| BB-50 | Bluebonnet | homeowner inside the city, west of Main; a re-read blocked by a locked gate, Jun 2027 | R-U | `service-orders.md` SCN-0209 |
| BB-51 | Bluebonnet | homeowner inside the city, west of Main; meter M-5106; a re-read replaced by a meter test, Jun 2027 | R-U | `service-orders.md` SCN-0210 |
| BB-52 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; a sale that falls through, Jun 2027 | R-U | `account-lifecycle.md` SCN-0214 |
| BB-53 | Bluebonnet | renter inside the city, west of Main, read on the 15th; cut off for non-payment Jun 14, 2027, then moves out | R-U | deposit $250 posted Sep 15, 2026; `account-lifecycle.md` SCN-0217 |
| BB-54 | Bluebonnet | renter inside the city, west of Main, read on the 15th; moves out with its May bill in dispute | R-U | deposit $250 posted Oct 15, 2026; `account-lifecycle.md` SCN-0218 |
| BB-55 | Bluebonnet | renter inside the city, west of Main, read on the 15th; shares the house with BB-56, moves out Jun 10, 2027 | R-U | deposit $250 posted Oct 1, 2026; `account-lifecycle.md` SCN-0221 |
| BB-56 | Bluebonnet | BB-55's roommate, an authorized-agent contact on its account; takes the gas from Jun 11, 2027 | R-U | `account-lifecycle.md` SCN-0221 |
| BB-57 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; a sale that falls through after the deposit was settled, Jun 2027 | R-U | deposit $150 posted Sep 15, 2026; `account-lifecycle.md` SCN-0226 |
| BB-58 | Bluebonnet | BB-57's would-be buyer; applies Jun 9, 2027 for the gas from Jun 11, never moves in | R-U | deposit $150 paid Jun 9, 2027; SCN-0226 (d) |
| BB-59 | Bluebonnet | renter; applies at the counter Jun 21, 2027 for a vacant house inside the city | R-U | deposit $250 paid Jun 21, 2027; SCN-0227 |
| BB-60 | Bluebonnet | renter; phones Jun 21, 2027 for the same house as BB-59 | R-U | deposit $250 paid by card Jun 21, 2027; SCN-0227 |
| BB-61 | Bluebonnet | renter inside the city, west of Main, read on the 15th; moves out Feb 5, 2027, gas off; disputes its final bill | R-U | deposit $250 posted Sep 15, 2026; SCN-0229 |
| BB-62 | Bluebonnet | landlord living outside the service area; owns three rented houses inside the city, west of Main, read on the 15th; takes the gas between tenants from Jan 15, 2027 | R-U | landlord deposit $300 posted Jan 15, 2027; SCN-0230 |
| BB-63 | Bluebonnet | homeowner inside the city, west of Main, read on the 15th; leaves its June 2027 bill unpaid | R-U | deposit $150 posted Jan 15, 2026, credited to its bills from Jan 16, 2027 by route (a), used up by its March bill, none held since; `collections.md` SCN-0232, 0234 |
| PF-19 | Pecan Flat | residential | — | `meters-and-readings.md` SCN-0201 (c) |
| PF-20 | Pecan Flat | residential, a four-dial Ccf meter; two re-reads in 2027 | — | `service-orders.md` SCN-0213 |
| PF-21 | Pecan Flat | residential; $100 deposit; moves out Jun 8, 2027; its last check comes back | — | `account-lifecycle.md` SCN-0215 |
| PF-22 | Pecan Flat | residential; moves out Jun 14, 2027 with a $45.00 reconnection charge on its May bill in dispute | — | deposit $100; `account-lifecycle.md` SCN-0220 |
| PF-23 | Pecan Flat | residential; a disconnect order scheduled Jun 10, 2027; moves out Jun 9 | — | deposit $100; `account-lifecycle.md` SCN-0224 |
| PF-24 | Pecan Flat | residential; its May check comes back after its deposit's refund was paid | — | deposit $100; `account-lifecycle.md` SCN-0225 |
| PF-25 | Pecan Flat | residential; its May check comes back after the move-out, before its deposit's refund is started, before it is sent, or after | — | deposit $100; `account-lifecycle.md` SCN-0228 |
| PF-26 | Pecan Flat | residential; leaves its May 2027 bill unpaid and is cut off on Jun 10 | — | deposit $100; `collections.md` SCN-0231 |
| PF-27 | Pecan Flat | residential; a payment plan from May 4, 2027 | — | deposit $100; `collections.md` SCN-0239 |
| GP-24 – GP-26 | Gulf Plains | residential, unincorporated area, on a short May 2027 route; GP-26 behind a locked gate | — | `meters-and-readings.md` SCN-0205 |
| GP-27 | Gulf Plains | residential, unincorporated area; two estimates in a row and a third waiting | — | `meters-and-readings.md` SCN-0202 (e) |
| GP-28 | Gulf Plains | residential, unincorporated area; a gas leak found and shut off Jun 1, 2027 | — | `service-orders.md` SCN-0211 |
| GP-29 | Gulf Plains | residential, unincorporated area; moves out Jun 11, 2027 | — | $200 cash deposit posted Aug 3, 2026; `account-lifecycle.md` SCN-0216 |
| GP-30 | Gulf Plains | residential; closed in the old system Sep 30, 2025, its $200 deposit refunded there; loaded closed | — | `account-lifecycle.md` SCN-0219 |
| GP-31 | Gulf Plains | a customer who left in 2024, found in a paper file | — | `account-lifecycle.md` SCN-0219 |
| GP-32 | Gulf Plains | residential; sells, notice to end Jun 15, 2027 | — | `account-lifecycle.md` SCN-0222 |
| GP-33 | Gulf Plains | residential; buys GP-32's house, asks for gas from Jun 10, 2027 | — | `account-lifecycle.md` SCN-0222 |
| GP-34 | Gulf Plains | residential, unincorporated; a deferred payment plan from Mar 1, 2027; moves out Jun 15 | — | $200 cash deposit posted Oct 1, 2026; `account-lifecycle.md` SCN-0223 |
| GP-35 | Gulf Plains | residential, unincorporated, living permanently in a house with its own meter; leaves its January 2027 bill unpaid | — | no deposit; `collections.md` SCN-0233 |
| GP-36 | Gulf Plains | residential, unincorporated; a payment plan from Mar 1, 2027, kept and paid off | — | `collections.md` SCN-0235 |
| GP-37 | Gulf Plains | residential, unincorporated; the same plan, an installment missed | — | `collections.md` SCN-0236 |
| GP-38 | Gulf Plains | residential, unincorporated; the same plan, a current bill unpaid or disputed; February usage 8.0 Mcf (2025), 8.0 (2026) | — | `collections.md` SCN-0237 |
| GP-39 | Gulf Plains | residential, unincorporated; a plan signed Mar 12, 2027 and keyed Mar 16 | — | `collections.md` SCN-0238 |
| PL-01 | Prairie Line (Fremont) | residential | — | deposit $200 |
| PL-03 | Prairie Line (Fremont) | homeowner in the City of Lakeview (invented) | — | `tax.md` SCN-0112 |
| PL-04 | Prairie Line (Fremont) | residential | — | `disputes.md` SCN-0179 |

---

## Questions the real tariffs raise (for Kyle)

None of the five tariffs read publishes these; the scenarios need an answer, or a rule that the tariff must state one. **Questions 1–4 and 6 were sent to Kyle on Nov 2 and answered on Nov 3** (GBM `application/kyle-decisions-2026-11-03-scenario-batch-1.md`; his standing rule: always follow the tariff, and the platform default applies only where it is silent); the answers are folded into the tables above. Question 5 is raised with Ryan when collections scenarios start (after -26 mirrors); question 7 is a schema question for Ryan.

1. *Answered (Kyle 11-03, 1): the method is stated when the rate change is entered, no default; the gas cost adjustment is one locked figure per billing month, never split.* **A rate change partway through a billing period.** No tariff says. Brenham's 2021 release suggests the whole bill goes at the new rates from the first billing cycle after the change. What do city systems do in practice: whole bill by cycle, by read date, or split by days? And if a tariff doesn't say, should the platform refuse to bill the straddling period until the utility states its policy? Second half: is a city's monthly gas cost adjustment a figure per billing cycle (never split), or a dated factor that splits by days like a rate?
2. *Answered (2): only in the month the city passes it on.* **The pipeline safety fee.** Do city systems bill it, and on which bill?
3. *Answered (3): the current bill only by default; the tariff's wording wins.* **The 10% late penalty.** Is it on the current bill only, or on the whole amount due (previous balance and taxes too)?
4. *Answered (4): inside city limits only, on the lines flagged taxable.* **Local sales tax on residential gas, where a city adopts it.** Is the base every gas line (customer charge, distribution, gas cost), and is it charged outside the city limits on a rural schedule?
5. **The combined city bill.** These systems bill gas with water, sewer and trash, and an unpaid bill puts every service at risk. The platform bills gas only at first (Ryan, 2026-10-02). How should a scenario treat a customer whose gas is paid but whose water is not? (This one may be Ryan's, as a product question.)
6. *Answered (13): a condition of the twelve-month route, not a route of its own.* **Brenham's second refund route.** "It is also refunded if no bill is past due." Read literally, almost every customer qualifies at twelve months and the late-penalty limit does nothing. Does it mean at twelve months, or at disconnection?
7. *Answered (Ryan, 2026-11-04): the gas conversion figures are required only on a line billed in an energy unit (therm, dekatherm, MMBtu); a gas line's unit is one of those or Ccf or Mcf; a multiplier is stored with the raw quantity it multiplied. The money stream's patch.* **Bill lines billed in Mcf.** The platform's rule for bill lines (Ryan 10-14, CI-016) requires every gas usage line to carry a meter factor, hundreds of cubic feet used, therms billed and a commodity rate. Both source tariffs bill per Mcf with no therm conversion, and carry the gas cost as its own line. (This one is a schema question for Ryan, not for Kyle.)
