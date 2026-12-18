# Review: "a bill's life" (SCN-0193 – 0198), round 17 (confirmation) — Opus

Read-only. I checked `scenarios/bills.md` and `scenarios/cast.md` at c497af5 against the three round-16 reports. I checked them against `sql/tu.sql`, using the last definition of each function: `ledger_entry_remaining` 42957, `enforce_ledger_reversal` 43009 (with its cap at +214–245), `void_invoice` 43410 (it reverses at 43562), `enforce_late_fee_ledger` 57423, and the account-status guard 17802–17811. I also read SCN-0004 and SCN-0033 (`cancel-rebill.md`), SCN-0026 (`periods-and-aging.md`), the account status table (`account-lifecycle.md`), and the DECISION-LOG's 2026-11-25 entries. Line numbers are `bills.md`'s unless another file is named.

**Verdict: ready.** One should-fix remains, a phrase in the "on time" reading. It can be applied without another round. Every round-16 finding is fixed, or departed from soundly. Every new figure and weekday is right. The new "collectible" reading gives the right answer in each case the brief names. The two new "today" claims in SCN-0198 (c) hold in tu.sql. Four nits.

---

## 1. Round-16 findings: disposition

| Finding (round 16) | Now | Line |
|---|---|---|
| The late fee proposed at 159 days (Opus B1, Fable 4) | **Fixed** (Opus's option ii). The fee is proposed and approved Mon Sep 27, the account stays in collections until then, and closes Sep 27. `cast.md` §3 now counts the age "from the receivable's own date" | 158, 160, 163; `cast.md:89` |
| The $40.00 recovery left $40.00 collectible (Opus S1, Fable 2, Codex 1) | **Fixed.** The payment is applied to the bill, settled by rule as bookkeeping (where the money ends up is the same either way). The arithmetic is shown: 100.00 + 40.00 − 140.00 = 0 | 31, 164 |
| A courtesy reversal, and a reversed recovery, missing from "collectible" (Opus S2, Fable 3, Codex 2) | **Fixed.** Collectible is read from the charge's whole reversal tree, as the void reads it, less the applications. Below zero, it is a credit | 31, 35 |
| Bluebonnet's refund route said to count delinquent occasions (Opus S3, Fable 1, Codex 3) | **Fixed.** Only §7.45(5)(F)(ii) (Gulf Plains) counts occasions. Route (a) counts the late penalties that stand, and reads "past due" on the day it decides. SCN-0193 (c) and SCN-0194 (b) apply this | 36, 71, 76, 95 |
| Kyle's answer 5 cited for occasions (Opus S4) | **Fixed.** The point is now *Settled by rule (fail toward protection)*: the customer's date decides, by analogy with penalties, and §7.45 is silent | 36 |
| Re-assessing the penalty on the lower amount is already ruled (Opus S5, Fable 5, Codex 5) | **Fixed.** $5.57 is stated as SCN-0033's rule. The question asks only whether the amounts stay written off. The "today" sentence says the reversal is refused | 165 |
| For the schema 6 and the provisional disagreed; records unstated (Opus S6, Fable 5) | **Fixed.** The provisional is stated: the core does not void; it raises an exception that does not block delivery, recording $211.40 and $5.57; the recovery caps are the core's (the built cap is named); the collections step gets the corrected figures; the account stays closed | 165, 176 |
| "Past due" against the SCN-0196 (d) provisional (Opus S7, Fable 6) | **Fixed.** The past-due row names the later date while the question is open. (d) adds that a payment dated by Apr 5 is on time and the days before it are no delinquent occasion | 34, 131 |
| "Paid in full, on time" judged only by the payment that cleared the bill (Codex 4) | **Fixed in substance.** The test is now whether the payments dated by the due date cover the bill. The wording has a gap (finding 1) | 32 |
| Opus nits N1–N11 | All fixed. N5 (the agency figure) is now settled by rule. N6 makes Bluebonnet's meaning a setting that defaults to Kyle's answer, with Ryan's 2026-11-25 go-live rule cited, which exists (DECISION-LOG 2026-11-25). N7 is stated at 165 | 14, 11, 38, 125, 165, 131, 158, 27, 164, 182 |
| Fable nits 7–15 | All fixed: 11; 139 (the void in (d) aside); 158 (Labor Day: the core's run, a supervisor on a workday); 13 (whether a write-off naming nothing is refused is left to the money stream: a sound departure); 129; 177 ("$60.00 in charges"); `cast.md:89`; `cast.md:233–235`; 182 | — |

All departures are sound.

## 2. The changed text

**Figures (all correct).**
- SCN-0198 (b): (226.40 − 126.40 + 40.00) − (100.00 + 40.00) = **0.00** collectible. Written off: 126.40 − 40.00 = **86.40**.
- SCN-0198 (c): 5% × 111.40 = 5.5700, so **$5.57**. The other figures ($15.00, $211.40, $111.40, $100.00, $15.00 credit) are unchanged and right.

**Weekdays and day counts (all correct).**
- Mar 31 + 180 = **Mon Sep 27, 2027**. Mar 10 + 180 = Mon Sep 6 (Labor Day), approved Tue Sep 7.
- Nov 16 is a Tuesday, and so is Oct 12.
- Mar 19 + 15 = Sat Apr 3, moved to Mon Apr 5.

**The "collectible" reading against tu.sql and the scenarios.**
- **The tree it reads.** `ledger_entry_remaining` (42957) is the entry plus the sum of every row beneath it at any depth (`ledger_tree_ids`, found by the reversal link alone). The void reverses minus that (43562).
  - Applications are a separate table, so they are never in the tree.
  - The cap on reversals (+214–245 of `enforce_ledger_reversal`) keeps each tree's net between 0 and minus its entry.
  - So "the charge, net of everything filed beneath it, less the applications" is a well-defined figure. The reading is as of D while the void's read is live (nit N1).
- **SCN-0004.** 65.83 − 10.00 − 0 = **55.83** collectible. This is right; the old wording gave 65.83.
- **SCN-0198 (a).** 226.40 − 126.40 − 100.00 = **0**. It reads written off $126.40, and is neither paid in full nor past due. Right.
- **SCN-0198 (b).** **0** (above). Right.
- **SCN-0198 (c), voided.** "Collectible" is defined for an unvoided bill only, so it does not apply. Today's void reverses 100.00 (43562). See nit N2 on "owes $111.40, collectible".
- **SCN-0026 (c), the reversed recovery.** The charge is 120 − 120 + 50 − 50 = 0. Less the $50 now applied under the new rule, that is **−50**: "a credit owed to the customer". This matches SCN-0026 (c)'s $50.00 credit, and the write-off reads $120.00 again, which also matches.

**The new claims in SCN-0198 (c).**
- **"SCN-0033's reversal of the written-off fee is refused": holds.**
  - The fee's posting is +6.32 and its write-off −6.32 beneath it, so the tree nets to −6.32, its floor.
  - A full reversal (−6.32) would take the net to −12.64. The cap refuses that ("outside 0 to …", 43253).
  - `enforce_late_fee_ledger` lets a negative row in the fee's own tree through (57505–57520), so the refusal comes from the cap. The claim is right. For the schema 6 words it differently (nit N3).
- **"The account stays closed while it owes": holds.** "closed reopens only to active" (17802). The account table (`account-lifecycle.md:17`) lists "a correction of its final bill" among the moves from closed to final billed that are refused today. Under the provisional nothing is voided, so the account rightly stays closed.
- **Closing on Sep 27: allowed.** A move from collections to closed is not refused, and the deposit's $0.00 refund is recorded on Mar 10 (the deposit guard, 17807).

## 3. The two Kyle questions

- **SCN-0196 (d)** asks whether §7.45(4)(A)'s "not less than 15 days after issuance" counts from posting or from sending.
  - It is now a question of law only, on Gulf Plains' rule.
  - Bluebonnet's meaning of its own tariff is a setting that defaults to Kyle's answer. That is right under the go-live rule.
  - It can be answered alone, and money turns on it (the penalty).
  - The provisional protects the customer: not past due, no penalty and no collections step before Mon Apr 5, and an Apr 5 payment counts as on time.
  - Ryan's 10-14 ruling (posting makes a bill owed) is correctly distinguished.
- **SCN-0198 (c)** asks whether the corrected $111.40 and the re-assessed $5.57 stay written off, or become a live debt again at the bill's own age.
  - It is one question, with the figures given.
  - The provisional protects the customer: no void, the recoveries capped at the corrected figures, any excess refunded, the agency's figure lowered.
  - It is plausibly Kyle's as industry practice that sets a default affecting money (DECISION-LOG 2026-11-25). But a write-off does not forgive a debt, and the agency already pursues only the corrected figures (settled by rule). So the question should say what differs between the two answers (nit N4), or Kyle may read it as bookkeeping.

## 4. Findings

### Should-fix

**S1. Line 32, "on time": "cover the bill" reads as the bill's total. A bill lowered by a courtesy reversal and paid on time would then read "paid in full, late".**

- **Evidence:** in SCN-0004 the bill is $65.83 with a −$10.00 courtesy reversal naming its charge. Suppose $55.83 is paid with a customer date before the due date. Collectible is then 0 and nothing is written off, so the bill is paid in full. But $55.83 does not "cover the bill" ($65.83), so the bill reads late.
- **Also:** "the due date" here does not mention the provisional later date, which the past-due row (34) gives while SCN-0196 (d) is open. (d) states it for its own case.
- **Fix:** "*On time* if, counting only the payments whose customer date is on or before the due date (as the past-due row reads it), with the credits and deposits applied by then, nothing was collectible."

### Nits

- **N1 (31).** "Read as the void reads it": the void reads the tree live, under its lock (42971), but a reading is as of D. Say "the same tree, its rows counted as of D". This matters for SCN-0194 (d)'s "a reading for Apr 8, recorded at any time".
- **N2 (165).** "GP-22 then owes **$111.40** again, collectible": on the ledger, yes (226.40 − 100 − 126.40 + 6.32 − 6.32 − 100 + 211.40 = 111.40). But by the new reading the rebill shows $211.40 collectible until the core moves the deposit's $100.00 application to it. Say "the account owes $111.40; the rebill reads $111.40 collectible once the core moves the deposit's application".
- **N3 (For the schema 6, 176).** "The re-assessment of a written-off late fee is refused, nothing being left of it." It is the full reversal SCN-0033 requires that the cap refuses. A new late-fee charge for $5.57 under a new collections decision is not refused (one charge per decision, 56946), but it would stand beside the unreversed $6.32 write-off. Say "the reversal that SCN-0033 makes before re-assessing is refused, nothing being left of the fee", as line 165 already says.
- **N4 (165), the Kyle question.** Add one clause on what differs between the answers. For example: whether the utility's own collection acts and the aging resume on the $116.97, or only the agency pursues it, and whether the bad-debt figures already reported are restated. A write-off does not extinguish the debt, and the agency's figure is already settled, so without this clause the question can read as bookkeeping.

## 5. Plain language

There are no table or column names in the scenario text. Backticks hold only scenario file names. Codes appear only as pointers (CI-, SCN-, §, Kyle answer numbers), and "R-U" is the cast's rate code. The new text describes effects in words ("the cap refuses", "closed reopens only to active").

**Verdict: ready**, with S1 applied (one phrase). The nits are optional.
