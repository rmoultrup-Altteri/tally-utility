# Opus review, round 47: Kyle's rulings of 2026-12-02 folded into the scenarios (commit af00fa9)

Read: the diff, both GBM ruling files, the scenarios named in the brief and those they lean on, `sql/tu.sql` (last definitions, by grep), `sql/v5.4.2-37-cutoffs.sql`, `law/dispute`, `law/disconnect`, AC-46 and AC-59. No database run. Line numbers are the working tree's. No other report in this folder was read.

**Verdict: NOT READY.** One blocking finding; the should-fix findings are mostly old answers left in lines the commit did not touch. The rulings themselves are folded accurately and every new figure recomputes.

## Blocking

**B1. SCN-0142 (c) and (d) still hold the fourth month's bill and start the escalation a month late, against batch 7 question 7.**
- `gas-cost-zones-and-reads.md:299`: "A fourth estimate raises the exception again. The supervisor dispatches a field order, **and the bill waits for its result**." Kyle rejected holding the bill ("breaches monthly billing"), and `:419` (SCN-0148) now says "the bill is never held". Both scenarios are Gulf Plains with the same cap, so a test of each cannot pass together.
- `:298` (c) resolves the third estimate by an override alone, with an appointment noted. Kyle: "the supervisor resolving the third estimate's exception issues the escalation field order".
- SCN-0148 has the same clash inside itself: the Given (`:412`) says each estimate past the cap was approved by an override; the ruling line (`:419`) says that "here" June's supervisor issues the field order on Jun 1; `:414` (b) has only an October field order.
- Fix: in SCN-0142, (c) issues the field order and the estimate is approved; (d) issues the July bill estimated, marked. State June's order in SCN-0148's Given, with the failed attempts before Oct 1.

## Should-fix

**S1. SCN-0120's title, (c) and rule still tie the protection to the receipt being aged (batch 6 question 2).** `unmatched-cash-and-pledges.md:103`: "Held money **past the service level** bars disconnecting…". `:118` (c): with no service level set, "**no** Pecan Flat customer is cut off". That followed from "aged" being unknowable. Under Kyle's rule the hold runs from the day the money arrives, whatever the service level, so the bar can be evaluated: the listed candidate is held off, others are not, and only the aged list refuses to run. As written, (c) expects every cut-off blocked. Mark that as today's built behaviour and state the new expected result. `:121` leans on (c) as a safety net. (d) is also missing from the When (`:112`).

**S2. The billing month is still the month of issue in four places (batch 7 question 4).**
- `bills.md:183`: "a hold that crosses a month end (the billing month is the month of issue, so the gas cost figure changes, `cast.md` §6)". This is exactly the case Kyle reversed.
- `cast.md:63`: "The figure locked at the end of a month applies to bills **issued** in the next month".
- `gas-cost-zones-and-reads.md:363` (SCN-0146 rule): "every bill issued in a billing month uses that month's one figure"; `:382`: "January's figure … the bill is issued in January (SCN-0130)".
- The figures in SCN-0146 do not change; the reasons do.

**S3. Lines that still call a ruled question open.**
- `cash.md:11` (common to the whole file): "whether one posts is SCN-0084's Open". Ruled: it posts on the day the return is recorded.
- `cash.md:347`: "its base is SCN-0033's Open". Ruled (batch 4 question 5).
- `gas-cost-zones-and-reads.md:85` (SCN-0132): "SCN-0089, whose Open asks what happens to the excess". Ruled (batch 4 question 1). `:67` still calls (b) and (c) "this stream's reading", while `:87` says ruled as written.
- `gas-cost-zones-and-reads.md:493` (SCN-0153): "how the correction reaches the customer is unruled (SCN-0138's Open)". Ruled (batch 7 question 2).
- `gas-cost-zones-and-reads.md:289` (SCN-0142 rule): "which reasons fall on which side is an engineering proposal, not Kyle's ruling"; `:660` (SCN-0161): "under the engineering proposal". Ruled (batch 7 question 5). At `:660` the two conditions, documented and card sent, should be stated or left to SCN-0142.
- `account-lifecycle.md:525`: "who pays for gas used there then is SCN-0167's question". Ruled: no customer, recorded and reported.
- `periods-and-aging.md:196`: "`tax.md` SCN-0108's open question … revisit this figure when Kyle answers batch 5's question on it". He has; the promised revisit was not done. Bluebonnet must state a method for the Jan 1 district tax, or the $65.83 must be justified.

**S4. Kyle's holiday due-date points have no home.**
- His flag 1 on SCN-0174 (d) has two halves. The Sunday cut-off was fixed (Mon Jan 11). The other half was dropped without a word: December's bill is due Fri Jan 1, New Year's Day, and "standard practice moves a holiday due date to the next business day". `disputes.md:131, 136` keep Jan 1 and post the penalty on Sat Jan 2; `cast.md:26` says a holiday due date "does not move (**invented**)".
- The same date drives the $4.27 on Jan 2 in SCN-0183 (`account-lifecycle.md:88-89`) and Jan 2 in SCN-0180.
- Batch 3 question 2's "fixture gap" (Gulf Plains' due-date-on-holiday rule; Memorial Day, May 25, 2026, in SCN-0027) is also nowhere. `cast.md:90` speaks of weekends only.
- An invented setting may stand, but say that Kyle questioned it, and ask or decide. It moves the day a penalty posts.

**S5. SCN-0228: "the deposit makes the check good" is a money point settled by this stream.** `account-lifecycle.md:492, 495` and the decision log ("Settled by rule in folding") decide that a deposit applied by the 10th makes the returned check good, so the $20.00 is not charged. Kyle said only "not made good by the 10th". It decides whether a customer owes $20.00, so it is not bookkeeping. It is labelled this stream's reading in the scenario, but the log files it under settled by rule. Mark it provisional (customer-protective) and add it to the open questions for Kyle.

**S6. The written-off balance (SCN-0188 (g), `account-lifecycle.md:181`) drops a condition of Kyle's.** "The next occupant of its old house **never** owes it." Kyle's rule has an exception: an identity change made to evade payment (§7.45(3)(C)(vi)), an operator's call. Also missing: matching is on customer identity only; for an investor-owned utility on the federal accounts, recovery is a credit to Account 144. The last sentence (a reopened account's line names "its earlier spell") is this stream's adaptation of "transfers to the new account" and is not labelled. Nothing says what is built.

**S7. SCN-0039's "Built otherwise" is wrong about the database.** `backbilling.md:299`: "the hold closes only when the bills are loaded". In `sql/tu.sql:25516-25656` a hold closes as `completed` or `unrecoverable`; nothing checks that bills were loaded, and the table comment says whether a closure is allowed is the core's. The database would even accept `unrecoverable` with a closure reference. The restriction is in the core's rules, `application/a2-rules-for-the-core.md` §10.2, which already allows "or the billed units entered". What is missing is a supervisor's estimate and its basis. Correct the line and item (6) of the board note to rates.

**S8. SCN-0124 does not say that -37 differs from the ruling, and its status is out of date.** `unmatched-cash-and-pledges.md:202`: the law row is "not written yet, so the protection below is the stream's reading of the rule, to be confirmed". The ruling now confirms it, and -37 has the row. That row protects for `billing_period`, the only value the schema admits (`sql/v5.4.2-37-cutoffs.sql:972-979`, `law/disconnect/disconnect_rules.yaml:45`). So "the later of the period and the pay-by date" (Mon Oct 26) cannot be expressed: by the row, protection ends Sep 30. The board says only "**check -37**"; state the answer there and add "Built otherwise" to the scenario. `:225` "not yet built" should name -37's `received_on` (in review).

**S9. The senior's late proof of age is reopened in the roadmap but still settled in its scenario.** K-31 (3) and the decision log list it as open with Kyle. `deposits.md:107` (SCN-0011) still reads "Settled by rule … no time limit", with no pointer. SCN-0033 got such a pointer for notices (`cancel-rebill.md:346`). Add one, and add SCN-0011 to K-31's "needed by".

**S10. K-14 is marked answered, but its figures check was not.** K-14 includes batch 2's figures and the new figures of SCN-0033, 0069, 0070 and 0078. Kyle's batch 3 section has no figures ruling. Only SCN-0033 (b) was checked, under batch 4. Say what is unanswered in K-14, or carry it to K-31. Conversely, SCN-0033's status (`cancel-rebill.md:263`) still says its figures "are not yet checked by Kyle", though (b)'s split, payment rows and aging were. `date-tracking-and-immutability.md:13` (SCN-0069) says "not yet sent to Kyle"; it was sent 2026-11-26.

## Nits

- **N1.** `gas-cost-zones-and-reads.md:270, 280-281` (SCN-0141) still say "a billed estimate stays as billed" and "never deleted or replaced", with catch-up as the default. (b′) now offers a void and rebill while the bill is unpaid. Limit those lines to an estimate that was too low or already paid.
- **N2.** `gas-cost-zones-and-reads.md:591` (SCN-0158 status): the six-month check "would decide whether a customer's reading counts". Ruled: it does not.
- **N3.** `account-lifecycle.md:17` points to "0167 (b)" as a corrected final bill. (b) now stands; the corrected one is (b″).
- **N4.** `disputes.md:47` (SCN-0169 (g)): "Both dates are stored." The built dispute has one date, `received_on` (`sql/tu.sql:53937`). The board says so; the scenario's "Not built" does not. (g) is not in the When, and neither are SCN-0171 (b), (c) or SCN-0124 (e) – (g).
- **N5.** `cash.md:331` (SCN-0095 (f)): charging the fee when the customer's bank had sent a corrected number and the utility had not yet had time to act follows from R04, but the case is this stream's application, not Kyle's words. Label it.
- **N6.** `gas-cost-zones-and-reads.md:222` (SCN-0138): the $798.41 "ages from Jan 4", while SCN-0033 ages the hidden extra from the next bill. Not from this commit, but batch 3 question 2 now makes it one rule.
- **N7.** The $200 installment threshold (`:227`) is a Bluebonnet setting and is not in `cast.md`.

## 1. Where each ruling went

| Ruling | Home | Result |
|---|---|---|
| WO-1 | SCN-0188 (g); `bills.md:166` | S6 |
| B9-1, B9-2, B9-3 | SCN-0169 | ok (N4) |
| B9-4 | SCN-0170, 0172 (b), 0180 (e), 0237 (c2) | ok, the separate-notice variant included |
| B9-5, B9-6 | SCN-0171 (b), (c) | ok |
| B9-7 | SCN-0175 (a), common section, SCN-0033 | ok |
| B9-8 | SCN-0165 | ok |
| B9-9 | SCN-0167, 0185, 0186 | ok (S3, N3) |
| B9-10 | common section, SCN-0174, 0176, 0177, 0220, 0033 | ok |
| Batch 9 flags 1 – 4 | SCN-0174 (d), 0167, K-31 | flag 1 half dropped (S4) |
| R-B3-2 | SCN-0027, 0028, 0069, 0033, 0132 | ok; fixture gap dropped (S4) |
| R-B3-3 | SCN-0039 | S7 |
| R-B4-1 | SCN-0082 (c), 0089, 0180 (b1) | ok (S3) |
| R-B4-2 | SCN-0093 | ok |
| R-B4-3, R-B4-4 | SCN-0084, 0095, 0122, 0045, 0215, 0225, 0228 | ok (S3, S5, N5) |
| R-B4-5, R-B4-6 | SCN-0033 | ok (S3) |
| R-B4-7 | SCN-0099 | ok |
| R-B5-1 to R-B5-5 | SCN-0107, 0108, 0109, 0114, 0111 | ok (S3) |
| R-B6-1 | SCN-0124, 0126 | S8 |
| R-B6-2 | SCN-0120 | S1 |
| R-B6-3, 4, 5, 6 | SCN-0125 (d); 0124 (g); 0120, 0183, 0231; 0127 | ok |
| R-B7-1, R-B7-2, R-B7-3 | SCN-0132, 0138, 0141 | ok (S3, N1, N6) |
| R-B7-4 | SCN-0130 | S2 |
| R-B7-5, R-B7-6 | SCN-0142, 0148, 0158 | S3, N2 |
| R-B7-7 | SCN-0148 | B1 |
| R-B8-1, R-B8-2 | SCN-0155, 0168, 0162 | ok |
| Figures rulings | status lines | S10 |

No ruling is wholly without a home. The homeless parts are the holiday due-date points (S4) and the evasion exception (S6).

## 3. Figures and dates

All new or changed figures recomputed; no error found. Covered: SCN-0033 ($0.81), 0084 ($115.05, $135.05), 0093 ($5.40), 0108 ($65.54, $65.99, $65.18), 0109, 0114, 0122, 0124 ($17.80; Sep 16; Oct 26), 0126 (Oct 27), 0130 ($65.83), 0138 (three installments add to $798.41), 0141 (−$3.93, $57.72, $72.47), 0155 ($90.75, $8.19; (b″) $39.19, $82.56), 0167 (3.1 and 9.6 Mcf; $22.13, $3.58, $227.87), 0168 ($44.50), 0171 ($75.00, $45.00), 0176, 0215 ($93.82, $113.82), 0225 ($122.73, $129.16), 0228 ($34.13, $54.13, $102.73). Day 60 (Jan 18, Apr 20, Jul 18, 2027; May 3 in SCN-0237) and the changed weekdays are right.

## 4. Built and not-built claims

Confirmed: the default's rows end at 60 days (`tu.sql:53917-53918`; `law/dispute/dispute_platform_defaults.yaml`); AC-46 and AC-59 read the old way; an overpayment credit needs the customer's approval (`tu.sql:43913`); the held-money bar is for aged receipts (`tu.sql:50245, 56394`), and -37 does not change it, so the board's "check -37" can be answered; a lapse dated Oct 26 is admitted (`tu.sql:50355, 51147`). Wrong or incomplete: S7, S8.

## 5. Points this stream settled

The lapse dated Oct 27 follows the earlier next-business-day rule and is bookkeeping. The deposit making a check good is money (S5).
