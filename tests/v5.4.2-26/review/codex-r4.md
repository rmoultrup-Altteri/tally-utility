**Codex — v5.4.2-26, review round 4**

**Verdict: not yet.** The original partial-reversal and isolation defects are addressed in source, but the new one-route rule omits positive restorations of an existing posting. Restoring a fully reversed fee after it has been billed reintroduces both routes. The race-producer work is also incomplete.

**N0 — executed: freeze verification and review boundary.**

Checked the brief against `review-brief-26-r4.md5`, then the eight frozen files, before reviewing implementation. Every hash matched:

| File | MD5 |
|---|---|
| review-brief-26-r4.md | c4faecc189e91d8e0653154284cf8d3b |
| patch-26-frozen-r4.sql | 4b50ae522ee86b9cc6c97c34684bb920 |
| battery-26-frozen-r4.sql | dee1ef37b5c686dd9c3e9948871a2bb8 |
| collections-26-frozen-r4.sh | 26367147c0ded0ecca4fe4b7fbf7f509 |
| mutations-26-frozen-r4.py | a03daf6bb32dd4baca264cabff945405 |
| migration-26-frozen-r4.py | 607a7f540c80a24dc6cb76f4a6871152 |
| fill-manifest-26-frozen-r4.py | 2d5b35f42ef92918cc0e4cda8be7ac02 |
| battery-21-for-26-frozen-r4.sql | 6374028ac799c67b2f5ff37f69a6b115 |
| battery-22-for-26-frozen-r4.sql | a2db5166491b92abe67e91afcbdc052f |

Read the r4 plan first after verification, the earlier brief and my r3 review/results, the r4 changes, the design/inventory and relevant DECISION-LOG and PATCH-LESSONS material, and the referenced rulings in gas-billing-memory/application. I did not read `opus-r4.md` or `fable-r4.md`. No docker, psql, races, migration runner, mutation runner (including self-test), manifest generator or CI was executed. “Executed” below means a source/file assessment, never a database observation. All database outcomes below are **predicted**, with author-run SQL in `codex-r4-probes/`. Earlier `.author-run.txt` files are author evidence about r3, not executions of r4 by me.

**B1 — predicted: restoring a fee after switching to the bill-line route bypasses A14.**

Evidence: `patch-26-frozen-r4.sql:1286` checks the nonvoid bill-line route only inside the new-root `late_fee` branch. The positive-reversal branch at lines 1303–1320 finds the root, takes the same charge lock, reads the charge FOR SHARE, and checks only `v_net + NEW.amount > c.amount`. It does not perform A14.

Probe: **02-restoration-and-boundaries.sql**, extending the frozen battery's T3e without disabling any guard. T3e leaves CC4's $5 posting LP4 fully reversed by LU4 and places CC4 on nonvoid draft bill 0a. The probe then inserts a +$5 `adjustment` reversing LU4. Prediction: admitted; readback shows **ledger net $5 and one live $5 fee line** for the same $5 charge. This is precisely the state that T3b and T3d prohibit. The underlying ledger tree is individually valid: +5 → -5 → +5; its own cap cannot enforce exclusivity with a bill line.

The same probe covers a `write_off`/`write_off_recovery` route using CC2: take back its remaining $4.99, bill the charge while its net is zero, then recover $4.99. Prediction: the recovery also restores the ledger route alongside the line. Both cases print their actual SQLSTATE/message on refusal and the money/line readback on admission. A negative take-back is tested separately.

This is not a request to reject legitimate full reversals or to remove the permitted route switch. Apply the other-route check to **every positive late-fee-tree restoration**, under the existing charge lock, and test restoration-after-line as well as line-after-restoration. Include the write-off recovery variant and both concurrency directions. The current charge lock orders these operations but cannot compensate for the missing predicate on one side.

**S1 — executed source assessment: round-3 race-producer finding is partly fixed, not complete.**

Evidence: `collections-26-frozen-r4.sh:250` (`waiting`), 291–321 (`verdict`), 344 onward (call sites), and the final CR15b branch; `mutations-26-frozen-r4.py:549` onward (`classify` and `SELFTEST`).

The improvements are real: `one`, `expect`, `late_sync`, setup and the two legs capture command failures; CR9 and CR12–CR14 add count readbacks; successful zero-row writes on those paths are BROKEN. The earlier simple CR7/CR7b connection-failure false-PASS route is removed.

Three remaining discrepancies with the plan/header:

- `verdict` still makes its readback optional. Calls for CR1–CR5, CR8 variants and CR11b omit it; an exit-zero B on a refusal leg becomes “damage: B was admitted” without proving a row/state change. CR3, CR6 and CR11 also have exit-zero admission paths without a readback in `verdict` (CR6 has a subsequent stage check). CR15b prints PASS on exit zero alone. Require a check-specific identity/state readback at every admission, including UPDATE outcomes.
- `waiting` does not inspect the status of its psql pipeline or propagate a failed monitor query separately. It can retry a failed read and later return 1, or return 0 after infrastructure failure. This is usually conservative for the final verdict, but does not meet “every psql call's exit status is read.” Preserve monitor failures as BROKEN, with diagnostics.
- The five new self-test cases remain **already-formatted producer output strings**, most beginning BROKEN. They test `classify`; they never feed FATAL, a failed connection, a failed readback or an exit-zero/no-row result into the actual producer functions. The requested producer-to-classifier test is still absent.

Literal source counterexample, not a database claim: `AST=0`, `BST=0`, `WAITED=1`, a refusal leg and no fourth argument reach `damage="B was admitted, not refused ..."` independently of whether a row exists. The classifier accepts the resulting named FAIL. This does not establish that any reported r4 mutation catch was false; it shows the implementation cannot yet substantiate its general claim. Do not count the 15/15 classifier result as producer testing.

**S2 — predicted: the charge row adds an undocumented transaction-level lock inversion.**

Probe: **03-A.sql / 03-B.sql**, run in that order on one fresh clone. A commits fixture setup, updates CC2's metadata and holds its row. At A's prompt, start B's one-cent restoration of LU2a; B takes the close-head SHARE lock, the charge advisory lock, then waits for the charge row FOR SHARE. Resume A, which attempts a restoration requiring B's advisory lock. Prediction: one session catches **40P01**. Either victim is valid; both test transactions end in ROLLBACK.

This directly answers the brief's universal deadlock question: **no**, the new order is not deadlock-free against every charge writer. A transaction can hold a charge row before entering either fee guard. The header discusses decision ordering and transfer/cancellation ordering but does not explicitly cover this charge-update-then-fee pattern. State the transaction-level protocol for charge edits and billing/posting, and retain retry of the whole transaction, not just the failed statement.

This is a liveness/contract finding, not evidence that a forbidden posting commits. Do not casually fix it by moving the fee lock ahead of the close head: the close participates in the existing ledger protocol. `void_invoice` also owns an invoice row before its close-head/tree work and charge dispositions (`sql/tu.sql:43453,43543,43558,43585`), and charge attachment reads the invoice FOR SHARE. Those existing writer orders must be considered when specifying any broader protocol. Probes 01/T3h, 05 and 06 retain the sequential void paths; they are not a proof of universal deadlock freedom.

**N1 — predicted database outcomes, executed source assessment: disposition of the r4 plan and my r3 items.**

“Fixed” means the named source defect is addressed, subject to author execution of the probes; it does not mean I reproduced the reported suite.

| Plan item | Disposition | Evidence / remaining limit |
|---|---|---|
| 1: isolation and charge read | Fixed for the reported stale-snapshot attack | Both ordinary fee paths invoke `collections_late_fee_lock` before reading the charge; the helper rejects any isolation other than READ COMMITTED. Charge is then read FOR SHARE. Probe 07 covers RR and SERIALIZABLE, including positive restoration at RR. S2 covers transaction-order limitations. |
| 2: partial reversal/net cap | Fixed for the original ledger-only overposting attack | `collections_late_fee_net` sums whole trees; new roots and positive restorations compare the prospective net with the amount. Probe 01/T1c–T1i covers partial reversal, repost and restoration. Probe 02 adds write-off recovery. This ledger bound is distinct from B1's missing cross-route check. |
| 3: one route per charge | **Partly fixed** | New roots and new lines mutually exclude each other under the charge lock; positive restorations do not check lines. B1 / probe 02. |
| 4: closed bills | Fixed as settled | `collections_dunning_stage` limits the closed-stage exception to ungated escalation; `enforce_dunning_event` retains a closed stage for a gated act whose decision does not name that bill. Probe 01 E2, S7, T4 covers the ladder, non-escalation resolution, plan resumption, location-act log and bill-specific reopening. |
| 5: old transaction/unseen execution | Fixed for the stated direction | Under the subject lock, decision insertion checks executed visits for the same customer/location against its transaction start. Probe 04 A/B covers both disconnect acts, with and without meter, a future-arrival attempt and a fresh-transaction retry. The opposite long-transaction direction remains R8. |
| 6: race producers | **Partly fixed** | S1: main failure handling improved; optional readbacks, monitor status and preformatted self-tests remain. |
| 7: invariant coverage | Fixed for the named drift | Nine helper bodies/settings/grants are added; deployment-history trigger and order-created-at NOT NULL are pinned; extra triggers on the five-table set are rejected. Probe 01/S10i–l. See N4 for the compatibility cost. |
| 8: unreachable late_fee undo branch | Fixed | Branch removed; S4f names the existing ledger reversal-type CHECK. Whole-tree corrections use the established reversal vocabulary. Probe 01/S4f and T1; probe 02. |
| 9: comments and missing checks | Fixed for the enumerated edits | Counts and function comments updated; S7c no longer claims a broken-plan event; strictness drift tested; T1f, T3f–i and T8 fill the named gaps. Frozen battery-21/-22 headers now state the -26 dependency. Remaining test scope limits are N5. |

My r3 **B1** (partial reversals) and **B2** (RR duplicates) are addressed as above. My r3 **S1** remains partly fixed; **S2** (unreachable undo contract) is fixed. My r3 **N1–N3** comment/dependency/strictness/void-rebill gaps are addressed by item 9; their caution about producer evidence and universal lock claims still applies. The author-run r3 probes confirm why those original B findings required changes; they do not certify this new revision.

**N2 — predicted: fee paths, writers, state changes and route boundaries.**

Probes **01, 02, 05, 06, 07** provide the executable cases behind this assessment.

For a valid ordinary line or root posting, the isolation check and advisory lock precede charge/other-route reads. It is not literally true that every late-fee-related write first enters that helper: negative reversals return early; positive reversals first read the immutable ledger root to determine whether they concern a late fee. The latter read acquires no new row lock. Base -23 also pins reversal writes to READ COMMITTED. That immutable classification read is different from reading the mutable charge/net before the mutex.

The negative early return preserves the `tally_void` path before any new charge read. A positive non-late-fee tree now does the root lookup, then returns. `ledger_tree_root` and ledger reads are already available to `tally_void`; this is not a new charge-table dependency for its ordinary bill reversal. Probe 02 enumerates effective table/column INSERT writers across installed roles, while 01/T3h and 05/06 exercise real sealed void paths. No extra role creation or grant is needed by the probes.

A separate writer cannot update the locked charge row while the fee-writing transaction holds FOR SHARE. **The same transaction can update its own row**, however; probe 02 records a waiver after fee work and rolls that case back. “Standing” is consequently an admission-time predicate, not a guarantee that no subsequent status change occurs before commit. Amount is different: the final mirrored `enforce_adhoc_charge_immutable` at `sql/tu.sql:45168` freezes it from insertion, including while pending; probe 02 expects its amount edit to fail. Do not infer mutability from the earlier superseded function definition in tu.sql.

The route predicates test `i.status <> 'void'`, with no credit-memo type exemption. A credit memo is not itself evidence that the original fee line's invoice is void. Probe 01/T3f–i tests the actual void-and-rebill path, including void and replacement within one transaction; it is intentionally permitted once the old bill is void. That is not the B1 escape. Probe 02 changes the draft carrier to credit_memo and tests A14 again. No complete credit-memo issuance workflow is certified here; the claim is about the predicates' absence of a type exemption. Full reversal permits switching routes, but B1 demonstrates that the switch is not preserved under restoration.

**N3 — predicted: temporal checks, later_blocks and residuals.**

Probe **04-A/B** makes the old transaction start explicit, commits a later execution, then attempts location-wide and meter-specific order/execute decisions from that older transaction. The lock key omits meter, and executions take both order and execute subject locks. Thus the new read is protected for both grains. The predicate is broader than “execution cites this decision”: it intentionally scans executions at that customer/location. A future executed arrival cannot normally manufacture the condition because F2f bounds it by the visit transaction's now(); 04-B prints that refusal. A retry begins after the committed arrival. CR15 covers only the execute/location-wide variant and uses timed sleeps; 04 expands the subject cases without claiming a measured result.

`later_blocks` is reset before assignment, populated for executions from both covering-decision queries with a NULL as-of cutoff, and otherwise left NULL. Probe 01/T6/T8 tests later execute/order blocks and the no-block case. Probe 02 supplies a fake value on an abort and tests ordinary app and owner UPDATE refusals. Probe 04 supplies a fake value on an execution. The column records what those queries found **at sync**; it is not a live list that changes when later decisions are inserted, nor proof of physical arrival time. An eligible successor alone is not a noneligible covering block.

R1's UTC business-day approximation, R6's core-authored ungated facts (resolved → payment plan → reminder), and R7's evaluation/enrollment/credit-reporting/type-based limits remain explicit scope boundaries. The removed-meter history is still date-grained and location-specific. R8 still trusts arrival supplied by the field tool, cannot replay past occupancy without occupancy history, and cannot repair the decision-first long-transaction window by adding the converse retry check. `record_seq` is recording order; it is not a physical-time attestation. These residuals are not new blockers for this scoped patch. The short-transaction contract, required cut-off configuration before go-live and external field-tool audit/report remain substantive integration work. B1 is an implementation omission in the settled one-route rule, not an accepted residual.

**N4 — predicted invariant behavior, executed source assessment: the exact trigger set is deliberately closed to later additions.**

Probe **01/S10i** adds a harmless extra stamping trigger and expects the invariant to reject it. At `patch-26-frozen-r4.sql:1875` the reverse EXCEPT comparison includes every noninternal trigger on the four new tables and dunning_events. Therefore a legitimate later stream adding a trigger there will also fail the invariant until that stream deliberately updates the manifest/contract. This is the direct cost of item 7's requested exact set, not evidence of a current patch regression. Coordinate such additions; “another stream added it” is not an automatic exemption.

The nine helper list and deployment-history guard match the new generator inputs. The NOT NULL check is explicitly one-way preservation, as requested. The invariant is a catalog-drift audit, not a data audit: B1's rows do not alter the function hashes or trigger set. S10j tests one replaced helper and S10k strictness; the lists cover the other named helpers even though each does not have its own negative test.

**N5 — executed source assessment; database expectations delegated to probes: test quality and limits.**

- **T1/M172/M184:** meaningful tests of remaining money and restored reversals across two posting roots. They stop short of restoration after the line-route switch. **T3/M185/M186** cover new roots in both sequential directions, not the positive descendant route. This explains why B1 can coexist with those checks.
- **S4b/M169** now uses $1 against a $5 unbilled charge, isolating amount equality from the upper bound. **S4c–e/M170–171** retain distinct amount, duplicate/net and void-source cases. **S4f** properly tests the base CHECK rather than claiming a viable late_fee reversal. **M168** still targets a bare posting. **M173** now targets the ungated-escalation exception.
- **T4/M187** tests a written-off bill and a location decision; E2 and S7 retain resolution and reminder/plan behavior. Add a resolved-bill location-log counterpart for direct coverage of both closed states, although the source predicate treats them together.
- **T6/T8/M189/M193** distinguish recording-time queries from arrival-cutoff queries and check both acts. Their single-transaction artificial later stamps are useful predicate fixtures; they are not elapsed-time concurrent executions. Probe 04 and the source CR10/10b supply separate schedules.
- **CR7c/d/M181–182** test the two helper calls' isolation pin, not just advisory locking. **CR12/M183** tests competing bill lines; **CR13** competing ledger roots; **CR14** posting then line. Add line then posting, restoration then line, and line then restoration with readback. Charge-status waiting is not directly exercised by these races.
- **CR15/M188** targets the new retry condition and reads back a wrong stamp when A succeeds. **CR15b** still lacks admission readback. Timed sleeps can make CR15 inconclusive when setup scheduling is delayed; explicit barriers are preferable. Do not treat infrastructure/scheduling failure as a mutation catch.
- **S10i–l/M190–192** test added trigger, changed helper, strictness and dropped NOT NULL. M190–192 are catalog-integrity mutations, appropriately narrower than behavioral protection claims. No mutation in M181–193 tests B1's missing restoration A14; a green set cannot prove a branch the set omits.
- **Migration** is unchanged from r2: its second-apply comparison of counts is narrower than a full “changes nothing” comparison, and marker-based reapply is not a new invariant audit. The relocated Python review copies retain live-tree path assumptions; do not execute them directly expecting identical fixture resolution. I make no new strict-apply, migration, classifier, 190-catch or 56-step CI claim.

**N6 — executed: probe delivery and execution instructions.**

All files are under `tests/v5.4.2-26/review/codex-r4-probes/`. Run as owner on fresh disposable clones with frozen r4 strictly applied and TEMP revoked from PUBLIC, tally_app and tally_core. Setup failures are errors, not expected refusals. All caught exceptions print SQLSTATE and message; no COPY probes are used. Every file ends in ROLLBACK.

| File(s) | Purpose / order |
|---|---|
| 01-frozen-regressions.sql | Frozen r4 battery with exception diagnostics added; predicted 323 checks, not measured. |
| 02-restoration-and-boundaries.sql | Battery fixtures plus B1 adjustment/recovery readbacks, negative take-back, amount/status boundary, later_blocks writes and writer inventory. |
| 03-A.sql, 03-B.sql | A first; at prompt start B, let B block, then resume A. Charge-row/advisory inversion; either session may report 40P01. |
| 04-A.sql, 04-B.sql | A first; at prompt run B to completion, then resume A. Old transaction retry for both acts/grains, future-arrival refusal, fresh retry. |
| 05-battery-21.sql | Frozen integrated -21 regression with exception diagnostics. |
| 06-battery-22.sql | Frozen integrated -22 regression with exception diagnostics. |
| 07-isolation.sql | RR/SERIALIZABLE late-fee writes, including positive restoration. |

03, 04 and 07 deliberately COMMIT their setup so another transaction can see it; 04-B also commits the execution needed by A. Their test/readback transactions end in ROLLBACK, and the author must drop the disposable clones afterward. The other probes roll back their entire fixture transaction. I created no clone and ran none of these probes. Static inspection checked their rollback endings and exception diagnostics; it is not SQL execution or a claim of successful setup.

Before the next freeze: close B1's restoration route, complete S1's producer evidence, clarify S2's charge-writer transaction order, and have the author run the probes and corresponding maintained regression tests.
