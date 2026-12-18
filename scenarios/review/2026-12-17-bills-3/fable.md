# Review (Fable): "a bill's life", SCN-0193 – 0198, round 17 (confirmation)

Read-only review of `scenarios/bills.md` and `scenarios/cast.md` at commit c497af5, against the three round-16 reports, the changed text only (`git diff ddde37d c497af5`), `sql/tu.sql` (58,223 lines, last definitions), `periods-and-aging.md` SCN-0026 and 0034, `cancel-rebill.md` SCN-0004 and 0033, `account-lifecycle.md` SCN-0182 and its status table, the §7.45 text, and Kyle's 11-03 and 11-05 answers. Line numbers are `bills.md`'s unless another file is named.

**Verdict: ready.** Every round-16 finding is fixed or soundly departed from. Every changed figure and weekday recomputes. The new "collectible" definition gives the asserted result in each case the brief names, and it is the quantity the void reads in `tu.sql`. Both new "today" claims in SCN-0198 (c) hold. Nothing is blocking. One should-fix remains (finding 1: a question already with Kyle overlaps the fee half of the one left here; one sentence), and six nits. None changes a figure or an assertion, so none needs another round.

---

## Findings

### Should-fix

**1. SCN-0198 (c), the question for Kyle (line 165): its late-fee half overlaps a question Kyle already has and has not answered.**

- **Evidence:**
  - The money stream sent Kyle a question on 2026-11-28: once a late fee is written off, may it be charged again, or does it come back only as a recovery? (`application/kyle-brief-2026-11-28-written-off-late-fee.md`; DECISION-LOG `## 2026-11-28 (money, -26)`.)
  - It is still open: Ryan mirrored the collections patch with it open on 2026-12-16 (DECISION-LOG `## 2026-12-16 (money, -26)`), and gas-billing-memory has no answer (`wiki-ingestion-pending.md:1327`, "until Kyle answers").
  - Meanwhile the schema builds "only by its recovery" (`tu.sql:57553`, the function's description: what stands plus what is written off and not recovered is never more than the fee's amount).
  - Line 165 asks whether "the re-assessed $5.57" is "still written off, or a live debt again". For the fee, "a live debt again" is a written-off late fee charged again: the same money question in a new setting (a correction, where the earlier one was a returning customer).
- **Why it matters:** Kyle would be asked twice about one thing, and the two answers could disagree. A reader of this scenario also cannot tell that the provisional handling here is already what the schema builds.
- **Fix (one sentence in line 165):** say that whether a written-off late fee may be charged again is already with Kyle (sent 2026-11-28, unanswered), that this question adds the correction case and the bill's own $111.40, and that the provisional ("stay written off") agrees with what is built for the fee. When the question is sent, send it as a follow-up to that one.

### Nits

2. **Line 49 (SCN-0193's Rule sources)** still cites "Kyle 11-05 answer 5" for "on time is judged by the customer's date". Answer 5 says only that a reversed penalty never counts (GBM `kyle-decisions-2026-11-05-scenario-batch-2.md:18`). Round 16 (Opus S4) fixed the same citation at line 36 and left this one. Cite CI-058 and SCN-0034 for the customer's date, and answer 5 for the reversed penalty.
3. **Line 34 ("past due")**: "the end of the utility's period counted from the day the bill was first sent" leaves out the weekend move that line 131 applies (15 days from Mar 19 is Sat Apr 3, moved to Mon Apr 5). A test built from the table alone gets Apr 3. Add "moved as the tariff moves a due date". Line 32's "on or before the due date" relies on the same date; say "the date past due counts from".
4. **Line 31 ("collectible")**: "read as the void reads it" names the right quantity, but the void reads it live (`tu.sql:42957`, "Live, not as-of"), and the reading is at a money date and a recorded instant (line 27). Add "counting the entries dated and recorded by then".
5. **Line 165**: "neither the correction of a written-off bill nor the fee's re-assessment has a record today". The refused half is verified (the reversal). Whether a fresh $5.57 fee could be posted beside the written-off $6.32 is not said; if it could, the fee would stand twice. Say "the reversal is refused, so the re-assessment cannot be completed", or have the money stream confirm the second half with finding 1.
6. **Line 31's rule that a recovery's payment is applied to the bill** now also governs `periods-and-aging.md` SCN-0026 (a) and (c), which do not mention an application. The results agree (see the table below), but SCN-0026 should carry a one-line pointer so the two files say the same thing.
7. **Line 165, the question as Kyle would receive it**: the facts he needs (a $226.40 final bill, $100.00 paid by the deposit, $126.40 written off after 180 days, then a reading found 2.0 Mcf too high, $15.00) sit eight sentences above the question, between schema statements. Restate them in the question's own sentence so it can be pasted alone.

---

## Check 1: round 16's findings

| Round-16 finding | Status | Where |
|---|---|---|
| The late fee proposed for write-off at 159 days (Opus B1, Fable 4) | fixed: the bill on Sep 6 – 7, the fee on Sep 27, the account closing Sep 27 | 158, 160, 163; `cast.md:89` |
| The $40.00 recovery left the bill $40.00 collectible (Opus S1, Fable 2, Codex 1) | fixed: the payment is applied to the bill the day received, as a rule in the readings table | 31, 164 |
| Two figures for one "written off" reading; "the older of the two" (Fable 2, Opus N10) | fixed: "written off $86.40"; "the older debt (the bill, Mar 10, before the fee, Mar 31)" | 35, 164 |
| A courtesy reversal not subtracted; a reversed recovery (Opus S2, Fable 3, Codex 2) | fixed in the definition. Codex's worked assertions were not added; sound, since SCN-0004 and SCN-0026 (c) are the worked cases and both agree | 31, 35 |
| Bluebonnet's refund does not count delinquent occasions (Fable 1, Opus S3, Codex 3) | fixed: §7.45 counts occasions; Bluebonnet counts standing penalties and reads past due on the day | 36, 71, 76, 95 |
| Answer 5 cited for occasions (Opus S4) | fixed at 36, marked settled by rule; one leftover at 49 (nit 2) | 36 |
| "Paid on time" judged by the last payment only (Codex 4) | fixed: the payments dated by the due date, with credits and deposits applied by then, cover the bill | 32 |
| The Kyle question re-asked a ruled calculation; the agency figure (Opus S5, N5; Fable 5; Codex 5) | fixed: $5.57 stated as ruled, the agency figure settled by rule, one question left | 165 |
| The provisional records unstated (Opus S6, Fable 5) | fixed: no void, a non-blocking exception with the corrected figures, the two limits on recoveries, the collections step told, the account closed | 165, 176 |
| "Past due" and SCN-0196 (d)'s provisional disagreed; on time and occasion not covered (Opus S7, Fable 6) | fixed (nit 3 aside) | 34, 131 |
| For Bluebonnet the question is a setting, not law (Opus N6) | fixed: Kyle is asked §7.45 only; Bluebonnet's is a setting defaulting to his answer | 131 |
| The account stays closed while it owes (Opus N7, Fable 5) | fixed | 165 |
| The remaining nits (Opus N1 – N4, N8, N9, N11; Fable 7 – 15) | all fixed. Fable 10 (whether a write-off naming nothing is refused) is handed to the money stream, which is the right owner | 11, 13, 14, 27, 38, 125, 129, 139, 158, 177, 182; `cast.md:89`, `233 – 235` |

## Check 2: the changed text

**Figures, all recomputed.**

- SCN-0198 (a): $226.40 − $126.40 written off = $100.00 left of the charge; less $100.00 applied = nothing collectible.
- SCN-0198 (b): $100.00 + $40.00 recovered = $140.00 left; less $140.00 applied = nothing collectible; $126.40 − $40.00 = $86.40 written off.
- SCN-0198 (c): 2.0 × $7.50 = $15.00; $211.40; $111.40; 5% = 5.5700, $5.57. The void today reverses $226.40 − $126.40 = $100.00.
- SCN-0196 (d): $130.69 as in (b); 12 days from Mar 19 to Mar 31.

**Weekdays and counts, all right (Jan 1, 2027 a Friday).** Mar 31 + 180 days = Sep 27, a Monday. Sep 6 Mon (Labor Day), Sep 7 Tue, May 29 Sat (Mar 30 + 60), Oct 12 Tue, Nov 16 Tue, Mar 19 Fri, Mar 25 Thu, Apr 1 Thu, Apr 3 Sat, Apr 5 Mon, Apr 12 Mon.

**The new "collectible" definition against each case.**

| Case | By line 31 | The scenario says | Agree? |
|---|---|---|---|
| SCN-0198 (a) | $0.00; written off $126.40 | collectible nothing | yes |
| SCN-0198 (b) | $0.00; written off $86.40 | the same | yes |
| SCN-0198 (c), after today's void and rebill | the rebill: $211.40 − $100.00 = $111.40 | owes $111.40 again | yes |
| SCN-0004 (a $10.00 courtesy reversal on a $65.83 bill) | $55.83 | the charge has $55.83 left | yes |
| SCN-0026 (c) (the $50.00 recovery reversed, the payment standing) | $120.00 − $120.00 + $50.00 − $50.00 = $0.00 left, less $50.00 applied: $50.00 below nothing, a credit; written off $120.00 | a $50.00 credit, $120.00 written off again | yes |

**Against `tu.sql`.**

| Claim | Verdict | Evidence |
|---|---|---|
| The void reverses what is left of the charge: its amount plus the net of everything beneath it at any depth, so a recovery and a recovery's reversal are both counted | right | `tu.sql:42935 – 42968` (the walk is recursive); no later definition |
| Only a void's reversal, a returned payment, a recovery, an adjustment or a write-off may sit beneath an entry; an application never does | right | `tu.sql:42895 – 42897` |
| SCN-0033's reversal of the written-off fee is refused | right: the fee's $6.32 has a −$6.32 write-off beneath it; any further row beneath the fee takes the net outside zero to −$6.32, which the cap refuses; and only a recovery may name the write-off | `tu.sql:43222 – 43257`, `43148 – 43152` |
| A closed account reopens only to active, so GP-22's stays closed while it owes | right | `tu.sql:17802`; `account-lifecycle.md:75` |
| The account may close on Sep 27: nothing left to collect, the deposit's $0.00 refund recorded | right | `tu.sql:17807`; `account-lifecycle.md:19` |
| A non-blocking exception may be raised on a bill already sent (the provisional record) | right: only a delivery-blocking one is refused | `tu.sql:17522 – 17527` |

## Check 3: the two questions for Kyle

- **SCN-0198 (c)**: one question, where the money ends up (written off, or a live debt at the bill's own age). The provisional handling fails toward protection and is now stated as records a test can assert. Two points: finding 1 (the overlap) and nit 7 (the facts in the question's own sentence).
- **SCN-0196 (d)**: law only (§7.45(4)(A), "not less than 15 days after issuance", `tac7-45.txt:249 – 252`), answerable alone. Bluebonnet's side is rightly a utility setting. The provisional (nothing against the customer before Mon Apr 5) is protective.
- Nothing marked "settled by rule" is really Kyle's.

## Check 4: plain language

No table or column names in the new text. Status values appear only as the words a clerk sees; codes appear only as pointers.
