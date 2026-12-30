# Opus review: collections SCN-0235 – 0239 (round 44, 2026-12-30)

Read: commit abab52f; `sql/tu.sql` (last definitions); `sql/v5.4.2-37-cutoffs.sql` (r2); `tac7-45.txt`; `cps-tc.txt`; Kyle's D8-1, D8-3, D9-2; CI-060; AC-69, AC-70; the DECISION-LOG entries cited. By reading only: nothing was run against a database. Line numbers in `collections.md` are those at 8101a04.

**Verdict: not ready.** No blocking finding. Nine should-fix: none overturns a scenario's main outcome, but 1 – 4 would make a test assert something false or miss the case it is named for.

## Blocking

None.

## Should-fix

**1. SCN-0235 (c): a plan does not stay active "until a supervisor acts" (`collections.md:117`).** As built, completing or cancelling a protection takes a supervisor, but recording it *expired* does not. For a plan with a calendar end date, once that date has passed any active user may record it expired, giving a notice reference and a date sent (`tu.sql:58649-58675`: the supervisor test covers `canceled`, `completed`, and `expired` only for an event-type expiry; S4d and S4e ask only for the date and the notice). SCN-0239 (d) says the core gives every plan its last installment's day as its end date (`collections.md:181`), so every plan here is open to this from the next day.
- For SCN-0235 (c), from Jun 2 an ordinary user can end the paid-off plan as "expired", not "completed".
- Worse, and not mentioned: when the *last* installment is missed, the end date passes on the first day of grace, so a lapse could end the protection while the customer can still pay in time. That defeats D8-1.
- Fix: say what is built; say the core never records a payment plan as expired (it is completed, broken, superseded or cancelled); add a finding for money; add the last-installment case.

**2. SCN-0239: the first cut-off day is May 10, not Jun 10 (`collections.md:176`).** PF-27's April bill is due Sat May 1. Pecan Flat cuts off a bill unpaid on the 10th after its due date (`cast.md` §1, §7; SCN-0231: due Jun 1, cut off Jun 10). So the day the plan first protects is **Mon May 10**. The scenario tests only Jun 10 and never mentions May 10. On SCN-0231's timetable (decision the day after the due date, a workday; mailed the next) a notice may also already be out or about to go when the plan is signed Tue May 4: May 3 + 5 = May 8, naming May 10. The scenario should say whether one was mailed, and that nothing happens on May 10.

**3. SCN-0238 (b): the outcome leaves out half of the decision it cites, and what the next payment does (`collections.md:163`).**
- Ryan's accepted cost on 2026-12-19 reads: "the utility waits for the next missed installment, **or records a breach for new arrears with its evidence**" (DECISION-LOG, 2026-12-19, -33 r4). The scenario says flatly "The core cannot break the plan for it". That may still be right for Gulf Plains, whose tariff counts only an unpaid *current* bill as new arrears, but then the reason is the tariff, not only the database, and it must say so. A supervisor's cancellation with evidence is also open (`tu.sql:58649-58663`).
- By SCN-0235's own rule (fallen-due installments first, oldest first), a $50.00 payment on Apr 1 goes to the bounced $54.75, due Mar 12. The April installment is then unpaid, and the plan breaks on Apr 12 though GP-39 paid $50.00 on the April due date. A test needs this case, and the answer is a consequence for the customer that should be stated.
- The Given (`:157`) should say the plan has **four** installments, the first $54.75 due Mar 12. The database requires the installments to sum to the $204.75 covered (P3b, `tu.sql:58723-58727`); "three installments" plus a payment reads as a down payment outside the schedule, as in the common paragraph.

**4. SCN-0236 (d): a mailed notice cannot be "withdrawn" (`collections.md:132`).** The record of sendings is add-only (`tu.sql:59738`), nothing marks a notice as withdrawn, and the -37 header leaves "one whose own decision has since been overtaken" to the core. The wrongful Apr 12 notice therefore stays usable for 30 days. If the replacement plan's May 1 installment is missed, the grace ends May 11, the break is recorded May 12, and the Apr 12 notice is exactly 30 days old that day: admitted (the guard refuses only *more than* 30, `v5.4.2-37:3488`). January's bill is still unpaid, so the paid-bill check does not stop it either. Say that the core must not cite it, and add this to finding 14 (or 18). It is the (e) question with a stronger answer, since this notice was wrong when sent.

**5. SCN-0238 (c): a conflict of law and money put to Ryan alone (`collections.md:164`).** Whether a customer is held to the signed 10 days or the tariff's 5 is a question of which governs, a signed agreement or a filed tariff. By the standing rule that is Open, for Kyle (or tariff counsel), with the protective reading provisional. Asking Ryan to narrow his 2026-12-23 rule is right as well, but not instead. Also:
- AC-70 states the opposite as a contract on the core: "A plan typed late is held to the terms in force the day it is typed" (`APPLICATION-CONTRACTS.md`, AC-70, "REJECTS: a payment plan"). The scenario does not cite it. If its reading stands, AC-70 needs an edit.
- CI-060 requires a break to be reproducible from the payment history and the plan's terms. Finding 16 should say that this reading breaks that until the signed terms are recorded.
- The question is in no list: finding 18 names only (e) and SCN-0238 (a).

**6. SCN-0235: the blocked notice decision is on the wrong day (`collections.md:113`).** It is dated Tue Mar 2. Gulf Plains' core sends no notice until the five working days after delinquency (Mar 1 – 5) have run, so the first day a notice could be decided is **Mon Mar 8** (`cast.md` §7; SCN-0236 (e) and SCN-0238 use Mar 8; SCN-0233 (d) puts its blocked decision on the first day after the window). On Mar 2 the waiting period would stop the notice with or without the plan, so a test on that day does not show that the plan stops it.

**7. SCN-0236 (e): the city half has no setting and nowhere to keep one (`collections.md:134`).** It says that for a city, whether an earlier notice still serves after a broken plan "is the city's setting, stated before go-live". Neither city states one in `cast.md` (§1 "Payment plans", §7), and neither the -35 plan tariff (`breach`, `grace_days`, `on_breach`, `one_time_penalty`; `tu.sql:62740` on) nor the -37 row has a term for it. Finding 13 or 18 should list the missing term. The CPS quotation is accurate but narrower than its use: it covers "payment extensions", a bill paid before the next bill's due date (`cps-tc.txt:1429-1435`). CPS defines a deferred payment plan separately (`:1444-1447`) and says nothing there about an earlier notice. Say so, so that Kyle does not take it as a precedent for instalment plans.

**8. SCN-0239: what the penalty exemption does once the plan breaks is missing.** Case (a) exempts the balance "while the plan is kept"; case (e) breaks the plan on Aug 7 with $60.00 due. Unsaid: whether the Aug 2 penalty, skipped while the missed Aug 1 installment was in its grace, is charged after the break, and whether the next is 10% × $60.00 = $6.00 on Sep 2. These are dollars on a customer's bill, they follow from the setting this scenario introduces, and the city must state them. SCN-0223 (b2) leaves the like question for Gulf Plains unworked.

**9. SCN-0239 and finding 17: the built text does say whom an exemption reaches, and it says the customer (`collections.md:179`, `:205`).** The registered meaning of the late-fee tariff's exempt list is "The assistance programs whose **customers the utility does not charge**" (`tu.sql:62961-62962`; the law's list likewise, `:62959-62960`), and AC-70 speaks of "whether an assistance program exempts **the customer**". Read as written, a customer on a plan takes no penalty on any bill, a new unpaid one included. The scenario says the record "does not say", and picks the reading that charges the customer more. Either follow the built words, or keep the narrower reading as a stated setting of the city, with the built description named as in conflict and a term asked of money. Which bills take a penalty is money, so "this stream's reading" is not enough, and the provisional outcome should be the protective one.

## Nits

1. **SCN-0239 (d)** (`:181`): "built, where both plans carry an end date" is not the guard. It asks for a supervisor when the *new* plan has a calendar end date and the old one has none, a later one, or an event-type expiry (`tu.sql:58690-58692`). The gap is a new plan with no end date, which passes with no supervisor.
2. **SCN-0236 (d)**: money left in a drop box on Apr 9 and found Apr 13 is treated as received Apr 9. `cast.md` §3 and SCN-0098 say only "the day the office received it". State it as Gulf Plains' setting (**invented**), and say what shows the day it was left.
3. **SCN-0237 (b)**: say that the plan still stops a notice and a cut-off for February's bill from Mar 26 to Apr 4, though the bill is unpaid.
4. **SCN-0053** says the monthly repeat "mostly reaches customers whose cut-off on the 10th is held back (weather, medical, a payment plan)". With Pecan Flat's new plan row, a plan customer there takes none. The late-penalty row of `cast.md` §1 ("charged every month an amount stays unpaid") could point to the exception.
5. **Stale lines:** finding 8 says its questions are "not yet in `decisions.json`", but K-29 holds them (`decisions.json:69`), and finding 18 itself refers to K-29. `cast.md:166` still says -37 is "not yet built"; the common section now says built, in review.

## What was checked and holds

**Built claims (`tu.sql`).**
- Terms and installments fixed from activation: 58477-58481. The renewal supersedes in one act: 58729-58741. One active plan: 58744-58751.
- A break names its installment, is dated the day recorded, is final, and needs no supervisor: 58563-58625. An installment due before the plan was recorded is refused: 58605-58619.
- A break for new arrears cites free text: 58621-58626. Completion takes a supervisor and evidence: 58649-58663.
- The later of the first day and the day keyed governs the tariff: 64242, 64307. A withdrawn tariff is refused through `lateness_rules_cite`: 64023.
- `payment_arrangement` is a condition a blocked decision can name: 56383. `plan_breach_notice` is a kind of sending: 59202. A late-fee tariff names exempt programs, checked against the program types: 62239, 62961.
- Finding 13 matches the schema: no term for a part-paid installment or a notice of a break. Finding 15 is right: a dispute can stop a notice, an order, a cut-off, a late fee, a referral and credit reporting, not a plan's break (52053-52059). Finding 17 is not (should-fix 9).

**(-37) claims.**
- The plan stops the order and the cut-off, and only a bankruptcy stops the notice, in the Texas row: 2828. Notice good for N days: 3488. Not before the named day: R3d.
- SCN-0236 (e): the Mar 8 notice, 22 days old on Mar 30, would be admitted, as stated.
- Finding 9 closed (`late_charge_alone`, 1042, 2112). Finding 10 closed (R3f, measured by the rule the notice was sent under). Finding 11 partly closed (city and district rows for homes, 2831 and 2834: order and cut-off, not notice). The edits to SCN-0231 (e) and SCN-0232 (e) match.

**Law and rulings.** The quotations of §7.45(2)(D)(i) and (v) are exact, and (iv), (vi), (4)(C) and (6)(D) are read fairly. D8-1 and D8-3 are used as written.

**Figures and dates.** Every bill, penalty, installment sum and total recomputed and right: $195.00, $9.75, $204.75, $135.00, $90.00, $4.50, $6.75, $241.75, $75.00 / $60.00, $9.00 + $6.00 + $3.00 = $18.00. Every weekday named is right for 2027. Grace windows and working-day counts are right: Apr 12 to Apr 19, Mar 30 to Apr 6, Apr 5 to Apr 12, Mar 8 to Mar 15.

**Consistency.** The grace count agrees with SCN-0223 (b2), the average-bill method with SCN-0169, the payment tiers with SCN-0180, the break date and the new notice with SCN-0233 (d).

**Settled by rule.** SCN-0235's payment order, SCN-0235 (c)'s refusal to break a paid-off plan, and SCN-0237 (c)'s protected amount follow from Kyle's answer 16, CI-060 and §7.45(6)(D), and are fairly settled. SCN-0236 (d)'s restoration follows from D8-1; its notice does not (should-fix 4).

## Cases a test would still need

- The last installment missed, with the plan's end date passing during the grace (should-fix 1).
- A payment after a bounced first installment (should-fix 3).
- The restored plan broken again within 30 days of the wrongful notice (should-fix 4).
- The city's penalty after a break (should-fix 8).
- An installment paid by a check that comes back after the grace has ended: was it missed, and from which day? SCN-0238 (b) covers only a check for an installment that cannot be named.
