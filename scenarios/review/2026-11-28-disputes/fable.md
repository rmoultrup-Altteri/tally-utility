# Review (Fable): scenario family "disputes", SCN-0169 – 0179, round 11

Read-only review of `scenarios/disputes.md` (line numbers below are that file's) and the new `cast.md` rows, against `sql/v5.4.2-25-disputes.sql` ("-25"; mirrored, the same bodies found in `sql/tu.sql` at 53589, 53818, 54630), `sql/v5.4.2-26-collections-decisions.sql` ("-26", in review), the law rows, AC-46 / AC-54 – 60, `tac7-45.txt`, and the DECISION-LOG entries of 2026-11-07 and 2026-11-22. Every weekday, every day 60 and every dollar figure was recomputed with python3 (Decimal, half-up).

**Verdict: not yet.** Six blocking findings (one wrong date, one wrong customer, one cap computed against its own stated rule, one wrong meter figure, two claims of a record the schema does not hold or that is written elsewhere), then should-fix items. Most of the arithmetic and every weekday but one check out.

---

## Blocking

**B1. SCN-0171, line 72: the last protected day is Sat Jul 3, 2027, not Sun Jul 4.**
The bill is issued Wed May 5 and the issue day is day 1, so day 60 is May 5 + 59 days = Jul 3 (27 days left in May, 30 in June, 3 in July). The other four day-60 dates are right (Apr 5, May 3, Jan 18, Apr 20). Evidence: the built check computes the same way, issue date + (days − 1) (-25, `enforce_dispute_determination`, the `v_last := v_anchor + (days - 1)` line, about 3108). A determination recording Jul 4 would be refused as past the rule's last day. Fix: "Sat Jul 3".

**B2. SCN-0171, line 67: "GP-10 disputes the usage" names the wrong customer.**
The scenario is about GP-17 (newly built house from Mar 1, 2027). GP-10 is `gas-cost-zones-and-reads.md` SCN-0161's customer (newly built house from Feb 10, 2027; `cast.md` line 187), on different facts. Fix: GP-17.

**B3. SCN-0169 (b), line 37: the amount is not computed by the rule the scenario states (line 21) or by AC-59 as worded. $100 of protection hangs on it.**
- The Rule line and AC-59 (`APPLICATION-CONTRACTS.md` 489–490) both say: the customer pays the undisputed part plus the disputed part up to the average. Applied literally to (b): undisputed $140.00 + the lesser of the disputed $100.00 and the average $112.50 = **$240.00 to pay, $0.00 protected**.
- The scenario instead gets $140.00 to pay, $100.00 protected, by a different rule: stack the undisputed part first, and protect whatever part of the bill lies above the average bill ($15.00 + $112.50 = $127.50). That rule can be written as: to pay = the greater of the undisputed part and (the lesser of the bill and the average bill). It gives (a) $127.50, (b) $140.00, (c) $120.00, and 0171 / 0172's figures, so (a), (c), 0171 and 0172 agree under both readings; only (b) splits them.
- The scenario's (b) is probably the better reading of §7.45(6)(D)(ii) ("the disputed portion of the bill which exceeds the amount of that customer's average usage"): the customer always pays at least an average bill, and no more of the disputed part than that. But it is not what line 21 or AC-59 says, and a core built from AC-59's sentence would ask GP-14 for $100.00 more.
- Fix: state the formula in the Rule line in the words (b) actually uses; mark it as this stream's reading of the law; add it to the Open for Kyle (it is a reading of law that moves money); and send a board note to money that AC-59's sentence gives a different answer in the (b) shape. The comparator's ranking (undisputed charges never asks more than the cap) holds under either reading, so no schema change follows.

**B4. SCN-0176, line 152: "the meter ran 40% fast, so the true usage was 6.0 Mcf" is wrong arithmetic by the usual definition.**
A meter 40% fast registers 1.4 for every 1.0 passed, so 10.0 registered is 10.0 ÷ 1.4 = 7.1 Mcf true. For 10.0 registered and 6.0 true the meter is 66.7% fast (10 ÷ 6). The scenario's downstream figures (6.0 × $15.10 = $90.60) are right for 6.0 Mcf. Fix: say "the meter registered two-thirds more than passed (66.7% fast)", or keep "40% of what it registered was not gas used" in plain words; do not leave "40% fast". No other scenario file fixes a percent convention (checked `backbilling.md`, which states dollar errors only).

**B5. SCN-0170, line 56: "The duties are recorded as done" has nowhere to be recorded.**
-25 holds the duties only as terms of a rule (the vocabulary and the law row's list). A dispute's events are six kinds: opened, stage entered, escalated, decided, resolved, withdrawn (-25 line 2334, `dispute_events_type_check`). Nothing records that an investigation was made, the result reported, or the complaint route given, and no column of the determination does either. The Status line (48) lists only stages and the escalation as built, so this sentence reads as built when it is not. Fix: say the stage decision of Mar 4 is the only built trace, that a record of each duty done is **not built** (a gap for money, on the board), and note that §7.45(2)(B) separately requires a one-year complaint record (name, address, date, nature, disposition), which is also not a dispute event.

**B6. Line 3: "Already written elsewhere: … payments on a disputed bill (`cash.md`)" is not true.**
`cash.md` mentions disputes once, in its header (line 3), and only to say they belong elsewhere ("as are payments on a disputed bill (-25)"); `unmatched-cash-and-pledges.md` has no mention at all. No scenario anywhere says what a payment does on a disputed bill: for example GP-14 paying $200.00 of the $240.00, or paying $100.00 against a $127.50 must-pay. Fix: drop the claim, and either write the case here (see Gaps, G1) or list it as owed.

---

## Should-fix

**S1. SCN-0175, line 133 (and line 9): "a dispute received on the due date is in time" is given as "settled by rule, Ryan 2026-11-07", but Ryan's words say the opposite on their face.**
All three places that state the default say "raised before the bill's due date": DECISION-LOG 2026-11-07 (line 107), 2026-11-22 (line 94), and AC-46. The law row copied says "before delinquency" (`dispute_platform_defaults.yaml`), and -25's header leaves the due-date case to the core (residual 8). So the due date being in time is this stream's reading of two wordings that disagree, not a ruling. The quoted phrase "mirrors 16 TAC §7.45(6)(D)" is also not verbatim (the entry says "It mirrors the Texas rule for investor-owned and cooperative utilities"). It decides money: in (a), $10.57 of penalty or none. Fix: mark it "this stream's reading" and put one line to Ryan (default: in time, the more protective reading and the one the row's term gives), then correct AC-46 and SCN-0033's "before the due date" to match.

**S2. SCN-0174, line 128: the Open for Ryan is a real open question, but it is not framed evenly.**
- It is correctly Ryan's: the 2026-11-22 ruling (line 89) covers only the 60 days running out, and no entry covers a decision or withdrawal before day 60.
- "(A) … so it is late at once" overstates A. Under A the customer has from Dec 22 to Jan 1 to pay with no penalty; the penalty comes only at the Jan 2 run.
- The worked example does not show where the options differ. Both charge the same $6.04; only the date moves. Add one payment date that splits them: PF-11 pays the $60.40 on Jan 15. Under A: $6.04 penalty (Jan 2), and a January cut-off could have rested on it. Under B: nothing.
- It does not say that A is what happens with no new rule. As built, the protection simply ends on the resolution day (-25, `dispute_shelter_as_of`, about 3400: a resolution dated on or before the day asked ends it), and the bill's due date never moved. B needs a new ruling; A needs none.
- It leaves out the argument each way that is already on file: for A, Kyle's 11-05 principle in SCN-0033 that a customer is late on money they knew about; for B, Ryan's own reason on 11-22 (a bill and a date to pay by before any penalty). And it leaves out B's cost in case (c): a customer can dispute, withdraw, and gain up to two months with no penalty.
- A third option is missing: a fresh due date counted from the day the decision is reported (say, the bill's usual payment period), which gives notice without waiting for the next bill.
- "The January cut-off" has no date; Jan 10, 2027 is a Sunday.

**S3. SCN-0178, line 190: what the determination records is not stated in a way the schema can hold or a test can assert.**
A determination that stops anything must be of the "protected" kind; the "not protected" kind may list nothing stopped (-25, `enforce_dispute_determination`, the outcome-shape checks, about 3046–3052). So Bluebonnet's determination is "protected", with an amount protected from disconnection and credit reporting, and the whole bill to pay. The scenario says only "Protected from the late penalty: nothing". Fix: state the protected amount (the bill, $65.83, since BB-29 names no amount), that it is protected from disconnection and credit reporting only, and that the penalty engine posts the penalty because the late fee is not among the acts stopped (AC-46). Also say, in (c), whether a disconnection may rest on the unpaid $6.59 penalty and tax while the investigation is open; the text does not.

**S4. SCN-0169 (c), line 38: "protected $0.00" does not say which answer is recorded.**
The schema admits both "protected, $0.00, last day Apr 5, three acts listed" and "not protected". They read differently to the -26 gates. (f) says "not protected" for the late dispute; (c) should say which it is (this reviewer would record "protected, $0.00": the dispute was in time and the rule applied).

**S5. SCN-0172, line 86: the Mar 2 "not protected" determination cannot be written without inventing figures.**
A determination must name an amount record, an amount record must be more than zero (-25 line 2226), and a "not protected" answer must carry the amount to pay (about 3046). On Mar 2 there is no bill, so no dollar amount exists. Residual 5 says only that such a dispute *can* be recorded as not protected, not that it must be. Fix: say no determination is written until the bill is issued (nothing requires one), or say what amount the core records and why.

**S6. SCN-0178 (d), line 195: "recorded as a dispute by phone … the protection starts when the written request is received" does not say how.**
A dispute's received day and channel are written once (-25, `enforce_dispute_update`, about 2568), and the rule in force and the protection are keyed to that day. So the written request has to be a second dispute of the same bill (as SCN-0172 does), with the phone one left open or withdrawn. Say which. Also: "follow the tariff" and "fail toward protection" pull opposite ways here (a customer who phoned is unprotected from disconnection until a letter arrives); it moves no money, so settling it by rule is fair, but name the conflict.

**S7. SCN-0173, lines 103 and 106: the findings are the right four kinds, but the count and one sentence are off.**
- Checked against the comparator (-25 1833–2007) with the policy as given: against the protected-customer row it raises exactly late fee missing (blocks), the complaint-route duty missing (duties), the first stage not the designated employee (stages; it stops at the first mismatch), and the five excluded subjects (subjects). Start (any time), end (resolution) and must-pay (undisputed charges against the average cap) raise nothing. So the scenario's list and its ranking are right, and none is missed.
- But the policy is compared with every class's row, and the row for other customers also admits every subject, so the subjects finding is named **twice** (five messages, not four). A test asserting four would fail. The order raised is blocks, duties, stages, subjects.
- Line 106, "compared only with the law in force when it is entered": the check reads the law rows in force over the policy's own dates (from Feb 1), as on file when it is entered (`tu.sql` about 29325–29364), not the law in force on Jan 25.
- Line 98, "then an executive within 30 days": the CPS file has filed within 30 days of the manager's decision, decided within 90. Say which window is meant.

**S8. Line 10 (and the brief): the wrong scenario is cited for Gulf Plains counting the day received.**
It is `cash.md` SCN-0098 (line 372), not SCN-0091 (a payment marked as a deposit). SCN-0098 itself is consistent with this family: day received, a late penalty invented for that scenario only.

**S9. SCN-0169, line 23, and `cast.md` §3: January 2026 is not wholly the platform's month.**
Gulf Plains went live on Jan 15, 2026, so GP-14's January 2026 usage (16.0 Mcf) is part migrated history, part platform readings. The scenario says only the 2025 figure is migrated. `backbilling.md` (line 291) has the platform's first bill cover Jan 15–31 in its variant. Fix: say the January 2026 figure is the migrated history's too (or the sum of the two parts), or move the scenario to a month with two clean years (GP-16's February is clean). Also unverified: nothing found in `tu.sql` that holds a migrated usage history by billing period (no match for a usage-history object); the Status line should say "not built" or name where it lives.

**S10. Lines 7 and 155: two of the day-60 details are this stream's readings, stated as the rule.**
DECISION-LOG 2026-11-22 (line 91) lists as "this stream's readings, not ruled": the next regular bill is the first issued *after* the 60th day; the amount is carried, not billed or taxed again; it keeps its age. SCN-0176 marks only the aging. The first one decides a month in SCN-0170 (line 57: a bill issued on day 60 itself is skipped, so May 25 rather than Apr 25); for the platform default the same edge is Ryan's and unruled. Mark both, and name the day-60-bill edge.

**S11. SCN-0169, line 35: "current rates" and the customer charge are readings of law that move money, and are not in the Open for Kyle.**
Whether "at current rates" means the disputed bill's own rates, and whether the customer charge sits outside "usage", change the protected amount. They are marked as this stream's reading only. Add them to the Open with B3's formula.

**S12. SCN-0169, line 44: the proposed default for the late letter runs against the standing rule.**
The question (does "given" mean received or posted) is properly Kyle's. But the stream's proposed answer (late) is the less protective one, and "fail toward protection" would hold the letter in time until Kyle answers. Say which the core does meanwhile.

**S13. SCN-0172 (b), line 90: it sends the Gulf Plains case to a question that does not ask it.**
"Kyle's for Gulf Plains (SCN-0170)" — SCN-0170's Open asks only about the 60 days ending. No question asks Kyle when the protected amount is due at Gulf Plains after a decision against the customer before day 60. Add it to SCN-0170's Open (it is the Texas twin of S2).

**S14. SCN-0177 (b), line 172: the consequence is harsher than the text admits, and nobody is told.**
PF-14's bill was issued Feb 20 under the default. The ordinance's five-day window (to Feb 25) had already closed when the ordinance took effect on Feb 26, so PF-14 never had a day on which a dispute would be protected after it, though the default gave until Mar 1. The built check does require the city's rule for a dispute received Feb 27 (-25, about 2992–2998, verified), and the default's file says "received". But Ryan's 11-07 ruling says only that the city's rule "replaces" the default, not whether by the bill's date or the dispute's. Say the consequence in plain words and put it to Ryan in one line (keyed to the day received, as built, or to the bill's issue day).

**S15. SCN-0176, lines 152–158: a fast meter does not stop at November, and (b) leaves a fact out.**
A meter that over-registers did so in December (12.0 Mcf billed and paid), January and February too. The scenario corrects November only. Say the other months' refund is the backbilling family's and not worked here, or a test will expect one correction and find several. In (b), the Mar 2 penalty "on the $60.40 alone" needs February's bill (issued Feb 20, due Mar 1) to have been paid; say so. "Unpaid through March" should be "until Mar 8".

**S16. SCN-0175 (a), line 140, and line 7: "with no amount recorded" cannot stay literally true once a determination exists.**
A determination must name an amount record (-25 line 2263). So the core writes one for the whole bill, $105.70, and says who set it. State that, so the test knows what to expect.

**S17. Line 8 and throughout: "upheld" is not one of the built outcomes.**
The built outcomes are sustained, adjusted, waived (-25 line 2343). The family uses "upheld" for "the bill stands". Say once that "upheld" here is the built outcome "sustained", read as the bill stands, since "sustained" could be read as the customer's dispute succeeding.

**S18. SCN-0179, lines 204 and 213: who blocks the act.**
Verified: a determination cannot be written with no law row (the rule is required, and the class must be one of the state's, -25 2269, about 2931–2952), and the dispute itself can be recorded. In -26 the database refuses an act whose decision is not "eligible"; marking the dispute condition as one that cannot be evaluated when no determination exists is the core's decision, not something the database detects. Say "the core records the decision as unevaluable; the database then refuses the act (-26, in review)".

---

## Nits

- N1. SCN-0170, line 56: "entered then decided on Apr 20" does not say when the regulator's stage was entered (Mar 15?). A stage event must also name a user of the utility as the one recording the decider (-25 about 3258); the regulator's decision is entered by a Gulf Plains user.
- N2. SCN-0170, line 53: say when the Commission forwarded the complaint; §7.45(2)(C)'s next-working-day response runs from the utility's receipt. Line 60: add "unless additional time is granted within the 15-day period".
- N3. Lines 122 and 190: at a city, the determination also cites the Texas row that leaves disputes to the city (the rule is always required), beside the default or the city's rule.
- N4. Line 8: the built channels are written, oral, portal, regulator referral. "By phone" should be "orally (by phone or at the office)"; PF-11 comes to the office.
- N5. Saturday events at an office that counts the day received: SCN-0169 line 39 (payment Sat Feb 20), SCN-0175 (c) (dispute Sat Nov 28). Say the channel (portal, drop box) or move to a weekday.
- N6. SCN-0174 / 0176: Pecan Flat's re-read is free once a calendar year, otherwise $5 unless the city's read was wrong (`cast.md` §1). Say this is PF-11's free one, or (b) owes $5.
- N7. SCN-0178 (b), line 193: give the correction's date (SCN-0033 corrects on Dec 4; the re-read here is Dec 3).
- N8. Plain language: no table or column names found. One function name in a Sources line (line 96, `dispute_tariff_compare`) and one row name (line 21). Shorthand that Ryan would have to look up: "R5", "R6", "R8", "L1", "L6", "K-CCK", "K-07", "batch 9"; each mostly follows a plain statement, but lines 79 and 174 lean on the code.
- N9. SCN-0174, line 124: December's due date is Fri Jan 1 (a holiday) and the run Sat Jan 2; Pecan Flat's tariff has no roll rule, so this is consistent, but say the run happens on a Saturday.

---

## Gaps (check 6)

- **G1. A payment on a disputed bill** (see B6): partial payment below the must-pay; payment above it; what it pays first. Nothing covers it.
- **G2. The disputed amount revised.** The record is built for it (a new amount, a determination that supersedes the last); no scenario raises or lowers an amount mid-dispute.
- **G3. A second dispute of the same bill after the first is decided.** Nothing in -25 refuses it. Does it restart the protection? This is the abuse the disputed-amount-only ruling worried about.
- **G4. The default for a large customer at Pecan Flat.** Ryan ruled 2026-11-22 that the default reaches every class; only GP-15 (no protection under Texas law) is shown, never its contrast.
- **G5. A small commercial customer at Gulf Plains** (protected by §7.45; only residential is shown).
- **G6. A late dispute later decided for the customer** (SCN-0175 (b) continued): the $10.57 penalty already posted is reversed with the correction.
- **G7. The disputed part paid under protest, then decided for the customer:** the refund, never held back.
- **G8. A resolution "waived"** (the third built outcome) never appears.
- **G9. A disconnection notice sent during the protection** at Pecan Flat (the default does not stop notices): stated in line 7, never exercised.

---

## Verified, no finding

- **Arithmetic:** every bill and penalty other than B3 and B4: $240.00, $120.00, $127.50, $6.38, $1,215.00, $60.75, $5.63, $60.00, $210.00, $112.50 / $97.50, $135.00, $151.00, $60.40 / $90.60, $190.20, $105.70, $10.57, $6.57, $6.04, $12.08, $66.44, and SCN-0033's $65.83, $6.52 + $0.07, $52.61, $5.21 + $0.05.
- **Weekdays:** all 60-odd checked; all right. Due dates (issue + 20 at Gulf Plains; issue + 15 at Bluebonnet) right.
- **Law:** §7.45(6)(D)(i), (ii) quoted and applied correctly; (4)(A) (delinquent if unpaid by the due date, so the due date is in time); (4)(C) (five working days after delinquency, and notice five working days before); (2)(B) ("at its office, by letter, or by telephone", residential and small commercial only); the section's reach (unincorporated areas, residential and small commercial). **SCN-0170's "found in the source" is right:** §7.45(2)(C) sets the utility's final response within 15 days of the complaint; the seeded row (`dispute_rules.yaml`, stage s2) uses it as the regulator's time to decide.
- **Built claims found in -25:** the rule cited must be the one in force for the utility, class and received day (about 2931–2952); the city's own rule where in force, else the default (2992–3013); "no terms" before Nov 22, 2026 (the default rows start that day; the check at about 3013); a dispute's bill and reading written once (2568); not received before its bill's date (2494) or its reading's; a reading-only dispute can be protected only once a bill names it (the last-day check has no issue date to count from, about 3104–3113); the reading marked disputed only under an open dispute, and released in the closing transaction or the commit is refused (3675–3750); the policy comparison at entry; a city's rule compared with nothing; no determination without a law row; an adjusted resolution names one correction; credit reporting is not a gated act in -26.
- **Rulings:** the three regimes, the disputed amount only, the whole bill when no amount is named, every class, the three acts stopped and the three not, the 60-day move to the next bill, and Bluebonnet's penalty all match DECISION-LOG 2026-11-07 and 2026-11-22.
- **Cast:** all ten new customers and the two new rows are present and consistent, apart from B2 and S9. SCN-0161 (GP-11's house, 8.4 Mcf in March 2026) and SCN-0002 / 0033 are used consistently.
