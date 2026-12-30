# Codex — v5.4.2-31, review round 3

Verdict: **ready**. No blocking item. This is a source-only delta review; database outcomes are **predicted**, not executed by me. One nonblocking wording qualification remains.

## Evidence and scope — executed

Checked the seven frozen MD5s immediately after reading the brief, before inspecting the patch. All matched:

| Frozen file | MD5 |
|---|---|
| patch-31-frozen-r3.sql | 5c2a6efd39012ecf07e2d69281aeb17f |
| battery-31-frozen-r3.sql | a9903bbb39d2ed78f6b67afcffa9f628 |
| mutations-31-frozen-r3.py | 6455d4c4ddc0e842f52b490ad1a53e91 |
| preconditions-31-frozen-r3.sh | adbc7c11ee8c5134353f8cd921d34fcf |
| franchise-31-frozen-r3.sh | f468cf7ccbdb673e6b8ec69ba50c08a8 |
| older-tests-31-frozen-r3.diff | 69a95ffec3df697c8cae42826ca99892 |
| r2-to-r3.diff | 22b54e31b1f3715b8165ebdcf0e9722b |

Read the delta, relevant frozen patch/battery/mutation source, all three round-2 reviews, my author's round-2 probe output, the r3 plan, draft contract, relevant design and DECISION-LOG text, Kyle's franchise-base decision, AC-15/31 and targeted grep extracts of `sql/tu.sql`. Grepped DECISION-LOG headings first. Did not read either other reviewer's r3 file.

No Docker, psql, CI, database command, or script under tests was executed. The supplied round-2 output is author-executed evidence and ends with the X26 pass and rollback notice. The brief's r3 apply/reapply, dump/restore, 146 PASS, 109 mutations, races, preconditions and CI results remain author-reported; I have not independently reproduced them.

Every database prediction below is represented in [01-r3-regressions.sql](codex-r3-probes/01-r3-regressions.sql). O/F/C/Q/G/S/K reproduce the frozen r3 battery with full SQLSTATE/message notices added to every catch; they are **not independent tests**. X1–X17 are my additions. The file is self-contained, starts its own transaction, changes no role, and ends in ROLLBACK. Run as owner on a fresh clone of tally with frozen r3 applied, following the brief's clone preparation. Some baseline checks deliberately SET ROLE tally_app; independent X fixtures run as owner. Author execution is pending.

## Blocking items

None.

## Should-fix items

### S1 — executed wording review; predicted counterexample: qualify L4 by the elected date too

At `patch-31-frozen-r3.sql:53–54`, L4 now says a citation of a concurrently closed row is refused “where its end falls before the bill's days; otherwise it is accepted”. This improves the old unconditional refusal, but omits the independent `valid_at` alternative.

A correction of June elected at May 15 may cite a row closed at June 1: the close leaves no overlap with the correction's period, but May 15 remains inside the row. X13–X15 isolate this **sequential** predicate case, with both an accepted May election and a refused September election. They do not simulate an in-flight transaction or certify replay concurrency.

Suggested wording: “A citation is refused if the close leaves the row in force on neither the bill's admitted days nor its elected date; otherwise the citation can remain accepted even though a later replay differs.” This is a comment correction, not a SQL defect or a reason to hold the mirror. AC-47's operational limit remains.

## Notes and answers

### N1 — executed source/document comparison: round-2 dispositions

| Round-2 item | Disposition |
|---|---|
| Codex S1, additive citations, after-period levies, profile boundaries and hidden-parent coverage | Closed to the requested branch-coverage scope: K9–K11, G1e–G1i, S17b and S18b. S17b proves the early parent guard across all names; it does not supply seven successful older-table fixtures. That distinction remains explicit. |
| Opus S1, first-day rule compared with correction's end | Closed in the contract, design §4 step 5 and DECISION-LOG: compare against the **voided** bill's end; use the correction's own period for its city and first-day read. |
| Opus S2, missing profile reported as no_fee_row | Closed by the function comment and contract telling the operator to record the profile. A separate gap kind was explicitly not taken; the same stop remains. |
| Opus S3 / Fable S2, unpinned profile state/service/start and additive choice | Closed by the new fixtures and mutations, traced in N4. |
| Fable S1, correction invoice date makes K3/K5 artificial | Closed by the correction-specific `v_to`, real correction invoice dates and K7/K8. K9 retains the deliberate additive choice. |
| Fable S3 / Opus N1/N2, AC-15 exceptions and an election with no possible row | Closed in the draft: both exceptions scheduled for AC-15 at the mirror; offer another election or a valid missing row, with only another election available before the city's existence. These are application requirements, not newly implemented UI behavior. |
| Fable N2, overstatement about a close in flight | Substantially corrected; S1 above supplies the remaining elected-date qualification. |
| Opus N3 and the prior additive-rule discussion | Kept as an explicit limit, not stronger enforcement. L5 and the citation bullet continue to distinguish admissible provenance from actual rate selection. |
| Other round-2 notes: L1–L3, draft invoice-date discipline, older-table representative coverage, concurrency/runtime limits and money-stream housekeeping | No new change requested by these notes. Their stated limits remain; r3 does not establish new guarantees outside its delta. |

The source/test coverage entries above are executed inspections. Their database expectations are predicted in the corresponding baseline sections of the probe, not fresh runtime evidence.

### N2 — executed control-flow inspection; predicted database outcomes: the one condition is correctly scoped

The operative change is `patch-31-frozen-r3.sql:536`: corrections end their admitted period at `period_end`; all other types retain `greatest(period_end, invoice_date)`. The same variable is passed into the range and refusal message. The range still includes the last day, and the separate election disjunct is unchanged.

For a fixed valid correction, the new admitted range is a subset of r2's; it opens no new date. The tenant/recorded-at predicate, known-close calculation, parent/issued checks and seven older-table branch are unchanged by this delta. Baseline S/K exercise those predicates; X4/X5 check the displayed end explicitly. X17 checks the existing freeze against changing a snapshotted correction into a credit memo.

**No legitimate correction read identified in the supplied contract falls outside the two alternatives.** The fee and levy read is at snapshot valid_at; the optional first-day fee read is at the correction's period_start, inside its admitted period. Reading the premise's city is a different lookup and does not require a third fee/levy citation day. A shortened period is covered by X8–X12.

**Keep the restriction limited to correction for this patch.** AC-31 explicitly distinguishes that type from a credit memo or duplicate naming another bill. The revised DECISION-LOG expressly retains the wider window for other bills. X1–X3 cover all six other invoice types, with replaces_invoice_id on the memo and duplicate: an ordinary snapshot date is still period_end, while the provenance window remains wider. These are predicted compatibility checks, not approval to price a bill at any citable date.

The contract provides no fee-reading reason to use the later invoice date on those other types. Removing that allowance could be considered separately, but is not required by the present decision and would be a broader compatibility change. L5 now states the breadth. This review does not interpret a successful citation as proof of correct pricing.

### N3 — executed contract reading; predicted database examples: corrected period and coincident elections

The June 1–30 to June 1–28 example is now internally consistent:

1. Historical valid_at is June 30, the voided bill's end.
2. The initial city comes from June 28, the correction's own end.
3. Where the selected row says period_start, equality to the voided end invokes the first-day rule on June 1, including the first-day city read described in the preceding bullet.
4. The stated first-day row supplies 2%, rather than the later 5% row.

X6–X12 provide the dated rows, lookups, independent originals, historical/custom elections and shortened correction snapshots. They check available rows and citation admissibility; there is no billing engine here to execute the contract's fee calculation.

Equality is **date equality**, not a test of election mode. A custom override equal to the voided end takes the first-day branch. A current election also takes it if CURRENT_DATE equals that end; otherwise it uses the elected date alone. X9/X10 cover historical, equal custom and equal current dates and reject using the shortened correction end as valid_at.

The phrase “no other date was elected” is therefore best read as “the resolved date is unchanged”; it must not be implemented as `rate_date_mode = historical`. I found no need for a further policy decision given the explicit comparison in the draft, design and decision log.

The AC-15 mirror edit is still required work at integration. The draft explicitly lists both exceptions; it does not pretend the live AC-15 has already been changed.

### N4 — executed test/mutation-source review: the new catches have the intended causes

| New mutation | Intended first failure | Source reason |
|---|---|---|
| Profile state comparison removed | G1f | New Mexico's live master-meter profile would answer for the Texas master-meter fee. |
| Profile service comparison removed | G1i | Gas/water distribution profiles would answer for the electric row. |
| Profile start omitted | G1f | The May propane profile would answer the March question. |
| Correction extends to invoice date | K3 | September 2025 lies before today's correction invoice date, outside June and the May election. |
| Correction includes one extra day | K7 | July's row begins exactly the day after June 30. |
| Election-only correction citation | K9 | June's row lies inside the period and outside both elected dates. |

The existing S4 anchor follows the new variable; S12/S13 still target the ordinary invoice-date boundary. The state/service/start fixture changes isolate the intended predicate failures, rather than relying on a missing table or unrelated refusal. This is source tracing, **not an executed mutation score**.

K3/K5 now use realistic correction dates. K8's mention of “another city” describes its fixture: its refusal proves date exclusion, not city validation. K9 proves additive fee citations for both elections; K10 proves June's levy on the May election and September's levy on the September election. It does not separately exercise every combination. S17b now requires the invoice-specific message, closing the earlier ambiguous “not found” check.

No new claim/check mismatch warrants blocking. For durable coverage, consider promoting X1–X5 and X9–X12: the frozen battery has ordinary-versus-correction coverage but no dedicated memo/duplicate or shortened-period/equal-mode cases. These are additional regression suggestions, not an uncovered implementation defect.

### N5 — executed review limits: ready for the mirror

The patch is ready to enter `sql/tu.sql` within its documented rule-side scope. Carry the draft contract and AC-14/15/19 edits at that integration; S1 is a small wording improvement.

No conclusion here certifies concurrent schedules, reapplication, dump/restore equivalence or the complete CI run. A rollback-only probe cannot reproduce those deployment operations. The unchanged preconditions and race hashes and the author's results are evidence of scope and reported execution, not my execution.

Only this review and the r3 probe file were written.
