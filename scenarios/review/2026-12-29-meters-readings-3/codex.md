**Round 20 review of `94f027a` — verdict: not ready.**

Static, read-only review against the last applicable definitions in `sql/tu.sql`, all three round-19 reports, and the referenced local rulings. No files changed; no database or C# tests run.

The estimate-cap correction is right. Deriving *replaced* removes the collision with *disputed*, and the revised redeployment example correctly exposes the indirect bypass. Two contradictions remain: excluding an unconsumed reading already released to billing has no permitted transition, and SCN-0201(c) contradicts the newly retained run-time approval setting.

**Disposition of every round-19 finding**

“Right” assesses the resulting contract, not whether the author adopted the reviewer’s suggested implementation.

| Codex finding | Assessment | Result |
|---|---|---|
| 1. Estimate-cap bypass | **Right** | Entry-time exception and first-approval enforcement are correctly distinguished. |
| 2. Correction window | **Partial** | Invented rule removed; §4.3 governs. The misleading consequence in SCN-0203(e) remains. Finding 4 below. |
| 3. Consumed replaced readings | **Partial** | Keeping consumed readings *locked* or *void released* is right. The unconsumed, already-released case remains contradictory. Finding 1. |
| 4. Replacement chains | **Right**, with coverage missing | A replaced replacement still replaces its predecessor; voiding removes that replacement’s effect. These cases still need worked assertions. Finding 3. |
| 5. Disputed precedent and precedence | **Right** | *Replaced* is derived independently; a reading can remain stored *disputed*. SCN-0172(a) now names the core’s write correctly. |
| 6. Unreviewed-read setting | **Partial** | Three meanings are selected and Bluebonnet’s choice is clear. SCN-0201(c) still contradicts *proceed with a warning*. Finding 2. |
| 7. Premise attribution | **Partial** | Common description is correct; the example still says “every reading entered after the edit” without fixing its reading date or purpose. Finding 5. |
| 8. Deterministic fixtures and missing cases | **Partial** | Cycle completion is defined. GP-26’s arithmetic is explicitly outside scope, but its estimator fixture remains unspecified; historical re-release coverage is absent. Finding 3. |
| 9. Indirect redeployment bypass | **Right** | SCN-0203(g) demonstrates the built bypass and proposed refusal. |

| Opus finding | Assessment | Result |
|---|---|---|
| 1. Estimate-cap bypass | **Right** | Corrected. |
| 2. Correction-window rule | **Partial** | Main rule corrected; SCN-0203(e)’s consequence remains misleading. |
| 3. Stored replacement collides with disputed | **Right** | Removed by deriving replacement. |
| 4. Consumed readings and exclusion | **Partial** | Consumed status preserved; released-but-unconsumed path unresolved. |
| 5. Unreviewed-read setting | **Partial** | Meanings selected; SCN-0201(c) remains inconsistent. |
| 6. Existing excluded filters and validated-estimate streak | **Right** | Only the previous-reading lookup newly skips *excluded*; post-validation exclusion leaves an estimate counted. |
| 7. Correction-window consequence in SCN-0203(e) | **Missing** | Sentence remains. Finding 4. |
| 8. Caller-supplied premise and removal/final reads | **Right** | Common section now includes both. |
| 9. Proposed marker on SCN-0205(d) | **Missing** | Still not explicitly marked proposed. Finding 6. |
| 10. Usage versus register reading in SCN-0196(b) | **Missing** | Still describes “a replacement reading of 13.1 Mcf for Mar 15.” Finding 6. |
| 11. Billing consequence of wrong premise | **Missing** | Neither answered nor explicitly deferred. Finding 5. |

| Fable finding | Assessment | Result |
|---|---|---|
| B1. Estimate-cap bypass | **Right** | Corrected. |
| B2. Correction-window rule | **Partial** | New rule removed; misleading SCN-0203(e) consequence remains. |
| B3. Correction-run-only re-release | **Right** | Restriction removed; built re-release remains available for an ordinary replacement of a never-issued bill. |
| S1. Stored replacement departs from bills decision | **Partial** | Design now follows bills; the requested durable decision entry remains absent. Finding 6. |
| S2. Consumed replacement and restoration | **Partial** | Consumed status and final voiding fixed; released-but-unconsumed exclusion still lacks a path. |
| S3. Disputed and replaced simultaneously | **Right** | Derived replacement resolves the conflict. |
| S4. Meaning of skip | **Right** | Explicitly redefined as waiting, with the protective rationale stated. |
| S5. Proceed with a warning | **Partial** | Keeping it is a defensible alternative to dropping it; SCN-0201(c) must acknowledge it. |
| S6. Disputed readings and existing excluded filters | **Right** | Proposed predicates include disputed readings and identify which excluded filter is new. Preserve the readers’ other eligibility conditions. |
| N1. Cycle-retention attribution | **Missing** | Still attributes both protections to -21. |
| N2. Migration inventory | **Partial** | Pointer direction is stated in the proposed table; cycle counts, the affected index, and consumed-reading pointer permissions remain absent from the migration inventory. |
| N3. “Approved again” | **Missing** | Today the reading never left *approved*; the proposed reapproval actor remains unstated. |
| N4. Usage averages allegedly powering checks | **Missing** | Unsupported coupling remains. Finding 5. |
| N5. Caller-supplied previous reading | **Missing** | Lookup still described without its caller-empty condition. Finding 5. |
| N6. Closer replacement example | **Missing** | SCN-0199(d) still cites SCN-0002 rather than SCN-0196(b). |

**Numbered findings**

1. **Blocking — The proposal requires excluding a released reading but retains a transition matrix that cannot do it.**

   **Location:** [meters-and-readings.md:46](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:46), schema items 2–4 at lines 181–184.

   A reading already *released to billing* but never consumed is still eligible to be voided or replaced. The proposal requires its exclusion in the same transaction. However, it retains the built moves and adds *released → pending review* **only when an exception is raised**.

   The built matrix permits *released → locked* only. Direct *released → excluded* is refused, and a replacement or void need not raise an exception. Preserving consumed readings’ historical statuses fixes the earlier problem but does not supply this missing path.

   **Evidence:** [sql/tu.sql:55307](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:55307); scenario lines 16 and 46.

   **Fix:** Explicitly permit a guarded *released → excluded* transition for an unconsumed reading being voided, replaced, or excluded by the specified exception resolution. Alternatively, define a complete permitted intermediate path. Add one released-but-unconsumed example each for replacement and voiding.

2. **Blocking — SCN-0201(c) contradicts the retained “proceed with a warning” setting.**

   **Location:** [meters-and-readings.md:103](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:103), versus lines 23 and 188.

   SCN-0201(c) says that with automatic clean-read approval off, “only … a person … approves it.” The revised setting expressly allows the run itself to approve a clean unreviewed reading.

   Automatic approval off plus *proceed with a warning* is the combination that gives the third setting its distinct purpose. Both statements cannot govern that configuration.

   **Evidence:** The scenario’s own setting definitions; the built matrix and exception gate allow the successive approval, release and lock steps, provided their requirements hold (`sql/tu.sql:55298`, `17257`).

   **Fix:** Keep the direct-approved import refusal. Qualify subsequent approval: a person approves it, **or the run does so when the utility selected “proceed with a warning.”** State Pecan Flat’s run setting if this scenario intends to assert mandatory manual approval.

3. **Should-fix — Several requested edge cases remain prose rules rather than executable scenarios.**

   **Location:** [meters-and-readings.md:47](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:47), lines 49, 166–174 and 184.

   The revised rules are substantially clearer, but the following requested cases still lack concrete events and assertions:

   - A → B → C: A and B remain replaced; only C may proceed.
   - B replacing A, then B voided: B replaces nothing; an unconsumed A remains excluded until a person returns it to review.
   - A historically consumed reading moving *locked → void released → released*, followed by an attempted exception.
   - A cycle whose run posts while one customer’s bill waits.

   GP-26’s amount need not be asserted in this status family. Nevertheless, “the core makes” an estimate needs either historical inputs or an explicit controlled estimator result. Saying the figure is not asserted does not provide the data needed to produce the record.

   **Evidence:** The historical exception gap remains in [sql/tu.sql:17149](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17149); the proposed cases above appear only in the common contract.

   **Fix:** Add compact variants with initial states, actor and expected statuses. For GP-26, supply an estimator fixture or explicitly make the state test consume a supplied estimate. For restoration, distinguish an excluded unconsumed original from a consumed original that must retain its historical status.

4. **Should-fix — SCN-0203(e) still implies an unsupported correction-window consequence.**

   **Location:** [meters-and-readings.md:141](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:141).

   The sentence still says that anything reading installations, including a correction window, “misses its service from then on.” Under §4.3, no qualifying overlapping deployment means **no deployment bound**. It does not establish that the correction omits those readings or loses the service period.

   **Evidence:** [a2-rules-for-the-core.md:270](/Users/ryanscomputer/code/tally-utility-scenarios/application/a2-rules-for-the-core.md:270): candidate selection, evidence fence and the explicit no-bound result.

   **Fix:** Limit the consequence to the missing installation history. If retaining the correction example, explain the no-bound result and leave the full calculation to §4.3. Also preserve that section’s distinction between Kyle’s ruling and the corroboration interpretation recorded as OQ-1; this family should not imply that interpretation has newly received Kyle’s approval.

5. **Should-fix — Some “today” descriptions still omit material conditions or assert an unbuilt connection.**

   **Location:** [meters-and-readings.md:25](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:25), SCN-0204(a), line 154.

   Three qualifications remain necessary:

   - The previous-reading lookup fills missing previous values/dates. A caller supplying both bypasses it. Thus a disputed predecessor does not invariably make the next read start from the month before.
   - The stored usage rollup filters as described, but the schema does not establish that it powers the high/low checks. Application access was revoked.
   - Premise derivation uses the **reading’s date**, not its entry date. “Every reading entered after the edit” still includes backdated readings. The second-house billing consequence also remains unanswered.

   **Evidence:** [sql/tu.sql:36732](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:36732), `4826`, `21569–21578`, and [12901](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:12901).

   **Fix:** Add “when the caller leaves the previous value or date empty”; call the averages the “stored usage averages”; make SCN-0204(a) an ordinary reading dated after the move, entered without a supplied premise. Either state the billing-selection consequence with evidence or explicitly defer it.

6. **Nit — Previously requested documentation corrections remain outstanding.**

   **Locations and fixes:**

   - `meters-and-readings.md:40`: distinguish the cycle’s earlier retention protection (`tu.sql:13280`) from its meters’ -21 protection.
   - `meters-and-readings.md:51`: include derived cycle counts, the affected *under review* index (`tu.sql:7727`), and reconciliation of the removed pointer’s consumed-reading edit permission (`55381`) in migration work.
   - `meters-and-readings.md:88`: today the reading **remains approved**; under the proposal a named reviewer approves it again after resolution.
   - `meters-and-readings.md:174`: mark the cycle’s automatic transition to *billed* as proposed.
   - [bills.md:130](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/bills.md:130): identify 13.1 Mcf as corrected **usage**, and distinguish the March 17 re-read date from the period it corrects.
   - `meters-and-readings.md:72`: use SCN-0196(b) as the closer consumed-misread example.
   - `application/DECISION-LOG.md`: record the family’s decisions and rationale. The December 17 bills precedent exists; a December 29 meters/readings entry does not.

**Checks of the commit’s schema claims**

| Claim | Result |
|---|---|
| Third estimate raises an exception at entry | **Correct.** Stored streak plus other eligible pending estimates plus this estimate reaches three (`17343–17363`). |
| Voiding afterward does not allow its approval | **Correct.** The open exception remains; first approval independently checks the stored streak and qualifying resolution (`17257`, `17293`). |
| An estimate excluded after first approval remains counted | **Correct.** The streak derives from validated readings, not their current review or second status (`16895`). |
| Supplied premise wins; removal/final prefers a deployment closed that day; otherwise covering deployment then meter premise | **Correct** in the common section (`12901–12946`). The example needs finding 5’s date qualification. |
| *Removed → inactive → active* bypasses “a new record” | **Correct**, with the specified non-overlapping start date. Only the direct transition is refused; reactivation from inactive opens a deployment (`883`, `909–925`). |
| Previous-reading lookup selects active readings and does not exclude excluded ones | **Correct**, subject to the caller-empty condition (`36732–36743`). |
| Usage averages select active, approved/released/locked readings | **Correct**, retaining the existing service-transition and non-null-consumption conditions (`4826`). Their claimed connection to checks is unsupported. |
| All three readers currently test “is active” | **Not literally correct.** The pending-estimate reader already uses “not voided or replaced.” Lines 51 and 185 should describe changing each reader’s applicable status predicate while preserving its other filters. |

**Design and ownership**

Reading *replaced* and *under review*, while storing *disputed* and final *voided*, follows the bills precedent. The replacement-chain predicate is coherent: B continues to replace A when C replaces B; voiding B removes B’s effect on A. Retaining *locked* or *void released* for consumed originals preserves history.

SCN-0172(a) now correctly separates the stored transition out of *disputed* from derived replacement. SCN-0139(a) is consistent with it.

Keeping all three run settings is a legitimate resolution of the reviewers’ differing recommendations. *Skip* now has an explicit protective meaning; *proceed with a warning* retains a separate utility choice. No new Ryan decision is necessary merely to reconcile SCN-0201(c) with those meanings.

The correction calculation remains owned by §4.3, including its existing recorded OQ-1. This family introduces no new Kyle question by deferring to it. The wrong-premise-from-inception question remains explicitly Ryan’s.

**C# readiness:** findings 1 and 2 prevent a single consistent expected result. Finding 3 identifies the remaining fixture and coverage work. The corrected estimate-cap and indirect-redeployment cases are now testable as written.

**Verdict: not ready.**