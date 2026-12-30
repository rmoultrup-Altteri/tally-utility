# Opus review: collections SCN-0235 – 0239, round 46, confirmation (2026-12-30)

Scope: commit 29c6ddb against its parent, and the three round-45 reports. By reading only; no database. Line numbers are `scenarios/collections.md` at 85b97fb.

**Verdict: ready.** No blocking finding, no should-fix, three nits.

## Blocking

None.

## Should-fix

None.

## Nits

1. **SCN-0235 (a4)** (`:120`): the installment "does on **Wed May 12** unless its $50.00 is paid by then". The grace ends Tue May 11, as the same bullet says, so a payment on May 12 is late (D8-1). Say "unless its $50.00 is paid by Tue May 11".
2. **SCN-0237 (c2)** (`:158`), the other reading: it gives the grace and the break but not the penalty. SCN-0170 has the 5% post on the day the amount becomes delinquent: 5% × $60.00 = $3.00 on Tue May 4. Raised by Fable in round 45 and not taken.
3. **SCN-0235 (c)** (`:123`): Mon Jul 5 follows a Sunday Jul 4. It is a staffed day only because the cast closes Gulf Plains on Presidents' Day alone (`cast.md` §7). A few words saying so would stop a test's holiday calendar from moving it.

## Round-45 findings

| Finding | State |
|---|---|
| Installments counted from every payment since the first day (Opus 2, Codex 1, Fable S2) | Fixed (`:103`): only money put toward the plan's debt by direction or by SCN-0235's order, less payments that came back. The $54.75 of Mar 1, PF-27's $12.00 and the current-bill payments no longer count. SCN-0238 (b) still works: its signing payment is an installment inside the plan, and it came back |
| SCN-0237 (c2), a break on Jun 5 of a paid-off plan (Opus 1, Fable S1) | Fixed (`:158`): May and June paid on time, no break, consistent with SCN-0235 (c); the Jun 5 break is kept only for a plan with an installment still to come; May 14 is stated with June's $50.00 left |
| An installment and a bill both overdue (Codex 2) | Fixed: (a4), checked below |
| SCN-0236 (b2), the break after midnight; the closed office (Codex 3, Fable nit 1) | Fixed (`:138`) |
| SCN-0238 (b), current bills; Fri Apr 9 at the office (Opus nits 1, 2) | Fixed (`:168`, `:172`) |
| SCN-0235 (c), the day (Opus nit 3, Fable nit 2) | Fixed: Mon Jul 5, after Jun 28 – Jul 2 |
| Finding 19's reference (Fable nit 3) | Fixed (`:217`) |

## New text checked

- **(a4).** 5% × $90.00 = $4.50 on Mon Apr 26. Graces Apr 26 – May 5 and May 2 – 11 are ten days each. The bill (due Apr 25) is older by due day than the installment (May 1), so the $90.00 pays it whole. Installment first would leave $90.00 − $40.00 = $50.00 of the bill, and a break on Thu May 6. All right.
- **The order by due day** agrees with (a), (a2) and (a3) (April's installment, Apr 1, before March's bill, Apr 25) and with SCN-0238 (b) (the installment of Mar 12, then April's, then a bill due Apr 25). It is marked provisional and is with Kyle (finding 18 (ii)).
- Every new or changed weekday is right for 2027.
