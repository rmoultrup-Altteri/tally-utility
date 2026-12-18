**Verdict: not ready.** The rewrite fixes the March totals, the void calculation, and the principal “built versus core” errors. The remaining blocker is the recovery example’s conflict with the proposed collectible formula. The deposit-rule mapping also overstates what Bluebonnet counts.

Read-only review completed against the current files and the last applicable definitions in `sql/tu.sql`. No report file was written: the task supplies no report path, and the workspace is read-only. This is the full report, as requested.

**Numbered findings**

1. **Blocking — SCN-0198(b): the formula produces $40 collectible, contradicting the expected result.**

   **Location:** `scenarios/bills.md:31`, `:164`.

   The scenario records a −$40 payment and a +$40 recovery, but never applies that payment to the bill. Its stated collectible formula therefore gives:

   **$226.40 − $100.00 − ($126.40 − $40.00) = $40.00 collectible.**

   Line 164 instead says nothing is collectible and the account stays closed. The account’s ledger balance does remain zero, because the payment and recovery offset; that does not establish the bill’s proposed reading.

   **Evidence:** `scenarios/periods-and-aging.md:182` explicitly distinguishes the offsetting payment and recovery. `sql/tu.sql:44597` reads applications separately from ledger entries. This is the unresolved application question raised by Opus 6, Fable 7 and Codex 7.

   **Fix:** State whether the recovery payment is applied to the bill, with its application and recording dates. If it is, include that $40 in the formula and assert zero collectible. Otherwise define how recovered money reduces the bill’s collectible reading without an application. Ensure the payment cannot also pay another debt.

2. **Should-fix — The readings still omit courtesy reversals and recovery reversals.**

   **Location:** `scenarios/bills.md:31`, `:35`, `:156`.

   The collectible definition subtracts applications and unrecovered write-offs, but not a courtesy reversal against the charge. The common section expressly recognizes that kind of reversal at line 11. A bill reduced by such a reversal consequently reads too much collectible under the proposed formula.

   Likewise, “write-offs less their recoveries” does not explicitly restore the written-off amount when a recovery is reversed. SCN-0026(c) requires precisely that result: the full write-off returns, while the payment remains and produces an account credit.

   **Evidence:** `scenarios/periods-and-aging.md:172`, `:184`; `sql/tu.sql:42957` calculates the net of the whole reversal tree. The late-fee implementation explicitly handles recovery reversals and nested write-offs at `sql/tu.sql:57245`.

   **Fix:** Define the adjustments included in collectible, and define outstanding write-offs net of recoveries **and their reversals**, at both stated time coordinates. Add assertions for a courtesy reduction and a reversed recovery. This completes the unresolved portions of Fable 7 and Codex 7.

3. **Should-fix — Bluebonnet’s deposit condition is incorrectly described as a historical delinquency count.**

   **Location:** `scenarios/bills.md:36`, `:95`.

   Line 36 says “delinquent occasion” is what Bluebonnet’s route (a) counts; line 95 says this occasion is counted by that route. Bluebonnet’s stated conditions are distinct: no bill currently past due, a rolling limit on late penalties, and the returned-check and disconnect-notice conditions. They do not establish a separate historical delinquent-occasion counter.

   **Evidence:** `scenarios/cast.md:70`; Kyle’s answer 13 in `gas-billing-memory/application/kyle-decisions-2026-11-03-scenario-batch-1.md:27`. SCN-0034’s ruling concerns reversed **penalties**, not merging every deposit condition into one counter (`scenarios/periods-and-aging.md:48`).

   **Fix:** Keep the historical occasion reading for §7.45’s occasion test. For Bluebonnet, separately assert current past-due balance, countable late penalties, returned checks and disconnect notices. In SCN-0194(b), say the unpaid balance fails the current-past-due condition; any penalty has its own counting rule.

4. **Should-fix — “Paid in full on time” cannot generally depend only on the payment that finally cleared the bill.**

   **Location:** `scenarios/bills.md:32`.

   Customer dates and arrival dates can be out of order. For example, part of a bill could be paid with a late customer date, followed by a delayed check carrying an on-time postmark that clears the remaining balance. The proposed wording calls the whole bill paid on time because the clearing check was on time, even though part was paid late.

   **Evidence:** SCN-0098 separates customer dates from posting dates (`scenarios/cash.md:370`), and SCN-0102 separates timeliness from availability (`scenarios/cash.md:439`). The rewritten SCN-0193(c) correctly demonstrates that separation.

   **Fix:** Determine whether sufficient valid payments and other qualifying settlement amounts count by the due date, rather than examining only the last clearing transaction. State how credits and deposits participate. Continue to leave the returned-check consequence open under SCN-0084.

5. **Should-fix — SCN-0198(c) unnecessarily reopens the already-ruled penalty calculation.**

   **Location:** `scenarios/bills.md:165`, question (2).

   Asking whether the corrected debt and corrected penalty remain written off is a genuine money-disposition question. Asking whether the penalty is recalculated on the lower amount repeats SCN-0033’s rule, which this same paragraph cites.

   **Evidence:** `scenarios/cancel-rebill.md:264` requires reassessment on the lower amount; Kyle’s answer 1 in `gas-billing-memory/application/kyle-decisions-2026-11-05-scenario-batch-2.md:13`.

   **Fix:** Present **$5.57** as the corrected penalty amount under the existing ruling. Ask Kyle whether that amount remains written off or becomes collectible alongside the corrected principal. If the intended question is whether a written-off penalty can be revived, say that explicitly.

**Disposition of every round-15 finding**

References below are to the reviewers’ numbered findings. Line numbers are current `scenarios/bills.md` unless another file is named. “Partly fixed” identifies an outstanding issue or coverage gap, rather than requiring the reviewer’s exact suggested wording.

| Opus finding | Disposition | Current evidence |
|---|---|---|
| 1 — Void calculation | Fixed | 158, 165: gross bill and deposit supplied; $100 reversal and alternative $15 credit are correct. |
| 2 — Label readers/index | Fixed | 13, 171: all three readers, the unreliable payment note and due-date index identified. |
| 3 — Gate does not skip | Fixed | 120, 128: core holds first; database refusal is an error. |
| 4 — Held-bill exclusion | Fixed | 105, 115: expressly core behavior. |
| 5 — Write-off link optional | Fixed | 13, 155, 176: optional today, core responsibility and proposed enforcement stated. |
| 6 — Write-off/collectible readings | Partly fixed | 31–35, 164: initial write-off works; recovery conflicts with formula. Finding 1 above. |
| 7 — Late arrival, on-time payment | Fixed | 53, 71: actual late-arrival case and separate delinquency reading. Departure is sound; see below. |
| 8 — Bounce/delinquency history | Fixed | 36, 97: returned-check condition added; unresolved consequence explicitly deferred to SCN-0084. |
| 9 — Online settlement | Fixed | 91: card settles that day. |
| 10 — Issue-date question | Fixed | 131: posting ruling distinguished from due-date interpretation; workflow choice settled separately. |
| 11 — Protective correction handling | Fixed in substance | 165–176: corrected caps, refund protection and core correction prerequisite replace the former unsafe provisional. |
| 12 — Collections “written off” | Fixed as a scoped handoff | 13, 163, 178: lack of backing acknowledged; collections family owns the stage contract. |
| 13 — Recovery entries/allocation | Partly fixed | 163–164: both entries and oldest-first destination stated; application remains unspecified. |
| 14 — Account closure | Fixed | 163–164: both debts written off; account closes. |
| 15 — High-usage threshold | Fixed | 40, 108, 123; `cast.md:151`. |
| 16 — Reading boundary cases | Partly fixed | 27 supplies both coordinates; 21 handles unsent credit memos; 182 defers remaining readings. |
| 17 — History types/hold reason | Fixed | 14, 38, 116, 174. |
| 18 — Pending bypass path | Fixed | 120 explicitly includes it. |
| 19 — Good Friday | Fixed | 91 moves counter payment to March 25; calendar gap acknowledged at 182. |
| 20 — Day-after delinquency | Fixed | 34 expressly states the protective interpretation. |
| 21 — Unexplained K-22 shorthand | Fixed | Removed; money disposition now expressed in words at 165. |
| 22 — Threshold applies to any receivable | Fixed | 158; `cast.md:89`. |
| 23 — Database clock | Fixed | 51 explicitly requires a controlled clock. |

| Fable finding | Disposition | Current evidence |
|---|---|---|
| 1 — Missing annual fee | Fixed | 40, 66–67, 88–89, 129. |
| 2 — Void calculation | Fixed | 165. |
| 3 — Write-off link not required | Fixed | 13, 155, 176. |
| 4 — Account closure | Fixed | 163–164. |
| 5 — Three label readers | Fixed | 13, 171. |
| 6 — History inventory/types | Fixed | 14, 38, 174. |
| 7 — Reading definitions | Partly fixed | 27–35: credit-line and time-coordinate fixes work; findings 1–2 remain. |
| 8 — Arrival versus customer date | Fixed in the worked case | 32, 53, 71; general timeliness needs finding 4. |
| 9 — Bounce question already open | Fixed | 36, 97 defer it explicitly. |
| 10 — Settlement day | Fixed | 91. |
| 11 — Recovery versus live late fee | Fixed | 163 writes off both debts; 164 specifies oldest first. |
| 12 — Correction question/protection | Partly fixed | 165 supplies genuine money alternatives and protective caps; finding 5 narrows the question further. |
| 13 — Hold/core distinction | Fixed | 105, 120, 128. |
| 14 — Issue question, vendor delay, sending stamp | Fixed | 131, 175. |
| 15 — Transition boundaries and secondary labels | Fixed as scoped | 7, 20, 25, 171, 178. |
| 16 — Worked hold bill/leak policy/month end | Fixed | 116 works $119.10; unsourced leak liability removed; month-end case deferred at 182. |
| 17 — Final-bill date | Fixed | 158 uses March 10, matching SCN-0191. |
| 18 — Supervisor policy invented | Fixed | 158. |
| 19 — Good Friday | Fixed | 91. |
| 20 — Billing-period inconsistency | Fixed within this family | 40, 51, 78 use February 16–March 15. |
| 21 — GP-22 cast reference | Fixed | `cast.md:230`. |
| 22 — Database-role wording | Fixed | 142. |
| 23 — Plain language | Pass retained | No table or column names found in scenario prose. |

Fable’s additional unnumbered gaps are partly addressed: undelivered-by-design bills are covered at line 21; zero/negative bills, failed delivery, voided applications and open exceptions/disputes remain explicitly deferred at line 182.

| Codex finding | Disposition | Current evidence |
|---|---|---|
| 1 — Missing annual fee | Fixed | 40, 67, 89, 129. |
| 2 — Void calculation | Fixed | 158, 165. |
| 3 — Refusal versus automatic skip | Fixed | 105, 128. |
| 4 — First-issue-only checks | Fixed | 10, 12. |
| 5 — History inventory | Fixed | 14, 38, 174. |
| 6 — Unreliable payment flag/readers | Fixed | 13, 171. |
| 7 — Settlement/write-off definitions | Partly fixed | 31–35; findings 1–2 and 4 above remain. |
| 8 — Historical coordinates | Fixed for the worked paths | 27, 70, 91–97 state the coordinates and return/undo dates. |
| 9 — Late-fee branch/account state | Fixed | 163–164. |
| 10 — Complete correction question | Partly fixed | 158, 160, 165 supply the amounts and separate branch; finding 5 remains. |
| 11 — Transition boundaries | Partly fixed | 19–25 resolve hand drafts, held-to-draft and imports; delivery/consolidation/split-due cases remain deferred at 182. |

**Verification and departures from suggested fixes**

All worked charge components and taxes recompute correctly with half-up rounding:

| Case | Gas-line base | Taxes | Annual fee | Total |
|---|---:|---:|---:|---:|
| 7.4 Mcf | $77.92 | $0.78 + $0.19 | $1.00 | **$79.89** |
| 10.0 Mcf | $100.80 | $1.01 + $0.25 | $1.00 | **$103.06** |
| 11.8 Mcf | $116.64 | $1.17 + $0.29 | $1.00 | **$119.10** |
| 13.1 Mcf | $128.09 | $1.28 + $0.32 | $1.00 | **$130.69** |

The $53.06 remainder, $50 returned-payment reopening, $6.32 original penalty, $15 correction, $211.40 corrected bill, $111.40 unpaid corrected principal, $5.57 corrected penalty and $86.40 unrecovered write-off are correct.

All stated weekdays and intervals check out. March 10 + 20 days is Tuesday March 30; +60 days from that due date is Saturday May 29. March 10 +180 days is Labor Day, Monday September 6; automated proposal that day and human approval Tuesday September 7 are coherent. March 19 +15 days is Saturday April 3, moved to Monday April 5. The counter payment now avoids Good Friday.

The revised database claims are supported:

- System holds may omit a person: `sql/tu.sql:189`.
- Issue checks bypass issued-to-issued moves and held-to-void discards: `:21031`, `:19531`, `:39664`, `:45300`.
- The pre-delivery gate raises an error and does not skip a bill: `:17624`.
- The void uses the charge’s reversal tree, not applications: `:42957`, `:43560`; application persistence is documented at `:44615`.
- The three label readers and due-date index are correctly inventoried: `:43476`, `:43496`, `:17522`, `:6943`.
- History includes deep-chain events; its final type list has no dedicated issued event: `:12082`, `:17591`.

The author’s departure from Opus’s proposed retroactive “not past due” treatment is sound. SCN-0193(c) preserves the historical unpaid position while separately recognizing on-time payment and removing its delinquency consequence. That follows SCN-0102 without treating unreceived money as available.

Deferring the fully paid check’s later bounce to SCN-0084 is also sound; adopting a new retrospective delinquency rule here would preempt Kyle’s existing question.

SCN-0196(d) is a self-contained law/tariff question, with protective provisional handling through April 5. SCN-0198(c) now supplies a self-contained money example and protective recovery caps. Its remaining question should concern the disposition of the corrected debt and penalty, with the penalty calculation presented as already ruled.

The credit-line proposal is explicitly distinguished from today’s positive-line position and gives the expected $50 settlement for $60 of positive charges less a $10 credit. No new unsourced leak-liability rule remains. Plain-language requirements are met.

**Final verdict: not ready until the recovery/collectible contradiction and the remaining reading definitions are corrected.**