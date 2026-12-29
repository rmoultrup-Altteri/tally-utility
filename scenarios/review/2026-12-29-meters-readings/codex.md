Reviewed the supplied brief against the local schema, earlier scenarios and Kyle’s recorded rulings. This was a static, read-only review; no files were changed and no database tests were run.

1. **Blocking — SCN-0205: deleting a cycle meter is already refused.**  
   **Location:** `scenarios/meters-and-readings.md:36,154,166,178`.  
   The claim that all six operations in (e) are accepted is wrong for (iv). The later retention patch includes cycle meters, installs always-enabled deletion and truncation guards, and revokes those permissions from the application.  
   **Evidence:** [sql/tu.sql:39358](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:39358); the retained-table inventory confirms it at [sql/tu.sql:40545](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:40545).  
   **Fix:** Mark (e)(iv) as refused today. Describe “never deleted” as existing protection, not a new proposal. Qualify “built: nothing” as referring specifically to status transitions.

2. **Blocking — SCN-0204(a): the claimed premise attribution is reversed.**  
   **Location:** `scenarios/meters-and-readings.md:145`; related overstatement at line 132.  
   Editing the active meter’s premise is allowed, but a subsequently inserted reading with no supplied premise uses the deployment covering its reading date first. With deployment no. 1 still open, that reading is attributed to the **first** house. The meter’s current premise is only the fallback. Conversely, SCN-0203(c)’s missing deployment does not leave the reading without any attribution mechanism: that fallback still exists.  
   **Evidence:** [sql/tu.sql:12901](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:12901), particularly the deployment lookup and fallback at line 12935.  
   **Fix:** State that the meter master and deployment disagree, and that default reading attribution follows the stale deployment. Separately describe caller-supplied premises, which pass through without this derivation.

3. **Blocking — SCN-0200: returning a released reading to review requires changing the transition matrix.**  
   **Location:** `scenarios/meters-and-readings.md:42,174`.  
   The proposal retains “the eight values and their moves as built” while requiring a new exception on a released reading to return it to pending review. Today, *released to billing* can move only to *locked*. The approved-reading example in (d) does not exercise this conflict.  
   **Evidence:** [sql/tu.sql:55307](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55307).  
   **Fix:** Explicitly add the guarded *released to billing → pending review* transition and a scenario for it. Distinguish an unconsumed released reading from a previously consumed reading released again for correction.

4. **Blocking — SCN-0200(c): the stated resolution does not trigger the proposed exclusion rule.**  
   **Location:** `scenarios/meters-and-readings.md:78,83,173`.  
   The exception is resolved as “manual read entered,” but the Then says its disposition automatically carries the original reading to *excluded*. The proposed table requires that coupling only for an exception resolved “excluded.” Those are distinct dispositions, and a resolved exception cannot subsequently be changed.  
   **Evidence:** [sql/tu.sql:17099](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17099); [sql/tu.sql:17135](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17135).  
   **Fix:** Either explicitly exclude the original reading as a separate, reasoned operation in the same transaction, or extend the proposed rule to the replacement dispositions. Keep the table, Then and schema list consistent.

5. **Blocking — Common insert row: “reviewed with exception” is not an ordinary insertion path.**  
   **Location:** `scenarios/meters-and-readings.md:11`.  
   Before inserting that status, the reading guard requires an exception already naming the reading. But inserting the exception first requires the reading already to exist. Thus the normal path cannot satisfy the listed insertion requirement.  
   **Evidence:** [sql/tu.sql:17246](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17246); [sql/tu.sql:17143](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17143).  
   **Fix:** Remove *reviewed with exception* from the ordinary insert destinations. Show insertion as pending review, creation of the exception, then transition to reviewed with exception. Insertion as approved or released is genuinely supported, subject to the other gates.

6. **Blocking — SCN-0202: an earlier scenario explicitly writes the stored “replaced” status.**  
   **Location:** `scenarios/meters-and-readings.md:43,111,175`.  
   SCN-0172(a) does more than describe a reading as replaced: it instructs the core to mark it replaced when closing the disputes, contrasting that choice with what the database enforces. Removing the stored value leaves that earlier instruction incompatible with this proposal.  
   **Evidence:** [scenarios/disputes.md:90](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:90); the deferred dispute-release check at [sql/tu.sql:55479](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55479).  
   **Fix:** Update SCN-0172(a) to distinguish leaving the stored disputed state from deriving replacement from its record, within the same transaction. The less specific “marked replaced” wording in SCN-0139 can describe a derived result, but should also be clarified.

7. **Blocking — SCN-0199 overstates what is built about automatic approval.**  
   **Location:** `scenarios/meters-and-readings.md:57,65`; related classification at lines 73–78.  
   “Built: every move and refusal below” includes automatic approval because the utility setting is on. The schema permits that transition and stamps validation, but does not perform the setting-driven approval. The common section correctly acknowledges this. Likewise, automatic high-read detection should not be confused with the built guard on an explicitly raised exception.  
   **Evidence:** setting description at [sql/tu.sql:4768](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4768); transition enforcement at [sql/tu.sql:55261](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55261); validation stamping at [sql/tu.sql:17205](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17205).  
   **Fix:** Separate built transition/validation guards from the core’s proposed automatic approval and detection steps. Tests should explicitly distinguish those responsibilities.

8. **Blocking — Common exception inventory: the guard does not cover every previously consumed reading.**  
   **Location:** `scenarios/meters-and-readings.md:25`, interacting with lines 42 and 174.  
   The text says an exception is raised only on a reading not yet consumed. The actual exception guard rejects only current *locked* and *void released* statuses. After *void released → released to billing*, the reading remains historically consumed, but the exception-insertion check no longer rejects it on that basis.  
   **Evidence:** [sql/tu.sql:17149](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17149); permitted re-release at [sql/tu.sql:55314](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55314); persistent consumption protection at [sql/tu.sql:55373](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55373).  
   **Fix:** Describe the current coverage precisely and identify this gap. Add a correction-run case so the proposed exception reset cannot silently send a consumed reading back through ordinary review.

9. **Should-fix — SCN-0203 needs explicit redeployment dates and a successful return case.**  
   **Location:** `scenarios/meters-and-readings.md:30,120,132–133`.  
   Existing reactivation uses the meter’s stored start date, not automatically the return date. That date is non-null. Reactivating a meter whose start date remains June 1, 2024 can therefore attempt an overlapping deployment and fail. Merely extending the trigger to include removed meters does not establish the proposed May 17 installation date. Also, the “new record” guard checks only the direct removed-to-active transition; a route through another non-active status deserves coverage.  
   **Evidence:** [sql/tu.sql:909](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:909); [sql/tu.sql:3696](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:3696); exclusion constraint at [sql/tu.sql:12872](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:12872); policy check at [sql/tu.sql:883](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:883).  
   **Fix:** State the installation date recorded by the return operation, assert the resulting interval, and add a successful testing-to-active case. Test whether intermediate statuses can circumvent the selected redeployment policy.

10. **Should-fix — SCN-0201/0202: define the operational consequences of voiding and replacement.**  
    **Location:** `scenarios/meters-and-readings.md:43,96,104,111–113,175`.  
    Deriving *under review* from open exceptions is coherent. Deriving replacement avoids a duplicate label, but “a later reading names it” does not specify what happens when that replacement is itself voided or corrected. Calling *voided* final also does not explicitly prohibit approving, releasing or billing that reading through its separate review status. The current workflow guard does not make that connection.  
    **Evidence:** [sql/tu.sql:55298](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55298); Kyle’s replacement ruling at [GBM, D-5](/Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-08-18-coda-items.md:361); Ryan’s reasoning at [application/DECISION-LOG.md:486](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:486).  
    **Fix:** Define replacement history versus the currently effective replacement, including an erroneous replacement. Explicitly prohibit a voided reading from entering billing and define the correction route for an erroneous void. These bookkeeping rules can be settled without inventing a new utility policy; any resulting choice about correcting an already issued bill must follow the existing correction rulings.

11. **Should-fix — Several Then clauses need additional fixture facts.**  
    **Location:** SCN-0204 `scenarios/meters-and-readings.md:140–146`; SCN-0205 lines 157–165.  
    SCN-0204’s latest recorded reading of 1,402.0 does not establish that the meter’s independent stored last-read value is 1,402.0—the absence of maintenance is the very defect under test. SCN-0205 references SCN-0142’s estimate but supplies neither GP-26’s estimate history nor its prior failed-access count, so a test cannot determine its estimate or whether this month requires the second-failure action.  
    **Evidence:** copying the independent value at [sql/tu.sql:895](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:895); SCN-0142’s necessary facts at [scenarios/gas-cost-zones-and-reads.md:291](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:291).  
    **Fix:** Put the stale stored value explicitly in SCN-0204’s Given. Give GP-26 its last actual date, prior failed attempts and estimate basis, and identify the resulting estimate record. No dollar figures are needed.

12. **Should-fix — SCN-0205’s proposed cycle contract is not yet sufficiently precise for tests.**  
    **Location:** `scenarios/meters-and-readings.md:45,159–166,178`.  
    “Forward only” does not specify whether stages may be skipped or whether cancelled is terminal. “Every meter has an outcome” does not identify which outcomes permit completion or billing. The proposed late-meter remedy—“a cycle of its own”—also needs to account for the existing one-cycle-per-billing-cycle-and-period uniqueness constraint.  
    **Evidence:** lifecycle descriptions at [sql/tu.sql:4339](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4339) and [sql/tu.sql:4386](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:4386); uniqueness at [sql/tu.sql:5615](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:5615).  
    **Fix:** List allowed transitions, terminal states and completion prerequisites. Specify how a supplemental cycle is represented. Add refusal cases for premature completion, a capture naming another meter’s reading, and billing without the required approved readings or estimates.

13. **Should-fix — The migration-cost statement omits required reconciliation and behavior changes.**  
    **Location:** `scenarios/meters-and-readings.md:47`.  
    New histories are additive, but removing two replacement pointers requires reconciliation into the canonical relationship. Kyle explicitly calls this a data migration. The proposal also changes accepted insertions and transitions, and the existing stored replacement instruction in SCN-0172 needs updating. “No reading is live” reduces production-data risk; it does not eliminate those dependencies.  
    **Evidence:** [GBM, D-6 migration caution](/Users/ryanscomputer/code/gas-billing-memory/application/kyle-decisions-2026-08-18-coda-items.md:402); [scenarios/disputes.md:90](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/disputes.md:90).  
    **Fix:** Separate additive histories, changed workflow contracts, and pointer/status migration. State that any existing loaded or test records must be reconciled before dropping the old representations.

14. **Nit — SCN-0203(b): the failure does not survive in the final status.**  
    **Location:** `scenarios/meters-and-readings.md:131`.  
    After *testing → failed → removed*, the stored status is removed. Neither the intermediate failed status nor its May 5 date survives there.  
    **Evidence:** the status-changing deployment logic at [sql/tu.sql:878](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:878).  
    **Fix:** Say the intermediate failure and its date are lost unless separately recorded.

The new cast rows and README family row are consistent, and all stated weekdays checked correctly. I found no additional conflict with the cited void/rebill, dry-run, destroyed-meter or seasonal-account scenarios. The proposed *under review* derivation fits the earlier exception-based scenarios. No new utility default or law interpretation in this family clearly requires escalation; the principal problems are schema accuracy and incomplete operational contracts.

**Verdict: not ready.**