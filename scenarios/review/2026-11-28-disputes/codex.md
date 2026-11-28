# Disputes review — 2026-11-28

Reviewed SCN-0169–0179 and the new cast facts against the brief's contracts, rulings, law text, YAML, -25 implementation and -26 draft. This is a static review, not a database or C# test run. Read-only Python checks recomputed dates and monetary arithmetic. Seven relevant -25 function definitions were also compared with `sql/tu.sql` and match exactly: dispute insert/update/determination, tariff comparison, reading-status entry/exit, deferred reading release, and the bill shelter reader. Only this report was written.

## Findings

1. **Blocking — SCN-0169(b), `scenarios/disputes.md:37`: the average cap is applied to the whole bill instead of the disputed portion.**

   AC-59 explicitly requires the undisputed part **plus the disputed part up to the average** (`application/APPLICATION-CONTRACTS.md:489`). Here the undisputed amount is $140.00, the disputed amount $100.00, and average usage at current rates $112.50. Under that contract, must-pay is $140.00 + min($100.00, $112.50) = **$240.00**, and protection is **$0.00**. The fact that the undisputed amount exceeds $127.50 does not absorb the cap. The scenario's $140.00/$100.00 answer contradicts both AC-59 and its own Rule at line 21. The database only bounds the amounts; it does not calculate this answer (`sql/v5.4.2-25-disputes.sql:3078`).

   **Fix:** use $240.00 must-pay and $0.00 protected. If the author intends a different legal interpretation, identify it as a conflict with AC-59 for adjudication, not an already-settled calculation. Cases (a), (c), SCN-0171 and SCN-0172 otherwise apply AC-59 correctly.

2. **Blocking — SCN-0171, `scenarios/disputes.md:72`: day 60 is one day too late.**

   May 5, 2027 + 59 days is **Saturday July 3**, not Sunday July 4. May 5–31 contributes 27 days, June contributes 30, and July 3 is day 60. The inclusive rule is explicit in `application/APPLICATION-CONTRACTS.md:478` and implemented as anchor + days − 1 in `sql/v5.4.2-25-disputes.sql:3112`.

   **Fix:** replace “Sun Jul 4” with “Sat Jul 3”; assert protection on July 3 and its expiry on July 4. This is a protection deadline, so a holiday/weekend payment-date convention does not extend it.

3. **Blocking — SCN-0176, `scenarios/disputes.md:152`: a meter running 40% fast does not turn 10.0 Mcf into 6.0 Mcf.**

   A meter registering 140% of actual usage gives actual usage = 10.0000 ÷ 1.4000 = **7.1429 Mcf** to four decimals. The scenario subtracts 40% of the registered amount instead. Consequently, its asserted 6.0 Mcf correction and full $60.40 adjustment do not follow from the test result. The 10.0 Mcf original and $15.10 rate are at `scenarios/disputes.md:117`; the resulting correction and refund are at line 158. Calling the test invented does not make these quantities consistent.

   **Fix:** preserve the intended financial example by saying the test establishes that only 60% of the registered usage was actually delivered, or directly establishes actual usage of 6.0 Mcf. Alternatively, keep “40% fast,” specify usage precision/rounding, and recompute the correction, amount still owed, penalty treatment and refund. Do not simply change the final total while leaving the full reversal assertions.

4. **Blocking — SCN-0171, `scenarios/disputes.md:67`: the wrong customer disputes the bill.**

   The Given establishes GP-17 but says GP-10 disputes its usage. GP-17 is the new March 1 house (`scenarios/cast.md:199`); GP-10 is the different February 10 house (`scenarios/cast.md:187`, `scenarios/gas-cost-zones-and-reads.md:650`). If translated literally, the bill/customer identity check rejects the dispute (`sql/v5.4.2-25-disputes.sql:2485`).

   **Fix:** change GP-10 to GP-17. The cast's GP-17 row itself is consistent.

5. **Blocking — SCN-0175(c), `scenarios/disputes.md:142`: paying $65.70 leaves the $6.57 penalty unpaid, so the unconditional no-cutoff result is unsupported.**

   The same bullet assesses $6.57, then guarantees no cutoff after payment of only $65.70. Pecan Flat's stated rule is unpaid at 1 p.m. on the 10th, with no penalty-only exemption (`scenarios/cast.md:25`). The scenario protects the disputed $40.00, not the penalty on the undisputed debt. Compare SCN-0176(a), which explicitly requires payment of both principal and penalty to avoid cutoff (`scenarios/disputes.md:156`).

   **Fix:** make the payment **$72.27 = $65.70 + $6.57**, leaving only the protected $40.00. If Pecan Flat instead excludes penalty-only balances from cutoff, state and source that utility setting before asserting this result; do not silently invent the exemption.

6. **Should-fix — SCN-0172(a)/(b), `scenarios/disputes.md:89`: the closing guard enforces leaving “disputed,” not the particular replacement status.**

   The sentence “marked replaced, and the commit is refused if it does not” can be read as claiming the database demands “replaced.” The deferred guard only refuses a reading left disputed after its last open dispute closes (`sql/v5.4.2-25-disputes.sql:3723`). The immediate status guard also prevents leaving disputed while another dispute remains open (`sql/v5.4.2-25-disputes.sql:3698`). Neither chooses replaced for an adjustment or active for an upheld dispute.

   **Fix:** separate the core's intended status from the database condition: close both disputes, then have the core mark the original reading replaced in (a), active in (b); commit refuses if it is still disputed. Include the negative case where only one dispute closes and an attempted release is refused. That distinguishes the two-dispute behavior the scenario is meant to test.

7. **Should-fix — SCN-0173, `scenarios/disputes.md:103`: identify findings by law class if “each finding” is an exact expectation.**

   All four named categories are real comparator findings. However, comparison runs over **both** Gulf Plains law classes, not just the protected class. The unprotected row also admits any subject (`law/dispute/dispute_rules.yaml:42`, especially its subjects term), and the comparator checks admitted subjects even when that row grants no protection (`sql/v5.4.2-25-disputes.sql:1856`, `:1912`). There are therefore **five findings** for the stated policy: protected-class blocks, duties, stages and subjects, plus unprotected-class subjects. The stage loop stops at its first mismatch, so it does not separately emit a second-stage finding (`sql/v5.4.2-25-disputes.sql:1887`).

   **Fix:** spell out these five findings, or explicitly say the text groups findings into four categories and subjects fails for both classes. No start, end or must-pay finding is missing: any-time, resolution-only and undisputed-charges rank as claimed (`sql/v5.4.2-25-disputes.sql:1927`, `:1952`, `:1977`). The CPS-derived example is invented; its executive decision within 30 days is not the cited YAML's actual 30-day filing window and 90-day decision window (`law/dispute/examples/dispute_tariff.cps.yaml:1`, `:11`). Label that timing as a deliberate modification if retained.

8. **Should-fix — SCN-0179, `scenarios/disputes.md:204`, `:213`: explicitly assign unknown-dispute evaluation to the core.**

   -25 rejects a determination without the applicable law row (`sql/v5.4.2-25-disputes.sql:2943`). But -26 does not itself look for that failed determination and discover an unevaluable dispute. It checks a collections decision supplied by the core, including its outcome and condition lists (`sql/v5.4.2-26-collections-decisions.sql:365`, `:641`), and refuses acts whose decision is not eligible (`:512`). The -25 shelter reader can return an open dispute with a null determination and no shelter; the core must interpret that absence as unknown rather than unprotected (`sql/v5.4.2-25-disputes.sql:3388`, `:3407`).

   **Fix:** add a Core assertion: the open dispute without a determination produces an unevaluable collections decision naming the dispute condition. Then assert separately that -26 rejects the late-fee/order/execution attempts citing that decision. Supply a Fremont class/profile fixture if testing specifically the missing-law guard, since an absent class is rejected earlier (`sql/v5.4.2-25-disputes.sql:2930`). Keep the pre-go-live proposal labeled unruled, as it is now.

9. **Should-fix — SCN-0176, `scenarios/disputes.md:156`–`:158`: branch payments and later bills are insufficiently specified for exact balances.**

   Branch (a) first leaves the $60.40 unpaid, then conditionally pays $66.44 on Feb 8. The closing bullet subsequently treats that optional payment as a fact of all of (a). Branch (b) says “unpaid through March” but does not say February's own charges are paid; nor does it state whether the permitted February cutoff actually happened and added the tariff's $20 fee. With Pecan Flat's full-amount monthly penalty base, those facts affect March's penalty (`scenarios/cast.md:24`–`:25`).

   **Fix:** make (a) explicitly the Feb 8 payment branch; make (b) explicitly no payment on the disputed carry or its penalties, all later regular charges paid, and no cutoff/service charge actually imposed. Then $6.04 on each run, $12.08 reversed in (b), and $66.44 owed back in (a) are reproducible, subject to fixing finding 3.

10. **Should-fix — SCN-0170(b), `scenarios/disputes.md:59`, and family coverage: add a concrete partial outcome and revised amount.**

    “Finds the meter misread” does not establish the correction quantity, the amount upheld, or whether the whole $112.50 is removed. The full penalty reversal thus lacks the money facts needed for a test. All other worked adjustments remove the whole contested excess. The family also promises revised dispute amounts in its common section (`scenarios/disputes.md:8`) without working a revision; the core is required to write a new determination when the answer changes (`application/APPLICATION-CONTRACTS.md:477`).

    **Fix:** supply the correction quantity and work the split between the customer-favorable and upheld amounts, including which penalties are reversed/reassessed and which due-date question remains open. Add a before/after disputed-amount revision with exact must-pay/protected totals and an unchanged earlier record. This can use GP-14 or PF-11; no new cast is necessary. Leave an unresolved legal due-date choice labeled open rather than inventing an expected result.

11. **Should-fix — SCN-0169/0174–0176, `scenarios/disputes.md:39`, `:124`, `:156`: add a payment-allocation assertion for a still-open disputed bill.**

    The family says payments on disputed bills are already covered by `cash.md` (`scenarios/disputes.md:3`), but that file does not supply a worked dispute-protection allocation case. Its opening paragraph instead points to `unmatched-cash-and-pledges.md`, which also does not work one. The scenarios here say later bills are paid without specifying a direction or the allocation that preserves the older disputed balance. Once protection expires, an older unpaid amount can again compete with newer charges under the cash rules (`scenarios/cash.md:17`–`:19`; customer direction at `:232`).

   **Fix:** use PF-11 to state exactly which bill each payment is directed to and what remains on the older bill, both before and after expiry. Include a payment larger than the undisputed rest, or a refund requested after a successful paid dispute. This closes a money-placement gap without asking Kyle to settle routine record layout. Also correct the introductory claim that the case already exists elsewhere.

12. **Nit — common section/SCN-0169, `scenarios/disputes.md:10`: the payment-date cross-reference is SCN-0098, not SCN-0091.**

    Gulf Plains' received-day example is `scenarios/cash.md:367`–`:376` (SCN-0098). SCN-0091 concerns customer payment directions (`scenarios/cash.md:229`). The underlying received-day fact agrees; only the reference is wrong. The brief repeats the same mistaken reference.

    **Fix:** cite SCN-0098. A payment receipt convention is not by itself statutory proof of when a mailed dispute is legally notified; preserve that distinction in SCN-0169's Open.

13. **Nit — SCN-0169/0173, `scenarios/disputes.md:21`, `:96`: replace implementation identifiers in the prose.**

    The rule-row identifier `tx_gas_iou_coop_protected` and comparator function name `dispute_tariff_compare` make reviewers decode implementation names. The strict prohibition is on table/column names, and I did not find a literal table/column name used as scenario prose; these identifiers nevertheless miss the plain-language intent of `scenarios/README.md:29`.

    **Fix:** use “Texas rule for protected gas customers” and “comparison of the utility's policy with applicable law.” File citations can remain as source references.

## Arithmetic and calendar audit

The calculation checks used decimal arithmetic and half-up cent rounding per line. The supplied examples do not expose a new four-decimal rounding edge beyond the existing Bluebonnet reference correction. Apart from findings 1 and 3, the dollar figures recompute correctly:

| Case | Recomputed result |
|---|---|
| GP-14 original | $15.00 + $123.00 + $102.00 = $240.00 |
| GP-14 average / (a) | 15.0 × $7.50 = $112.50; must-pay $127.50; protected $112.50 |
| GP-14 (b), corrected to AC-59 | $140.00 + $100.00 = $240.00 must-pay; $0.00 protected |
| GP-14 (c) | $15.00 + $57.40 + $47.60 = $120.00; $0.00 protected |
| GP-14 unpaid rest penalty | $127.50 × 5% = 6.3750 → $6.38 |
| GP-15 | $15.00 + $656.00 + $544.00 = $1,215.00; 5% = $60.75 |
| SCN-0170 proposed penalty | $112.50 × 5% = 5.6250 → $5.63 |
| GP-17 | $120.00 bill; average usage $45.00; must-pay $60.00; protected $60.00 |
| GP-16 | $210.00 original; average usage $97.50; must-pay $112.50; protected $97.50; correction $135.00 |
| SCN-0173 corrected policy | $15.00 must-pay; $225.00 protected |
| PF-11 | $151.00 original; $60.40 disputed; $90.60 undisputed/corrected; December $190.20 |
| PF-12 | $105.70 original; full penalty $10.57; $40.00 disputed leaves $65.70; penalty $6.57 |
| PF-11 carry | $60.40 × 10% = $6.04; twice $12.08; $60.40 + $6.04 = $66.44 |
| BB-29 original | $65.18 gas + $0.65 tax = $65.83; $6.52 penalty + $0.07 tax |
| BB-29 correction | $12.80 + $13.32 + $24.08 + $1.89 = $52.09; + $0.52 tax = $52.61; $5.21 penalty + $0.05 tax |

The BB-29 correction preserves line rounding: commodity 4.5 × $5.35 = 24.0750 → $24.08 before computing tax. It agrees with SCN-0002 and SCN-0033(a) (`scenarios/cancel-rebill.md:35`, `:277`). Pecan Flat's $20 minimum does not affect any worked bill. Its residential tax treatment and November/December gas-cost figures agree with `scenarios/cast.md:19`, `:34`, `:133`; Gulf Plains agrees with `:135`–`:137`.

All **82 explicitly written weekdays** match their stated calendar dates. That does not make every deadline correct: July 4 is indeed Sunday, but is the wrong day count in SCN-0171.

| Bill issued | Inclusive day 60 | Scenario result |
|---|---|---|
| Feb 5, 2027 | Mon Apr 5 | Correct, SCN-0169/0170 |
| May 5, 2027 | Sat Jul 3 | Fix SCN-0171 |
| Mar 5, 2027 | Mon May 3 | Correct, SCN-0172 |
| Nov 20, 2026 | Mon Jan 18, 2027 | Correct, SCN-0174–0176 |
| Feb 20, 2027 | Tue Apr 20 | Correct, SCN-0177 |

## Rulings, law and the open questions

- **Common regimes and the default:** the cited November 7 and November 22 entries were read individually (`application/DECISION-LOG.md:81`–`:110`), not by reading the whole log. They support city-policy precedence, disputed-amount-only protection, all customer classes for the default, the three blocked acts, and the unresolved-day-60 carry. The earlier conflicting money-stream ruling is expressly superseded. The first bill strictly after day 60 and original aging are explicitly the stream's readings in the November 22 entry (`:91`), not new verbatim Ryan rulings. SCN-0176 correctly labels the aging interpretation; the common section would be clearer if it similarly labeled the first-after-day-60 interpretation.
- **SCN-0174's Ryan Open is legitimate and substantially fair.** The cited ruling addresses expiry while unresolved, not an upheld decision or withdrawal before expiry. Option A works a January 2 penalty of $6.04 using Pecan Flat's monthly schedule, rather than inventing a new December run; option B works a February 2 penalty of $6.04 after a new February 1 due date. Both retain no December penalty. For an easier decision, explicitly add the cutoff dates: A can reach the January 10 cutoff; under B's new due-date reading, it should not rest on this amount before the February due date, with the ordinary February 10 cutoff thereafter. A preference for B is marked as a proposal, not a ruling. This is a real money/timing choice for Ryan, not bookkeeping to settle silently.
- **SCN-0169's mailed notice Open is a permissible legal question.** The invented office-receipt rule already supplies the provisional test behavior, but whether a postmark legally suffices under the statute is not resolved merely by how Gulf Plains counts payments. State that distinction rather than asking Kyle to re-decide the invented setting. SCN-0171's predecessor-house and one-year-history questions likewise remain readings of law; SCN-0161's utility estimate setting does not conclusively settle the statutory dispute average.
- **SCN-0170's due-date Open remains a legal question.** Ryan's silent-city ruling does not automatically decide a regulated utility's statutory debt timing. The two $5.63 calculations are sound alternatives. Specify that the Commission forwarded the complaint and Gulf Plains received it March 15 if March 16 is to be tested as the mandatory next-working-day response. March 30 is 15 days after March 15.
- **SCN-0170 correctly identifies the seeded deadline error.** `law/dispute/dispute_rules.yaml:36` assigns a 15-day decision window to the regulator. The supplied statute instead assigns the utility an initial response by the next working day and a final response within 15 days, subject to an extension (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:115`). This is an existing source/model defect already disclosed by the scenario, not an additional undisclosed scenario finding.
- **Statutory reach and payment/disconnection prerequisites:** the supplied law's opening limits these standards to residential/small-commercial customers and qualifies incorporated-area application (`tac7-45.txt:2`). Gulf Plains' unincorporated examples fit. The minimum 15-day payment period and delinquency language are at `:248`; five working days after delinquency and at least five working days' proper termination notice are separate conditions at `:258`. SCN-0169(d) does not contradict these, but a concrete earliest-cutoff test should provide the notice-delivery date and holiday calendar. Telephone complaints are explicitly covered at `:107`; investigation and complaint-route duties at `:485` are not conditioned on obtaining monetary protection. The family correctly retains investigation when protection is zero or the complaint is late. The online [§7.45 text](https://www.law.cornell.edu/regulations/texas/16-Tex-Admin-Code-SS-7-45) was also checked; the repository copy remains the review's line-addressable source.
- **SCN-0178:** the Brenham model and November 7/22 rulings support the whole bill still being payable, no late-fee exemption, and disconnection/credit protection through resolution. Written request is a tariff requirement; treating email/portal text as writing is expressly an author reading. The channel-term and credit-reporting implementation gaps are correctly disclosed. “Built” should be understood as the schema's ability to store the policy and enforce its citation: the example YAML is not evidence that a Bluebonnet tenant policy was actually seeded in `tu.sql`.
- **SCN-0179:** design L1 supports unknown law refusing determination (`application/wave3-build-2026-10-18/v5.4.2-25-design.md:12`). Ryan's November 25 go-live rule concerns utility settings needed by cutoff checks (`application/DECISION-LOG.md:39`); extending that to platform state-law loading is properly labeled a proposal, not a settled Ryan rule.
- **Standing rules and refunds:** Kyle's original November 3/5 answers were checked in GBM (`application/kyle-decisions-2026-11-03-scenario-batch-1.md:9`, `:21`–`:24`; `application/kyle-decisions-2026-11-05-scenario-batch-2.md:13`–`:18`). They support tariff precedence, correction/aging and gross-rate penalty arithmetic. I found no “Settled by rule” statement that secretly settles a new allocation-of-money question. The successful paid-dispute case should go one step beyond “owed to the customer” to exercise a requested refund; a missing policy or unresolved unrelated dispute must not become a reason to hold it back.

## Built-behavior audit and remaining coverage

| Claim | Evidence and conclusion |
|---|---|
| Bill/reading identity written once; bill not received before its date | `sql/v5.4.2-25-disputes.sql:2451`, `:2495`, `:2560`; matches SCN-0172. The original reading-only dispute cannot acquire a bill later. |
| Reading-only dispute under an issue-anchored rule initially not protected | `:3112` uses the dispute's own bill date, so no bill means no usable issue anchor; AC-56 `application/APPLICATION-CONTRACTS.md:479`. Merely issuing a bill that uses the reading does not change the immutable original dispute. The second bill-naming dispute in SCN-0172 supplies the needed record. |
| Issuing on a disputed reading is not prohibited by the dispute-status guard | `:3680`–`:3710` guards entry/exit of disputed status; it does not impose a billing hold. The normal billing validation remains separate (`:3527` onward). The scenario correctly describes issuing as the stream/core's behavior. |
| Closing events and the reading's release | `:2560`, `:3723`; closure is event-driven and release is checked at commit. See finding 6 for the narrower guarantee. |
| Amount revisions, events and append-only records | The amount/determination/event structures and guards occupy `:2092`–`:3377`; append-only triggers are enumerated at `:4024`–`:4030`. The common description is supported, but worked revision coverage is missing. |
| Determination uses received-date law/tariff/default | `:2943`–`:3020`; correct for SCN-0177. A later determination cannot casually switch an old dispute to the new ordinance. |
| No terms before Nov 22 at a silent Texas city | `law/dispute/dispute_platform_defaults.yaml:13`, `:31`; the underlying Texas municipal delegation still exists. `sql/v5.4.2-25-disputes.sql:3010` and `:3038` enforce no-terms shape. Correct; this differs from Fremont's missing law. |
| A regulated policy is compared on entry; later law combines per dispute | `:1833`–`:2030`, `:2768`, `:3022`; correct subject to finding 7's exact findings. No comparison with the platform default is required for a city's own rule. |
| Protection expires automatically | `:3380`–`:3407`; expiry is after the last sheltered date, while resolution/withdrawal removes protection from its event date. Common section and same-day resolution examples agree. |
| Late fees and disconnection gates | -26 remains explicitly in review. Its gate checks an eligible collections decision, not dispute arithmetic or legal interpretation itself (`sql/v5.4.2-26-collections-decisions.sql:512`, `:564`). Core computes protected amounts, schedules penalties and carries due dates; the database checks recorded decisions. |

The new cast rows otherwise agree with the scenarios. Two years of migrated Gulf Plains usage make the 2025 history usable without pretending those bills were issued on Tally. GP-11's predecessor-house analogy is accurately distinguished from the customer's own history. Pecan Flat's ordinance is expressly confined to SCN-0177. BB-29 and PL-04 do not conflict with another customer history found in the reviewed cast/context.

After the findings are fixed, the most valuable additional boundaries are: a small-commercial Gulf Plains customer and a large-commercial silent-city customer (the two class reach rules differ); two overlapping bill disputes whose protected amounts must not simply be double-counted; only one of two reading disputes closing; an amount/determination revision with an as-of read of the old answer; and a decision/withdrawal exactly on day 60. These can reuse existing cast customers with explicit scenario-local facts. They should assert the core's monetary result as well as database acceptance: -25 intentionally does not prove the evaluation correct.
