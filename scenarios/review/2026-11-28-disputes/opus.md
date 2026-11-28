# Review: `scenarios/disputes.md` (SCN-0169 – 0179) and the new cast rows — Opus

Read-only. Every weekday and day-60 count was recomputed in python3; every dollar figure was recomputed with four decimals, rounded half-up to the cent on each line. I checked every "built" claim against `sql/v5.4.2-25-disputes.sql` and confirmed it is in `sql/tu.sql`. The -26 claims were checked against `sql/v5.4.2-26-collections-decisions.sql`, which is not mirrored: `collections_decisions` appears 0 times in `tu.sql`.

**Verdict: not yet.** There are 5 blocking findings, 12 should-fix and 9 nits. Most of the arithmetic is right. What blocks:
- a wrong day 60;
- a wrong customer;
- a protection formula in SCN-0169 (b) that contradicts the family's own Rule line and AC-59's wording;
- a "duties recorded as done" claim that nothing in -25 records;
- a wrong meter-error percentage.

---

## Blocking

### B1. SCN-0171: the last protected day is Sat Jul 3, not Sun Jul 4
- **Where:** `disputes.md:72`. It says "until the earlier of resolution and Sun Jul 4 (May 5 is day 1)".
- **Evidence:** May 5 + 59 days = 2027-07-03, a Saturday. May 5–31 is 27 days and June is 30 more (57), so Jul 3 is day 60. The database agrees: the last day allowed is the anchor plus (days − 1) (`v5.4.2-25-disputes.sql:3109`, `v_last := v_anchor + (days - 1)`). A determination recording Jul 4 would be refused [D4p].
- **Fix:** "Sat Jul 3".

### B2. SCN-0171: the disputing customer is named GP-10, not GP-17
- **Where:** `disputes.md:67`, "GP-10 disputes the usage, $105.00, on Mon May 10."
- **Evidence:** the Given is about GP-17 (`cast.md`, the GP-17 row). GP-10 is SCN-0161's customer, a different new-build from Feb 10, 2027 with its own March history (`gas-cost-zones-and-reads.md`, SCN-0161 (a)). A test built from this line would dispute on the wrong account.
- **Fix:** "GP-17 disputes …".

### B3. SCN-0169 (b) uses a different protection formula from the family's own Rule line and from AC-59
- **Where:** `disputes.md:21` (the Rule: "What the customer must pay is the undisputed part plus the disputed part up to the average (AC-59)") against `disputes.md:37` ((b): must pay $140.00, protected $100.00).
- **Evidence:** AC-59 (`APPLICATION-CONTRACTS.md:489-490`) reads: "the customer pays the undisputed part of the bill, plus the disputed part up to their average usage." Read literally on (b):
  - undisputed $140.00 + min(disputed $100.00, average $112.50) = **$240.00 to pay, $0.00 protected**.
  - The scenario instead uses "the larger of the undisputed part and the average bill": max($140.00, $127.50) = $140.00, so $100.00 is protected.
  - The two readings agree in (a), (c), SCN-0171 and SCN-0172, because there the disputed amount is all of the usage. They differ only when the customer disputes part of the usage, which is exactly (b).
- **Which reading is right:** the law says the customer need not pay "the disputed portion of the bill which exceeds the amount of that customer's average usage" (`tac7-45.txt:495-497`). Naturally read, the bill's usage above the average is $225.00 − $112.50 = $112.50, and the disputed $100.00 lies inside it, so $100.00 is protected. The scenario's figure is the better reading of the law, and it is also the more protective one, so failing toward protection settles it. But the scenario's own Rule sentence, and AC-59's words, say the other thing. A C# builder following AC-59 would fail this test.
- **Fix:**
  1. Restate the Rule line as: the protected amount is the smaller of the disputed amount and the part of the bill above the average bill (customer charge plus average usage at current rates).
  2. Mark it settled by fail-toward-protection.
  3. Send a board note to money: AC-59's sentence reads as the less protective formula and should be reworded. The comparator's ranking ("a withholding of the whole disputed amount asks no more than the cap") holds under both readings, so no schema change follows.

### B4. SCN-0170 says the utility's duties are "recorded as done", but -25 has no record of a duty being done
- **Where:** `disputes.md:56`, "The duties are recorded as done: investigation (the Mar 3 test), the result reported (Mar 4), the complaint route given (Mar 4)."
- **Evidence:** -25's event types are only opened, stage entered, escalated, decided, resolved and withdrawn (`v5.4.2-25-disputes.sql:2337-2338`). Duties exist only as a list on the rule (`:315-321`, `:1627-1641`). Nothing records that a duty was performed, or when. A "decided" event also carries no result ("the bill stands"); only a resolution carries an outcome (`:2342-2343`).
- **Fix:** move the sentence into a "**Not built**" or "**Gap (money)**" line: the record cannot show that the investigation, the report or the complaint-route notice happened, or on what day. §7.45 also requires keeping a record of complaints and how each was disposed of for a year (`tac7-45.txt:110-114`). Also drop "the bill stands" from the "decided" event, or say it is not recorded.

### B5. SCN-0176: "the meter ran 40% fast, so the true usage was 6.0 Mcf" is wrong
- **Where:** `disputes.md:152`.
- **Evidence:** a meter that registers 10.0 Mcf for 6.0 Mcf used is 66.7% fast (10.0 ÷ 6.0 = 1.6667). At 40% fast, the true usage of a 10.0 Mcf reading is 10.0 ÷ 1.4 = 7.1429 Mcf. A test that derives the true usage from the stated error would get 7.14, and the correction would not be $90.60. The 40% is the share of the *registered* figure that was spurious (4.0 ÷ 10.0), which is not what "fast" means.
- **Fix:** "the meter registered 10.0 Mcf for 6.0 Mcf used (66.7% fast)". Or keep 40% and recompute: 7.1 Mcf if the true usage is rounded to the tenth, which changes every figure downstream. The first fix is simpler.

---

## Should-fix

### S1. The -26 gates do not "read the protection"; the core's decision does
- **Where:** `disputes.md:20` (SCN-0169 Status: "the late-fee and disconnection gates that read the protection (-26)"); `:213` (SCN-0179: "blocked, since the dispute condition cannot be evaluated … (-26)"); and similar wording in SCN-0174, 0178.
- **Evidence:** -26 never calls the shelter readers. The reader is named only in a condition's description (`v5.4.2-26-collections-decisions.sql:286`). The database requires an *eligible* core decision for each act, and refuses an act while a live decision is blocked or can't be evaluated [A1–A4, A10]. It "checks the record, never the evaluation" (`:40-50`).
- **So:**
  - Nothing in the database stops the core writing an "eligible" late-fee decision on an amount a dispute protects.
  - In SCN-0179, the block happens only if the core writes an "unevaluable" decision, or writes none at all.
- **Fix:** say "the core decides each act against the protection; -26 (in review) refuses an act without an eligible decision". Name the gap: no database check ties a collections decision to an open dispute's protection.

### S2. SCN-0178: the determination's protected amount is not stated, and it decides whether disconnection is blocked
- **Where:** `disputes.md:190`, "The amount to pay is the whole bill, $65.83. Protected from the late penalty: nothing. Stopped: ordering a disconnection, carrying one out, credit reporting."
- **Evidence:** a "sheltered" determination records one protected amount, between 0 and the disputed amount [D4i], plus the rule's blocks [D4h] (`v5.4.2-25-disputes.sql:3058-3083`). The reader returns that amount and the blocks. If the core records $0.00, the disconnection block protects nothing.
- **Fix:** state that the record is "sheltered", protected **$65.83**, to pay **$65.83**, blocks as listed, and no last day. Also say how the penalty engine knows the late fee is not among the blocks (it reads the blocks, not the amount). A test needs both figures.

### S3. Two scenarios need an amount record that the scenario does not give
- **Where:**
  - SCN-0175 (a), `disputes.md:140`: "With no amount recorded, the whole $105.70 is protected."
  - SCN-0172, `:86`: a reading-only dispute with a "not protected" determination.
- **Evidence:** every determination must cite an amount record of its dispute, written before it [D4j] (`v5.4.2-25-disputes.sql:2904-2909`). "The whole bill when no amount is recorded" is the core's reading, not a term (`dispute_platform_defaults.yaml` header; AC-46). So the core must first write an amount of $105.70, saying who determined it (the customer's claim, an agreement, the utility, or a regulator's interim estimate).
- **Fix:**
  - (a): "the core records the disputed amount as the whole bill, $105.70 (the utility's reading of a claim naming no amount), then the determination."
  - SCN-0172: say what amount the reading-only dispute records (for example $195.00 of usage, or $0.00) and who determined it.

### S4. SCN-0175's "settled by rule" leans on words Ryan did not use
- **Where:** `disputes.md:133`; also the common section, `:7`, `:9`.
- **Evidence:** Ryan's rulings say "raised before the bill's due date" (DECISION-LOG 2026-11-07, "where a city records no dispute rule…"; 2026-11-22 "the scenarios version stands"; AC-46, `APPLICATION-CONTRACTS.md:455`). Read literally, a dispute on the due date is not before it. The seeded row says "before delinquency" (`dispute_platform_defaults.yaml`), and treating the due date as in time is left to the core (`v5.4.2-25-disputes.sql` header R8). `cancel-rebill.md` SCN-0033 keeps Ryan's wording ("disputed the November bill before Dec 1"; "a dispute raised before the due date").
- **Fix:** settle it honestly: the row as mirrored says before delinquency, and fail-toward-protection takes the due date as in time. Cite those two, not the "mirrors" quote. Send a board note to money that AC-46's "before the bill's due date" should read "before the bill is delinquent". Reword SCN-0033's dispute paragraph to match, or note it.

### S5. SCN-0169's open question about a late letter: the common section already decides the answer, and failing toward protection points the other way
- **Where:** `disputes.md:10` ("Gulf Plains counts a payment, and a dispute, on the day its office receives it (invented …)") and the Open at `:44`.
- **Evidence:**
  - The invented counting rule already makes a letter received Feb 26 late, so the question to Kyle is answered before it is asked.
  - What "given" means is law. Under §7.45 the utility's own counting rule cannot narrow the customer's right.
  - The proposal (received, so late) is the *less* protective reading. Fail-toward-protection would take the postmark.
- **Fix:** drop "and a dispute" from the invented fact, or mark it as hanging on the Open. In the Open, say the stream's proposal is the less protective reading and why it is still proposed.

### S6. SCN-0170's question to Kyle covers only the 60 days running out, but SCN-0172 (b) points there for a decision before day 60
- **Where:** `disputes.md:58` (the Open) and `:90` (SCN-0172 (b): "When the $97.50 falls due is SCN-0174's question, and Kyle's for Gulf Plains (SCN-0170)").
- **Evidence:** SCN-0172 (b) is resolved "upheld" on Mar 8, well before day 60 (May 3). SCN-0170's Open asks only about the amount after day 60. For Gulf Plains, "when is the protected amount due after a decision against the customer before day 60" is not asked of Kyle anywhere, and it is law (§7.45(6)(D)(ii): "until the earlier of … resolution").
- **Fix:** widen SCN-0170's Open to both ends (the 60 days, and a decision before them), or add the second question to SCN-0172 (b).

### S7. SCN-0170: the seeded 15-day decision time for the Commission is right to flag, but the scenario should say what it does here
- **Where:** `disputes.md:53`, `:56`, `:60`.
- **Evidence:** the finding is correct.
  - §7.45(2)(C) gives the *utility* an initial response by the next working day and a final response within 15 days of the complaint (`tac7-45.txt:116-122`).
  - The seeded Texas row gives the regulator's stage 15 days to decide, citing that clause (`dispute_rules.yaml`, the second stage). That misreads it.
  - In SCN-0170 the Commission decides on Apr 20, 36 days after the Mar 15 complaint. That is past the seeded 15 days, and nothing in -25 checks it: stage events are checked for the stage and its decider only (`v5.4.2-25-disputes.sql:3248-3266`).
- **Fix:** add one line: the regulator's Apr 20 decision is outside the seeded 15 days, and nothing refuses or reports it; the core must not read the 15 days as a deadline. The utility's own 15-day final response (Mar 30) is the deadline §7.45(2)(C) sets, and the record has no event for it.
- **Also:** a stage event needs a decider who is a user of the utility (`:3257`, `decider_user_id IS NULL` is refused). So the Commission's decision is entered by a Gulf Plains user in the regulator's role (header R4). Say so.

### S8. SCN-0173: the subject finding is raised twice, and "compared only with the law in force when entered" is imprecise
- **Where:** `disputes.md:103`, `:106`.
- **Evidence:**
  - The comparator runs against every law row in force for the utility, of every class (`v5.4.2-25-disputes.sql:2020`; the policy has no class key). The Texas row for large customers also admits every subject, so the five excluded subjects are a finding against it too.
  - Against the residential and small commercial row, the four findings are right:
    - the late-fee block is missing;
    - the complaint-route duty is missing;
    - subjects are excluded;
    - the stages do not start with the law's. The comparator stops at the first stage that doesn't match, so this finding names the designated-employee stage only (`:1880-1901`).
  - Nothing is missed:
    - "any time" admits every dispute, so the start is no finding (`:1937-1939`);
    - "until resolution" outlasts "the earlier of resolution and 60 days" (`:1965`);
    - "the undisputed charges" asks no more than the average cap (`:1998-1999`).
  - The start, end and must-pay ranking in the scenario is correct.
  - `rule_tariff_check` compares the policy with the law rows recorded *at entry* whose dates *overlap the policy's dates* (`tu.sql:29330-29368`, comment "law rows in force over its dates"). That includes a law row already entered with a later start date.
- **Fix:**
  - List the subject finding as raised against both class rows (five subjects each).
  - Reword: "a policy is compared with every law row entered by then whose dates overlap its own".
  - Add "or a term that cannot be ranked against the law's" to the Rule's list of refusals (`:96`).
  - The Given's "an executive within 30 days" should be "an appeal filed within 30 days of the manager's decision, decided by an executive within 90" (`dispute_tariff.cps.yaml`).

### S9. SCN-0173 (b): the accepted policy reaches GP-15 too, and the scenario doesn't say so
- **Where:** `disputes.md:105`.
- **Evidence:** a utility's policy has no class key (key `[]`; header "one per utility, state, service, system and dates"). Once accepted, the core must cite it for every class (D4q: "where the law governs, the utility's policy in force is cited"). So GP-15's large-commercial dispute of SCN-0169 (e) would now be protected under the policy, though the law gives that class none.
- **Fix:** add one line saying the policy reaches every class, with GP-15's figures under it (must pay the undisputed part, protected until resolution). Or record that a class-limited policy cannot be expressed (gap, money).

### S10. SCN-0178 (d): the record of a phone call followed by a letter is not specified
- **Where:** `disputes.md:195`.
- **Evidence:** a dispute's received date and channel are written once (D1f, `v5.4.2-25-disputes.sql:2563-2568`). The Brenham row starts the protection "any time" and has no channel term. So for the Nov 25 phone dispute the database would admit a "sheltered" record. The rule "the protection starts when the written request arrives" then has to be the core's, in one of two shapes:
  - a "not sheltered" record on the phone dispute, and a second dispute (written, received on the letter's day) that is sheltered; or
  - one dispute, re-determined when the letter arrives, with the received date still Nov 25.

  A test can't be built until the scenario picks one.
- **Fix:** state the shape. The first fits the received date honestly.

### S11. A payment made while part of an older bill is protected is never worked
- **Where:**
  - SCN-0174 `:124` (December's $190.20 paid Dec 28 while the November $60.40 is protected);
  - SCN-0176 (a) `:156` ("pays January's own charges but not the $60.40");
  - the header `:3`, which says payments on a disputed bill are written in `cash.md`.
- **Evidence:**
  - `cash.md`'s header says they are in `unmatched-cash-and-pledges.md` "(-25)", and that file has no dispute scenario at all (grep "disput": no match). The case is written nowhere.
  - The allocation rule is oldest first, and charges that can lead to a disconnection come first (`cancel-rebill.md` SCN-0033, settled by rule; `cash.md` SCN-0081, 0091).
  - With no direction from the customer, the Dec 28 payment and the January payment would go to the November $60.40 first, unless a protected amount is passed over. In SCN-0176 (a), "pays January's own charges but not the $60.40" needs the customer to direct the payment (SCN-0091 (d)).
- **Fix:**
  - In SCN-0176 (a), say PF-11 directs the payment to the January bill.
  - Add a scenario, or an Open: does an undirected payment pay a protected amount before a newer bill?
  - Correct the header's pointer.

### S12. The common section cites the wrong scenario for "Gulf Plains counts the day received"
- **Where:** `disputes.md:10`, "as `cash.md` SCN-0091". (The brief repeats it.)
- **Evidence:** SCN-0091 is about marking a payment as a deposit. Gulf Plains counting a payment on the day received is SCN-0098 (`cash.md:367-381`).
- **Fix:** "SCN-0098".

---

## Nits

- **N1. The resolution outcome "upheld" is built as "sustained".** `disputes.md:8`, `:56`, `:90`, `:126`, `:192`: "upheld". The built outcome values are sustained, adjusted and waived (`v5.4.2-25-disputes.sql:2343`). "Upheld" is the better plain word, but "sustained" could be read as the customer winning. Say once in the common section that "upheld (the bill stands)" is the built "sustained". "Waived" is never exercised (see Gaps).
- **N2. SCN-0179's refusal comes from an earlier check than the scenario implies.** A determination for Fremont is refused because Fremont has no customer classes (23503, `v5.4.2-25-disputes.sql:2930-2935`), before the law-row check [D4a] runs. A test asserting the "no law row" message would fail. Write "refused (Fremont has no dispute classes or rows)".
- **N3. The phone-call claim rests on the complaints clause, not the disputes clause.** SCN-0169 `:43`: §7.45(2)(B) is about *complaints* ("at its office, by letter, or by telephone", `tac7-45.txt:107-109`, quoted correctly). The disputes clause (6)(D)(i) says only "notification … must be given", with no channel. Label the phone point "this stream's reading, from (2)(B)".
- **N4. The rule says no "designated employee".** §7.45 names none (grep: no match). The seeded first stage's decider is a modelling choice. SCN-0170 `:53` could say "the employee Gulf Plains designates (the seeded row's first stage)".
- **N5. Some Givens lack what a test needs.**
  - SCN-0177 gives no bill amounts, though (b) says "the Mar 2 penalty and the Mar 10 cut-off proceed on the whole bill". Give a figure (February 2027 needs a Pecan Flat gas cost; the cast has none), and say who decides under the city's rule.
  - SCN-0177 (c) has no customer, dates or amounts; it needs a dispute received, say, Oct 25, 2026 on an Oct 20 bill.
  - SCN-0174 and 0178 have "When the city investigates" as the one event. Name it: the determination written on Nov 25.
  - SCN-0174 needs the channel of an office visit ("oral", `:2198`).
- **N6. SCN-0174 Open (Ryan): the framing is fair and both options are worked. Two costs are missing.** The figures check: (A) $6.04 on Sat Jan 2; (B) Wed Jan 20 bill, due Mon Feb 1, $6.04 on Tue Feb 2.
  - Under (A), no bill shows the $60.40 as due before the Jan 2 penalty or a January cut-off. The December bill was issued Dec 20, before the Dec 22 decision. That is the same lack of notice Ryan gave as the reason for choosing (B) on 2026-11-22.
  - Jan 10, 2027 is a Sunday, so "the January cut-off" needs a date.
  - Under (B), a customer who loses still has until Feb 1, so a dispute buys time even when it fails.
- **N7. The common section states the stream's own readings as rules.** Line 7: "the first issued after the 60th day" and "not charged or taxed again" are recorded in DECISION-LOG 2026-11-22 as "this stream's readings, not ruled". Mark them so.
- **N8. Codes standing in for meaning, and a function name in the scenario text.**
  - Codes with no meaning beside them: `:79` (Sources "residual R5; AC-55, AC-56"), `:159` ("K-14 … batch 9"), `:96` (a function name, `dispute_tariff_compare`), `:21` (a row name). Add the plain meaning or move them to a pointer.
  - No table or column names appear in Given, When or Then. Quoted values ("dispute recheck", "adjusted") follow precedent.
- **N9. Cast and minor gaps.**
  - The cast's GP-14 row doesn't list SCN-0173 (b).
  - The Gulf Plains cast paragraph says two years of usage were migrated, but no record holds usage by billing period outside readings and bills. Say where the core reads it (readings loaded at go-live?), or note it as a fixture the test supplies.
  - SCN-0172 (a): the database requires the reading to *leave* "disputed" (`v5.4.2-25-disputes.sql:3735-3741`), not to become "replaced"; the core chooses "replaced". Also, the next reading's previous index skips a reading still marked disputed (`tu.sql:36733-36743`, active readings only), relevant to (b) if it stays open past Apr 1.
  - SCN-0176 voids a November bill in March, after November has closed; the correction posts into the open period (SCN-0005). Say so.

---

## What checks out

**Figures.** These agree:

| Scenario | Figures |
|---|---|
| SCN-0169 | $240.00, $112.50, $127.50; (c) $120.00; (d) $6.38; (e) $1,215.00 and $60.75 |
| SCN-0170 | $5.63 |
| SCN-0171 | $120.00, $60.00 |
| SCN-0172 | $210.00, $112.50, $97.50, $135.00 |
| SCN-0173 (b) | $15.00, $225.00 |
| SCN-0174 | $151.00, $60.40, $90.60, $190.20, $6.04 |
| SCN-0175 | $105.70, $10.57, $65.70, $6.57 |
| SCN-0176 | $6.04, $12.08, $66.44 |
| SCN-0178 | $6.52, $0.07; (b) $52.61, $5.21, $0.05, matching SCN-0033 (a) |

**Dates.** Every weekday is right except B1. Every day 60 is right: Apr 5, May 3, Jan 18, Apr 20 (SCN-0033's Jan 14 is consistent).

**Built claims confirmed in -25 and in `tu.sql`:**
- A determination cites the law row, policy or platform default in force on the received date [D4a, D4c, D4e, D7a, D7b]. SCN-0177 (a) and (b) are built as written.
- Before Nov 22, 2026 the only answer is "no terms" [D4d, D7a]. SCN-0177 (c) is built.
- A dispute's bill and reading are written once [D1f], and it cannot be received before its bill's date or its reading's [D1d]. SCN-0172 is right.
- A reading is "disputed" only while an open dispute names it [T2], and it must leave that mark in the transaction that closes its last dispute [T2c, deferred to commit]. SCN-0172 (a) and (b) are right.
- A reading-only dispute can only be "not sheltered" under a rule counted from the bill's issue [D4p, R5].
- A policy looser than the law is refused at entry, with every finding in one message (`tu.sql:29364-29369`).
- A city's own policy is compared with nothing; a delegation compares nothing (`:1847`).
- The platform default's rows are from 2026-11-22 for every class, with the late fee and both disconnection steps blocked (`dispute_platform_defaults.yaml`; `tu.sql` has the seed).
- -26 is in review and not mirrored.

**Rulings cited.** These match what the scenarios say:
- DECISION-LOG 2026-11-07: a city's own rule wins; the disputed amount only; the 60-day default.
- DECISION-LOG 2026-11-22: the scenarios version stands; every class; three blocks; the amount moves to the next bill after day 60.
- DECISION-LOG 2026-11-26: keep both terms when they cannot be ranked.
- DECISION-LOG 2026-11-25: go-live settings, cited by SCN-0179 by analogy only.

**Law.** These are read correctly:
- (6)(D)(i) and (ii);
- (4)(A): delinquent if unpaid by the due date;
- (4)(C): five working days and the notice;
- §7.45 reaching residential and small commercial customers (`tac7-45.txt:1-11`).

SCN-0170's finding that the seeded row misreads (2)(C) is correct.

---

## Gaps (cases the family should cover, within the cast)

1. **A payment on a disputed bill** (S11): it is written nowhere, though two files point to each other for it.
2. **A revised disputed amount mid-dispute** (a new amount, and a new determination replacing the live one) is never exercised. SCN-0175 (c), a $40 dispute of the gas cost line only, is the natural place for a dispute limited to particular lines, which the per-line reader needs.
3. **A dispute that reaches Gulf Plains through the Commission** (received as a regulator's referral; §7.45(2)(C)'s next-working-day and 15-day responses).
4. **The "waived" resolution**, and a dispute resolved by a credit or an adjustment entry rather than a correction bill.
5. **A paid bill disputed and corrected down**, under Bluebonnet's rule ("credits anything shown to have been paid in error"). SCN-0178 (b) mentions it but does not work it.
6. **A Gulf Plains small commercial customer** (the protected class other than residential).
7. **Repeated small disputes**, the abuse CI-074 names ("manufacturing nominal disputes"): the default protects only the disputed amount. One scenario showing that a $1 dispute protects $1 would pin it.
