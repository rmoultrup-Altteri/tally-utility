# Review, round 51 (Opus): Kyle's nine answers on cut-offs and pledges

Read at HEAD. No database was run; claims about v5.4.2-37 and `tu.sql` are from reading the code. Other reviewers' reports in this folder were not opened.

## Blocking

None.

## Should-fix

**S1. "Or other hold" is stated as Kyle's rule, then not applied to a freeze, and not said to be a reading.**
Kyle, pledges answer 2: "If that date passed while a pledge **or other hold** was protecting the customer, send a new one." `collections.md:13` repeats it ("a pledge or another hold protected the customer is spent too").
- `collections.md:75` (SCN-0233 (b)) and `:77` (SCN-0233 (c)) cut GP-35 off on Feb 4, Feb 8 or Feb 16 on the notice that named Feb 3, after that day passed under a freeze block. In (c), Feb 4 is an emergency under the rule itself. If a freeze is a "hold", every one of those dates is wrong and a new notice is needed.
- There is an argument that it is not one: `unmatched-cash-and-pledges.md:120` lists "any hold" as held money, a pledge, an agency's review and a dispute. But no scenario makes that argument, and nothing labels the outcome as this stream's reading.
- The dispute, held money and agency-review holds are also dropped downstream. Finding 6 (`collections.md:210`) leaves to the core only "a notice whose day passed while a **pledge** protected the customer". The patch does the same: R2p covers only plans and medical holds (`sql/v5.4.2-37-cutoffs.sql`, the R2p block near 3761-3777), and its header names only the pledge (68-69).
- Fix: say which protections are holds, label the freeze outcome as a reading, and widen finding 6 to every hold. Whether a freeze is one decides if a household is cut off without fresh notice, so I would ask Kyle; the protective provisional answer is a new notice at least in (c).

**S2. SCN-0217 (c) does not say that its outcome cannot be recorded today.**
`account-lifecycle.md:313` has $161.55 "held again" after the $88.45 was refunded and recorded as paid on Jun 14. As built, a deposit with a `refunded` event takes no further events: "post a new deposit if one is required again" (`tu.sql:36342`). There is also no event type that undoes an application (the event function, `tu.sql:36305` on). The status line lists the application and refund as built and says nothing of this; its "Not built" names only who holds the premise. SCN-0228 (b) marks its like gap "**Today** this cannot be recorded". The gap is in finding 3 and on the board, but not in the scenario. Posting a new deposit would also lose the age from Sep 15, 2026 that the scenario keeps.

**S3. A reason is given in Kyle's name that Kyle did not give.**
`application/DECISION-LOG.md:16`: "*Why (Kyle's, and ours):* the notice now reaches the customer while the medical window is open", as the reason the notice may run beside the five days. Kyle's answer 2 gives no reason for the overlap. Their remark on timing ("a mailed notice leaves little time to get a doctor's letter") is the reason for accepting medical requests until the gas is off, and it points the other way: the window is still too short. The reason should be marked ours.

**S4. SCN-0233 (b)'s utility that "had chosen the high would cut off that day" would be refused by the patch as the forecasts are set up.**
`collections.md:75`, with the 48-hour forecasts of `:14` and `:68`. For a utility reading the high, the patch requires the cited forecast to run exactly the rule's 24 hours, because a longer high can hide a cold first day (`sql/v5.4.2-37-cutoffs.sql:3897` and the comment above it). A 48-hour forecast is refused [R5c]. The same limit bears on reading the law's high from a 48-hour forecast: it is safe here only because the common section invents "the same low and high throughout". Say that a utility on the high needs a 24-hour forecast, or give the cast one.

**S5. Findings 10 and 14 still speak from the old version.**
- `collections.md:214` (finding 10) cites "SCN-0233's Feb 3 naming Feb 9". That example was in the old SCN-0233 and is gone.
- `collections.md:218` (finding 14) says a notice sent on a mistaken break "stays good for its 30 days", then "Once a notice sent before a plan serves no act after it, finding 6 (iii)". Finding 6 has no (iii) now, and the point is settled: SCN-0236 (d) says the new plan cancels the notice, and the eighth round refuses it. This is the "old notice serving after a plan" that check 2 asks about, left as a future condition.

**S6. Two inferences are not labelled as this stream's.**
- `collections.md:98`: a check for the bill's $57.05 alone "would have been enough". Kyle said only "if the check covers what was needed to stop the cut-off". The inference is sound (it rests on Bluebonnet's own invented rule, and matches SCN-0231 (e)), but it follows "(Kyle 12-30)" with no label.
- `collections.md:80`: a medical request after the shut-off changes nothing and the case is an ordinary reconnection. It follows from "until the gas is actually cut off", but Kyle was not asked about a request after it. The only citation there is for the agreement standing in for payment.

## Nits

- **N1.** `collections.md:75`: "The two rows it cites show which rule blocked it." Both rows are cited in (b) and in (c) alike, and the patch checks citations only on eligible decisions (trigger at `:3940`). Which rule blocked it is found by comparing the stored forecast with each row. Board note item (4) (`HANDOFF.md:108`) asks that a margin block not cite 7.460, and is then marked met by the eighth round; the scenario has it cite both.
- **N2.** Neither SCN-0234 (e2) nor SCN-0217 (c) says what happens when the late check bounces at a customer whose deposit was held again. Kyle's "start over with a new notice" covers the notice only.
- **N3.** A medical request received before the shut-off and keyed after it is not worked. By Kyle's answer 7 it would follow the day received; SCN-0233 (e) and (e2) stop on either side of it.
- **N4.** `account-lifecycle.md:314`: "Had BB-53 stayed" now sits below (c), where BB-53 does stay. Add "and the cut-off stood".
- **N5.** `account-lifecycle.md:313` puts "counts against the customer nowhere" in quotation marks as the thing being read. The words are ours (SCN-0234, and the question Kyle answered "Yes to all of it"), not Kyle's.
- **N6.** `disputes.md:41`: "After the five working days and the notice" can be read as one after the other. "Once both have run" would match answer 2.
- **N7.** K-29 in `decisions.json` leaves out of its answer summary: a returned notice, medical requests until the gas is off, the second forecast check, and starting over after a bounce. The scenarios hold all four.
- **N8.** `DECISION-LOG.md:25` still reads "Open with Ryan", corrected on the next line.
- **N9.** `cast.md:179` describes Gulf Plains as the Texas row's list "with" a plan and a medical hold stopping the notice. The eighth round's Texas row now has both itself.

## Check 1: where each answer lives

| Answer | Home | Complete? |
|---|---|---|
| 1, the count | SCN-0233, `cast.md` §7 | yes, including why Jan 26 is not day one |
| 2, the notice beside it; later medical requests | SCN-0233, (e); `cast.md` §7 | yes; reason misattributed in the log (S3) |
| 3, a plan or hold stops and cancels the notice | common section, SCN-0233 (d), 0236 (e) | yes |
| 4, the forecast | common section, SCN-0233 (b), (b2), (c) | yes |
| 5, the full 20 days | SCN-0233 (d) | yes |
| 6, mailing and returns | common section, SCN-0233 (f), (f2) | yes |
| 7, paid before, recorded after | SCN-0234 (e), (e2), (f), 0238 (a), 0217 (c) | yes; N2 |
| Pledge 1 | SCN-0124 (e) | yes |
| Pledge 2 | SCN-0125 (d), common section | "or other hold" only partly (S1) |

## Check 2: old answers

A search of the scenario files for the listed old answers found none still asserted as the rule, apart from S5's leftovers. The general "Feb 3 naming Feb 10" at `collections.md:12` is a counting example, not the old order of notice and wait.

## Check 3: recomputed

By script, counting the mailing day and not the named day; Presidents' Day closed. All agree.
- First cut-off day: due Jan 25, Feb 3; due Feb 25, Mar 8; due Mar 25, Apr 5; due Jun 25, Jul 5. For a Friday due date, counting six from the due date adds a day, as stated.
- Notices: Jan 26 alone allows Feb 2, so Feb 3 by the first count; Jan 27, Feb 3; Jan 28, Feb 4; Feb 2, Feb 9; Feb 23, Mar 2; Mar 8, Mar 15; Mar 30, Apr 6; Apr 5, Apr 12; Apr 12, Apr 19; Jun 28, Jul 5; Sep 24, 2026, Oct 1; Oct 26, 2026, Nov 2.
- SCN-0233: $75.00, $3.75, $78.75; holds Feb 3-22 and Feb 4-23; grace Feb 11-20; notice ages 13 and 21 days.
- SCN-0234: Jul 9 a Friday, Jul 12 a Monday; Jul 20 + 10 = Fri Jul 30, barred, so Mon Aug 2.
- SCN-0236: grace Mar 20-29, break Mar 30, notice 22 days old; in (d), 30 days old on May 12.
- SCN-0217 (c): $88.40 + $73.15 = $161.55; $250.00 - $161.55 = $88.45; Jun 11 a Friday, Jun 16 a Wednesday.
- SCN-0124 (e): $47.80 - $30.00 = $17.80; Oct 25 a Sunday, so Oct 26.

## Check 4: built and (-37) claims

Confirmed by reading: a sending can be recorded as returned (`tu.sql:59753`); the Texas home row counts from delinquency for both the earliest day and the medical window, reads the high, keeps the hold on a broken plan, and has a plan and a medical hold stop a notice (`v5.4.2-37:2994`); an order or cut-off on a notice that a plan or hold outlived, or that came back, is refused (R2p, R2q); a returned agency payment restricted to one bill leaves another bill's notice standing (R2o); a notice that served a cut-off serves no other (R2m), which supports SCN-0234 (e2); a short pledge can be accepted; nothing marks a cut-off wrongful. Exceptions: S2, S4, N1.

## Check 5: the four readings

- **A plan signed after the five working days also cancels the notice:** sound, labelled, and what the eighth round does.
- **No top-up, and the deposit's age kept:** sound and labelled. The cost is the utility's: it holds $161.55 where it held $250.00.
- **A check for the bill alone is enough:** sound, unlabelled (S6).
- **A medical request after the shut-off is an ordinary reconnection:** sound, unlabelled (S6).

One point that should be Open and is not: whether a freeze is an "other hold" (S1).

## Verdict

**Not ready.** Nothing blocks and every recomputed figure and date holds, but S1 to S6 should be fixed first. All are text changes; S1 also needs a question to Kyle or a labelled provisional answer.
