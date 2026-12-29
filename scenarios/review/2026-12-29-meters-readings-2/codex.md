Round 19 review of commit `e63cc4c` and the current scenario text. Static, read-only review against the last applicable schema definitions and recorded rulings. No files changed and no database tests run.

The round-18 findings are addressed as follows:

| Round-18 finding | Assessment | Result |
|---|---|---|
| 1. Cycle-meter deletion already refused | **Right** | Existing retention protection is now distinguished from proposed status guards. |
| 2. Premise attribution reversed | **Partial** | Deployment-first attribution is corrected, but caller-supplied premises remain omitted. Finding 7 below. |
| 3. Released → pending review missing | **Right** | Explicitly added and exercised by SCN-0200(e). |
| 4. Replacement disposition did not exclude | **Right** | The table, scenario and schema note now include “manual read entered” and “read corrected.” |
| 5. Invalid ordinary insertion destination | **Right** | *Reviewed with exception* removed from ordinary insertion destinations. |
| 6. Earlier stored-replacement instruction | **Right** | SCN-0172(a) and SCN-0139(a) now distinguish today’s core write from the proposed database-maintained value. |
| 7. Automatic approval overstated as built | **Right** | SCN-0199 separates core automation from database guards. |
| 8. Historically consumed exception gap | **Partial** | Current coverage and proposed prohibition are accurate; the requested re-release refusal case is still absent. |
| 9. Redeployment dates and return case | **Partial** | Explicit dates and a successful return added; the indirect policy-bypass case remains absent. Finding 9. |
| 10. Voiding and replacement consequences | **Partial** | Final voiding and billing exclusion are explicit, but replacement chains and consumed readings conflict with the proposed contract. Findings 3–5. |
| 11. Missing fixture facts | **Partial** | Stale stored read and failed-access history fixed; GP-26 still lacks its estimate history. Finding 8. |
| 12. Cycle contract underspecified | **Partial** | Transitions, cancellation, completion and supplemental-read handling clarified; partial billing remains undefined. Finding 8. |
| 13. Migration costs understated | **Right** | Changed contracts and reconciliation of loaded/test records are explicit. |
| 14. Failure allegedly retained in final status | **Right** | Test history and missing status-move history are correctly distinguished. |

1. **Blocking — SCN-0202(e): the claimed estimate-cap bypass does not occur.**

   **Location:** `scenarios/meters-and-readings.md:108,111–120`, with the broader claim at line 25.

   GP-27 already has two validated estimates. Inserting its third pending estimate raises the cap exception immediately. Marking that reading *voided* afterward neither removes nor resolves the exception, so approval is refused.

   There is also an independent first-approval check: the stored streak plus this estimate reaches three, requiring a resolved override or field order regardless of the reading’s second status.

   **Evidence:** [sql/tu.sql:17343](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17343), [sql/tu.sql:17363](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17363), [sql/tu.sql:17293](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17293).

   The status filter at line 17353 applies to **other pending estimates** counted when a new estimate arrives. It does not exclude the newly inserted estimate itself or replace the approval guard.

   **Fix:** Make the current result “void label accepted; approval refused.” If illustrating the pending-count weakness, construct a separate case with other unvalidated estimates and distinguish insertion-time exception detection from approval-time enforcement.

2. **Blocking — The correction-window rule is neither faithful to the recorded ruling nor internally consistent.**

   **Location:** `scenarios/meters-and-readings.md:38,48,129,133,138,140,185`.

   Kyle’s R-37 computes the window from the applicable terms and targets the defective meter’s readings **across every deployment and occupant**, including relocation. It does not introduce a “same premise, no other meter between” boundary.

   The existing core specification selects the earliest qualifying deployment overlapping the window, subject to the evidence fence, and applies corroboration for refunds. It explicitly identifies part of that interpretation as an unanswered question for Kyle.

   The example also contradicts its own proposed rule: M-5101 has a spare installed between its two deployments, yet SCN-0203(c) retains June 1, 2024 under a rule requiring no intervening meter. Finally, a deployment bound is not the complete correction window; the other window terms still apply.

   **Evidence:** [Kyle’s R-37:69]( /Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-09-23-a2-override-and-cause-freeze.md:69), [application/a2-rules-for-the-core.md:230](/Users/ryanscomputer/code/tally-utility-scenarios/application/a2-rules-for-the-core.md:230), [application/a2-rules-for-the-core.md:268](/Users/ryanscomputer/code/tally-utility-scenarios/application/a2-rules-for-the-core.md:268), [sql/tu.sql:23744](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:23744).

   **Fix:** Separate deployment bookkeeping from correction calculation. Preserve the established window terms, evidence fence and meter-wide scope. Remove the new uninterrupted-installation rule or mark it **Open for Kyle**, because it changes which historical charges are corrected. Rewrite the spare-meter example accordingly.

3. **Blocking — Blanket exclusion of replaced readings contradicts the preserved consumed-reading workflow.**

   **Location:** `scenarios/meters-and-readings.md:46,74,182`; `scenarios/bills.md` SCN-0196(b).

   The proposed table says a replaced reading “is excluded,” while retaining the existing transitions except for the specified released-to-review addition. But a consumed reading cannot move from *locked* or *void released* to *excluded*.

   SCN-0199(d) explicitly says a wrong reading remains *void released* while its replacement is billed. The revised SCN-0196(b) preserves that same outcome. Thus the proposal gives two incompatible expected review statuses for the same replaced, consumed reading.

   **Evidence:** [sql/tu.sql:55290](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55290), [scenarios/meters-and-readings.md:74](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:74), [scenarios/meters-and-readings.md:46](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:46).

   **Fix:** Restrict automatic exclusion to unconsumed readings and define the required path for already released ones. Preserve consumed readings’ historical review statuses while preventing their future reuse after replacement. Add assertions for replacement before billing and after a bill’s void.

4. **Blocking — Replacement chains can remove replacement status from an earlier superseded reading.**

   **Location:** `scenarios/meters-and-readings.md:46–47,184`.

   Consider B replacing A, then C replacing B. Under the proposal, B becomes excluded. A’s replacement status must consequently clear because its direct replacement, B, is now excluded—even though C continues the correction chain.

   Exclusion may keep A out of billing temporarily, but the retained *excluded → pending review* transition leaves its eventual treatment ambiguous. Clearing *replaced* when an erroneous replacement is voided also does not specify whether or how the original returns to use.

   **Evidence:** The interaction between the exclusion rule and the direct-pointer predicate at [scenarios/meters-and-readings.md:46](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:46); Kyle’s insert-and-supersede requirement at [D-5:361](/Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-08-18-coda-items.md:361).

   **Fix:** Define effective replacement through a chain, the treatment of an erroneous replacement, and whether an original may be restored. Add A → B → C and “B voided” cases, asserting both status and billing eligibility. One canonical pointer remains appropriate; the missing part is its operational meaning.

5. **Should-fix — The disputed precedent does not establish the claimed automatic equivalence, and status precedence is missing.**

   **Location:** `scenarios/meters-and-readings.md:42,47`; `scenarios/disputes.md:90`.

   Today’s dispute guard constrains entering and leaving *disputed*, and the deferred check requires leaving it after the final dispute closes. These guards do not automatically set the status whenever an open dispute exists.

   The proposal also requires *replaced* exactly while a live replacement names the reading, while retaining the refusal to leave *disputed* while a dispute remains open. A replacement entered before the final dispute closes therefore creates competing requirements for one stored value.

   **Evidence:** [sql/tu.sql:55431](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55431), [sql/tu.sql:55479](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55479), [scenarios/disputes.md:90](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:90).

   **Fix:** Describe the precedent accurately and define precedence or transaction requirements for replacement during an open dispute. Keeping a database-maintained replacement value is a defensible engineering choice, but its invariant must cover overlapping facts.

6. **Blocking — The unreviewed-read setting’s new meaning is not settled by the lock guard.**

   **Location:** `scenarios/meters-and-readings.md:23,53,187`; `scenarios/cast.md:153`.

   The lock guard establishes that an unapproved reading cannot be locked directly. It does not determine whether the core should hold that customer’s bill, generate an approved estimate, or perform another explicitly authorized review workflow.

   The existing setting describes *skip unreviewed* as proceeding with estimates. The new Bluebonnet fixture instead holds the affected bills. Schema note 8 additionally leaves two alternatives—redefine *proceed with a warning*, or remove it—while asserting that no utility loses a choice.

   **Evidence:** [sql/tu.sql:4775](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4775), [sql/tu.sql:55307](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55307), [scenarios/cast.md:153](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:153).

   **Fix:** Preserve the approval gate, but put the setting’s supported meanings and retirement decision with **Ryan**. Distinguish “skip and estimate” from “hold the bill,” record Bluebonnet’s selected policy, and choose one expected outcome before writing tests.

7. **Blocking — SCN-0204(a) still overstates premise attribution.**

   **Location:** `scenarios/meters-and-readings.md:36,153`.

   “Every reading” after the edit goes to the first house is false. A caller-supplied premise passes through unchanged. For derived premises, removal/final readings first prefer a deployment closed on the reading date; ordinary readings then use the covering deployment, with the meter’s premise as fallback.

   **Evidence:** [sql/tu.sql:12901](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:12901).

   **Fix:** Specify an ordinary reading inserted without a supplied premise in SCN-0204(a). Qualify the common description and separately state the caller-supplied and removal/final-read cases.

8. **Should-fix — Some expected outcomes still lack enough facts for deterministic tests.**

   **Location:** `scenarios/meters-and-readings.md:46,49,165–173,192`.

   GP-26 now has a last actual date and first-miss history, but no same-month-last-year readings or usage. Naming Gulf Plains’ estimation method does not establish the estimate the core should create.

   The cycle also has no defined billing-completion condition when one captured reading remains unapproved or one customer’s bill waits. “By the run that bills it” does not distinguish partial completion from completion of the whole cycle; that case is expressly deferred at line 192.

   Finally, the proposed refusal of exceptions on historically consumed, re-released readings has no executable scenario.

   **Evidence:** [scenarios/cast.md:147](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/cast.md:147), [scenarios/meters-and-readings.md:165](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:165), [sql/tu.sql:17149](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17149).

   **Fix:** Supply GP-26’s historical estimate inputs and identify its resulting estimate; define and exercise partial-cycle billing; add locked → void released → released followed by an attempted exception.

9. **Should-fix — SCN-0203(f) still omits the indirect redeployment-policy bypass.**

   **Location:** `scenarios/meters-and-readings.md:33–34,133,141`.

   The built refusal checks only the direct *removed → active* transition. Under “a new record,” an operator can first move *removed → inactive*, then reactivate with a non-overlapping start date. The latter path opens a deployment.

   The statement that a removed meter returns “only as a new meter” therefore exceeds the built guard, and the proposal does not say how the indirect route is treated.

   **Evidence:** [sql/tu.sql:883](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:883), [sql/tu.sql:909](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:909).

   **Fix:** Limit the current claim to the direct transition and add the indirect path, with an explicit proposed refusal preserving the utility’s selected policy.

Other checks passed: the revised insert destinations, automatic-approval distinction, reactivation date requirement, meter-test history, retention guards, cycle uniqueness and skip-reason checks match the schema. The three second-status readers exist as described, subject to finding 1’s distinction between pending counting and approval enforcement. Usage statistics and the pending-estimate count already filter excluded readings; the proposed additional excluded filter principally changes the previous-reading lookup. Deriving *under review* from open exceptions is coherent.

All stated weekdays checked correctly, including Friday January 1 and Monday November 15, 2027.

**Verdict: not ready.**