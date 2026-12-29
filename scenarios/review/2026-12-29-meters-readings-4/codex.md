**Round 21 — verdict: ready, with should-fixes.** Both round-20 blockers are resolved. Static, read-only review of `3ba6572`; SQL checked by targeted searches against the last definitions. No tests run.

| Round-20 finding | Status | Evidence |
|---|---|---|
| 1. Released reading cannot reach excluded | **Fixed** | Proposed table explicitly adds guarded *released → excluded* for replacement, voiding or exception resolution (`meters-and-readings.md:46,185`). Requested released-state examples remain missing. |
| 2. Run approval contradicts SCN-0201(c) | **Fixed** | SCN-0201(c) admits run approval and specifies Pecan Flat’s *block* setting. Table distinguishes run approval from the automatic flag and records its warning (`:46,105,190`). |
| 3. Missing scenarios and estimator fixture | **Partial** | New SCN-0199(f) and SCN-0200(f) cover historical re-release, chains and unconsumed restoration. GP-26 still lacks estimator inputs or a supplied result; no concrete cycle member’s bill waits (`:168–176`). |
| 4. Unsupported correction-window consequence | **Fixed** | SCN-0203(e) now describes missing installation history. The common section identifies corroboration as the unanswered engineering reading, consistent with core §4.3 (`:38,142`). |
| 5. Incomplete “today” descriptions | **Fixed** | Caller-empty qualification added; averages no longer claimed to power checks; premise example uses reading date and explicitly defers billing consequences (`:25,156`). |
| 6. Documentation corrections | **Fixed** | Retention attribution, migration inventory, reapproval actor, proposed marker, corrected usage wording, closer cross-reference and decision entry supplied (`:40,51,72,89,176`; `bills.md:130`; `DECISION-LOG.md:16`). |

**Blocking:** none.

**Should-fix — remaining coverage from findings 1 and 3.**
- Supply GP-26’s historical estimator inputs or explicitly supply an estimate fixture; “figure not asserted” does not produce the record.
- Add a cycle variant naming the customer whose bill waits and asserting that the remaining run posts and the cycle becomes *billed*.
- Explicitly start one replacement and one voiding example at *released, never consumed*. SCN-0200(f) establishes neither reading as released; SCN-0201(b) starts approved. See [scenarios](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:174).

**Nit — the “all three readers previously use active” claim is still missing its correction.**
The pending-estimate reader already uses `status NOT IN ('voided','replaced')`, alongside its existing excluded filter ([SQL:17349](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17349)). Correct scenario lines 51/187 and the newly repeated claim in decision-log line 19: change each reader’s applicable status predicate while preserving its other filters.

**Nit — migration inventory.**
Line 51 lists the new *released → pending review* move but omits the now-added *released → excluded* move. Add it.

**New scenario coherence**
- **SCN-0199(f): coherent.** It explicitly places the exception after re-release and before re-lock. Today’s last exception guard checks current *locked/void released* only ([SQL:17135](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17135)); the last workflow permits *void released → released* (`55314`). The proposed historical-consumption refusal therefore addresses a real gap.
- **SCN-0200(f): coherent.** With A ← B ← C, A and B remain replaced. Voiding B is refused while C replaces it; voiding unconsumed C removes that relationship, leaving B excluded until a person restores review. B continues replacing A. These outcomes match table lines 46–47.
- Other revised SQL descriptions checked correctly: caller-empty lookup (`36733`), stored averages (`4826`), premise lookup (`12901`), affected index (`7727`) and consumed-reading pointer permission (`55381`).

**Verdict: ready.** Remaining issues concern coverage and wording; neither former blocking contradiction remains.