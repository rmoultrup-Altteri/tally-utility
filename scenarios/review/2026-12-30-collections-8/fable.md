# Fable review: collections SCN-0235 – 0239, round 45, confirmation (2026-12-30)

Checked commit 51a35cc against its parent, and against the three round-44 reports (`scenarios/review/2026-12-30-collections-7/`). Nothing was run: no database. Line numbers are `scenarios/collections.md` at 51a35cc.

**Verdict: not ready.** No blocking finding. Two should-fix, both in text the fixes wrote; each would make a test assert something the family itself denies elsewhere. Every round-44 finding from the three reports is fixed or soundly handled.

---

## Should-fix

### S1. SCN-0237 (c2): on the provisional reading there is no plan left to break on Jun 5

`collections.md:157`: "the grace runs May 26 – Jun 4, and the plan breaks on Sat Jun 5."

GP-38 holds the common plan: three installments, the last due **Tue Jun 1** (`:105`). Nothing in (c2) has it miss one, so by Jun 5 every installment is paid. Then:

- if the supervisor recorded the completion on Jun 1, the plan is completed and cannot be broken (final, `sql/tu.sql:58568-58573`);
- if nobody did, SCN-0235 (c) says the core, provisionally, does **not** break a paid-off plan for a later unpaid bill (`:122`), the question put to Ryan.

Either way the stated outcome contradicts the family. Only the other reading's date (Fri May 14, with the June installment's $50.00 still to come) is a real break.

**Fix:** on the provisional reading say what does happen on Jun 5: no break; the $60.00 and its $3.00 are ordinary arrears, and the notice path starts (or is blocked by the uncompleted plan, as SCN-0235 (c)). To keep a break in the provisional branch, give GP-38 a longer plan or an earlier bill. On the other reading, add that the 5% posts on May 4 (5% × $60.00 = $3.00), as SCN-0170 has it, and that the break makes the $50.00 fall due.

### S2. "What the record leaves to the core": the stated way of telling which installments are paid gives wrong answers in these same scenarios

`collections.md:103`: "The core works out which installments are paid from the payments since the plan's first day, earliest installment first."

Read as written, every payment since the first day counts toward installments:

- the common paragraph's **$54.75**, paid on Mar 1, the plan's first day (`:105`), would pay the April installment before it is due;
- GP-38's **$75.00** of Mar 24 for February's bill (`:156`) would pay April's installment and half of May's;
- GP-36's **$90.00** to March's bill (`:118`) would pay installments, not the bill.

None of that is meant: SCN-0235's own order sends money to current bills first-tier and to installments by tier. The sentence is new, and it is the one a test would implement for "installment paid".

**Fix:** say that an installment is paid by the money the payment order (SCN-0235's rule, or the customer's direction) put toward the plan's debt after the plan was signed, earliest installment first; current-bill payments and the down payment made before signing do not count. Finding 20 already says none of this can be checked from the record.

---

## Nits

1. **SCN-0236 (b2)** (`:137`): "a payment credited by any channel before midnight Central keeps the plan", but the common paragraph has Gulf Plains take payments only at the office on a staffed day (`:105`), and Apr 11 is a Sunday. Say "were one received" or name the channel as hypothetical.
2. **SCN-0235 (c)** (`:122`): "the first day a notice could go" for May's bill has no date. It is Mon Jul 5 (delinquent Sat Jun 26; five working days Jun 28 – Jul 2), if Gulf Plains is staffed that day; the cast closes it only on Presidents' Day.
3. **Finding 19** cites SCN-0235 (c), (d); the statement itself is in "How a plan ends" (`:101`).

---

## Round-44 findings: all handled

**Mine.** B1 (bounced down payment): the three built routes are stated, Ryan's ruling quoted in full, the outcome provisional and Open (Kyle), the next payment worked (`:171`). S1 (the notice that cannot be recalled, the drop-box day): stated, with the May 12 case and finding 14 extended (`:139`, `:211`). S2 (end date and lapse): "How a plan ends" and finding 19; SCN-0235 (d) adds the last installment's grace. S3: SCN-0235 (c) gives the outcome and puts it to Ryan. S4: finding 20. S5: two notices, one a bill, with the part-payment case (`:155`). S6: clause (ii), and (c2) added. S7: the order is this stream's reading, Open (Kyle), in finding 18 (ii); (a2), (a3) added. Nits 1 – 9: all taken (Mar 8, May 10, weekend payments, the due-date rule sourced, `cast.md:166`, figures for Aug 4, the penalty around a break, AC-70 named, the outside down payment listed as not yet written).

**Opus's.** 1 – 9 are covered by the same edits; 7 (the CPS clause is about payment extensions, and no record holds a city's choice) is at `:141` and finding 13; 9 (the registered description says the program's *customers*, `sql/tu.sql:62961-62962`) is at `:187`, with Pecan Flat's narrower policy marked invented and `cast.md` §1 changed to match. Nit 1 (the gate is the new plan's calendar end date) is at `:189`.

**Codex's.** 1 (SCN-0238 (c) to Kyle as well as Ryan): done, in finding 18 (iv). 3 (finding 10 closed for calendar days only): done, and it matches the guard, which subtracts dates whatever the unit (`sql/v5.4.2-37-cutoffs.sql:3497-3510`). 5: (c2) added; its day 60 is **May 3**, not Codex's May 4 (Mar 5 is day 1, as SCN-0169 counts Feb 5 to Apr 5). 6: (b2) added. 7, 8: the municipal sentence narrowed (`:177`), the status labels agree (`:9`, `cast.md:166`).

## New text checked and right

- **Figures:** (a2) $50.00 + $90.00, then $50.00 and $10.00 early; (a3) $50.00 + $20.00, $70.00 left, 5% = $3.50; SCN-0238 (b) $4.75 + $50.00 = $54.75; (c2) $3.00; Pecan Flat's $15.00 × 4 and $6.00 on Sep 2.
- **Dates:** every new weekday is right (Sat Jun 5, Fri Jun 25, Sat Jun 26, Sat Jun 12, Mon May 3, Wed May 5, Tue May 25, Wed May 26, Fri May 14, Wed May 12, Mon May 10, Thu Sep 2, Sep 1 – Dec 1). Apr 12 to May 12 is exactly 30 days, and the guard refuses only more than 30 ([R2i]). 7:30 p.m. Central on Sun Apr 11 is 00:30 UTC on Apr 12 (daylight time). Grace windows Jun 2 – 11, May 26 – Jun 4, May 4 – 13 are right.
- **Built claims:** a lapse by any user after the end date with a lapse notice (`sql/tu.sql:58664-58677`, `:60364`); a sending never changed (`:59559`); the supervisor gate on a shorter renewal only for a new plan with a calendar end date (`:58690-58692`); a sent bill's due date fixed (`:13411`); the breach admitted by UTC date with no grace check (`:58580-58586`, `:58608-58622`); the three routes of SCN-0238 (b) (`:58608-58629`, `:58652-58663`).
- **(-37) claims:** a notice belongs to one bill and a paid bill ends it ([R2l]); the Apr 12 notice still good on May 12.
- **Findings 10, 13, 14, 16 – 20** say what the scenarios show; K-29 is in `application/roadmap/decisions.json:69`, as finding 8 now says.
