Review completed read-only. No report path was supplied; the full report follows.

1. **Blocking — SCN-0193, SCN-0194 and SCN-0196: the March bills omit the annual $1.00 pipeline safety fee.**  
   **Location:** `scenarios/bills.md:37`, `:55`, `:76`, `:124`.  
   **Evidence:** `scenarios/cast.md:78` requires the fee on Bluebonnet’s March bills. `scenarios/tax.md:143` explicitly excludes it from every tax base. These residential customers have no stated exemption.  
   **Fix:** Add the untaxed fee. The corrected totals are **$79.89**, **$103.06** and **$130.69**, respectively; the existing gas components and taxes are correct. Change SCN-0193’s full payment and open balance to $79.89. In SCN-0194, $53.06 remains after the $50 payment, so change the April 5 payment to $53.06 to preserve the intended full-payment case. If $52.06 remains the payment, April 5 leaves $1.00 unpaid and the bounce leaves $51.00.

2. **Blocking — SCN-0198(c): the claimed zero-dollar void does not follow from today’s implementation.**  
   **Location:** `scenarios/bills.md:160`.  
   **Evidence:** `sql/tu.sql:43560` computes the reversal from the original charge’s remaining amount. `sql/tu.sql:42957` derives that amount through reversal links, not payment applications or entries merely referencing the same bill. `sql/tu.sql:42878` permits a write-off to name a reversed entry but does not require it. The distinction is also demonstrated by the fully paid bill in `scenarios/cash.md:196`: its charge is still reversed in full.  
   **Fix:** Remove “which is nothing: the deposit and the write-off took it.” Specify the original charge, deposit settlement and whether the write-off reverses that charge or merely references the bill. Then compute the actual reversal and resulting account balance. A write-off referencing the bill alone does not consume the charge’s reversal capacity. The downstream claim that the correction charges the customer again in full must be recomputed from those records.

3. **Blocking — SCN-0196(a): a refused update does not automatically make the run post without that bill.**  
   **Location:** `scenarios/bills.md:123`; related built claims at `:9` and `:100`.  
   **Evidence:** `sql/tu.sql:17624` raises an exception when the blocked draft enters pending. It does not hold the bill, exclude it from a run or continue posting other bills. `sql/tu.sql:1715` describes held bills being excluded from posting, but that comment is a workflow contract, not an implementation of the posting operation.  
   **Fix:** Separate the database refusal from the core workflow. State that the core holds or explicitly excludes the blocked bill before posting eligible bills. If the scenario instead attempts the prohibited update, assert its failure and specify transaction boundaries; do not infer successful posting of the remaining run. Similarly, label exclusion of held bills as the core’s posting behavior rather than a demonstrated database guard.

4. **Blocking — Common section: issue checks do not run on every transition into an issued status.**  
   **Location:** `scenarios/bills.md:10`.  
   **Evidence:** The current guards at `sql/tu.sql:21031`, `:19531`, `:39664` and `:45300` return immediately when the old status is already issued. They also exempt a transition to void. The first-issue stamp at `sql/tu.sql:20610` excludes held-to-void discards.  
   **Fix:** Say that the checks run when a working bill first becomes issued, including the four bypass labels in SCN-0196(c), but not on issued-to-issued moves or a held bill’s void. This preserves the correct assertions in SCN-0197(e) and (f).

5. **Blocking — Common section and schema note: the history inventory is inaccurate.**  
   **Location:** `scenarios/bills.md:14`, `:65`, `:169`.  
   **Evidence:** `sql/tu.sql:12070` records excessive correction-chain depth in the bill’s history; the trigger is created at `:12091`. Thus history contains more than voids and exceptions. The final event-type constraint at `sql/tu.sql:17591` includes `status_changed`, but no dedicated `issued` type.  
   **Fix:** Include correction-chain-depth events in the description of today’s history. For the proposed issue event, explicitly choose either a newly added event type or the existing generic status-change event. Remove the claim that every proposed move already has its own type.

6. **Blocking — Schema note: the void’s stale payment flag is not “always false today.”**  
   **Location:** `scenarios/bills.md:166`; related claim at `:13`.  
   **Evidence:** `sql/tu.sql:43507` sets the flag from whether the stored status is paid or partial. Those labels remain permitted and can be assigned manually—the draft itself relies on this in SCN-0194 and SCN-0196. Also, `sql/tu.sql:17499` reads these labels when deciding whether a blocking exception may be raised, contradicting the claim that the void is their only reader.  
   **Fix:** Describe the flag as unreliable: false for a paid bill still marked sent, and true for a manually labelled paid/partial bill regardless of actual applications. Include the exception-admission guard in the dependency inventory before removing the labels.

7. **Should-fix — Proposed readings: “nothing left” needs distinct, testable meanings for settlement and write-off.**  
   **Location:** `scenarios/bills.md:25`–`:33`, `:158`–`:159`.  
   **Evidence:** `sql/tu.sql:44575` derives bill-line openness solely from line amounts and net applications. An ordinary ledger write-off does not change that calculation. SCN-0052 instead shows a write-off reducing the account balance (`scenarios/periods-and-aging.md:254`). SCN-0026 also permits a recovery to be reversed (`:184`).  
   **Fix:** Define separately the amount unpaid by applications, the amount currently written off and the collectible amount. State whether written-off bills remain “open” or “past due,” and ensure a write-off alone does not mean “paid in full.” Define recovered amounts net of their reversals. Give paid/part-paid readings an explicit issued, unvoided scope, and define on-time settlement when credits rather than a final payment clear the bill.

8. **Should-fix — Historical readings need explicit dates for applications, undos and knowledge.**  
   **Location:** `scenarios/bills.md:67`, `:86`–`:92`.  
   **Evidence:** `sql/tu.sql:44597` requires both a money date and a recorded instant. `scenarios/cash.md:361` separately dates the returned payment and its application undo. CI-058’s customer date determines timeliness, not when an application reduces a bill (`application/APPLICATION-CONTRACTS.md:334`; `scenarios/cash.md:439`).  
   **Fix:** State that the March 26 and April 5 payments arrive, post and are applied on those dates; that the return and application undo are dated and recorded April 12; and whether each historical assertion means “as known then” or “using today’s knowledge.” With those facts, SCN-0193’s posting/customer-date distinction and SCN-0194’s April 8 reading are sound, after correcting the amounts.

9. **Should-fix — SCN-0198(a): staying in collections depends on the unresolved late-fee branch.**  
   **Location:** `scenarios/bills.md:158`.  
   **Evidence:** The scenario leaves the $6.32 fee’s write-off optional, then says the account stays in collections. The cited account proposal allows collections-to-closed when the balance is written off (`scenarios/account-lifecycle.md:18`) and defines closed accordingly (`:19`).  
   **Fix:** Make the fixture definite. If only the bill is written off, state that the $6.32 fee remains owed and keeps the account in collections. If both are written off, assert closure once the other closing conditions are satisfied. Give the recovery case its corresponding account outcome.

10. **Should-fix — SCN-0198(c): Kyle’s correction question needs a complete money example and clearer alternatives.**  
    **Location:** `scenarios/bills.md:153`, `:160`.  
    **Evidence:** SCN-0191 supplies only the invented $126.40 remaining after the deposit (`scenarios/account-lifecycle.md:225`), not the gross charge or deposit amount. The current recovery guard requires a positive recovery against a negative write-off, and only a recovery may directly reverse a write-off (`sql/tu.sql:43143`). Therefore “enter the $15.00 as a credit to it” does not unambiguously describe reducing the write-off.  
    **Fix:** Supply the gross bill, deposit applied, write-off, remaining fee and zero-recovery assumption in the question itself. Describe each alternative by its resulting customer balance and remaining write-off, distinguishing a credit to the customer from a reduction of the write-off. Keep the substantive disposition with Kyle; correct the independently verifiable “today” claim first.

11. **Should-fix — The proposed transition table needs boundary cases before it becomes an enforceable contract.**  
    **Location:** `scenarios/bills.md:15`, `:19`–`:23`, `:35`, `:175`.  
    **Evidence:** The table allows held-to-draft, despite saying stored steps happen once and in order. Its prose says pending is reachable only from “the step before,” although the table allows both draft and held. It describes creation only by a run, while SCN-0073 explicitly includes a hand-started draft (`scenarios/date-tracking-and-immutability.md:98`). SCN-0089 also requires a correction increase with a separate later due date (`scenarios/cash.md:203`).  
    **Fix:** Treat hold/release as an explicit repeatable review detour and enumerate allowed predecessors consistently. Cover hand-created drafts and controlled pre-go-live imports. Prioritize executable cases for failed delivery/resending, consolidated parent/child bills and a correction with split due amounts; these determine how the proposed statuses and past-due reading work, rather than merely adding coverage later.

All stated weekdays and date intervals check out, including May 30 and September 7. The cast additions and README row are consistent. Deriving paid, partial, overdue and written-off readings is consistent with Ryan’s October 21 rule; the cited deposit conditions require payment history, not stored bill labels. Both Kyle questions concern genuine law or money disposition. SCN-0196(d)’s provisional protection through April 5 is consistent with its stated assumption; the earlier “posting, not mailing” ruling settles immutability, not that due-date interpretation.