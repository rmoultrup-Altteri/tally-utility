# Opus review: collections SCN-0235 – 0239, round 45, confirmation (2026-12-30)

Read: commit 51a35cc against its parent, the three round-44 reports, and the guards behind the new claims. By reading only; no database. Line numbers in `collections.md` are those at 1fab4fa.

**Verdict: not ready.** No blocking finding. Two should-fix, both small and both in text the fixes added. Every round-44 finding is fixed or soundly handled.

## Blocking

None.

## Should-fix

**1. SCN-0237 (c2): the plan cannot break on Sat Jun 5 (the first bullet for (c2)).** The plan's last installment is due Tue Jun 1.
- If GP-38 keeps its installments, the plan is paid off on Jun 1, and SCN-0235 (c) says the core does not break a plan whose installments are all paid. So nothing breaks on Jun 5; the unpaid $60.00 is an ordinary late bill, subject to its own notice.
- If it missed the May installment, the plan broke on Wed May 12, before Jun 5.
- Only a customer who paid May's and is inside the June installment's grace (Jun 2 – 11) could see a break for arrears on Jun 5, and the case does not say so.
- The other reading's break (Fri May 14) is possible, with $50.00 of the plan left.

Fix: state what GP-38 does with the May and June installments. If it pays them, the provisional outcome is: the plan is paid off on Jun 1 and is not broken; the $60.00 and its $3.00 penalty stand alone once the completion is recorded. If a break on Jun 5 is wanted, say that June's installment is unpaid and within its grace.

**2. "What the record leaves to the core": the stated method miscounts in these very scenarios (family opening, third paragraph; finding 20 rests on it).** It works out paid installments "from the payments since the plan's first day, earliest installment first".
- In the common paragraph the customer pays the $54.75 on Mar 1, which is also the plan's first day. Counted as written, it pays April's $50.00 and $4.75 of May's. It is outside the plan. PF-27's $12.00 on May 4 (SCN-0239) is the same.
- "Payments" also takes in those that went to current bills (GP-36's $135.00 on Mar 22).

Fix: count only what payments put toward the debt the plan covers, after the signing payment, in the order SCN-0235 sets. SCN-0238 (b) is the exception to name: there the signing payment *is* the first installment.

## Nits

1. **SCN-0238 (b)**: does not say that GP-39 pays its current bills. With no direction, the Apr 1 $50.00 also competes with February's bill (due Mar 25) if that is unpaid. Add "it pays its current bills on time".
2. **SCN-0238 (b)**: "by Sun Apr 11" is a day the office is closed, and the common paragraph has payments made at the office. Say "by Fri Apr 9 at the office", or by another channel, as SCN-0236 (b2) does.
3. **SCN-0235 (c)**: "the first day a notice could go" has no date. A test needs one: May's bill is due Fri Jun 25, so the five working days are Jun 28 – Jul 2, and the first day is Mon Jul 5 if Gulf Plains is staffed that day (the cast lists only Presidents' Day as closed; Jul 4, 2027 is a Sunday).

## Round-44 findings

| Finding | State |
|---|---|
| Opus 1, Fable S2: a plan can be recorded expired | Fixed: family opening, SCN-0235 (c), (d), finding 19. Matches S4d, S4e (`tu.sql:58664-58675`) |
| Opus 2: May 10 | Fixed; "no notice has been mailed" is marked invented |
| Opus 3, Fable B1: the bounced down payment | Fixed: the three routes match P4b, P4c, S4a; the ruling is quoted in both halves; four installments; Open (Kyle) |
| Opus 4, Fable S1: the wrongful notice | Fixed; May 12, day 30, still admitted (`v5.4.2-37:3488`); finding 14 extended; the drop-box facts marked invented |
| Opus 5, Codex 1: signed terms against the tariff | Fixed: provisional, Open (Kyle or counsel), AC-70 and CI-060 named, Ryan's part kept apart |
| Opus 6: Mar 2 | Fixed: Mon Mar 8 |
| Opus 7: the city's setting | Handled: the scenario says neither city has stated one; finding 13 names the missing term; the CPS words are limited to extensions |
| Opus 8: the penalty around a break | Fixed: a stated Pecan Flat policy, in the cast |
| Opus 9, Codex 4: whom an exemption reaches | Fixed: the built meaning is stated, the narrower policy is Pecan Flat's own, no default elsewhere |
| Codex 2: the calendar expiry type | Fixed: SCN-0239 (d), family opening |
| Codex 3: finding 10 overstated | Fixed: closed for calendar days only |
| Codex 5, Fable S6: day 60, the clause cited | Clause fixed; day 60 added, but see should-fix 1 |
| Codex 6: the local-midnight boundary | Fixed: SCN-0236 (b2) |
| Fable S3: a paid-off plan and a later bill | Fixed: provisional, with its cost, for Ryan |
| Fable S4: no link from a plan to a bill or an installment | Finding 20 added; the method needs should-fix 2 |
| Fable S5: two bills, one notice | Fixed: two notices, matching R2l |
| Fable S7: the payment order | Fixed: provisional, finding 18 (ii), cases (a2) and (a3) |
| Nits | Taken, or listed under "Not yet written" |

## New figures, dates and claims checked

- (a2) 200 − 50 − 90 = 60, that is $50.00 and $10.00. (a3) $20.00 of March's bill, $70.00 left, 5% = $3.50. SCN-0237 (b) 135.00 + 6.75 = $141.75. (c2) 5% × $60.00 = $3.00. SCN-0238 (b) $4.75 + $50.00 = $54.75. SCN-0239 $6.00. All right.
- Day 60 from Mar 5 is Mon May 3, by SCN-0169's own count. May 25 + 10 days' grace is Jun 4; May 4 – 13 on the other reading, so Fri May 14. The June installment's grace is Jun 2 – 11, so Sat Jun 12. Every new weekday is right.
- 7:30 p.m. Central on Apr 11 is 00:30 UTC on Apr 12: right. The database checks no grace: right.
- A sent bill's due date is fixed (`tu.sql:13377`, `:38666`). An application names a bill line, with no installment and only five bases (`:43806-43816`).
- SCN-0239 (d): an ordinary user is refused, a supervisor with evidence accepted, and a new plan with no end date passes the gate (`:58690-58703`). (e): Sep 1 – Dec 1 ends later than Sep 1, so no supervisor.
- Findings 10, 13, 14, 16, 17, 18 and 19 say what the files show.
