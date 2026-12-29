# Review: account's life, SCN-0220 – 0225, round 31 (narrow confirmation) — Opus (2026-12-29)

Object: commit `6f4b642` (`scenarios/account-lifecycle.md` lines 349 – 468; `scenarios/cast.md` Pecan Flat's collections and deposit-refund rows, Gulf Plains' new plan-tariff paragraph, rows BB-56, PF-22, PF-23). `AL` = account-lifecycle.md, `tu` = sql/tu.sql (last definitions), `law` = `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt`.

## 1. Round-30 findings: fixed, partial, missing

### Opus (round 30)

| Finding | State | Evidence |
|---|---|---|
| B1: two opposite rules on whether a move-out deposit pays amounts owed but not yet due; SCN-0220's settled by rule against Kyle 10-30 | **Fixed** | One provisional rule in both (AL 356, 403): credits are one balance, never refundable while the customer owes (Kyle 10-30, answer 1). One question to Kyle covers both (AL 413, Open (1)); SCN-0220's status points at it (AL 355). The other reading is kept with figures in both (AL 368, 411). The cast row now says "whatever else is owed, oldest first" (cast.md 29). |
| B2: a reading keyed high also starts the final bill | **Fixed** | The dispute is now about a $45.00 after-hours reconnection charge (AL 358; cast.md 32 has $45 after hours), so a correction moves no reading. (c) voids and rebills the May bill to $80.00 and refunds the $45.00 as a credit (AL 366). |
| S1: SCN-0221 (c) settled a question with Kyle | **Fixed** | Status line cites batch 10 question 12 (AL 372); (c) is provisional and carries SCN-0191's supervisor flag (AL 382). |
| S2: SCN-0222 (a) settled who pays the newcomer's gas | **Fixed** | Rule carries SCN-0186's Open (AL 389); (a) is provisional (AL 396). |
| S3: SCN-0222 (b) impossible timing | **Fixed** | GP-32 now agrees Tue Jun 8 (AL 393); (c) adds the Jun 10 case: no end set on a past day, the Jun 10 reading ends GP-32's holding, GP-33 from Fri Jun 11 (AL 398). The rule says "never to a day already past" (AL 389). |
| S4: SCN-0223's rule ended every protection, but (b) kept the plan active | **Fixed** | The rule now splits a plan into a protection (guards nothing once the customer has left) and a payment schedule (goes on) (AL 403). |
| S5: a Gulf Plains medical hold comes with an installment agreement | **Partial** | The agreement is now there (AL 407, 414). But the hold is placed against a bill not yet delinquent. See new S1. |
| S6: SCN-0224's April bill unpaid on May 10, Pecan Flat's cut-off day | **Fixed** | The notices had not run by May 10 (the first went out Wed May 12, invented), so no cut-off and no $20.00 (AL 421). |
| S7: SCN-0220 (d) sent a disputed amount to collections | **Fixed** | Under the provisional reading nothing is owed, so nothing goes to collections (AL 367). Under the other reading the referral is stated and marked "to be added" to the departure already told to Kyle (AL 368). |
| S8: deposit application order; dispute of the final bill | **Fixed / rightly deferred** | Oldest first, each penalty after its bill, worked in SCN-0224 (AL 419, 426). A dispute of the final bill is on the "Not yet written" line (AL 468). |
| N1 interest | Fixed | $3.78 (AL 410), checked below. |
| N2 UTC date; Sep 1 completion | Fixed | The Given says everything is keyed before 7:00 p.m. Central (AL 405). (b1) says a supervisor records completion "on or after Sep 1" (AL 412). |
| N3 turn-off reading; finding 19 wording | Fixed | AL 427, 466. |
| N4 two anchors for collections | Fixed | The cast row now says "30 days after the final bill's due date, or after the due date of the bill carrying the amount if that is later" (cast.md 26). SCN-0220's other reading, SCN-0224 and SCN-0225 all agree with it. |
| N5 contact type | Fixed | authorized agent (AL 373; cast BB-56). |
| N6 `canceled` spelling | Not changed | Prose only; harmless. |
| N7 PF-23 row | Fixed | cast PF-23. |

### Fable (round 30)

| Finding | State | Evidence |
|---|---|---|
| B1: SCN-0222 (b) reading the day before asked | **Fixed** | as Opus S3 above. |
| B2: SCN-0223 ignored -35's plan tariff | **Fixed** | The status line names -35 (AL 402). Gulf Plains' plan tariff is in the cast (cast.md 92): it breaks on one missed installment or new arrears after 10 days' grace, the whole balance then falls due, no one-time penalty. (b2) is worked from that row: the break is recorded on or after Sat Jul 17 with its evidence (P4c, tu 58621), $100.00 falls due, and $140.32 is sent to collections. |
| S1: SCN-0220's deposit question labelled settled | **Fixed (differently)** | It is now Open with Kyle under the 10-30 answer, not Ryan's default. That fits: the default (disputes.md 7) lists no deposit act, so the question is Kyle's "one balance" answer. |
| S2: no shared principle | **Fixed** | One rule, "owed", oldest first (cast.md 29). The case that separated the readings no longer separates them, because "owed" now includes amounts not yet due. |
| S3: SCN-0223 (a) Open, with the other reading's figures | **Fixed** | AL 410 is marked provisional, Open (1) is at AL 413, and the other reading is $165.38 (AL 411). |
| S4: medical hold | **Partial** | see new S1. |
| S5: blocked decision; finding 19; "$20 likely" | **Fixed** | AL 418, 419, 426, 427, 466. |
| S6, S7 | **Fixed** | as Opus S2, S1. |
| S8: SCN-0225's Jul 2 penalty; the $20 provisional | **Fixed** | $6.43 and $122.73 (AL 441). The $20 is in the status line's Open (AL 431) and marked "provisionally" (AL 439). |
| S9: (d) "as (b)" closed with a dispute open | **Fixed** | AL 367, 368. |
| N1 – N8 | **Fixed** | N1 AL 383; N2 AL 373; N3 ("in writing" dropped, AL 389); N4 AL 405, 412, 410; N5 AL 405; N6 AL 403; N7 AL 421, 426; N8 AL 468. |

### Codex (round 30)

| Finding | State |
|---|---|
| 1. Deposit pays future installments without Kyle | **Fixed** (AL 410 – 413) |
| 2. Plan tariff missing; unpaid final bill against current bills | **Fixed** ((b2), AL 412: "The final bill is a current bill") |
| 3. SCN-0222 timing | **Fixed** |
| 4. SCN-0225 Jul 2 penalty, $122.73 | **Fixed** |
| 5. SCN-0220 (d) paid but still open | **Fixed** (the other reading, AL 368; the provisional reading has nothing owed) |
| 6. SCN-0224 application order and Jul 2 penalty | **Fixed** (AL 426) |

## 2. Figures and weekdays (new or changed)

Every weekday is correct: May 2, 2027 Sun; May 12 Wed; May 20 Thu; May 25 Tue; May 28 Fri; Jun 1 Tue; Jun 2 Wed; Jun 5 Sat; Jun 7 Mon; Jun 8 Tue; Jun 9 Wed; Jun 10 Thu; Jun 11 Fri; Jun 14 Mon; Jun 15 Tue; Jun 16 Wed; Jun 17 Thu; Jun 25 Fri; Jun 27 Sun; Jul 1 Thu; Jul 2 Fri; Jul 6 Tue; Jul 7 Wed; Jul 17 Sat; Jul 18 Sun; Jul 20 Tue; Jul 31 Sat; Aug 1 Sun; Aug 2 Mon; Aug 31 Tue; Sep 1 Wed; Sep 4 Sat; Mar 1, 2027 Mon; Oct 1, 2026 Thu.

- **SCN-0220.** $125 − $45 = $80 ✓. The Jun 2 penalty base is $0 (the $80 was paid May 28; the $45 is protected) ✓. The 60th day from May 20 is Jul 18 ✓. (a) $45 + $30 = $75, refund $25 ✓. Other reading: $100 − $30 = $70; 10% × $45 = $4.50; $49.50; Aug 31 is 30 days after Aug 1 ✓.
- **SCN-0223.** $150 + $38.40 = $188.40 ✓. Interest: Oct 1 – Dec 31, 2026 is 92 days, 200 × 3% × 92 ÷ 365 = 1.5123, $1.51 ✓. Jan 1 – Jun 15, 2027 is 166 days, 200 × 2.5% × 166 ÷ 365 = 2.2740, $2.27 ✓. Total $3.78. The rates match the common section (AL 27). $203.78 − $188.40 = $15.38 ✓. Other reading: $203.78 − $38.40 = $165.38 ✓. (b2): 5% × $38.40 = $1.92 on Jul 7 ✓. Ten days' grace Jul 7 – 16, so the break comes Jul 17 ✓. $100 + $38.40 + $1.92 = $140.32 ✓. Jul 6 + 60 days = Sep 4 ✓. (c): the hold runs Jun 7 + 20 days = Jun 27 ✓.
- **SCN-0224.** Total owed Jun 9: $168 + $22 = $190 ✓. Oldest first: $85 + $8.50 + $6.50 = $100, leaving May's $53.50 ✓. Left $53.50 + $14.50 + $22 = $90 ✓. Jul 2: 10% × $75.50 = $7.55, never on a penalty ✓. $97.55 ✓. Jul 31 is 30 days after Jul 1 ✓.
- **SCN-0225.** 10% × $64.30 = $6.43 ✓. $116.30 + $6.43 = $122.73 ✓.

## 3. Built claims (tu last definitions)

- **The -35 plan tariff** (`payment_plan_tariff` v1 schema, tu 62735 ff.). Required terms: breach (missed_installments, new_arrears, late_current_bills), grace_days, on_breach.full_balance_due, one_time_penalty. The table comment says a break is recorded only once the grace has run (tu 63129). This matches SCN-0223's status line and (b2).
- **A breach for new arrears cites its evidence** (P4c, tu 58621) ✓, as (b2) says.
- **Execution checks in SCN-0224's status line** (`enforce_field_visit`, tu 57652). Refused once a covering decision has turned [F2h] (tu 57711). Refused when the premise is another customer's [F2g] (tu 57739). Must cite a live, eligible decision that covers the day (table comment, tu 57831) ✓.

## 4. Findings

### Blocking

None.

### Should-fix

**S1. SCN-0223 (c): the medical hold is placed against a bill that is not yet delinquent, so Gulf Plains could not grant it.**
(c) has GP-34 leave "its May bill unpaid" and its doctor's statement put a hold on Mon Jun 7 (AL 407). The Given dates that bill: issued Sat Jun 5, due Fri Jun 25 (AL 405). On Jun 7 it is two days old and not due.

§7.45(4)(H) protects a "delinquent residential customer". The request and statement "must be received by the utility not more than five working days after the date of delinquency of the bill" (law 322, 328 – 330). A bill "is delinquent if unpaid by the due date" (law 252). So the May bill becomes delinquent only on Jun 26. A Jun 7 request comes before there is any delinquency, and there is no disconnection to guard against. A test built from (c) would record a hold the law does not grant: the same defect round 30 found (Opus S5, Fable S4), moved rather than removed.

The source line also drops the condition. "(4)(H) (a medical hold: 20 days, with an installment agreement)" (AL 403) leaves out "delinquent" and the five-working-day window.

Separately, "follows (a) or (b)" has no amount. The agreement's sum and schedule are not given, so the (a) path (the deposit pays the agreement and the final bill) cannot be worked to a figure.

Fix: use the April bill. It was issued Wed May 5, due Tue May 25, and is delinquent from Wed May 26. The request and statement are received within five working days, e.g. Tue Jun 1. The hold runs 20 days, through Mon Jun 21, so it is still in force at the Jun 15 move-out. Give the April bill's amount and the agreement's terms (for instance, the April bill in two installments, with current bills paid). Then work (c)'s (a) figure in one line. Add "delinquent; asked within five working days" to the source line.

### Nits

- **N1. SCN-0220: the other reading's refund date differs from (a)'s.** (a) records the $25.00 refund as paid Thu Jun 17. The other reading says "$70.00 is refunded on Jun 14" (AL 368). Say "recorded as paid Jun 17" in both, or give the reason they differ.
- **N2. The cast's Pecan Flat "Deposit refund" row is unconditional, but part of it is open with Kyle.** It reads "whatever else is owed, oldest first" (cast.md 29). In SCN-0220, the deposit paying a sheltered disputed charge is provisional, pending SCN-0223's Open (1). Add "(provisionally, for an amount a dispute rule shelters: `account-lifecycle.md` SCN-0223's Open)" so a test author does not take it as settled.
- **N3. Gulf Plains' plan tariff in the cast omits one of the built schema's required terms.** The schema requires `late_current_bills` (tu 62790). The cast states missed installments, new arrears, grace, the whole balance on a break, and no one-time penalty. It is silent on late current bills. Add "late current bills: not a trigger (invented)", or a count, so the row can be loaded as the schema requires.
- **N4. SCN-0223 (b2): the plan balance falls due after the date that sets the referral.** The $100.00 plan balance falls due Jul 17, after the final bill's due date of Jul 6. Gulf Plains sends it to collections Sep 4, 60 days after the final bill's due date. That follows Gulf Plains' cast row as written. But Pecan Flat's row now counts from the later bill when that is later (cast.md 26). Under that rule Gulf Plains' referral would be Sep 15. If the difference is intended (each utility's own setting), one clause in the cast saying so would stop a reviewer flagging it later.
- **N5. SCN-0223 (b): the built plan row stays active after the move-out.** In (b) the plan's built enrollment row stays `active` with `is_disconnect_protective = true` on an account that holds no premise. One clause, such as "the row stays active; its protection has no premise to act on", would tell a test what to expect.

## Counts and verdict

Blocking 0; should-fix 1 (S1); nits 5 (N1 – N5).

**Verdict: ready, with S1 applied.**

All round-30 findings from all three reviewers are fixed, rightly deferred, or (one nit) harmlessly left. The one exception is the medical hold, which is only partly fixed. Its installment agreement is now there, but the hold is placed against a bill that is not yet due, so Gulf Plains could not grant it. S1 is a local change to (c)'s Given (use the April bill, received within five working days of its delinquency) plus one worked figure. It needs no further round.

The two scenarios that answer to Kyle now share one provisional rule and one question to him. Every new figure and weekday is correct. The new built claims hold in tu.sql. No edit contradicts the family's earlier scenarios: SCN-0218 now agrees with SCN-0220 on the deposit paying a disputed amount; the deposit and dispute families agree; and SCN-0215 and SCN-0183 agree with the amended collections row.
