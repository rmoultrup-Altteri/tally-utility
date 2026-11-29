---
title: Scenario batch 9 (disputes, and two held gas-read questions): questions for Kyle
type: brief
status: SENT 2026-11-28 (Ryan, by Slack), awaiting answers (K-23; first labelled K-22, which the money stream holds)
created: 2026-11-28
blocks: SCN-0165, 0167 and SCN-0169 – 0179 being marked checked
---

# To Kyle: scenario batch 9 (bill disputes)

Drafted 2026-11-28 by the scenarios stream. Sources: the "Open (Kyle)" notes in `scenarios/disputes.md` SCN-0169 – 0179 after review round 11 (`scenarios/review/2026-11-28-disputes/`); the two questions held on 2026-11-26 (Ryan: "hold them") from `scenarios/gas-cost-zones-and-reads.md` SCN-0165 and SCN-0167; and Ryan's due-date question (SCN-0175), added at his request on 2026-11-28 ("draft batch 9 with the due-date question"). Triaged by standing rules before drafting: settled in the scenarios instead are when a disputed amount falls due after a city's dispute ends against the customer (Ryan 2026-11-28, a utility setting) and the received-day question at a city that adopts its own rule (SCN-0177, still Ryan's). Item 10 is a disclosure, not a question.

Paste from here.

---

Kyle, batch 9: mostly bill disputes. 9 questions, one thing for your information and a figures check; "yes" is enough where we have it right. The worked cases are in `scenarios/disputes.md` (SCN-0169 – 0179) and `scenarios/gas-cost-zones-and-reads.md` (SCN-0165, 0167).

*Disputes where 16 TAC §7.45 binds (Gulf Plains, investor-owned)*

Example for 1 – 3: a residential bill of $240.00 (30.0 Mcf; $15.00 customer charge, $4.10 delivery and $3.40 gas cost per Mcf). The same months in the two years before averaged 15.0 Mcf, so average usage is $112.50 and the average bill $127.50.

1. (SCN-0169) How much is protected when only part of the usage is disputed? The customer disputes $100.00 of the $240.00. We read §7.45(6)(D)(ii) as protecting the disputed part that sits above the average bill: the smaller of $100.00 and $240.00 − $127.50, so $100.00 protected and $140.00 to pay. The other reading is "the undisputed part, plus the disputed part up to average usage": the $100.00 is under the $112.50, so $0.00 protected and $240.00 to pay. They agree when the whole usage is disputed ($112.50 protected, $127.50 to pay). We use the first until you answer, as the more protective. Which is right?
2. (SCN-0169) "Average usage at current rates": we price the average at the disputed bill's own delivery rate and gas cost, and count the monthly customer charge as outside "usage" (so it is always owed). Right?
3. (SCN-0169) A mailed dispute postmarked the day before the due date that arrives the day after it. §7.45(6)(D)(i) says notice "must be given to the utility prior to the date the bill becomes delinquent". Is "given" the day it is sent or the day it is received? Until you answer, the postmark counts, though Gulf Plains counts payments on the day they arrive.
4. (SCN-0170) When does the protected amount fall due once the protection ends: when the 60 days run out, or when the dispute is decided against the customer first? §7.45 only says the customer need not pay it until the earlier of the two. We propose what Ryan set for cities: it goes on the first bill issued after the protection ends and takes that bill's due date. In the example, $112.50 shows on the May 5 bill, due May 25, with a 5% penalty ($5.63) only if it is unpaid then. The other reading: the original due date stands, so it is delinquent at once (Apr 6 here), takes the $5.63, and may ground a disconnection after the usual notice. Which does §7.45 allow? If both, we'd let each utility choose, defaulting to the next bill, as Ryan ruled for cities.
5. (SCN-0171) A new customer in a house with history (the previous occupant's) has none of their own. §7.45 averages "similar customers and under similar conditions" in that case. May the house's own history stand in for that, as we do for estimates?
6. (SCN-0171) A customer with one year of history in that period instead of two: is the average that one year, or do they count as having no history, so similar customers are used?

*Disputes at a city with no dispute rule (the platform default)*

7. (SCN-0175) Is a dispute raised on the due date itself in time? Ryan's rule says "raised before the bill's due date"; the stored rule says "before the bill is delinquent", which takes the due date too, as §7.45 does. Example: a $105.70 bill due Dec 1; the customer phones on Dec 1. In time: no 10% penalty on Dec 2 and no Dec 10 cut-off while the dispute is open (up to 60 days). Too late: the $10.57 penalty posts Dec 2 and the cut-off can go ahead. What do Texas cities usually tell customers? Until you answer, the due date counts as in time.

*Gas reads (held from batch 8)*

8. (SCN-0165) A customer's reading card arrives in time but fails the checks (two dials swapped: 547 Mcf against a normal 7). Is that "good reason" to estimate the bill at once, or must the utility first try to reach the customer (here a phone call and a photo fix it the next day)?
9. (SCN-0167) A customer moves out, no one takes service, and the meter can neither be read nor turned off (locked yard). Who pays for the gas used after the move-out: the departing customer until the meter is off, the owner under an agreement to take the account between tenants, or no one, with a report to the utility? And with no one following, should the estimated final bill stand, rather than be shared by days over mostly empty days? We'd make the first a utility setting: the owner where an agreement is on file, otherwise no one, with the report.

*For your information*

10. (SCN-0176) Under Ryan's 60-day rule for cities, once the 60 days pass, a disputed amount still under an open dispute can take a penalty, and can also ground a cut-off. Your answer 1 (11-05) and the invariants protect it until resolution. The penalty half was in batch 3 (K-14); this adds the cut-off. Say if you object.

*Figures*

11. Please check the dollar figures and dates in SCN-0169 – 0179 (and SCN-0165, 0167 if not already checked). Invented for the tests: every customer, usage history and dispute; Gulf Plains' 5% late penalty; the meter test results; Pecan Flat's dispute ordinance in SCN-0177; Gulf Plains' own dispute policy in SCN-0173.
