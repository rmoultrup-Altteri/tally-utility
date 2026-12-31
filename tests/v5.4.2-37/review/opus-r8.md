# v5.4.2-37 r8: review by Opus

**Verdict: ready.** Nothing blocking. Two should-fix items, both wording. S1 is worth doing before the mirror, because the two 7.45 rows' notes cannot be edited after it. Neither needs another review round.

The brief's md5 and all 37 in its two tables match. I worked on `rv37opus` and `rv37opusr`, both dropped. I opened no r8 file of another reviewer. This file is my only write in the repo.

## B: blocking

None. The rows' terms are what Kyle and Ryan said (executed: read back from the applied patch, compared with the rulings file):

| Answer | In the rows |
|---|---|
| Five working days and the medical window start after delinquency | both rows `after_delinquent` 5 working days; residential `file_within` 5 from `delinquent_day` |
| A plan and a medical hold stop the notice | residential: both in the notice list; small commercial: the plan in all three lists, and no medical hold, since 7.45(4)(H) names residential customers only |
| Freeze forecast is the high | residential `forecast: high`, 32 °F, 24 hours, yesterday's high 32 °F |
| The low and medical requests up to the cut-off are ours | not in the rows; in `disconnect_tariff.tx_standard.yaml`, labelled as ours |
| A broken plan does not shorten the 20 days | `hold_stands`, unchanged |

The seed embedded in the patch is the seed file's, line for line.

## S: should fix

### S1. Nothing says on which day a count of 5 allows the cut-off, and the same row uses "5 working days" two ways (by reading; the dates executed in a calendar script)

Kyle's example: due Mon Jan 25, delinquent Jan 26, days Jan 27, 28, 29, Feb 1, 2, **cut-off Feb 3**. So `after_delinquent` 5 means five whole days pass and the cut-off comes on the day *after* the fifth. The notice's `wait` of 5, in the same row, allows the cut-off *on* the fifth day after mailing (mailed Wed Jan 27, it may name Wed Feb 3; R2g refuses only fewer days than the count).

A programmer who reads `after_delinquent` as the notice's wait is read gets **Feb 2**, the date Kyle called wrong. What there is to go on points both ways:

- the design table says "more than 5 working days after the due date" (the day after the last);
- the refusal message says "no cut-off until 5 working_days after the bill becomes delinquent" (on the fifth);
- the city examples write "subject to disconnection" once the due date has passed (Brenham) as `after_due` 1 calendar day, which is the day after the due date only if the cut-off may come *on* the last day counted.

No comment in the patch defines the term. The residential note's "the cut-off clears both" can be read rightly. The small commercial note has no such words, and does not say the notice may run beside the count either.

Not blocking: the terms are right, the notes use Kyle's words, and a table comment can define the term later. But the notes are fixed at the mirror. **Suggested, in both notes:** "Due Monday January 25, 2027: the five are January 27, 28, 29, February 1 and 2, and the first day for a cut-off is February 3." Add the general rule to the comment on `disconnect_rules` (for `after_due` and `after_delinquent`, the cut-off comes after the last day counted; a notice's wait allows it on the last), and then check the cities' `after_due` 1 against it.

### S2. "A pledge or other hold" became "a pledge" (by reading; the gap executed, probe 8b)

Kyle's second pledge answer: if the notice's date "passed while a pledge **or other hold** was protecting the customer, send a new one". R2p covers a payment plan and a medical hold. The header's "Not done here" and the plan's list for the application's contracts give the core only the **pledge**. A dispute, or a bankruptcy stay, that covered the named day is in neither. A cut-off resting on a notice older than a `pending_dispute` hold is accepted, as built, and nothing tells the core to refuse it.

**Fix:** in the header and in the contract line, "a pledge or any other hold (a dispute, a bankruptcy stay)". No code. If a dispute was not meant, that is a question for Kyle and should be recorded as one.

## N: notes

- **N1. The ranking is right (executed).** Every due date of 2027, with holidays, both units, law counts 1 to 8 against tariff counts 1 to 10, all four pairings of due date and delinquency: no tariff passes that would allow a cut-off earlier than the law on any day. One kind is refused though it never does: law `after_due` N **calendar** days against a tariff of `after_delinquent` N-1 calendar days, which is always the same day (4 against 5: refused by the function itself). No law row has that form today, and it fails toward protection. The ranking assumes a bill is delinquent the day after its due date, as 7.45(4)(A) says.
- **N2. The medical window (executed).** Asked for until the cut-off (0 days, either unit): passes. 1 day before the cut-off, 5 from the due date, 30 calendar days from delinquency: refused. 6 from the due date: passes. "Until the cut-off is as long as any" holds because the same row's earliest day keeps the cut-off after the window; a law with a window and no earliest day would need another look.
- **N3. The freeze test.** A tariff on the low, over any number of hours, protects whenever the high does, since both periods begin at once; the high over more than 24 hours is refused (F1b, F1c pass).
- **N4. What R2p refuses (executed).** A plan that stood when the notice went and ended since; a plan entered after it; a hold whose last day is the notice's own UTC day; an order as well as a cut-off. It accepts a plan ended a minute before, or at the same instant.
- **N5. What gets past R2p (executed).** A hold asked for and not yet granted (the core's); a notice sent the evening of a hold's last day, already dated tomorrow in UTC (the same allowance as L1).
- **N6. Honest cut-offs R2p refuses.** A plan keyed by mistake and cancelled within the hour spends the notice (executed). So does a plan on the customer's other premises or service, since plans belong to the customer (predicted from the query). A new notice mends both.
- **N7. R2q (executed).** Refuses a returned or bounced notice for an order and a cut-off, one the customer refused, and one marked delivered first and returned later. Return records cannot be taken back, so one scanned against the wrong letter also costs a new notice. It covers every step's sending, not only the disconnection notice: a bounced e-mail reminder in a two-step tariff stops the path (by reading).
- **N8. A return recorded after the day's decision and before the crew's visit** does not stop the visit in the database (by reading). Limit L13 leaves it to the core, which must read again before the shut-off, as Kyle asks for the forecast too.
- **N9. Nothing else broke.** The changed function bodies are the comparison and the commit-time check only.

## What was run

| Check | Result |
|---|---|
| Patch applied strictly to two clones | clean |
| `battery-37-frozen-r8.sql` | all checks passed |
| `disconnect-37-frozen-r8.sh` on its own clone | all legs pass |
| 14 probes of R2p and R2q, after the battery's fixtures, rolled back | as in N4 to N7 and S2 |
| 10 direct calls of the comparison | as in N1, N2 |
| Calendar script over 2027 | as in N1; the last of Kyle's five days is Feb 2 |

I did not run the mutations, `ci.sh`, `terms-37` or the ported batteries. The probe for a plan writes it as the battery does, past the enrollment guards; the hold goes through them.
