# Disputes

A customer's dispute of a bill or a reading: which rule governs it, what it protects and for how long, what the customer must still pay, and what happens when it ends. Invariants: CI-074 (a dispute suspends collections on the disputed amount), CI-054 (the dispute side of the late fee), CI-017 (every reversal names what it undoes). Built by v5.4.2-25 (mirrored 2026-11-27). The collections acts a dispute stops (a late fee, ordering a disconnection, carrying one out) are gated by v5.4.2-26, **in review, not mirrored**: what is said here about those gates may still change. Already written elsewhere: a dispute beside a voided bill's penalty (`cancel-rebill.md` SCN-0033). How a payment is applied while part of a bill is protected: SCN-0180.

**Common to every scenario here.**
- **Three regimes, one per cast utility.** Where Texas law binds (Gulf Plains, investor-owned), the law's rule governs: 16 TAC §7.45(6)(D) for residential and small commercial customers, nothing for the rest. A city's own dispute rule wins where it has one (Bluebonnet, from Brenham's rules of service; Ryan 2026-11-07). A city with none takes the platform default (Pecan Flat; Ryan 2026-11-07, 2026-11-22). Fremont has no dispute rule yet (SCN-0179). Sources: `law/dispute/dispute_rules.yaml`, `dispute_platform_defaults.yaml`, `examples/dispute_tariff.brenham.yaml`; DECISION-LOG 2026-11-07 and 2026-11-22.
- **The platform default** (a city with no rule), as ruled: any subject; a dispute raised before the bill's due date (Ryan's words; the default's rule row says "before the bill is delinquent", which takes the due date itself too: which is meant is open with Ryan, SCN-0175); the undisputed charges must still be paid, and the disputed amount is protected (the whole bill when no amount is recorded); until the earlier of resolution and 60 days from issue, the issue day being day 1; it stops the late fee, ordering a disconnection and carrying one out, not notices, collections referral or credit reporting; every customer class. If the 60 days end unresolved, the disputed amount still unpaid is shown on the next regular bill and takes that bill's due date; a penalty posts on it only if that date passes, and is reversed with the amount if the utility later decides for the customer. Its protection lasts at most the 60 days. When a dispute ends against the customer before then (sustained or withdrawn), the amount falls due as the utility's setting says: by default the same way (the next regular bill's due date), or, if the utility chooses, on the original due date; a city's own rule wins where it says (Ryan 2026-11-28). *This stream's readings, not ruled* (DECISION-LOG 2026-11-22): the next regular bill is the first issued **after** the 60th day, so a bill issued on day 60 itself is not it; the amount is shown, not charged or taxed again; it keeps its original age.
- **What is recorded** (built, -25). A dispute names the bill, the reading, or both, with its subject, the day the utility received it and how: in writing, orally (by phone or at the office), on the portal, or referred by the regulator. These are written once. It opens when recorded. The disputed amount is its own record, more than zero, revised by a new one, never edited. The core's reading of the protection (a determination) names the rule it applied, the amount record it read, the amount protected, the amount still to pay, the last protected day and what is stopped. A determination that stops anything is of the "protected" kind, even when the amount protected is $0.00; a "not protected" one stops nothing. At a city it cites the Texas row that leaves disputes to the city, beside the city's rule or the default. The database checks that the rules cited are the ones in force for that utility, class and received date. It does not check the evaluation. Review stages, a decision and the resolution or withdrawal are events. The built resolutions are "sustained" (used here for "the bill stands"), "adjusted" and "waived". The resolution or withdrawal closes the dispute, and the protection ends that day without anything being reset. **Not built:** any record that a duty (investigate, report the result, give the complaint route) was done.
- **The core decides** (AC-56): the customer's class, whether the dispute earned the protection, the amounts and the figures behind them, and whether a dispute received on the due date is in time (where the rule counts from delinquency it is: a bill is delinquent if unpaid by its due date, 16 TAC §7.45(4)(A); -25's residual R8).
- **Who stops the act.** The core decides each late fee, disconnection order and disconnection against the protection, and records its decision. -26 (in review) refuses an act without an "eligible" decision. **Gap:** nothing in the database ties a decision to an open dispute's protection, so a core that wrote "eligible" on a protected amount would not be refused (board).
- **Gulf Plains' late penalty** in this family only: **5% of what is unpaid of a bill after its due date, charged once, the day after (invented)**; its tariff is not drafted (`cast.md` §3). Its rates are `cast.md` §6's ($15.00 a month, $4.10 per Mcf delivery, gas cost $3.40 in 2027), no tax line. A bill is due 20 days after issue. Gulf Plains counts a payment on the day its office receives it (**invented**, as `cash.md` SCN-0098); when a mailed dispute counts is Kyle's (SCN-0169).
- **No late-fee rule is built** (CI-054: no late-fee law or tariff rows); every penalty figure here is the cast's tariff applied by hand. Assessing it is the core's (AC-46).
- **Dates** are 2026 – 2027 as stated. New customers: GP-14 – GP-17, PF-11 – PF-14, BB-29, PL-04 (`cast.md`). Each scenario stands alone unless it says it continues another.

---

## Where Texas law binds (Gulf Plains)

### SCN-0169 — Gulf Plains: a residential dispute made in time protects what is above the customer's average usage

*Status:* draft (2026-11-28). **Built:** the dispute, its amount and the determination checked against the Texas row (-25). **Core:** the average and the amounts (AC-56, AC-59). **In review:** the gates (-26). **Not built:** a usage history by billing period loaded at go-live (`cast.md` §3 assumes one; nothing holds it today).
*Rule:* where §7.45 binds, a residential or small commercial customer who disputes a bill before it is delinquent need not pay "the disputed portion of the bill which exceeds the amount of that customer's average usage for the billing period at current rates". The average is their usage in the same period of the two years before. The protected amount is the smaller of the disputed amount and the part of the bill above the average bill (the customer charge plus the average usage at current rates). It takes no late fee and grounds no disconnection until the earlier of the dispute's resolution and the 60th day from issue. The utility must investigate, report the result, and, if the dispute is not resolved, tell the customer how to complain to the Railroad Commission. Sources: 16 TAC §7.45(6)(D)(i), (ii) (read 2026-11-28 from the copy in `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`); the Texas row for protected gas customers (its late-fee block is the money stream's reading: fail toward protection); §7.45(2)(B) (a complaint "at its office, by letter, or by telephone").

**Given** GP-14, residential, unincorporated. Its January usage: 14.0 Mcf in 2025 and 16.0 Mcf in 2026, so its average is **15.0 Mcf**. Both come from the history Gulf Plains loaded at go-live on Jan 15, 2026, January 2026's with its Jan 15 – 31 readings taken on the platform (`cast.md` §3). January 2027 reads 30.0 Mcf (read Mon Feb 1). The bill is issued Fri Feb 5, due Thu Feb 25:

| Line | Arithmetic | Amount |
|---|---|---|
| Customer charge | $15.00 | $15.00 |
| Delivery | 30.0 Mcf × $4.10 = 123.0000 | $123.00 |
| Gas cost | 30.0 Mcf × $3.40 = 102.0000 | $102.00 |
| **Total** | | **$240.00** |

**When** GP-14 phones on Wed Feb 10: the house was empty for half of January, so the usage must be wrong. (a) It disputes the usage, $225.00. (b) Instead it says the bill is "about $100 too much" and disputes $100.00. (c) Instead January read 14.0 Mcf, a bill of $120.00 ($15.00 + $57.40 + $47.60), and it disputes the usage, $105.00.

**Then**
- The average at current rates is 15.0 Mcf × ($4.10 + $3.40) = **$112.50** of usage, and the average bill $15.00 + $112.50 = **$127.50**.
- **(a)** The bill is $112.50 above the average bill, and all of the $225.00 disputed reaches into it: protected **$112.50**, must pay **$127.50**. Last protected day **Mon Apr 5** (Feb 5 is day 1). The determination cites the Texas row for protected customers and records the 15.0 Mcf average, the two Januaries and the rates used.
- **(b)** The disputed $100.00 lies within the $112.50 above the average bill: protected **$100.00**, must pay **$140.00** (provisional; Open below).
- **(c)** The bill is below the average bill: protected **$0.00**, must pay **$120.00**. The dispute was in time and the rule applied, so the determination is "protected", $0.00, with the three acts listed (this stream's reading; a "not protected" record is for a dispute that did not earn the rule, as in (f)). The duties still bind: Gulf Plains investigates and reports (§7.45(6)(D)(i) does not depend on the protection).
- Paid in time: in (a), GP-14 pays $127.50 at the office on Fri Feb 19. Nothing is unpaid outside the protection, so no late fee posts on Fri Feb 26 and no disconnection may rest on the bill.
- **(d)** In (a), GP-14 pays nothing. On Fri Feb 26 the late penalty is 5% × $127.50 = 6.3750, **$6.38**, never on the $112.50. After the five working days and the notice that §7.45(4)(C) requires, a disconnection may rest on the $127.50, never on the $112.50.
- **(e)** GP-15, a large commercial customer of Gulf Plains (**invented**, at the same rates for this scenario), disputes its $1,215.00 January bill (160.0 Mcf) the same way. The Texas row for every other class applies: no protection, the full bill to pay, a late penalty of 5% × $1,215.00 = **$60.75** if unpaid, and disconnection as for any unpaid bill. §7.45 sets no investigation duty for this class (its row lists none), though nothing stops Gulf Plains investigating. Which class a customer is in is the core's (AC-56).
- **(f)** When it was received. A dispute of the bill received on Thu Feb 25, the due date, is in time. One received on Fri Feb 26 is not: the bill is delinquent from that day, so the determination is "not protected" and the late penalty and disconnection proceed as for any unpaid bill. The investigation duty still binds.
- **Open (Kyle):** (1) The protected amount. Read with the contract the core is built to (AC-59: "the undisputed part of the bill, plus the disputed part up to their average usage"), (b) would protect **$0.00** and ask $240.00: the $100.00 disputed is under the $112.50 average usage. This stream, and one of three reviewers, read §7.45's words as protecting the disputed part that sits above the average bill, as in (b). It is the more protective reading, so it is used until Kyle answers (fail toward protection); the two readings agree whenever the whole usage is disputed. (2) "At current rates" is read as the disputed bill's own delivery rate and gas cost figure, and the customer charge as outside "usage". (3) A letter postmarked Wed Feb 24 that reaches Gulf Plains on Fri Feb 26: §7.45(6)(D)(i) says notice "must be given to the utility prior to the date the bill becomes delinquent". Until Kyle answers, the postmark counts and the letter is in time (fail toward protection), though Gulf Plains counts payments on the day received. Is "given" sent or received?

### SCN-0170 — Gulf Plains: the 60 days end while the dispute is with the Railroad Commission

*Status:* draft (2026-11-28). Continues SCN-0169 (a). **Built:** the review stages and the escalation as events of the dispute (-25). **Not built:** a record that each duty was done. **Core:** when the protected amount falls due once the protection ends (Open below).
*Rule:* a dispute the utility reports on and the customer does not accept is not resolved. The utility must then tell the customer how to complain to the Commission, and the dispute stays open through the complaint. The protection ends at the 60th day from issue even if the dispute is still open. On a complaint the Commission forwards, the utility gives an initial response by the next working day and a final response within 15 days of the complaint, unless more time is granted within the 15 days. Sources: §7.45(6)(D)(i), (ii); §7.45(2)(C).

**Given** SCN-0169 (a): GP-14 paid $127.50 on Feb 19. $112.50 is protected until Mon Apr 5.

**When** Gulf Plains tests the meter on Wed Mar 3: it is accurate (**invented**). On Thu Mar 4 the designated employee reports to GP-14 that the bill stands, and tells GP-14 how to complain to the Commission. GP-14 complains to the Commission on Mon Mar 15, and the Commission forwards the complaint to Gulf Plains the same day (**invented**). Gulf Plains responds on Tue Mar 16 and gives its final response on Tue Mar 30. The Commission's staff closes the complaint for the utility on Tue Apr 20 (**invented**).

**Then**
- The dispute's events: the first stage, the designated employee's, entered and decided on Mar 4 (the bill stands; not final); the escalation to the regulator and the regulator's stage entered on Mar 15; that stage decided on Apr 20, final, entered by a Gulf Plains user recording the regulator's decision (a stage event names a user of the utility); the resolution, sustained, on Apr 20.
- The duties are done (the Mar 3 test, the Mar 4 report and complaint route) but nothing records them; the Mar 4 stage decision is the only built trace (gap, board). Gulf Plains' Mar 16 and Mar 30 responses have no event either.
- The Commission's Apr 20 decision is 36 days after the complaint. The seeded Texas row gives the regulator's stage 15 days to decide; nothing refuses or reports a later decision, and the core must not treat that 15 days as a deadline. **Found in the source:** the row cites §7.45(2)(C), which sets the **utility's** final response within 15 days, not a time for the Commission (board note to money).
- The protection ends at the end of Apr 5. Gulf Plains' Apr 5 bill is issued on day 60.
- **Open (Kyle), this stream's proposal:** when the $112.50 falls due once the protection ends, both when the 60 days run out (here) and when the dispute is decided against the customer before them (SCN-0172 (b)). §7.45 says only that the customer need not pay it until the earlier of the two. We propose what Ryan set for the platform default (DECISION-LOG 2026-11-22): it is shown on the first bill issued after the protection ends and takes that bill's due date. Here that is Wed May 5, due Tue May 25 (the Apr 5 bill, issued on day 60 itself, is not after it: this stream's reading). A late penalty, 5% × $112.50 = 5.6250, **$5.63**, posts on Wed May 26 only if it is still unpaid, and no disconnection rests on it before then. The other reading: it was due Feb 25, so it is delinquent on Apr 6, takes the $5.63 that day, and may ground a disconnection after the §7.45(4)(C) notice. It is never charged again in either reading. (At a city, a decision before day 60 follows a utility setting, default the next regular bill: Ryan 2026-11-28, SCN-0174. If Kyle says §7.45 allows either, Gulf Plains' setting would choose the same way.)
- **(b)** If the Commission instead finds GP-14's January usage was 15.0 Mcf (a misread), the resolution is "adjusted", naming the correction bill: $15.00 + 15.0 × $7.50 = **$127.50**, already paid by the Feb 19 payment. Any late penalty already posted on the $112.50 is reversed, naming it.

### SCN-0171 — Gulf Plains: a customer with no history of their own is measured against similar customers

*Status:* draft (2026-11-28). **Core:** the estimate from similar customers and the basis it records (AC-56).
*Rule:* where no previous usage history exists, the average usage is estimated from similar customers under similar conditions. The determination records the basis. Sources: §7.45(6)(D)(ii).

**Given** GP-17 moved into a newly built house on Mon Mar 1, 2027, so it has no history of its own. Its April usage is 14.0 Mcf on actual readings (Apr 1 and Sat May 1). The bill is issued Wed May 5, due Tue May 25: $15.00 + $57.40 + $47.60 = **$120.00**. The core's estimate of April usage for similar new houses in the area is **6.0 Mcf (invented)**. GP-17 disputes the usage, $105.00, on Mon May 10.

**When** the core determines the protection.

**Then**
- The average bill is $15.00 + 6.0 × $7.50 = $60.00. Protected **$60.00**, must pay **$60.00**, until the earlier of resolution and **Sat Jul 3** (May 5 is day 1). The determination records that no history existed and names the basis: the similar customers chosen and their April average.
- **(b)** A new customer in an existing house, as GP-11 in SCN-0161: the customer has no history, but the house does (the previous occupant's). §7.45(6)(D)(ii) speaks of "the customer's usage", so the occupant's history is not the customer's own. This stream reads it as a fair "similar conditions" basis, recorded as such, as SCN-0161 reads the address's history for an estimate by analogy with §7.45(7)(B)(v)(II) ("consumption under similar conditions at the same location").
- **Open (Kyle):** (1) May the house's own history stand in as "similar customers and under similar conditions" for a new customer (b)? (2) A customer with only one year of history in that period: is the average that one year, or is the history "not previous usage history" so that similar customers are used?

### SCN-0172 — Gulf Plains: a reading disputed before the bill is issued

*Status:* draft (2026-11-28). **Built:** a dispute may name only a reading; the reading is marked disputed only while an open dispute names it, and the transaction that closes its last open dispute must take it out of "disputed"; a dispute's bill and reading are written once, and a dispute cannot be received before its bill's date (-25). **Core:** recording the bill's dispute, billing on a disputed reading, the reading's next status.
*Rule:* a dispute of a reading alone protects nothing until a bill names the reading (-25's residual R5). A dispute's bill cannot be added later, so once the bill is issued the operator records a dispute of the bill that names the reading too. Sources: residual R5; AC-55, AC-56.

**Given** GP-16, residential. Its February usage was 12.0 Mcf in 2025 and 14.0 in 2026, an average of **13.0 Mcf**. The Mon Mar 1, 2027 reading gives 26.0 Mcf. On Tue Mar 2 GP-16 sees it on the portal and disputes the reading there.

**When** the bill is issued Fri Mar 5, due Thu Mar 25, on that reading: $15.00 + $106.60 + $88.40 = **$210.00**.

**Then**
- Mar 2: the dispute names the reading, through the portal. The reading is marked disputed. No determination is written yet: there is no bill, so no amount (an amount must be more than zero), and nothing requires one.
- Nothing refuses a bill on a disputed reading. This stream's reading: the bill is issued as usual, since the protection, not a held bill, keeps the customer from paying the disputed part. A re-read for the dispute is ordered.
- Mar 5: the operator records a dispute of the bill, naming the bill and the reading, received Mar 5, with the disputed amount $195.00 (the usage). The average bill is $15.00 + 13.0 × $7.50 = $112.50: protected **$97.50**, must pay **$112.50**, until the earlier of resolution and Mon May 3. The first dispute stays open beside it, and the two close together (this stream's reading).
- **(a)** The re-read on Mon Mar 8 ("dispute recheck") shows the Mar 1 index was keyed 1,326.0 for 1,316.0, so the true usage is 16.0 Mcf. The bill is voided and the correction issued: $15.00 + $65.60 + $54.40 = **$135.00**. It is lower than the original, so it keeps Mar 25 as its due date (SCN-0033). Both disputes are resolved "adjusted", naming the correction. The re-read names the reading it replaces, and the reading leaves "disputed" in the same transaction: today the core marks it replaced (a free label); under `meters-and-readings.md`'s proposal (2026-12-29) the database marks it replaced, because a live reading names it, and the core moves it out of "disputed". The database refuses the commit only if the reading is still "disputed" when its last open dispute has closed.
- **(b)** If the re-read confirms 26.0 Mcf, both disputes are resolved "sustained", and the core returns the reading to active in the same transaction. When the $97.50 falls due is Kyle's (SCN-0170's Open).
- **(c)** Only the bill's dispute is closed, and the core tries to take the reading out of "disputed": refused, since the reading's own dispute is still open.
- **Gap (money):** nothing links the reading's dispute to the bill's. The first can only be closed as resolved or withdrawn, and "withdrawn" reads as the customer's act (board).

### SCN-0173 — Gulf Plains: a policy of its own looser than §7.45 is refused when it is entered

*Status:* draft (2026-11-28). **Built:** the comparison of a utility's own policy with every Texas row in force for it, at entry (-25: never looser than the law).
*Rule:* a regulated utility may give its customers more than §7.45 in its own dispute policy, never less. Section by section, a policy is refused if it stops fewer acts, owes fewer duties, admits fewer subjects, lacks the law's review stages first and in order, starts the protection later, ends it sooner, or asks the customer to pay more. It is compared with each Texas row (every class) in force over the policy's own dates, as on file when it is entered. A policy no looser than the law governs its disputes, and the determination cites both. Sources: the comparison of a utility's policy with the law (design L6); AC-57, AC-59.

**Given** Suppose that on Mon Jan 25, 2027 Gulf Plains enters a dispute policy of its own from Mon Feb 1 (**invented**, modelled on CPS Energy's terms in `law/dispute/examples/dispute_tariff.cps.yaml`). Under it: a dispute may be raised at any time; five subjects cannot be disputed (ability to pay, a deposit, how a rate was applied, a tamper finding, usage on an accurate meter); the undisputed charges must be paid; the protection lasts until resolution; a manager reviews, then an appeal to an executive, filed within 30 days of the manager's decision and decided within 90; it stops ordering and carrying out a disconnection; Gulf Plains investigates and reports the result.

**When** it is entered.

**Then**
- It is refused, with five findings, in this order: it does not stop the late fee; it does not owe the duty to tell the customer how to complain to the Commission; its first stage is not the law's (the designated employee) — the check stops at the first stage that differs; it excludes subjects the protected customers' row admits; it excludes subjects the other customers' row admits.
- Its start (any time), its end (resolution) and what it asks (the undisputed charges) are each at least as protective as the law's, so none is a finding. The undisputed charges ask no more than the average-usage cap (AC-59).
- **(b)** Corrected: it also stops the late fee, owes all three duties, excludes nothing, and its stages are the law's two. It is accepted. GP-14's dispute of SCN-0169 (a), had it been under this policy: must pay only **$15.00**, protected **$225.00**, with no 60-day end, until resolution. The determination cites the Texas row and the policy. The core takes its terms from the combined record (AC-57), which here is the policy's with the law's final stage.
- A policy has no class of its own, so it reaches every customer. GP-15's dispute of SCN-0169 (e) under it: must pay $15.00, protected **$1,200.00**, until resolution, though the law gives that class nothing. A policy for some classes only cannot be expressed (gap, board).
- A later, stricter law row would combine with the policy per dispute, the more protective term in each section (AC-57, AC-58); not written here.

---

## A city with no dispute rule (Pecan Flat, the platform default)

### SCN-0174 — Pecan Flat: the undisputed part paid, the disputed part protected, then the dispute decided

*Status:* draft (2026-11-28). **Built:** the default's rows, and the determination checked against them (-25). **Core:** the penalty run's base less the protected amount; when the disputed amount falls due after a decision against the customer (a utility setting, Ryan 2026-11-28). **In review:** the gates (-26).
*Rule:* at a city with no dispute rule, a dispute raised in time protects the disputed amount from the late penalty, from ordering a disconnection and from carrying one out, until the earlier of resolution and the 60th day. The undisputed rest is owed as usual. Pecan Flat's penalty is 10% of the full amount owed, excluding earlier penalties, every month an amount is unpaid (`cast.md` §1): the protected amount is left out of that base. Sources: Ryan 2026-11-07, 2026-11-22, 2026-11-28 (DECISION-LOG); `dispute_platform_defaults.yaml`.

**Given** PF-11, residential. Pecan Flat has no dispute rule (its source, Stinnett, states none). November's bill, issued Fri Nov 20, due Tue Dec 1, at November's gas cost figure of $6.10: 10.0 Mcf × $9.00 = $90.00, plus 10.0 Mcf × $6.10 = $61.00: **$151.00**, no tax (residential; `cast.md` §1). On Wed Nov 25 PF-11 comes to the office: the house was empty for two weeks and it used about 6 Mcf. It disputes 4.0 Mcf, **$60.40**. On Mon Nov 30 it pays **$90.60**.

**When** the city investigates. The re-read is PF-11's free one for 2026 (`cast.md` §1).

**Then**
- The determination cites the default's row for PF-11's class (and the Texas row leaving disputes to the city). Must pay **$90.60**, protected **$60.40**, last protected day **Mon Jan 18, 2027**. It stops the late fee, ordering a disconnection and carrying one out.
- Wed Dec 2, the penalty run: the full amount owed is $60.40, all of it protected, so the base is $0.00 and **no penalty** posts. Thu Dec 10: no cut-off may rest on the $60.40.
- December's bill, Sun Dec 20 (12.0 Mcf × $15.85 = **$190.20**, due Fri Jan 1), is paid on Mon Dec 28.
- **(a)** The re-read on Thu Dec 3 shows the Nov 15 index was keyed 4.0 Mcf high: the true usage was 6.0 Mcf. The bill is voided and the correction issued, 6.0 × $15.10 = **$90.60**, which the Nov 30 payment pays in full. The dispute is resolved "adjusted", naming the correction. No penalty was ever charged.
- **(b)** The re-read confirms 10.0 Mcf and a meter test finds the meter accurate (**invented**). The dispute is resolved "sustained" (the bill stands) on Tue Dec 22. The protection ends that day.
- **(c)** PF-11 instead withdraws the dispute on Tue Dec 22: the same as (b).
- **(b), (c): when the $60.40 falls due.** Pecan Flat sets nothing, so the platform default applies: it is shown on the next regular bill, Wed Jan 20, due Mon Feb 1, with no penalty unless it is unpaid then (Tue Feb 2: 10% × $60.40 = **$6.04**), and no cut-off may rest on it before Feb 10. It is not charged or taxed again. December carries no penalty on it either way, while it was protected.
- **(d)** Pecan Flat has chosen "the original due date" instead (**invented**). The $60.40 was due Dec 1, so from Dec 22 it is ordinary debt, the oldest owed. The Dec 28 payment of $190.20 pays it first, then $129.80 of December's bill (SCN-0180's order), leaving $60.40 of December open. The Sat Jan 2 penalty run charges **$6.04** on it, naming the December bill, and the Jan 10 cut-off could rest on it (after the usual notice). PF-11 pays December's $60.40 on Fri Jan 15. Under the default (b), the same payments owe nothing: the $60.40 waits in the second tier until Feb 1, so the Dec 28 payment pays December whole (SCN-0180 (b2)).

### SCN-0175 — Pecan Flat: the due date, the day after, and an unpaid undisputed rest

*Status:* draft (2026-11-28). As SCN-0174. **Open (Ryan):** whether the due date itself is in time.
*Rule:* the default takes a dispute raised in time. With no amount recorded, the whole bill is treated as disputed (Ryan 2026-11-07). A dispute received too late protects nothing. Sources: as SCN-0174.

**Given** PF-12, residential. November's bill, issued Fri Nov 20, due Tue Dec 1: 7.0 Mcf × $15.10 = **$105.70**. Unpaid.

**When** (a) PF-12 phones on Tue Dec 1 to say the bill is wrong, naming no amount; (b) instead it phones on Wed Dec 2, before the penalty run; (c) instead, on Sat Nov 28 it disputes **$40.00** through the portal, saying the gas cost figure looks too high, and pays nothing.

**Then**
- **(a)** Provisionally in time: the default's rule row takes a dispute "before the bill is delinquent", and a bill is delinquent from the day after its due date. The core records the disputed amount as the whole bill, $105.70, as PF-12's claim. Protected until Mon Jan 18: no penalty on Dec 2, no cut-off on Dec 10. **Open (Ryan):** Ryan's rulings say "raised before the bill's due date", which on its face makes Dec 1 too late and charges the $10.57 of (b). This stream proposes the row's reading (in time): it is the more protective, and the Texas rule the default copies counts the due date as in time.
- **(b)** Too late: the determination is "not protected". The Dec 2 penalty is 10% × $105.70 = **$10.57**. If the bill is unpaid at 1:00 p.m. on Thu Dec 10, the $20.00 service charge is added and service is cut off (`cast.md` §1). The dispute stays recorded, and Pecan Flat may still investigate it: the default sets no duty of its own. If the city later decides for PF-12, the correction reverses the $10.57 (SCN-0033).
- **(c)** Protected $40.00. The undisputed $65.70 is owed: the Dec 2 penalty is 10% × $65.70 = **$6.57**, and a Dec 10 cut-off may rest on the $65.70 and the penalty, never on the $40.00. If PF-12 pays **$72.27** ($65.70 + $6.57) before 1:00 p.m. on Dec 10, there is no cut-off.
- A phone call counts. The default sets no channel, and Pecan Flat's source is silent.

### SCN-0176 — Pecan Flat: the 60 days end unresolved; the disputed amount moves to the next bill; the city later decides for the customer

*Status:* draft (2026-11-28). Continues SCN-0174's Given: the bill, the dispute and the Nov 30 payment. **Core:** the carried amount and its penalty (Ryan 2026-11-22; no schema known).
*Rule:* as the common section's day-60 rule (Ryan 2026-11-22, with this stream's readings named there). Pecan Flat penalizes every month an amount stays unpaid, never on an earlier penalty. The protection, the disconnection block included, lasts at most the 60 days (Ryan 2026-11-22, the money stream's entry). Sources: DECISION-LOG 2026-11-22 (three entries); `cast.md` §1.

**Given** SCN-0174, but the city's investigation is not finished: on Thu Dec 3 its re-read matches the keyed reading, PF-11 says the meter must be fast, and the city sends the meter for testing (**invented**). Every later regular bill is paid by its due date, December's on Dec 28 and February's (issued Sat Feb 20, due Mon Mar 1) on time.

**When** the meter test comes back on Mon Mar 8, 2027: the meter registered 10.0 Mcf for the 6.0 Mcf used in the November period (it ran about 67% fast; **invented**).

**Then**
- The last protected day is Mon Jan 18. The January bill, Wed Jan 20, due Mon Feb 1, is the first issued after it. It shows "$60.40 from the November bill, in dispute, due Feb 1", not charged or taxed again. The $60.40 keeps its November age in the aging report.
- **(a)** On Mon Feb 1 PF-11 pays the amount of January's own charges, but nothing more. The $60.40 is still in the second tier that day, through its due date (SCN-0180), so the payment pays January's bill and the $60.40 stays unpaid. Tue Feb 2: the penalty is 10% × $60.40 = **$6.04**, naming the November bill. A cut-off on Wed Feb 10 may rest on the $60.40 and the penalty, since the protection has ended though the dispute is open. PF-11 pays the $60.40 and the $6.04 on Mon Feb 8, so there is no cut-off.
- **(b)** Instead PF-11 pays nothing toward the $60.40 until Mar 8, and the city does not cut off service on Feb 10 (**invented**). Tue Mar 2's penalty is again **$6.04**, on the $60.40 alone, never on the Feb 2 penalty.
- Mar 8: the dispute is resolved "adjusted". The November bill is voided and corrected to 6.0 × $15.10 = **$90.60**, which the Nov 30 payment pays. Every penalty on the $60.40 is reversed, each naming the one it undoes: $6.04 in (a), $12.08 in (b). In (a) the $66.44 PF-11 paid on Feb 8 is owed back to PF-11, as on any paid bill corrected down (SCN-0002, credit and rebill).
- A fast meter over-registered after November too (December's 12.0 Mcf, and later months). Correcting those bills is the backbilling family's and is not worked here; a test of this scenario expects the November correction only.
- **Known departure, told to Kyle:** CI-054 and CI-074 protect a disputed amount until resolution. Here a penalty, and a cut-off, can rest on an amount still in dispute (K-14 asks about the penalty; the cut-off is in batch 9, K-23, sent 2026-11-28).

### SCN-0177 — Rules over time: a city adopts its own rule, and the rule in force on the day a dispute is received governs it

*Status:* draft (2026-11-28). **Built:** a determination must cite the rule in force on the dispute's received date: the city's own rule where one is in force, else the default; the default's rows start on Nov 22, 2026 (-25). **Core:** the warning when a city enters a rule (Ryan 2026-11-28).
*Rule:* a city's own rule replaces the default for disputes received from the rule's date. A dispute already determined keeps the rule it cited. A city's rule is not compared with the default or with Texas law, since a city system sets its own policy (Tex. Util. Code §101.003(7)). When a city enters a rule, the app lists the bills already issued whose dispute window it would cut short, so the city can choose its start date. Sources: `dispute_platform_defaults.yaml` (header); Ryan 2026-11-07, 2026-11-28 (DECISION-LOG).

**Given** Suppose Pecan Flat adopts an ordinance in force from Fri Feb 26, 2027 (**invented**, for this scenario only): a customer who disputes a bill within 5 days of its date must pay the undisputed part. The city does not add the late charge or cut off service over the disputed part until it decides, and it decides within 30 days. The city enters it on Feb 26. February's bills are issued Sat Feb 20, due Mon Mar 1.

**When** (a) PF-13 disputes $30.00 of its February bill on Wed Feb 24; (b) PF-14 disputes $30.00 of its own on Sat Feb 27.

**Then**
- **(a)** The default governs: it was in force on Feb 24. $30.00 is protected until the earlier of resolution and Tue Apr 20. It stays under the default after Feb 26, and a later determination of this dispute still cites the default.
- **(b)** The city's rule governs: it is in force on Feb 27. Feb 27 is 7 days after the bill, outside the 5 days, so PF-14's dispute is not protected. The Mar 2 penalty and the Mar 10 cut-off proceed on the whole bill. In plain words: PF-14's bill came out under the default, which gave until Mar 1; the city's 5 days ended Feb 25, before its rule took effect; so there was no day on which PF-14 could have disputed under the city's rule and been protected after Feb 25. That stands: the rule in force on the day a dispute is received governs it (Ryan 2026-11-28), and the city was warned of this gap when it entered the rule (d).
- **(c)** A dispute at a silent city received before Nov 22, 2026, the default's first day, has no terms. The determination says so and protects nothing, as the rows stood then.
- **(d)** When the city enters its rule on Feb 26, the app lists the bills issued before Feb 26 that are not yet due and whose dispute window the 5-day rule closes before the rule's start: here every February bill issued Feb 20 (the 5 days ended Feb 25). It suggests starting the rule on the next billing day instead, Sat Mar 20 (**invented**). Pecan Flat keeps Feb 26, and the choice is recorded with the warning. Had it chosen Mar 20, PF-14's Feb 27 dispute would fall under the default, $30.00 protected as in (a). Nothing is refused: the start date is the city's.
- Not written here: a city rule entered late with an earlier date (a back-dated rule), which the core reports for review (-25's residual R6).

---

## A city's own rule (Bluebonnet)

### SCN-0178 — Bluebonnet: the disputed bill must still be paid; the dispute stops disconnection until it is resolved

*Status:* draft (2026-11-28); the penalty on an unpaid disputed bill is in batch 3 for Kyle (K-14, item 1), sent 2026-11-26. **Built:** a city's policy can be stored and a determination must cite it (-25); Bluebonnet's own row is modelled in `law/dispute/examples/dispute_tariff.brenham.yaml`, not seeded. **In review:** the gates (-26). **Not built:** any record of credit reporting; any term for how a dispute must be made.
*Rule:* Bluebonnet follows its own rule, from Brenham's rules of service. A customer may ask in writing for an investigation at any time. The disputed bill should still be paid. The city investigates promptly and credits anything shown to have been paid in error. During the investigation it neither disconnects nor harms the customer's credit. The rule says nothing of the late penalty, so the penalty posts on an unpaid disputed bill (Ryan 2026-11-07). The investigation ends at resolution, with no day limit. Sources: `cast.md` §2 (bill disputes); Ryan 2026-11-07, 2026-11-22.

**Given** BB-29, homeowner inside the city (R-U), receives the reference bill: issued Mon Nov 16, **$65.83**, due Tue Dec 1, 6.0 Mcf (`cancel-rebill.md`). On Wed Nov 25 BB-29 writes that the read is too high, naming no amount, and does not pay.

**When** the city investigates.

**Then**
- The core records the disputed amount as the whole bill, $65.83, as BB-29's claim. The determination cites Bluebonnet's rule (and the Texas row leaving disputes to the city) and is "protected": $65.83 protected from ordering a disconnection, carrying one out and credit reporting, and nothing else; the whole $65.83 still to pay; no last day.
- Wed Dec 2: the late fee is not among the acts stopped, so the penalty posts, 10% × $65.18 = **$6.52**, with city sales tax **$0.07** (SCN-0033). A disconnection notice may be sent, since the rule does not stop notices. No disconnection may be ordered or carried out while the investigation is open, however long it runs, including over the unpaid penalty (the rule's words, "no disconnection during the investigation"; this stream's reading).
- **(a)** The re-read on Thu Dec 3 matches. On Mon Dec 7 the city reports that the bill stands. Its one review stage, the designated employee's, is final, and the dispute is resolved "sustained". From Dec 7 a disconnection may follow the tariff's ordinary steps. The rule adds no grace period.
- **(b)** The re-read finds the true read was 4.5 Mcf, and the bill is corrected on Fri Dec 4: SCN-0033 (a). The bill is voided, the penalty reversed and re-assessed on the lower correction ($52.61; penalty $5.21 and tax $0.05). The dispute is resolved "adjusted", naming the correction. Had BB-29 paid, the difference would be credited (the rule's "credits anything shown to have been paid in error").
- **(c)** BB-29 writes only on Tue Dec 8, after the penalty. The rule takes a dispute at any time, so disconnection is stopped from Dec 8. The Dec 2 penalty stays.
- **(d)** BB-29 phones on Nov 25 and writes on Mon Nov 30. The rule asks for a request in writing, so the call is recorded as an oral dispute, BB-29 is told to put it in writing, and the protection starts with the written one (settled by rule: follow the tariff; it moves no money, though failing toward protection would count the call). A dispute's received day is written once, so the letter is a second dispute of the bill, received Nov 30; the two stay open and close together (as SCN-0172). This stream reads a portal message or an email as writing. **Gap (money):** a dispute policy has no term for how a dispute must be made, so the core must know it outside the policy row (board).
- **Gap (money):** credit reporting is one of the acts the rule stops, but nothing on the platform records it (no gated act in -26). Today there is nothing to stop.

---

## Where no rule is loaded

### SCN-0179 — Prairie Line: a dispute in a state with no dispute rule is recorded, and the acts it could stop are blocked

*Status:* draft (2026-11-28). **Built:** a determination needs the law row in force for the customer's class (-25). **Core:** recording an act's decision as one that cannot be evaluated. **In review:** an act without an eligible decision is refused (-26). **Proposed, not ruled:** loading a state's dispute rows before a utility there goes live.
*Rule:* no rule row is unknown law, never "no protection". A dispute can always be recorded. Its determination cannot be written until the state's rows exist, and until then the core records each late-fee and disconnection decision on that bill as one it cannot evaluate, which blocks the act (fail toward protection). Sources: design L1 ("no row is unknown law, which refuses"); `cast.md` §4 (Fremont's rows are drafted when a scenario needs them); the standing rule that launch scope is not architecture scope.

**Given** Prairie Line (Fremont), live since Jan 1, 2026. Fremont has no dispute rows. PL-04, residential, disputes its January 2027 bill in writing before its due date.

**When** the core tries to determine the protection.

**Then**
- The dispute is recorded. A determination citing no Fremont row is refused. (A test of that refusal needs PL-04's class to exist for Fremont, or it is refused earlier for the class.)
- The core finds an open dispute with no determination, reads it as unknown rather than unprotected, and records the late-fee and disconnection decisions on the bill as unevaluable, naming the dispute. The database then refuses those acts (-26, in review).
- Fremont's dispute rows are the platform's to draft from Fremont's law (an **invented** state: drafted when needed). This stream proposes that a utility cannot go live in a state, or for a service, whose dispute rows are not loaded, as Ryan's go-live rule requires a utility's own settings (2026-11-25). Prairie Line predates that, so its gap is reported, not refused.

---

## Payments on a disputed bill

### SCN-0180 — A payment while part of a bill is protected pays what can be cut off first, and each line's unprotected part first

*Status:* draft (2026-11-28), review round 12 applied. **Built:** the protected amount on the determination, the disputed amount's optional lines, and the per-line reading of the protection (-25); each application, its line and its recorded basis (v5.4.2-23). **Core:** which bills and lines a payment pays, and what is still protected after a payment. **In review:** the gates (-26). **Gaps:** no recorded basis says why a bill or a line was paid out of age order ("What is recorded").
*Rule:*
- **Across bills (settled by rule, Kyle 11-05, answer 16, as `backbilling.md` SCN-0058 applies it):** a payment with no direction pays in two tiers. First every regulated charge that can ground a disconnection and is not protected, oldest first. Then every regulated charge that cannot, oldest first across them: protected amounts and backbilled charges alike (this stream's reading of the order between those two). Unregulated charges come after both (SCN-0093's floor). Kyle's test is the disconnection alone. A protected amount goes in the second tier whatever acts its protection stops, because leaving it open exposes it only to the acts its protection leaves, while leaving any other charge open exposes that charge to all of them (fail toward protection).
- **Within a bill (settled by rule: the built record, and fail toward protection):** the protection rests on lines. It is spread over the disputed amount's own lines where it names them, otherwise over the bill's charges in proportion (the built per-line reading, -25). A payment pays each line's unprotected part first, in the utility's order, then the protected parts, in the same order. So a bill's protected part stays whole until its open balance falls below it, and the built per-line reading stays true after any payment.
- **The record:** the determination is not rewritten when a payment arrives. The protection in effect on a line is the smaller of its share and what is still open on it. The core works this out each time it reads.
- **More than the unprotected part:** a protected amount is a charge on the bill that is owed but cannot yet be collected. A payment beyond the unprotected part pays it and is not an overpayment (SCN-0082 does not apply). It comes back only if the dispute is decided for the customer.
- **A customer's direction to a bill** is followed, and the operator is warned when it leaves more open to a penalty or a cut-off (answer 16). Paying a disputed amount does not withdraw the dispute: Bluebonnet's rule requires the payment while the dispute is open (SCN-0178).
- **When the protection ends,** the amount stays in the second tier through the day it falls due (SCN-0174's setting; by default the next regular bill's due date). From the day after, it is ordinary debt, the oldest owed.
- **Sources:** Kyle 11-05, answer 16; SCN-0058; SCN-0081 (oldest first and the within-bill order); SCN-0093; SCN-0089 (a payment moved to a correction); SCN-0174; Ryan 2026-11-28 (DECISION-LOG: when the amount falls due).

**Given** SCN-0174's bill and dispute. PF-11's November bill, issued Fri Nov 20, due Tue Dec 1, is **$151.00**: the usage line, 10.0 Mcf × $9.00 = 90.0000, $90.00; then the gas cost line, 10.0 Mcf × $6.10 = 61.0000, $61.00, in Pecan Flat's order (`cash.md`'s common section). PF-11 disputes $60.40 on Wed Nov 25, naming no lines. The determination protects **$60.40** until Mon Jan 18, 2027. Spread over the charges, that is usage 60.40 × 90.00 ÷ 151.00 = 36.0000, **$36.00**, and gas cost **$24.40**. The unprotected parts are usage **$54.00** and gas cost **$36.60**. Every payment is made at the office with no direction unless the case says so. Each case has only the payments it names.

**When** (a) PF-11 pays **$50.00** on Mon Nov 30, not the $90.60. (b) It pays **$120.00** on Nov 30. (c) It pays $90.60 on Nov 30, as in SCN-0174, and on Mon Dec 28 pays **$190.20**, the amount of December's bill. That bill was issued Sun Dec 20, due Fri Jan 1: usage 12.0 × $9.00 = 108.0000, $108.00; gas cost 12.0 × $6.85 = 82.2000, $82.20. The dispute is still open. (d) As (c), but PF-11 tells the clerk the Dec 28 payment is for the November bill.

**Then**
- **(a)** The $50.00 pays $50.00 of the usage line's unprotected $54.00.
  - Open on November: **$101.00**. Usage is $40.00 ($4.00 unprotected, $36.00 protected); gas cost is $61.00 ($36.60 unprotected, $24.40 protected). In all, $60.40 is protected and **$40.60** is not.
  - Wed Dec 2: the penalty is 10% × $40.60 = 4.0600, **$4.06**, naming the November bill.
  - The Dec 10 cut-off may rest on the $40.60 and the $4.06, after the usual notice. Paying **$44.66** before 1:00 p.m. on Dec 10 avoids it. The $4.06 has no bill line until December's bill, so how a payment of it before Dec 20 is applied is SCN-0092's question.
  - Had the payment been counted against the disputed part first, $90.60 would be unprotected and the penalty $9.06. That is not done.
- **(b)** The $120.00 pays the unprotected parts, usage $54.00 and gas cost $36.60, and then $29.40 of the usage line's protected part.
  - Open: usage **$6.60** and gas cost **$24.40**, **$31.00** in all, every cent of it protected (the smaller of each line's share and its open balance). No penalty on Dec 2, and no cut-off on Dec 10.
  - The $29.40 paid toward the protected part is not an overpayment.
  - **(b1)** The dispute is resolved "adjusted", as in SCN-0174 (a), and the bill is corrected to $90.60. As in SCN-0089 (a), the Nov 30 applications are undone, $90.60 is applied to the correction, and **$29.40** is left over on the payment. Whether that needs PF-11's approval to hold as a credit is SCN-0089's open question.
  - **(b2)** The dispute is instead resolved "sustained" on Tue Dec 22. On Mon Dec 28 PF-11 pays $190.20. The protection has ended, but the $31.00 does not fall due until Mon Feb 1 (shown on the Wed Jan 20 bill, Pecan Flat's default setting), so it is still in the second tier. The $190.20 pays December whole, and Sat Jan 2 has **no penalty**. If the $31.00 is still unpaid on Tue Feb 2, the penalty is 10% × $31.00 = 3.1000, **$3.10**, and no cut-off may rest on it before Wed Feb 10. Oldest first alone would have paid the $31.00 on Dec 28 and left $31.00 of December open: $3.10 on Jan 2.
- **(c)** The Nov 30 payment pays the unprotected parts, usage $54.00 and gas cost $36.60. November's open **$60.40** (usage $36.00, gas cost $24.40) is all protected, and December's **$190.20** is not.
  - The $190.20 pays December whole (the first tier). November's $60.40 stays open and protected. Sat Jan 2: **no penalty**.
  - Oldest first alone would have paid November's $60.40 first and left $60.40 of December open: a $6.04 penalty on Jan 2 and a possible cut-off on the 10th, on a customer who had paid every cent not in dispute. The core does not choose that order.
- **(d)** The payment follows PF-11's direction. $60.40 pays November's usage $36.00 and gas cost $24.40. The remaining $129.80 pays December's usage line ($108.00) and $21.80 of its gas cost, by rule (oldest first; December is the only bill left open).
  - The clerk is warned that **$60.40** of December stays open to the penalty and the cut-off. The dispute stays open.
  - Sat Jan 2: if the $60.40 is still unpaid, the penalty is 10% × $60.40 = **$6.04**, naming the December bill.
  - If the dispute is later resolved "adjusted" to $90.60, the $60.40 paid on November is left over, as in (b1). The $6.04 stands: it was charged on an undisputed bill, by the customer's own direction, after a warning (this stream's reading).
- **(e) Gulf Plains, the same rule.** Take SCN-0169 (a): GP-14's $240.00 bill (customer charge $15.00, delivery $123.00, gas cost $102.00), due Thu Feb 25. GP-14 disputes the usage, $225.00, naming its two lines (**invented**: a dispute of the usage names the usage lines).
  - The $112.50 protected is spread over them: delivery 112.50 × 123.00 ÷ 225.00 = 61.5000, **$61.50**; gas cost **$51.00**. The unprotected parts are the customer charge $15.00, delivery $61.50 and gas cost $51.00: $127.50, the amount SCN-0169 says must be paid.
  - GP-14 pays **$100.00** at the office on Fri Feb 19. It pays the customer charge $15.00, delivery's unprotected $61.50, and $23.50 of gas cost's unprotected $51.00.
  - Open: **$140.00**, of which $112.50 is protected (whole) and **$27.50** is not.
  - Fri Feb 26: the late penalty is 5% × $27.50 = 1.3750, **$1.38**. A disconnection after the §7.45(4)(C) notice may rest on the $27.50 and the $1.38, never on the $112.50.
  - Counted against the disputed part first, $127.50 would be unprotected and the penalty $6.38.
  - When the $112.50 falls due after the protection ends, and so when it leaves the second tier, is open with Kyle (SCN-0170). Under the other reading it is delinquent the day after day 60 and joins the first tier at once.
- **Bluebonnet (rule only; no figures written).** A dispute there stops disconnection but not the penalty (SCN-0178). An older disputed bill is in the second tier, so a payment pays a newer bill first. Once the disputed bill's penalty has posted, the day after its due date, the order changes no penalty. Before its due date the order could leave the disputed bill short and earn it the penalty that oldest first would avoid. That needs a newer disconnectable charge open before the older bill is due, which the cast's billing days never produce. This stream reads the tier order as applying there too (to confirm with Kyle in the next batch).
- **What is recorded.** Each application names its line and its basis.
  - (a) and (b): "oldest first" (one bill). The basis does not say a line's unprotected part was paid before its protected part.
  - (c) and (b2): no basis fits. "Oldest first" would be accepted by the database and would misstate why December was paid before November. "Restriction" and "floor over restriction" belong to an agency's restricted payment, and an override needs an operator's choice.
  - (d): the clerk's override, naming the clerk, with the direction as its reason (SCN-0091 (d)). The $129.80 is "oldest first". An online payment with a direction cannot be recorded today, because an override needs a user (board, scenarios → money, 2026-11-22).
  - These gaps are the money stream's (board note). They include SCN-0058's backbill tier, which has no basis either.
- **Not written here:**
  - a credit applied to a disputed bill (the same order as a payment, this stream's reading);
  - Bluebonnet's figures;
  - where a payment between Dec 2 and Dec 20 goes in (a), among the unprotected $40.60, the penalty, and the protected $60.40;
  - a disputed amount naming lines at Pecan Flat;
  - the order between a backbill that takes a penalty and an older protected amount.
