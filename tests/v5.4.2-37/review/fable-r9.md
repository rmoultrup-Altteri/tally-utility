# Fable — v5.4.2-37 r9 (check of the changes since r8)

**Verdict: ready.** No blocking item. The one blocking item of r8 is answered: the small commercial row no longer has a payment plan stop anything, and its note says why. Both 7.45 notes now carry Kyle's worked dates, and they agree with the rule's text and with his answers. Two should-fix items remain; neither is in a row, so both can be mended after the mirror.

**What I ran.** The brief's md5 and all 37 md5s in its two tables match. Clones `rv37fable` and `rv37fabler` (TEMPLATE tally, TEMP revoked, frozen r9 applied strictly, rc 0), both dropped at the end, with the copied patch file. `battery-37-frozen-r9.sql`: 408 PASS, rc 0 (executed). `disconnect-37-frozen-r9.sh rv37fabler`: "all legs pass" (executed). `terms-37.py` (live copy, md5 equal to the frozen one), with the project's venv: 0 failures (executed). The nine `rule_row_seed` lines in the patch equal `law/disconnect/disconnect_rules.seed.sql` line for line, and the yaml's sha256 is the one the patch names (executed). Not run: `ci.sh`, `mutations-37.py`. Not read: the other two reviews of this round. Probe files: `/private/tmp/claude-501/s/442918085372/scratchpad/fable-r9/` (`probe1.sql`/`.log` the stays and the sending hour; `probe2.sql`/`.log` the comparison and the format; `probe3.sql`/`.log` a small commercial tariff). Each is the battery's first 1181 lines (its fixture) plus my statements, ending in ROLLBACK.

## B — blocking

None.

## Question 1: the two 7.45 rows and their notes

- **Small commercial: a plan stops nothing by law** (executed, `probe3.log` K1). An investor-owned utility's small commercial rule whose three lists hold no `payment_arrangement` is accepted; r8 refused it. The seeded row's lists are r7's again (`notice: [bankruptcy_stay]`). The note's sentence, "The payment plan (C) speaks of is (2)(D)'s, for residential accounts; a plan's effect here is the utility's own rule", is the text: (2)(D) reads "a deferred payment plan for delinquent residential accounts", and (4)(C) reads "a deferred payment plan pursuant to paragraph (2)(D)" (`tac7-45.txt` lines 126-128 and 258-261, read this round). Kyle's name now stands only on the counting sentence, which is (C)'s own count and the same for both classes.
- **The worked dates** (checked against a calendar: executed). January 25, 2027 is a Monday; no holiday falls before February 3. Both notes say: delinquent January 26; the five are January 27, 28, 29, February 1 and 2; first day for a cut-off February 3. The residential note adds the last day to ask for a medical hold, February 2. Each figure is Kyle's answer 1 word for word, and (4)(A) gives "delinquent if unpaid by the due date".
- **The notice's five days.** Both notes say the notice's five "allow the cut-off on the fifth day after mailing". Kyle's answer 2: a notice mailed January 26 or 27 can name February 3. By the note, a mailing of January 27 allows February 3 (28, 29, 1, 2, 3), and one of January 26 allows February 2, which the other count pushes to February 3. Agrees.
- **Residential row, the rest**: unchanged from r8, where I checked it against all nine answers (r8 N9).

## Question 2: the definitions against the code, the refusals, the rows and the examples

- **Earliest day** (executed, `probe2.log`). By the comment, `after_due N` allows the cut-off on due + N + 1, and `after_delinquent N` in calendar days on due + N + 2. The comparison follows: a law of 6 calendar days from the due date is met by a tariff of 5 after delinquency (C1) and not by 4 (C2); in working days no credit is given (C3 refused, C4 accepted), which is right, because on a Friday due date both counts start on Monday. The other way round still asks one more (C7 refused, C8 accepted), right on every weekday I worked by hand (due Monday, Thursday, Friday). Units are not ranked against each other (C10 refused).
- **`after_due` 0** (executed): accepted in calendar and working days (S1, S4); -1 refused (S2); `after_delinquent` 0 refused (S3). A law of 1 day from the due date refuses a tariff of 0 (C6). Brenham, Brady and CPS say 0, which by the comment is "the day after the due date", what their own line says.
- **A notice's wait** (read in the code, predicted): R2g refuses when the decision's day minus the sending's day is less than the count, and R3f when the named day minus the sending's day is less. That is "allowed on its last day, counted from the day after the sending".
- **The medical window** (executed): the same one day's credit in calendar days only (M1 accepted, M2 and M3 refused); "until the cut-off" still meets any window (M5).
- **Seeded rows**: the only rows with a count are the two 7.45 rows, 5 working days after delinquency, and the residential medical window, 5 working days from the delinquent day. Their notes give the dates the comment's reading yields. The other seven rows leave the day to the tariff or are unread.
- **Refusal wording**: "no cut-off until the day after 5 working_days from the bill becomes delinquent" (executed, C7). It matches the definition; the grammar is rough.

## Question 3: each finding, and what else changed

- **The sending hour** (executed, `probe1.log`). Hold's last day the UTC day before the sending: sent 09:59 UTC, refused [R2p] (T1); sent 10:00 UTC, accepted (T2). Hold's last day two days before, sent 03:00 UTC: accepted (T3). Sent 23:30 UTC on the hold's last day: refused (T4). The change only adds refusals; it admits nothing r8 refused.
- **Stays** (executed). A bankruptcy stay in force since the notice: refused (P1). Its end recorded before the notice went out: accepted (P2). Its last day passed but no end recorded: refused (P3), as a plan. Its end recorded after the notice went out: refused (P4). A deployment or a moratorium the utility's rule does not list: accepted (P5, P6).
- **What R2p still does not read** (executed): an enrollment for a dispute, a senior's delay or a pledge, with the rule listing its code for a notice, does not spend the notice (P7, P8, P9). The header now says so ("a pledge, a dispute or any hold R2p does not read"), and the plan carries it to the contracts.
- **The standard setup** is pinned twice now (battery F1a2, terms-37 T4; both pass).
- **Nothing else**: the diff touches the two function bodies, the two format files (one minimum), the two 7.45 rows, one table comment, the header and two hashes. Battery, races and document tests pass on the frozen files.

## S — should fix

### S1. The table comment does not define every count, though the plan says it does; the fixed day of the month is read two ways by the examples

- The comment defines the days after the due date and after delinquency, the notice's wait, and the last day of the medical window. It says nothing of `day_of_month`, of how a medical window "from the delinquent day" starts (the Texas note gives the answer, the comment does not), of a window counted back from the cut-off, of a hold's days, or of `good_for`.
- `day_of_month` matters most. Stinnett's file says "cut off ... on the 10th" and writes day 10: the day is the first day of the cut-off. Sealy's says "delinquent on the 20th" and writes day 20: the day is the day the bill becomes delinquent, and by the comment's own convention a cut-off comes no sooner than the day after. One of the two is off by a day once the term is defined.
- The code is consistent where I read it: a hold's last day is the day received plus its days (R6f), and a notice is good through the sending's day plus `good_for` (R2i). Only the words are missing.
- Not a row: a comment and two example files, mendable after the mirror. Predicted (the database counts no day of the month).

### S2. "The fifth day after mailing" in both permanent notes means the fifth working day

- Both notes: "The notice's five may run beside them ... allow the cut-off on the fifth day after mailing". Counted in calendar days, a mailing of Wednesday January 27 gives Monday February 1; the term and Kyle give February 3.
- The unit is set earlier in the same note ("the Termination Notice and its 5 working days"), and the row's own term says `working_days`, so I do not call it wrong or blocking. But the note cannot be edited after the mirror: if anything else causes another freeze, write "fifth working day". If nothing does, it can go in as it is.

## N — notes

- **N1. "Delinquent the day after it is due" is now a convention of the format, for every state and tariff.** A city whose bills become delinquent later (ten days after the due date, say) must write its earliest day from the due date, with the days added in. Worth a line in the contracts for whoever sets up a tariff.
- **N2. The function comment's "a payment plan or hold that stops a notice stood after [R2p]"** is wider than what the code reads (five kinds of enrollment). The header is exact; the comment is not.
- **N3. From local midnight to about 10:00 UTC a morning sending is read as the evening before** (T1), so a notice sent at 3 a.m. Central the day after a hold ended asks for a new notice. The plan says so; it errs toward a new notice.
- **N4. A stay whose last day has passed still spends a later notice until someone records its end** (P3). Right for a bankruptcy, whose end is a court's act; the application should say so where a clerk closes one.
- **N5. Not changed, as the plan says:** a refused letter counts as returned (my r8 S3), now a question for Kyle with the built behaviour as the default; a plan at one premises spends the notices of the customer's others (r8 N5). Neither is in a row.
