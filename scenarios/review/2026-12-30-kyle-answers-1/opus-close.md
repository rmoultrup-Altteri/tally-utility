# Closing check, round 50: commit 01158d7 (Opus)

`git diff 04b9cf2 01158d7`, leaving out `scenarios/review/`. Read only; no database was run. `AL` = `scenarios/account-lifecycle.md`.

**Verdict: ready, with one one-line fix to make first (C1).** The blocking finding and all seven should-fix are closed. No figure or date is wrong. The second message to Kyle matches the scenarios and is fit to send; C1 does not touch it.

## Open

### C1 (should-fix, new in this commit). `scenarios/bills.md:37` turns an open question into a ruling Kyle did not quite give
The old text: "A check that paid on time and bounced after the due date: **Open (Kyle)**". The new text: "is no payment, so the bill was past due from its due date (Kyle 12-30; `cash.md` SCN-0084)".
- **Attribution.** Kyle said a bounced check "is not a payment, so the 10% penalty posts as if the check had never come in", about a final check at Pecan Flat. Counting it as a *delinquent occasion* toward §7.45(5)(F)(ii)'s limit of two, which can hold back a Gulf Plains deposit, is a sensible extension but this stream's own. It is not labelled.
- **Too broad.** A check returned through the bank's own error does not count against the customer's deposit refund (`deposits.md` SCN-0045, settled by rule). The new sentence has no such exception.
- **Dated readings.** "Was past due from its due date" clashes with SCN-0194 (d) (`bills.md:98`): a reading for a day before the return "still says paid in full: the undo is dated Apr 12".

**Fix:** "…is no payment (Kyle 12-30, on the penalty), so the spell counts as a delinquent occasion once the return is recorded (*this stream's reading*), unless the bank's or the utility's own error caused it (SCN-0045); readings for days before the return are unchanged."

### Nits
- **C2.** The DECISION-LOG's list headed "to confirm with Kyle (K-32)" now holds three readings that neither K-32 nor the message asks: the cut-off ruling holding at Gulf Plains, a late sending never moving a due date earlier, and a new deposit not being the "additional" one. None needs asking: the first two follow from his words or protect the customer, and the third applies his answer. Say "recorded, not asked" for those three.
- **C3.** C-04 (`decisions.json`) still omits "or when it has left" from the ways service ends (part of my N2; the cast row is fixed).
- **C4.** Message question 13 (b) and K-32 (11) cite SCN-0004 for a courtesy credit "against a tariff fee". SCN-0004's $10.00 is a courtesy against a gas bill for a late service call, not against a fee. `service-orders.md:36` keeps such courtesies standing, so nothing conflicts, but the reference could make Kyle think that $10.00 is in question. Cite `service-orders.md` instead, or drop the number.
- **C5.** Message question 10 does not give the deposit's size, so Kyle cannot check the $44.62. Add "(the deposit and interest come to $203.78)".

## My findings

| Finding | State | Where |
|---|---|---|
| B1 due date stated three ways | closed | `bills.md:35` and `:132` and `HANDOFF.md:106` now all take the latest of the three, never earlier than printed; day-of-month cities covered |
| S1 stale "Open (Kyle)" | closed | `bills.md:40` |
| S2 SCN-0007's calendar months | closed | `deposits.md:23`; `AL:522`, `:525`; board (6) carries the caveat. The rolling limits over three years are stated as not worked |
| S3 voided final bill not asked | closed | `AL:259`, `:450 – 451`; K-32 (8); message Q6 |
| S4 "final bill" wording | closed | `AL:304`; K-32 (10); message Q12 |
| S5 stale lines | closed | `AL:288`, `:515` |
| S6 cast row and the penalty | closed | `cast.md:28` |
| S7 message gaps | closed | Q5, Q6, Q11, Q12, Q15. SCN-0007 is not mentioned to Kyle, rightly: both readings give Jan 5 there |
| N1 – N9 | closed, except N2's C-04 half (C3) | |

## New figures, dates and claims
- **Gulf Plains, SCN-0196 (d):** sent Thu Jan 7, 18 days to Mon Jan 25, unchanged; sent Wed Jan 13, + 15 = **Thu Jan 28**, not moved. Right.
- **$57.95:** 46.15 + 11.80 (SCN-0221 (a)'s first bill). Right; voided, $57.94.
- **SCN-0007:** twelve bills, Jan 15 – Dec 15, 2026, stand by Jan 5, 2027, when the deposit is also twelve months old. Both readings agree, as the text says.
- **Item 25 and board (7):** true. A partial return and a later application carry no link to a dispute, and nothing refuses them because one is open.
- **Item 26:** consistent with SCN-0190's account of the Texas row (`AL:201`). The platform does have a return reason for days after a non-payment disconnection (`sql/tu.sql:31560`), so the gap is in the law row, as item 26 says.
- **SCN-0220 (a):** "no close while part of the deposit is held" is built (`sql/tu.sql:17806`).
- `decisions.json` parses.

## The second message, question by question

| Q | Matches the scenarios | Note |
|---|---|---|
| Two replies | yes | |
| 1 – 4 plans | yes (SCN-0235, 0236, 0238) | |
| 5 billed months | yes | his Nov 3 words quoted correctly |
| 6 voided final bill | yes | figures and dates right |
| 7 interest at a city that pays none | yes | says plainly there is no provisional answer |
| 8, 9 bounced check | yes | |
| 10 final bill before installments | yes | C5 |
| 11 disputed bill, 0218 and 0229 | yes | |
| 12 two tariffs' wording | yes | |
| 13 fees and courtesy credits | yes | C4 |
| 14 – 17 left over | yes | 15 now gives the provisional answer and his earlier refusal |

None is already answered by a ruling on file. The figures lists are consistent; SCN-0228 now appears once.
