# Review, round 51: Kyle's nine answers on cut-offs and pledges folded into the scenarios (Fable)

Scope as the brief: commits 43d2040 and 12570df, files read at HEAD. Source of truth: GBM `application/kyle-decisions-2026-12-30-cut-offs-and-pledges.md`. No database run, nothing edited but this file, no other reviewer's report read.

**Verdict: ready, once the four should-fix items are edited.** No blocking finding. Every figure and date I recomputed is right. The nine answers each have a home and say what Kyle said. The should-fix items are about labels (one reading presented as Kyle's ruling), one leftover date from the old answer, and one place where the scenarios' forecasts do not fit what the eighth round of the cut-off patch admits.

---

## Blocking

None.

## Should-fix

### S1. A reading of this stream is recorded as Kyle's ruling: a plan signed after the five working days also cancels the notice (SCN-0236 (e))

Kyle's third answer responds to "a payment plan or medical hold **within those five days**". SCN-0236 (e) is a plan signed on Mar 9, after the five days (Mar 1 – 5). The scenario's own note says so and labels the extension correctly (`collections.md:148`, "*This stream's reading*"), and the DECISION-LOG lists it under "This stream's readings, recorded, not asked" (`application/DECISION-LOG.md:23`). But five other places state it as answered by Kyle:

- `collections.md:134`, the status line: "**Ruled (Kyle 12-30, answers 3 and 5 and the second pledge answer):** (e)".
- `collections.md:147`: "it serves no longer (Kyle 12-30)".
- `collections.md:217`, finding 13: "it does not, Kyle 12-30".
- `collections.md:222`, finding 18 (i): "**answered 2026-12-30, no**".
- `application/roadmap/decisions.json:71`, K-30 (1): "ANSWERED 2026-12-30 with K-29, so not sent"; and `application/DECISION-LOG.md:22`, "Confirmed as provisional: … no old notice after a plan (SCN-0236 (e))", which contradicts line 23 just below it.

The question as written for K-30 (1) was never put to Kyle. The reading itself is sound (see check 5), and the eighth round builds it (R2p makes no difference between a plan inside or outside the five days, `sql/v5.4.2-37-cutoffs.sql:3761-3776`). Fix: say "this stream's reading of Kyle's answer 3" in those places, and mark K-30 (1) as settled by this stream's reading, not as answered. It is a notice-law point, so one line to Kyle to confirm would be reasonable; it does not need to be Open, since it fails toward the customer and costs the utility only a second notice.

### S2. Two readings are not labelled as this stream's

- **SCN-0233 (e2)** (`collections.md:80`): a medical request received after the gas is off is "an ordinary reconnection". Kyle said only to accept requests "until the gas is actually cut off"; what happens after is inferred. The line cites "(Kyle 12-30, SCN-0217)" for the signed agreement serving in place of payment, which is his other file of that day, so a reader takes the whole sentence as his. Label it "*this stream's reading*". The reading is sound (check 5), but it means a seriously ill customer may be asked a reconnection fee and a new deposit, so it is worth naming as ours.
- **SCN-0234 (e)** (`collections.md:98`): "A check for the bill's $57.05 would have been enough". Kyle's condition is "if the check covers what was needed to stop the cut-off"; that $57.05 is what was needed follows from Bluebonnet's invented rule that a late penalty alone grounds no cut-off (`cast.md:178`). Sound, and consistent with SCN-0231 (e), but it should read as this stream's application of Kyle's words to an invented rule, not sit inside a sentence run that ends "(Kyle 12-30)".

### S3. A leftover of the old answer: Gulf Plains' notice mailed Mar 8 in SCN-0236 (e) and SCN-0238

Under the old provisional answer the notice waited for the five working days (Mar 1 – 5), so Mon Mar 8 was the first day it could be mailed, naming Mar 15. Both scenarios still say that (`collections.md:139`, `:147`, `:172`). Under Kyle's answer and `cast.md:172` ("Gulf Plains mails it on the first working day the bill is delinquent"), the notice goes out Fri Feb 26 and may name Mon Mar 8; SCN-0235 (c) relies on exactly that practice (`collections.md:129`). So within one family Gulf Plains mails on the first delinquent working day in one scenario and ten days later in two others, with no word that it is the case's fact. The common paragraph covers only "no notice by Mar 1" (`collections.md:111`). Nothing computed from Mar 8 is wrong (Mar 8 + 5 working days = Mar 15; 22 days old on Mar 30; new notice Mar 30 names Apr 6). Fix: either say "mailed late, this case's fact; a utility may wait longer (Kyle 12-30)", or re-date. Re-dating SCN-0238 would need care: a notice of Feb 26 naming Mar 8 puts the possible cut-off before the Mar 12 signing.

### S4. The scenarios' forecasts do not fit what the eighth round admits for a rule that reads the high

The common section invents forecasts "issued at 5:00 a.m. and cover[ing] the 48 hours from 6:00 a.m." (`collections.md:14`), and says of the design that a cut-off decision needs "a forecast covering the 24 hours after the cut-off" (`collections.md:9`). Against `sql/v5.4.2-37-cutoffs.sql:3889-3907` and the forecast table (`:2826-2845`):

- A stored forecast has an issue time and a number of hours "after it was issued": there is no separate start, so "issued at 5:00, covering from 6:00" and (b2)'s "issued at 11:00 … from noon" cannot be stored as written.
- Where the utility's rule reads the **high**, the forecast's hours must equal the rule's 24 exactly (`:3897`; the comment at `:3889-3891` says why: a high over more hours can hide a cold 24). So the sentence "A utility that had chosen the high would cut off that day" (`collections.md:75`) and "one may choose the high" (`:14`) cannot be recorded with the scenarios' 48-hour forecasts: a decision of such a utility citing one is refused. For the three cast utilities, which read the low, 48 hours are admitted.
- The patch tests the forecast's reach from the day's first moment in UTC (`:3895-3896`), not from the hour of the cut-off. "Covers the 24 hours after the cut-off" (Kyle's answer 4) is therefore the core's check, not the patch's; line 9 presents it as the design's.

The invented "same low and high throughout" keeps the narrative true, but tests built from SCN-0233 (b), (b2) would store a shape the high-reading rule refuses. Fix: say in the common section that the 48-hour forecast serves a rule reading the low, that a rule reading the high needs a 24-hour forecast, and that the cut-off's hour is the core's to check; give (b2) the crew's hour (if the crew goes before noon, the later forecast does not cover the first minutes after the cut-off). **For the money stream** (outside this review's edit scope): with exactly 24 hours counted from issue, no forecast issued before the cut-off can cover the full 24 hours after it, so Kyle's answer 4 and the exact-hours test pull against each other for a utility on the high.

## Nits

- **N1.** `collections.md:214`, finding 10: "(SCN-0233's Feb 3 naming Feb 9)" refers to the old SCN-0233. The rewritten one has no Feb 3 mailing, and its (f) has a valid notice mailed Feb 2 naming Feb 9, so the example now misleads.
- **N2.** `collections.md:218`, finding 14: "finding 6 (iii)" does not exist; finding 6 has no numbered parts. It means finding 6's third closed item, or finding 18 (i).
- **N3.** `collections.md:9`: "SCN-0231 – 0234 were written against its first design" is no longer true of SCN-0233, rewritten for the eighth round.
- **N4.** The hold's days in SCN-0233 (d) and (e) (`collections.md:78`, `:79`): "Feb 3 – 22" and "Feb 4 – 23". The last days agree with the patch (receipt + 20, `sql/v5.4.2-37-cutoffs.sql:4060-4063`), but the patch has the hold protect from the day of receipt itself (`:4056-4058`). In (e) that matters: the hold must already protect on Feb 3 to call the crew back, and "Feb 4 – 23" reads as though it did not. Suggest "from receipt on Feb 3 through Feb 23".
- **N5.** `unmatched-cash-and-pledges.md:202` and `:233`: both status lines still say "figures checked by Kyle 2026-12-02" with no caveat, though (e) and (d) gained new dates and amounts on 12-30 (Sep 24, Oct 1, $17.80; Oct 26, Nov 2, $39.60). SCN-0233's status line carries such a caveat; these should too.
- **N6.** `collections.md:13`: "one whose day is still ahead when a pledge fails stands (Kyle 12-30)". Kyle's answer was about the notice for **another** bill (January's, when February's payment bounced). For the same bill his 2026-12-02 ruling (a fresh notice after an agency's bounce) and the patch (R2o, `sql/v5.4.2-37-cutoffs.sql:3729-3760`) still spend the notice whatever its day. SCN-0125 (d) words it correctly ("A notice about another bill"); the common section drops the qualifier.
- **N7.** `collections.md:146`, SCN-0236 (d): "Without that, the database would allow one … still good (-37)". Since the eighth round the database refuses it too (R2p); a clause saying so would keep the "(-37)" claim current. Likewise finding 14's "it stays good for its 30 days".
- **N8.** `HANDOFF.md`, the note's item (4) asks that a decision the margin blocks "not cite 7.460", while SCN-0233 (b) (`collections.md:75`) has the blocked decision cite both the Texas row and Gulf Plains' row. Not a contradiction if (4) means the governing reason, but the two read oddly side by side.
- **N9.** SCN-0233 (f) (`collections.md:81`): "The five working days after delinquency do not start again" is this stream's (obvious) addition, unlabelled.

---

## Check 1: the nine answers, each with its home

| Answer | Home | Faithful? |
|---|---|---|
| 1. Count starts the first working day after the delinquent day; Feb 3; medical last day Feb 2; the wording | `collections.md:72`, `:64`; `cast.md:172`, `:175`; finding 6; K-29 | Yes |
| 2. Notice beside the five days; out from Jan 26; mailed Jan 26 or 27 can name Feb 3; a utility may wait; medical requests until the gas is off, beyond the rule | `collections.md:73`, `:66`, `:79`; `cast.md:172`, `:175` | Yes |
| 3. Stops notice and cut-off; cancel one already out; new notice, new date | `collections.md:13`, `:78`, `:123`; `cast.md:167`, `:179` | Yes; extended to a late plan, see S1 |
| 4. The high; the low as ours, labelled; the day before too; 24 hours after the cut-off; checked twice | `collections.md:14`, `:74-77`; `cast.md:174`; Ryan's ruling for where the low lives | Yes |
| 5. Full 20 days; replaces D9-2; only by agreement; after it a broken plan protects nothing, new notice | `collections.md:78` | Yes |
| 6. From mailing or handing over; no wait for proof; back before: does not count, new one; back after: stands, contact | `collections.md:12`, `:81-82`; `cast.md:167` | Yes |
| 7. Wrongful if the check covers what was needed; deposit held again, refunded part stays; paid or signed, not keyed, with proof; bounce: new notice; the year | `collections.md:98-100`, `:177`, `:146`; `account-lifecycle.md:313`; DECISION-LOG (the year) | Yes. "No fee, counts nowhere" was in the question sent (`application/kyle-brief-2026-12-30-scenario-batch-11.md:23`), so "yes to all of it" covers it |
| Pledge 1. $30 to the pay-by date, the rest to the period's end; notice asks for the rest and names a day after; tell the customer at acceptance | `unmatched-cash-and-pledges.md:221` | Yes |
| Pledge 2. Another bill's notice stands if its day is ahead; spent if its day passed under a pledge or hold | `unmatched-cash-and-pledges.md:245`; `collections.md:13` | Yes; see N6 |
| Opening and closing remarks (a city's tariff governs; two knowledge-base rules change) | `collections.md:10`, finding 8; GBM `wiki-ingestion-pending.md:1437` (Section CK) | Yes |

No answer, or part of one, is without a home.

## Check 2: old answers still asserted

Searched every file in `scenarios/` for each of the eight old positions (D9-2, delivery, medical, working days, forecast and freeze, termination notice, postmark and keyed-late, wrongful).

- Notice held until the five days have run: the Mar 8 mailings (S3) are the only residue.
- A count from the due date: none. `account-lifecycle.md:409` (SCN-0223, request received May 27 for a bill delinquent May 26) is inside the new window, and its hold "through Jun 16" counts as SCN-0233 does.
- A request refused though the gas is on; the freeze rule as the low; a cut-off waiting for delivery; a paid-before, keyed-after cut-off left standing: none found.
- A hold ended by a broken plan: none; D9-2 appears only as replaced (`collections.md:78`).
- An old notice serving after a plan: none asserted; N7 is a stale "the database would allow".

## Check 3: what I recomputed (all correct)

Weekdays checked by program for every date below (2027 for collections and SCN-0217; 2026 for SCN-0124, 0125).

- **SCN-0233.** $15.00 + 8.0 × $4.10 + 8.0 × $3.40 = $75.00; due Jan 5 + 20 = Mon Jan 25; 5% = $3.75; $78.75. Delinquent Tue Jan 26; count Jan 27, 28, 29, Feb 1, 2; cut-off from Wed Feb 3; medical last day Feb 2. Notice mailed Jan 26: its own five days Jan 26 – Feb 1 allow Feb 2, so Feb 3 by the first count; mailed Jan 27 (Jan 27 – Feb 2), Feb 3; mailed Jan 28 (Jan 28 – Feb 3), Feb 4. The Friday example: due Friday, count Monday to Friday, cut-off Monday; "six from the due date" gives Tuesday. (b) 31 ≤ 32, forecast high 36 > 32 (no emergency by the rule), low 24 ≤ 32 (margin blocks); Feb 4 with Wednesday at 45: goes ahead. (b2) 34/40 eligible; 22/30 an emergency by the rule. (c) Feb 4: 30 then 28, emergency by the rule; Fri Feb 5 barred; Mon Feb 8, 13 days into the notice; freeze to Feb 11, Fri Feb 12 barred, Mon Feb 15 closed, Tue Feb 16, 21 days. (d) hold to Feb 22 (Feb 2 + 20); grace Feb 11 – 20; break Mon Feb 22; new notice Tue Feb 23 (Feb 23, 24, 25, 26, Mar 1) names Tue Mar 2. (e) hold to Feb 23. (f) new notice Tue Feb 2 (Feb 2, 3, 4, 5, 8) names Tue Feb 9.
- **SCN-0234.** $57.05 + $5.71 = $62.76; postmark Fri Jul 9, cut-off Mon Jul 12, arrival Tue Jul 13; Jul 12, 2027 is a Monday (2026: Sunday), as Kyle's note. (e2) returned Tue Jul 20; + 10 = Fri Jul 30, barred; Mon Aug 2.
- **SCN-0235.** Due Thu Feb 25, delinquent Fri Feb 26, five days Mar 1 – 5, first cut-off Mon Mar 8. (c) due Fri Jun 25, penalty Sat Jun 26, first delinquent working day Mon Jun 28, five days Jun 28 – Jul 2, notice would name Mon Jul 5.
- **SCN-0236.** (b) notice Apr 12 names Mon Apr 19; (d) Apr 12 to May 12 is 30 days; (e) Mar 8 names Mar 15; grace Mar 20 – 29; break Tue Mar 30; notice 22 days old; new notice (Mar 30, 31, Apr 1, 2, 5) names Tue Apr 6.
- **SCN-0237 (b)**, **0238.** Apr 5 names Apr 12; Mar 8 names Mar 15; grace of the Mar 12 payment to Mar 22.
- **SCN-0217 (c).** $88.40 + $73.15 = $161.55; $250.00 − $161.55 = $88.45; postmark Fri Jun 11, cut-off Mon Jun 14, arrival Wed Jun 16.
- **SCN-0124 (e)** (2026). $47.80 − $30.00 = $17.80; period ends Wed Sep 30; pay-by Sun Oct 25, so Mon Oct 26; new notice Thu Sep 24 (Sep 24, 25, 28, 29, 30) names Thu Oct 1, after Sep 30.
- **SCN-0125 (d)** (2026). Notice Mon Oct 26 (Oct 26 – 30) names Mon Nov 2; bounce Wed Oct 28; $39.60.

## Check 4: "built", "(-37)" and "not built" claims

Confirmed against `sql/tu.sql` and `sql/v5.4.2-37-cutoffs.sql` (eighth round) and its plan:

- A sending's outcome recorded as returned is built: `sql/tu.sql:59753` (v5.4.2-34).
- The Texas residential row: earliest `after_delinquent`, 5 working days; medical window from `delinquent_day`; hold 20 days from receipt, shorter by agreement, `on_plan_breach: hold_stands`; forecast `high`, 24 hours, day before at or below 32; a plan and a medical hold in the notice's stops; the senior's date not in the notice's stops (finding 11 still right): `sql/v5.4.2-37-cutoffs.sql:2994`.
- The standard setup reads the low and takes medical requests to the cut-off day: `law/disconnect/examples/disconnect_tariff.tx_standard.yaml:13`, `:16`.
- A decision resting on a notice sent before a plan or hold ended is refused where the utility's rule has them stop a notice: `:3761-3776`. One resting on a returned notice is refused: `:3777-3782`. The agency-bounce rule spares another bill's notice when the payment was restricted to its own bill, as SCN-0125 (d) needs: `:3745-3753`.
- The accepted short pledge and the later-of rule: `:4097-4114`, the law row.
- Finding 6's "closed" and "left to the core" lists match the plan (`application/collections-rules-build-2026-12-23/v5.4.2-37-r8-plan.md`), including that nothing yet records a wrongful cut-off.

Not confirmed as worded: the forecast claims, S4; and N4, N7.

## Check 5: points settled by this stream

| Reading | Labelled? | Sound? | Should it be Open? |
|---|---|---|---|
| A plan signed after the five working days also cancels the notice (SCN-0236 (e)) | In the note, yes; elsewhere presented as Kyle's (S1) | Yes: Kyle's "any later cut-off needs a new notice", his pledge answer's "or other hold", and the patch treat every plan alike; a plan the utility chose to sign protects as one signed in time | No; fails toward the customer, costs one more notice. Relabel; a confirming line to Kyle is optional |
| No top-up after a wrongful cut-off; the deposit keeps its age (SCN-0217 (c)) | Yes (`account-lifecycle.md:313`; DECISION-LOG) | Yes: a top-up would take back the $88.45 that Kyle said stays refunded; "undone" keeps the age. The utility holds $161.55 against a $250.00 rule through no fault of the customer's | No; a money point, but small, in the customer's favour, and it follows from his words |
| A check for the bill alone is enough (SCN-0234 (e)) | No (S2) | Yes at Bluebonnet, by its own invented rule; the "here" keeps it from reaching Gulf Plains, where the penalty is part of what must be paid | No |
| A medical request after the shut-off is an ordinary reconnection (SCN-0233 (e2)) | No (S2) | Yes: the earliest cut-off is the day after the rule's window ends, so such a request is always outside the law's window, and Kyle set the cut-off as the outer limit | Not Open, but label it, since it lets a fee and a new deposit be asked of a seriously ill customer; worth one line to Kyle when next writing |

No money or law point is wrongly closed.
