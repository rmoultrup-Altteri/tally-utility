# Collections rules: source inventory and triage (money stream, 2026-12-23; wave 7)

The spec for the collections rule data. Each row names its source and the rule that settles it. A shape is built only with a real source; one without is a recorded residual (memory `source-inventory-first-triage-by-rule`). No patch number is claimed yet.

**Read for this:** GBM at `eb30eb9` (HEAD = origin/main); live `tally` through -34; `law/`; the parity measurement; the design notes of -25, -26, -33, -34; the scenarios in this clone. The legal texts are the copies saved in October (`application/wave3-build-2026-10-18/sources/law-text/`). Re-read there today: 16 TAC §7.45(2)(D), (2)(E), (4); §7.460; Util. Code ch. 182; 52 Pa. Code §§56.22, .114, .116; the CPS disconnection terms. The other states' rows are taken from October's survey (`sources/law-sources.md`), not re-read. **No website was checked today, so a change in law since October would not show here.**

## 1. What exists today (live `tally`)

- **The rule-row machinery** (-17): law and tariff tables, a checked document per row, dates, citations, a close floor. Registered areas: backbilling, deposits, payment allocation, tax levies, disputes. **Disputes (-25) is the model to copy**: a law table, a tariff table, and (only because Ryan ruled one) a platform-default table.
- **The decision record** (-26): every notice, late fee, disconnect order, disconnect and referral cites an eligible decision. Twenty named conditions exist (`collections_conditions`), including `closed_day`, `weather_moratorium`, `notice_sequence_incomplete`, `arrears_below_floor`, `elderly_due_date_delay` and `no_rule_in_force`. **Nothing says which conditions count for which act where.** A decision keeps the rule versions it read in its `inputs`; it cannot cite a row (-26 R2).
- **Payment plans** (-33): typed installments; a breach names its cause (`missed_installment`, `new_arrears`, `late_payments`). No count, threshold or grace is held. A medical hold may name its plan.
- **The record of what was sent** (-34): kind, channel, language, wording version, sent time.
- **Pieces of late-fee data:** `rate_item_versions.in_late_penalty_base` (which charges a penalty is worked out on, -30); `billing_cycles.due_days_after_bill` (one number, no roll rule, no fixed day of the month).
- **Place facts:** a county may name its `weather_station`. No reading or forecast is stored.
- **Not found:** a calendar of the days a utility is open; a record of a senior's due-date request; a record of a Spanish-notice exemption.

## 2. Sources

### Late fees and due dates

| Source | What it says | Binds a city-owned system? |
|---|---|---|
| **Util. Code §§182.001–.005** | On request, a customer 60 or older who is residential and occupies the entire premises has the payment date delayed, without penalty, to the 25th day after issue; for the latest bill, or it and every later one. Proof of age may be required. | **Yes** ("public or private entity"; Kyle 11-05, answer 18) |
| **16 TAC §7.45(4)(A), (B)** | Due no sooner than 15 days after issue. A 5% prompt-payment discount within 10 days is allowed. | No |
| **16 TAC §7.45(2)(D)(iv)** | A payment plan may carry one 5% late penalty on the original amount, not where the bill is unusually high through the utility's error; never a finance charge. | No |
| **Gov't Code §2251.021, .025** | A governmental payer is overdue on the 31st day (46th in some cases) and owes interest at prime + 1%. | Only if a city utility is a "vendor": the TML paper says so, the opinion it cites is unread |
| **52 Pa. Code §56.22** | At most 1.5% a month on the overdue part, 18% a year simple; none on a disputed estimated bill, unless access was refused. | Other state |
| **16 TAC §25.28(b)** (Texas electric, for contrast) | One 5% penalty, commercial and industrial only, never twice on a balance, never on the state. | No |
| **Brenham** | Due 15 days after issue, rolling off weekends and holidays; the late ("gross") rate is 10% higher. | Tariff |
| **Stinnett** | 10% of the amount due after the 1st; unpaid at 1:00 p.m. on the 10th, $20 more and cut-off. | Tariff |
| **Sealy** | Due the 1st; 10% after the 10th; delinquent on the 20th; $30 fee on a delinquent balance of $10 or more; the city manager may waive penalties. | Tariff |
| **Fort Stockton** | Due the 10th; unpaid on the 20th, 10% plus a $50 service-order charge, and cut-off is allowed. | Tariff |
| **Brady** | 10%; due on receipt in one place, at least 15 days after the bill in another. | Tariff |
| **Kyle 11-03 answer 3; 11-05 answers 1, 3a, 3b, 4, 5** | Default base: the current bill only, charged once. A utility may choose the full amount owed, less earlier penalties. Never compounds, never on a tax or state fee. Two types, forfeited discount (taxed like the gas) and penalty (untaxed). A reversed penalty never counts. | Platform |
| **Ryan 11-22** | On the full-amount base the utility must say whether an unpaid bill is charged once or every month. No default. | Platform |
| **Kyle R-11, K-07** | Late fees and exempt programs are dated rule data with a citation. Cities enter their own rules, with no assumed default. | Platform |

### Notices and disconnection

| Source | What it says | Binds a city-owned system? |
|---|---|---|
| ***Memphis Light v. Craft*** (1978) | A city utility that may cut off only for cause must give notice that tells the customer how to contest the bill, and a hearing before someone able to fix it. | **Yes, if** Texas law gives the customer that interest (with counsel) |
| **16 TAC §7.45(4)(C)** | Cut-off is allowed when the bill is unpaid five working days after delinquency **and** a "Termination Notice" was mailed or hand-delivered at least five working days before the stated date. English and Spanish as needed; the content is listed. | No |
| **16 TAC §7.45(4)(F); Util. Code §104.258(b); §7.460(b)(3)** | No cut-off on, or the day before, a day the utility has no staff to take payment and reconnect. | No |
| **16 TAC §7.460(b)(1), (c)** | No residential cut-off when yesterday's high was 32 °F or less **and** the temperature is "predicted to remain at or below that level for the next 24 hours". Bills due then are deferred, with a payment schedule. | No |
| **16 TAC §7.460(b)(2)** | No residential cut-off for a billing period in which an agency's written pledge is received. | No |
| **16 TAC §7.45(4)(H)** | Serious illness: request and physician's statement within five working days of delinquency; 20 days from receipt, or a shorter agreed time; the customer signs an installment agreement. | No |
| **16 TAC §7.45(4)(E)**; **Local Gov't Code §552.0025(a)** | Debts that cannot ground a cut-off. The second (a previous occupant's debt) binds cities. | No / **Yes** |
| **11 U.S.C. §366** | Bankruptcy: 20 or 30 days for adequate assurance (Kyle Family 9 research). | **Yes** |
| **CPS Energy (city-owned)** | No residential cut-off on a weekend or in extreme weather, **including a heat advisory and the two days after it**; critical care held up to 63 days from the bill's issue, with a certified letter 10 days before; an agency award covering part of the bill counts, with a plan for the rest. | Tariff |
| **Sealy / Brady** | 7 days' notice, a hearing, an appeal to council / 5 days' notice. | Tariff |
| **Stinnett, Brenham** | A cut-off with **no notice step stated** in the text we hold. | Tariff |
| **Pennsylvania §§56.82–.116** | 10 days' notice, good for 60 days; personal contact three days before; Monday to Thursday only; floor of $25; medical certificates of 30 days, two renewals; winter ban by income. | Other state |
| **Florida 25-7.089** | Five working days' notice, separate from the bill; none from noon Friday; "working day" = office open and mail delivered. | Other state |
| **IL, NM, CA, GA** (October survey) | 20 °F forecast (IL cities); winter notice and contact attempt (NM); 10 days plus 24 or 48 hours (CA cities); forecast **low** below 32 °F over 48 hours, with a plan signed (GA). | IL, NM, CA: their own cities |

### Payment plans and Spanish notices

| Source | What it says |
|---|---|
| **CI-060** | Three breach triggers (installments missed, new arrears, late current bills), each with its own count or amount, and a grace. |
| **Kyle D8-1, D9-2** (2026-07-10) | A payment within the utility's grace days means the breach never happened. A medical hold lasts exactly as long as its installment agreement. |
| **16 TAC §7.45(2)(D)(v)** | A customer who breaks a plan may be cut off under the ordinary rules, and need not be offered another. |
| **Q-8** (Kyle's file) | English and Spanish statewide, and an exemption on file per utility. §7.45 only. |

## 3. Where our own sources are wrong

These would have gone into rule rows as errors. GBM's text is not edited here.

1. **"Texas 15 + 5 + 5 per §104.258" (CI-068).** The figures come from §7.45(4)(A) and (C). And the text does not say the notice waits for the first five days to end: as we read it, the two five-day periods may overlap, so a chain of 15, then 5, then 5 is stricter than the rule.
2. **The freeze test (CI-080)** uses any forecast at or below 32 °F. The rule's "remain at or below" reads as the forecast **high**. Listed for Kyle in October; no answer found.
3. **The senior delay is not a "26th of the month" bar.** It moves the bill's due date (found in October; Kyle's answer 18 confirms the due-date reading).
4. **"No disconnects on weekends or holidays"** is not the Texas gas rule. The test is whether staff are available that day and the next.

## 4. Triage

Rules used: the schema represents, the core evaluates; build for good, not for now; Texas-first launch is not Texas-only design; the utility owns its regulated values; no assumed defaults (K-07), stated before go-live (Ryan 11-25); fail toward protection (K-CCK); a tariff may be stricter than binding law, never looser.

| Item | Grade today | Triage | Settled by |
|---|---|---|---|
| **Late-fee terms** (CI-054) | PARTIAL | **Build** a law table and a tariff table. Terms: type (forfeited discount or penalty); amount (percent, flat, percent a month, with any cap); base (current bill, or full amount less earlier penalties); once or monthly, required on the full base; the day it attaches; exempt programs. | R-11; Kyle 11-05; Ryan 11-22 |
| **The day it attaches** | — | Two shapes are needed: **days after the due date** (Brenham) and **a fixed day of the month** (Sealy the 10th, Fort Stockton the 20th). A single "grace days" number cannot hold the second. | City tariffs |
| **Due date** | one number per billing cycle | **Build** as terms: days after issue or a day of the month, and whether it rolls off closed days. | Brenham, Stinnett, Brady |
| **No late-fee row** | — | No late fee is charged; the decision records `no_rule_in_force`. | K-07 |
| **Senior delay** (ch. 182) | nothing | **Build** a law row binding every owner type, and the customer's request (scope, premise, proof of age, dates). | Kyle 11-05 answers 18, 19 |
| **Plan breach terms** (CI-060) | PARTIAL | **Build:** a count or amount for each trigger, grace days, whether the full balance falls due, the one-time penalty. The core records the breach only after the grace ends, so "never happened" needs no undo. | R-11; D8-1; -33 |
| **Notice sequence** (CI-068) | PARTIAL | **Build** as an ordered list of steps: notice kind, allowed channels, the wait before the next step, in working or calendar days, counted from what, and how long a notice stays good. | A-14; §7.45, PA, FL, CA |
| **Which conditions stop which act** (CI-067, CI-069) | PARTIAL | **Build** as a list per act, using the existing vocabulary. | A-14; -26 C9 |
| **Open-day calendar** (CI-079) | PARTIAL | **Build** a utility's dated record of the days it is staffed. Working days, due-date rolls and the closed-day rule all read it. | §7.45(4)(F); CI-079: the calendar is the utility's |
| **Weather rule** (CI-080) | PARTIAL | **Build** the terms (observed test, forecast test, threshold, hours, heat advisory and days after, season) **and** an add-only store of readings and forecasts, so a decision can be replayed. The weather feed itself is platform work. | §7.460, CPS, IL, GA |
| **Medical hold** (CI-081) | PARTIAL | **Build** terms: filing deadline, length and what it counts from, renewals, whether a plan is required, and what the plan's breach does to the hold. | §7.45(4)(H), CPS, PA |
| **Pledge hold** | link only | **Build** terms: what is protected (a billing period), whether a part award counts, or "no protection". Needs the day the pledge was received, already ruled. | §7.460(b)(2); Ryan 11-25 |
| **Balance floor** | — | **Build** as optional: amount, periods, age. No Texas source, so no Texas row states one. | PA §56.83(10) |
| **Spanish duty** (CI-088) | PARTIAL | **Build** a languages term on the notice step, and a dated exemption record. | Q-8 |
| **Decisions cite the rule row** (-26 R2) | in `inputs` | **Build** with the first collections rule table, as -26 planned. | -26 C9 |
| **City-owned systems in Texas** | — | A law row that says "the utility's own tariff decides", as disputes has. ch. 182, §552.0025 and §366 still bind. | K-07; -25 |
| Programs left out of weather adjustment and riders (CI-043, CI-105); estimate true-up (CI-114) | PARTIAL, GAP | **Not ours.** Rate items and readings belong to the rates stream; it needs a board note when we start. | Board ownership |
| Governmental payers | — | The class key must allow it. **No Texas row** until the "vendor" question is read at its source. | A row needs a read source |
| Military interest cap (CI-063) | — | **Residual.** The statute is not in our files, and whether a late fee is interest under it is unanswered. | Same |
| Winter ban by income (PA) | — | **Residual:** needs household income, which we do not hold. The season term leaves room. | Stopping rule |

## 5. Shape of the work

Two patches, because each is large enough to need its own review and the first is useful alone:

1. **What lateness costs:** due dates, late fees, the senior delay, plan breach terms, and decisions citing their rule row. Closes the data gaps in CI-054 and CI-060. Every city we have read charges a late fee.
2. **When service may be cut off:** the open-day calendar, notice sequence, blocking conditions, weather, medical and pledge terms, Spanish duty. Closes the data gaps in CI-067, 068, 069, 079, 080, 081 and 088.

The due-date roll reads the open-day calendar, so the calendar may have to move to the first patch: decide in design. CI-079 and CI-080 were missing from the handoff's list; the parity record assigns their rule rows here.

## 6. Open questions

**For Ryan, before the second patch's design:** what the platform does when a city's tariff states a cut-off but no notice step (Stinnett, Brenham). The one conflict found between a city's own rule and law that may bind it. **Settled 2026-12-23 (Ryan): at least one written notice that says how to dispute the bill is required; the city chooses the days** (DECISION-LOG).

**For Kyle (none blocks a design; each is a value in a row):**
- Does a broken installment agreement end a medical hold before the 20 days are up? D9-2 says the hold ends with the agreement; §7.45(4)(H) sets 20 days and names no early end except a shorter agreed time. Until he answers, the row keeps the 20 days.
- The forecast high or low in the freeze test (section 3).
- Already with him: what starts a bill's 15 days (K-25); whether a step completes when sent or delivered; a fresh notice after a pledge payment bounces.

**Counsel:** *Craft* for Texas cities; whether a city utility is a "vendor" under ch. 2251.

**To check in design:** where the flat charges that come with a cut-off live ($20 Stinnett, $50 Fort Stockton, $30 Sealy). The charge types exist; whether a tariff amount for them has a home was not checked.
