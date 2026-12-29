**Round 24 — not ready.** Reviewed commit `4a82f13`, its diff, all three round-23 reports, and the affected schema and scenario contracts. No files changed; this was a static review.

`SO` below means [scenarios/service-orders.md](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md). References use current line numbers.

**Blocking**

**B1. The new supervisor cancellation exit requires an exception the schema and reading family expressly refuse.**

Evidence: [SO:29](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:29), lines 151, 154 and 177.

SCN-0212(a) approves and bills the April reading after dispatch. The new cancellation exception in (d) then permits a supervisor to cancel the unworked order by raising another exception **on that reading**.

The last `enforce_read_validation_exception` refuses inserting an exception on a reading that is `locked` or `void_released`: [tu.sql:17149](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:17149). The reading family deliberately preserves and strengthens this restriction: a reading consumed by a run is corrected through a replacement, never reviewed again ([meters-and-readings.md:46](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/meters-and-readings.md:46), SCN-0199(f), line 74).

Consequently, the new exit fails precisely after the bill has gone out—the case it needs to handle. This is a new contradiction introduced while addressing Fable S4.

**Required fix:** distinguish unconsumed readings from consumed ones. A new reading exception can handle the former. For the latter, specify a separate recorded follow-up or an appropriate correction path consistent with the reading family; do not require an exception on the consumed original.

**Should-fix**

**S1. One completed child still clears a finding that requires several children.**

Evidence: [SO:24](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:24), item 7 at line 180.

The predicate remains:

> “a finding of more work, no child of the order completed, and the need not closed.”

If a finding requires two orders, completing either makes “needs follow-up” false while the other remains outstanding. An unrelated completed child has the same effect. Opus S2 explicitly identified this problem; that part is **missing** from the fix.

**Required fix:** associate the finding with its required work and keep the need visible while any required work remains unsatisfied. Follow superseded children to their successors and recognize recorded closure of the need. Alternatively, explicitly restrict a finding to one required child and define how additional work is represented.

**S2. The new shut-off rule requires a restore even for an ordinary move-out.**

Evidence: [SO:24](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:24), SCN-0207 at lines 63–69, item 7 at line 180; [DECISION-LOG.md:12](/Users/ryanscomputer/code/tally-utility-scenarios/application/DECISION-LOG.md:12).

The common rule now says:

> “Work that shut off an active account’s service always finds more work (its restore).”

An account remains **active after leaving its last premise until its final bill** ([account-lifecycle.md:15](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/account-lifecycle.md:15)). Therefore BB-48’s requested move-out shut-off meets this condition. It would require a restore child entered with the finding, although SCN-0207 promises no restore and has no incoming customer. SCN-0182 has the same problem. The board note and decision-log addition broaden this further to “a shut-off always finds more work.”

**Required fix:** limit the mandatory restore finding to the intended safety interruption of continuing service. Explicitly exclude a requested final shut-off ending the customer’s service, and align the common rule, board note and decision log.

**S3. SCN-0213(b) still infers that the original reading was correct from a later reading.**

Evidence: [SO:162](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:162), lines 164 and 168.

Moving the re-read from a month later to two days later improves the example, but does not establish correctness. May 19’s 4,514 could follow a correct May 17 reading of 4,512—or an actual May 17 reading of 4,480 and 34 Ccf of subsequent use. The words “two Ccf on in two days” assume the disputed starting value.

SCN-0140(b) supplies a fee for a reading **confirmed right**; it does not establish that any later, slightly higher reading confirms the earlier one ([gas-cost-zones-and-reads.md:256](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/gas-cost-zones-and-reads.md:256)). Thus the unsupported money interpretation identified by all three reviewers is only **partially fixed**.

**Required fix:** give branch (b) independent confirmation—for example, a dated photograph verifying the original index—and explicitly defer inconclusive results. Alternatively, refer their treatment to Kyle with a provisional customer-protective outcome.

**Nits**

**N1. The hold row still does not express one consistent rule for resumption and supersession.**

[SO:20](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:20) permits resumption on the same day on the technician’s recorded word; SCN-0209(e), line 105, still says “only on that visit.” The row also allows a held order to be superseded “on the same conditions as in progress,” although the *in progress* row does not allow supersession at all.

State whether same-day resumption requires no intervening dispatch, and explicitly state whether an unworked order held from *in progress* may be superseded.

**N2. The customer-requested re-read purposes remain inconsistent.**

SCN-0209(c), [SO:103](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:103), still uses *special request*. SCN-0213(a), line 167, now follows SCN-0140’s *dispute recheck*. Opus S4 requested alignment across all three. Either align them or explain the distinction; SCN-0213(b) should inherit the chosen purpose explicitly.

**N3. The common child-cancellation sentence omits the new closure exception.**

[SO:24](/Users/ryanscomputer/code/tally-utility-scenarios/scenarios/service-orders.md:24) still says a child is cancelled **only** with another child entered in the same step. SCN-0211(e), line 135, and item 7, line 180, correctly permit cancellation when the supervisor closes the need. Add that alternative to the common sentence.

**Round-23 finding dispositions**

These tables cover the findings raised in round 23. Settled round-22 material is not reopened.

**Opus**

| Finding | Status | Current evidence |
|---|---|---|
| S1 — Atomic consequences contradict the final-bill path | **Fixed** | SO 21, 25, 55, 69 and 175 separate consequence entry from checked completion. The reading and $50 remain while the surcharge is missing. |
| S2 — Follow-up closure, shut-off finding and multiple children | **Partial** | SO 24, 128, 132 and 135 store the shut-off and permit supervisor closure. The multiple-child predicate remains wrong: S1 above. The broadened shut-off condition introduces S2 above. |
| S3 — Disconnect charges incorrectly cite a collections decision | **Fixed** | The claim is removed from SO 10. This agrees with `enforce_adhoc_charge_decision`, tu.sql 57175–57179: only late fees or penalties cite that decision. |
| S4 — SCN-0140 linkage, unsettled fee interpretation and purposes | **Partial** | SO 159–160 cite SCN-0140 and K-20; line 167 adopts its free-request rule. Confirmation remains unsupported in (b), and purposes remain inconsistent: S3 and N2 above. |
| N1 — “Same visit” has no supporting record | **Partial** | SO 20 now records the technician’s statement, but line 105 retains “that visit”; the precise resumption condition remains unclear. |
| N2 — No-work attestation and held-order cancellation/supersession | **Partial** | SO 19–20 require a reason and carry the no-work condition into the hold row. Supersession wording still conflicts with the source row: N1 above. |
| N3 — Requested after hours but worked during office hours | **Fixed** | SO 35 and cast 72 now require “asks for, and gets.” |
| N4 — Rollover and the recorded wrong-read determination | **Fixed** | SO 167 explicitly rejects the enormous rollover interpretation and records the wrong-read result. |
| N5 — Follow-up location | **Fixed** | SO 24 and 180 require the parent’s premise or meter. |
| N6 — Change-out meter and customerless charge orders | **Fixed** | SO 25 requires charged orders to name their customer and reading-producing orders their meter; the change-out exception is explicitly deferred. |

**Fable**

| Finding | Status | Current evidence |
|---|---|---|
| B1 — All-or-nothing consequences contradict final billing | **Fixed** | SO 25, 55, 69 and 175 provide partial entry, duplicate protection and checked completion. |
| S1 — After-hours setting contradicts SCN-0182 and is absent from cast | **Fixed** | Cast 72 records the setting; account-lifecycle 68 now explicitly establishes the requested evening visit. |
| S2 — Requested time and policy are not recorded | **Fixed** | SO 26 records day/time or “any time”; 65 and 69 exercise correction; item 5 requires the setting before go-live. |
| S3 — Ownership checks compare against absent order subjects | **Fixed** | SO 25 requires the missing subjects; 47 names the turn-on meter, and 128 records the leak-check meter. |
| S4 — Frozen resolution takeover and no cancellation exit | **Partial** | SO 29 and 155 preserve the frozen resolution and follow replacement links. The cancellation exit conflicts with consumed-reading protections: B1 above. |
| S5 — Unsupported inconclusive re-read fee | **Partial** | Source and request date are supplied, and the free-request question follows SCN-0140’s recorded settlement. The fee-bearing branch still lacks independent confirmation: S3 above. |
| S6 — Unneeded follow-up cannot close | **Fixed**, with wording nit | SO 24, 135 and 180 provide supervisor closure with recorded reason. N3 identifies the remaining contradictory sentence. |
| N1 — Charge only when the requested after-hours visit occurs | **Fixed** | SO 35; cast 72. |
| N2 — Hold bypasses cancellation/supersession restrictions | **Partial** | SO 20 carries the no-work restriction, but its supersession reference is inconsistent: N1 above. |
| N3 — Issued-bill correction uses the wrong path | **Fixed by recasting** | SO 162–167 move the re-read before issuance and replace the unbilled reading. |
| N4 — June cycle reading precedes the re-read | **Fixed by recasting** | The re-read is now May 19, before the May 20 bills. |
| N5 — Consequence links and interrupted status omitted from board note | **Fixed** | SO 178 and 182 include both. |
| N6 — Shut-off not stored in the finding | **Fixed** | SO 24 and 128 explicitly record it. Its overbroad consequence is S2 above. |
| N7 — Existing follow-up cannot be named at finish | **Fixed** | SO 24 and 180 allow an existing open order to be named. |
| N8 — Late charge cannot name a completed order | **Fixed** | SO 25 and 175 explicitly permit this, recorded as late with its reason. |

**Codex**

| Finding | Status | Current evidence |
|---|---|---|
| B1 — Replacement loses resolution qualifications or edits a frozen row | **Fixed** | SO 29 requires the same meter, suitable type and dispatch; 155 refuses the scheduled successor and follows the link while retaining the frozen resolution. |
| S1 — Unsupported inconclusive re-read fee | **Partial** | SCN-0140 is now the stated authority, but the confirmation problem remains: S3 above. |
| S2 — Supervisor completion bypasses fee-waiver authority | **Fixed** | SO 21 and 175 limit the exception to an unavailable reading; an owed charge must be keyed and can be waived only if authorized. |
| S3 — After-hours setting contradicts SCN-0182 | **Fixed** | Account-lifecycle 68 and cast 72 now agree with SO 35. |
| S4 — Partial application contradicts atomic application | **Fixed** | SO 25, 55 and 69 consistently preserve entered consequences while completion waits. |
| S5 — Replacement reading must name two producing orders | **Fixed** | SO 25 and 176 separate producing-order ownership from reading replacement lineage. |

**Other narrow checks**

The revised disconnect paragraph remains outside the proposed table and agrees with the last definitions of [enforce_disconnect_order, tu.sql:57571](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57571), [enforce_field_visit, 57652](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:57652), and [enforce_visit_notice_and_read, 60220](/Users/ryanscomputer/code/tally-utility-scenarios/sql/tu.sql:60220). No new -26/-34 collision was found.

SCN-0213’s revised dates and arithmetic check: May 18–20, 2027 are Tuesday–Thursday; 4,486 − 4,431 = **55 Ccf**; the hypothetical rollover is **9,974 Ccf**. Cast’s billing date agrees. The decision-log addendum records the completion correction, but repeats the overbroad shut-off rule identified in S2.

**Verdict: not ready.** Resolve B1 and S1–S3 before treating the board note as a consistent implementation contract.