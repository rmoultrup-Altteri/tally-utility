# Fable review: account's life SCN-0220 – 0225, round 31 (narrow confirmation, 2026-12-29)

Object: commit 6f4b642 (`scenarios/account-lifecycle.md` SCN-0220 – 0225, findings 16 – 19, the "Not yet written" line; `scenarios/cast.md` Pecan Flat's two rows, Gulf Plains' plan tariff paragraph, the BB-56, PF-22 and PF-23 rows). Checked against round 30's three reports, `sql/tu.sql` last definitions, the family's earlier scenarios (0183, 0186, 0187, 0191, 0215, 0218) and `cast.md`. `AL` = account-lifecycle.md.

**Verdict: ready**, with one should-fix that is a change of dates in one case (SCN-0223 (c)) and needs no further round. Blocking 0, should-fix 1, nits 5.

---

## Round 30 findings: status

### Opus

| Finding | Status | Evidence |
|---|---|---|
| B1 two opposite deposit rules; SCN-0220 settled a money question by rule | **Fixed** | SCN-0220 and SCN-0223 now state the same provisional rule (credits are one balance, Kyle 10-30 answer 1), both marked provisional, one question to Kyle covering both (SCN-0223 Open (1); SCN-0220 status line points at it). Cast row now "the final bill and whatever else is owed, oldest first". "A refund is never held back" is no longer used as the reason. |
| B2 a keyed-high reading also starts the final bill | **Fixed** | The dispute is now a $45.00 after-hours reconnection charge (cast §1: $45 after hours); a correction moves no reading. (c) is consistent: May bill corrected to $80.00, the $45.00 the deposit paid is a credit refunded. |
| S1 SCN-0221 (c) settled a question with Kyle | **Fixed** | Status line carries the Open (batch 10, question 12); (c) marked provisional; "Settled by law" dropped. |
| S2 SCN-0222 (a) who pays for the newcomer's gas | **Fixed** | Rule carries "Open (Kyle, SCN-0186)"; (a) marked provisional. |
| S3 SCN-0222 (b) impossible timing | **Fixed** | GP-32 agrees Tue Jun 8 to end Wed Jun 9; new (c) covers being asked on Jun 10 (end Jun 10, GP-33 from Fri Jun 11); the rule says a date is never brought forward to a day already past. |
| S4 SCN-0223 rule ends every protection, (b) keeps the plan | **Fixed** | The rule now splits a plan into its protection (guards nothing after the last premise) and its schedule (goes on, provisionally); the enrollment stays one active record. |
| S5 medical hold "instead of a plan" | **Partial** | The hold now has its installment agreement and its 20 days (Jun 7 – Jun 27). But the bill it rests on is not delinquent: see S1 below. |
| S6 SCN-0224, May 10 passed with no cut-off | **Fixed** | Given: the April notices had not run by May 10 (first sent May 12, invented); no cut-off, no $20.00. |
| S7 referral to collections with the dispute open | **Fixed (as far as needed)** | Under the provisional rule nothing is owed in (d), so no referral. In "the other reading" the referral is stated plainly and flagged as beyond SCN-0176's departure, "to be added to it". |
| S8 application order of a short deposit; a dispute of the final bill itself | **Fixed / rightly deferred** | SCN-0224: oldest first, each penalty after its bill, worked ($85.00, $8.50, $6.50; $90.00 left; Jul 2 penalty $7.55). The dispute of the final bill is carried in "Not yet written". SCN-0223 has no short-deposit case (nit N4). |
| N1 – N7 | **Fixed** (N6, the spelling of the built code, left as prose: fine) | Interest worked to Jun 15, $3.78; "keyed before 7:00 p.m. Central"; "on or after Sep 1"; the execution cites its Jun 10 turn-off reading; finding 19 reworded; the cast's collections row has one rule (the later of the two due dates); BB-56 an authorized-agent contact (`sql/tu.sql:2813` has the value); PF-23's row dated. |

### Fable

| Finding | Status | Evidence |
|---|---|---|
| B1 SCN-0222 (b) unreachable | **Fixed** | As Opus S3. |
| B2 SCN-0223 stopped at -33; the plan tariff decides outcomes | **Fixed** | Status line and section intro cite -35; Gulf Plains' plan tariff added to `cast.md` §3 (invented): one missed installment or any new arrears, 10 days' grace, whole balance due on a break, no one-time penalty; (b2) works the unpaid final bill as new arrears, break on Jul 17 or after, $100.00 falling due; the Open (2) is asked knowing the tariff speaks only of a break. Matches the built document (`sql/tu.sql:62740 – 62830`) and the breach causes (`:58309`, evidence required for new arrears `:58621`). One term missing from the cast row: nit N1. |
| S1 SCN-0220 a money question labelled settled | **Fixed** | Now provisional and Open. Sent to Kyle rather than Ryan: nit N3. |
| S2 no single rule for what a deposit pays | **Fixed** | One rule: everything owed, due or not. The separating case I asked for is moot under it. |
| S3 SCN-0223 (a) should be provisional | **Fixed** | Marked provisional; the other reading given with its figure ($165.38). |
| S4 medical hold | **Partial** | As Opus S5; see S1 below. |
| S5 SCN-0224 (b) and finding 19 | **Fixed** | (a) records the decision blocked; (b) is conditional on the core still recording an eligible decision; "likely to follow" replaced by "provisionally no $20.00"; finding 19 reworded. The built check holds (`sql/tu.sql:57706 – 57713`). |
| S6 SCN-0222 (a) | **Fixed** | As Opus S2. |
| S7 SCN-0221 (c) and the supervisor flag | **Fixed** | The flag is raised (SCN-0191 (c)); served "whatever the supervisor finds", provisionally. |
| S8 SCN-0225 Jul 2 penalty and the amount sent | **Fixed** | $6.43 on Jul 2, $122.73 sent Jul 31; the $20.00 late fee and the fees in the base listed as open in the status line. |
| S9 SCN-0220 (d) "as (b)" | **Fixed** | (d) has its own ending under both readings. |
| N1 – N8 | **Fixed** | (d) of SCN-0221 dated; "records no debt of the contact's"; "in writing" dropped; May's bill paid Jun 10, the $1.92 and the interest worked; the UTC line; (2)(D)(i); the May 10 note and the order of application; the three unwritten cases listed. |

### Codex

| Finding | Status | Evidence |
|---|---|---|
| 1 (blocking) early payoff from the deposit needs Kyle | **Fixed; one part rightly declined** | Open (1) now covers it and (a) is provisional. Codex asked for a provisional that does not hold back the refund; the author kept "the deposit pays" because it follows an answer Kyle already gave (10-30, answer 1) and gave the other reading's figure. That is the defensible provisional. |
| 2 the plan tariff | **Fixed** | As Fable B2. |
| 3 SCN-0222 timing | **Fixed** | As Opus S3. |
| 4 SCN-0225 July penalty | **Fixed** | $6.43, $122.73. |
| 5 SCN-0220 (d) paid but still open | **Fixed** | Stated in the other reading; under the provisional rule nothing is owed. |
| 6 SCN-0224 allocation | **Fixed** | As Opus S8. |

---

## New findings

### Should-fix

**S1. SCN-0223 (c): the medical hold rests on a bill that is not yet late.** (AL, SCN-0223 Given and When (c).) The Given has May's bill issued Sat Jun 5 and **due Fri Jun 25**. (c) puts the hold on Mon Jun 7 "with an installment agreement for the May bill". On Jun 7 that bill is two days old and eighteen days from its due date; GP-34 moves out Jun 15 before it ever falls late. §7.45(4)(H) protects "a delinquent residential customer", and counts the request's deadline from "the date of delinquency of the bill" (`application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt:321 – 334`). There is nothing to hold off on Jun 7 and no late bill for the agreement to cover, so a test built from (c) creates a hold the rule would not call for. This is what remains of round 30's medical-hold finding (I asked for "the delinquent bill").

Fix, dates only: rest (c) on the **April** bill. Issued Wed May 5, due Tue May 25, unpaid; the request and the doctor's statement received **Fri May 28** (inside five working days of May 25; Mon May 31 is Memorial Day, so the last day is Wed Jun 2); the hold runs 20 days, through **Thu Jun 17**, so it is in force at the move-out on Jun 15; the installment agreement is for the April bill; the transfer sentence then ends "to its end on Jun 17". If the April bill's 5% penalty is not wanted in the figures, say (c)'s amounts are not worked.

### Nits

- **N1. `cast.md` §3, Gulf Plains' plan tariff.** The built tariff document requires three break terms: missed installments, new arrears, and late current bills (`sql/tu.sql:62784 – 62792`). The cast row states the first two. Add "late current bills: not a trigger" (or a count), so a test can build the row.
- **N2. SCN-0223 Given.** "It pays the April, May and June installments and every current bill, May's (issued Sat Jun 5, due Fri Jun 25) included, on Thu Jun 10" reads as if everything was paid on Jun 10, which would make the April installment ten weeks late. Say "each on its day, and May's bill … on Thu Jun 10".
- **N3. SCN-0220's question goes to Kyle only.** The platform dispute default is Ryan's ruling (`cast.md` §1, Bill disputes row). Whether that default leaves a sheltered amount out of a deposit's reach is partly a question about his default; name him beside Kyle in the Open, or say Kyle's answer on credits decides it.
- **N4. SCN-0223 has no case of a deposit smaller than the plan plus the final bill** (Opus S8, first bullet, second half). SCN-0224's order (oldest first) is stated as Pecan Flat's reading; one sentence in SCN-0223's rule saying the same order applies at Gulf Plains (as SCN-0187 (c), "the January bill first") would close it.
- **N5. SCN-0218's last bullet** still says a rule that shelters the amount is "not written here"; the platform-default case is now SCN-0220. Add the pointer. Also SCN-0223's Open (2) cites "§7.45(2)(D)" where the Sources line now says (2)(D)(i).

---

## Arithmetic and weekdays of the new figures: all correct

- **Weekdays (2027):** May 2 Sun, May 20 Thu, May 25 Tue, May 28 Fri, Jun 1 Tue, Jun 2 Wed, Jun 5 Sat, Jun 7 Mon, Jun 8 Tue, Jun 9 Wed, Jun 10 Thu, Jun 11 Fri, Jun 14 Mon, Jun 15 Tue, Jun 16 Wed, Jun 17 Thu, Jun 25 Fri, Jun 27 Sun, Jun 28 Mon, Jul 1 Thu, Jul 2 Fri, Jul 6 Tue, Jul 7 Wed, Jul 17 Sat, Jul 18 Sun, Jul 20 Tue, Jul 31 Sat, Aug 1 Sun, Aug 2 Mon, Aug 31 Tue, Sep 1 Wed, Sep 4 Sat; Mar 1 Mon; Oct 1, 2026 Thu.
- **SCN-0220:** $125.00 − $45.00 = $80.00; deposit pays $45.00 + $30.00 = $75.00, refund $25.00; other reading $100.00 − $30.00 = $70.00, 10% × $45.00 = $4.50, $49.50, Aug 31 = Aug 1 + 30; Jul 18 is the 60th day counting May 20 as the first.
- **SCN-0223:** interest 200 × 3% × 92 ÷ 365 = 1.5123, $1.51 (Oct 1 – Dec 31, 92 days); 200 × 2.5% × 166 ÷ 365 = 2.2740, $2.27 (Jan 1 – Jun 15, 166 days); $3.78, each span rounded on its own as SCN-0187 (c) does. $150.00 + $38.40 = $188.40; $203.78 − $188.40 = $15.38; other reading $203.78 − $38.40 = $165.38. (b2): 5% × $38.40 = $1.92; grace Jul 7 – 16, break Jul 17 or after; $38.40 + $1.92 + $100.00 = $140.32; Sep 4 = Jul 6 + 60. The hold's Jun 27 = Jun 7 + 20.
- **SCN-0224:** $85.00 + $60.00 + $8.50 + $14.50 = $168.00; + $22.00 = $190.00; deposit $85.00 + $8.50 + $6.50 = $100.00; left $53.50 + $14.50 + $22.00 = $90.00; Jul 2 penalty 10% × $75.50 = $7.55; $97.55; Jul 31 = Jul 1 + 30.
- **SCN-0225:** $116.30 + $6.43 = $122.73; Jul 31 agrees with the cast's revised rule (the later of the two due dates is the final bill's, Jul 1).

## No new contradiction found in

- The cast's revised collections rule against SCN-0183, SCN-0215 and SCN-0225 (all still count from the final bill's due date, which is the later date in each).
- SCN-0220's rule against `deposits.md` SCN-0009, SCN-0187 (c) (same Kyle answer, same use), SCN-0218 (same outcome at Bluebonnet) and the disputes default (it shelters from the penalty and a disconnection; a payment can reach a protected amount).
- SCN-0221 (d) and SCN-0222 against SCN-0186's rule and the day convention.
- Built claims added this round: the plan tariff's terms and the "break only once the grace has run" (`sql/tu.sql:62740 – 62770`, table comment `:63129`); a breach for new arrears cites its evidence (`:58621`); a hold names an installment agreement that is the same customer's payment plan (`:58420 – 58430`); an execution is refused once a live order decision has turned blocked (`:57706 – 57713`); dispute outcomes sustained / adjusted (`:54099`); the authorized-agent contact type (`:2813`).
