# Fable review: collections SCN-0235 – 0239, round 46, confirmation (2026-12-30)

Checked commit 29c6ddb against its parent, and against the three round-45 reports (`scenarios/review/2026-12-30-collections-8/`). Nothing was run: no database. Line numbers are `scenarios/collections.md` at 29c6ddb.

**Verdict: ready.** No blocking and no should-fix finding. Two nits, neither changing an outcome.

## Nits

1. **SCN-0235 (a4)** (`:120`): "the installment does on **Wed May 12** unless its $50.00 is paid by then." The grace ends Tue May 11, so the payment must come by May 11; "by then" reads as May 12. Say "by Tue May 11". The same bullet could add that the $4.50 penalty stays owed after the $90.00 and breaks nothing by itself (as SCN-0237 (a)).
2. **SCN-0237 (c2)** (`:158`), the other reading: it leaves out that the $60.00 takes its 5%, **$3.00**, on Tue May 4, as SCN-0170's other reading has it.

## Round-45 findings: all fixed

- **Mine, S1** (no plan left to break on Jun 5): fixed. GP-38 pays May's and June's installments; the plan is paid off on Jun 1 and not broken, by SCN-0235 (c); the $60.00 goes the ordinary way once the completion is recorded. The other reading's break on Fri May 14 now says June's $50.00 is still to pay. Opus's 1 is the same.
- **Mine, S2** (which payments count toward an installment): fixed at `:103`. Only money the customer's direction or SCN-0235's order sends to the plan's debt counts, less a returned payment; a sum paid at signing outside the plan and a payment to a current bill count for nothing. That agrees with every case: the common $54.75, GP-38's $75.00, GP-36's $90.00, and SCN-0238 (b), where the signing payment is installment 1. Opus's 2 and Codex's 1 are the same.
- **Codex's 2** (a short payment with an installment and a bill both overdue): (a4) added.
- **Nits:** SCN-0236 (b2) no longer has a Sunday office payment; SCN-0235 (c) names Mon Jul 5; finding 19 cites the opening; SCN-0238 (b) says GP-39 pays its current bills and gives Fri Apr 9 for the office.

## New text checked and right

- **The order by due day** (`:110`): each first-tier debt takes its place by the day it fell or falls due. It agrees with (a) and (a3) (installment due Apr 1 before a bill due Apr 25), with (a4) (bill due Apr 25 before an installment due May 1), and with SCN-0238 (b) (installment of Mar 12 before that of Apr 1).
- **(a4):** penalty Mon Apr 26, 5% × $90.00 = $4.50; grace Apr 26 – May 5 and May 2 – 11, each ten days; the $90.00 pays the bill whole; the break Wed May 12. The other order: $50.00 and $40.00, $50.00 of the bill left, break Thu May 6. All right, weekdays included (Mon May 3, Wed May 12, Thu May 6).
- **(c):** May's bill delinquent Sat Jun 26; five working days Jun 28 – Jul 2; Mon Jul 5 is a staffed day by the cast (only Presidents' Day is closed).
- **(c2):** day 60 Mon May 3; bill of Wed May 5 due Tue May 25; $3.00 on Wed May 26; grace May 26 – Jun 4; Sat Jun 5; the other reading's grace May 4 – 13 and Fri May 14.
- **SCN-0238 (b):** $50.00 against $54.75 leaves $4.75, plus April's $50.00, is $54.75; grace to Sun Apr 11, break Mon Apr 12, naming April's, which the database admits (due Apr 1, on or after the plan's recording on Mar 16; `sql/tu.sql:58608-58622`).
