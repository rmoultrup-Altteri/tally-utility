# Codex — v5.4.2-26, review round 6

**Verdict: not yet.** The round-5 overcharge is addressed by the new arithmetic. The positive-row reference fix also addresses the reported example. One smaller reference-integrity gap remains under the stated “tree's own charge” rule: a negative row in a late-fee tree can name an ordinary charge. This is **S1**, not a demonstrated overcharge. No new B item identified.

Database outcomes in this review are **predicted**, not executed. The author must run the supplied probes; an unexpected setup error is not confirmation. Source inspection and the database-free shell self-test are the only executed checks.

**N0 — executed: freeze and review boundary.**

Verified the brief first with the eight frozen sources, before substantive review. All nine match:

| File | md5 |
|---|---|
| review-brief-26-r6.md | cd71743c20d175e18623715116bfbd23 |
| patch-26-frozen-r6.sql | a2627e868af710a938859d0af5e469f9 |
| battery-26-frozen-r6.sql | 3374b72d4bf03c87011f1fc648ada364 |
| collections-26-frozen-r6.sh | 7d8261eb0cf1b231e2aaf441d25891c5 |
| mutations-26-frozen-r6.py | 195cd2d2b3f2e5e05796787e7efcf6ef |
| migration-26-frozen-r6.py | 607a7f540c80a24dc6cb76f4a6871152 |
| fill-manifest-26-frozen-r6.py | 1477cb9fa34c59472d081011bf9f77fc |
| battery-21-for-26-frozen-r6.sql | 6374028ac799c67b2f5ff37f69a6b115 |
| battery-22-for-26-frozen-r6.sql | a2db5166491b92abe67e91afcbdc052f |

Read the r6 plan first after verification, then the original brief, my r5 review and author-run evidence, the r6 diffs/frozen sources, design/inventory, applicable decision-log/ruling material and PATCH-LESSONS. Did not read opus-r6.md or fable-r6.md. Ran no database command, Docker, race, mutation runner, migration runner, manifest generator or ci.sh. The permitted frozen shell `--selftest` exited 0: **28 cases passed**.

**S1 — predicted: the negative branch still permits another ordinary charge's reference.**

Evidence: `patch-26-frozen-r6.sql:1491–1497` versus `:1515–1531`. Probe: **02-extra-boundaries.sql**, `S1 predicted gap`, with persisted-row readback and a positive-row control.

After W7, CF7's posting PF7 has $5 standing. Create a separate ordinary `miscellaneous` charge with no collections decision. File a -$1 adjustment beneath PF7, with `reference_type='adhoc_charge'` and `reference_id` naming that ordinary charge. The negative branch calls `collections_is_late_fee_charge(NEW.reference_id)`, gets false, and returns. The base reversal rules check the tree, sign and cap, not equality of the polymorphic charge reference to the root's charge. Predicted result: the adjustment persists with two different charge identities. The same ordinary reference on a positive restoration is refused by the new unconditional comparison.

This is outside the original **positive row naming another gated charge** example, which r6 fixes. It is nevertheless inside the broader r6 promise at lines 181–182 and the new diagnostic: a row in a late-fee posting's tree names that charge or none. U2d checks a negative row naming another **gated** charge; W7b checks a **positive** row. Neither catches this combination. No amount transfers to the ordinary charge, and this probe does not claim aggregate overcharging.

Apply the tree's own-reference check to negative descendants that name a charge as well, independent of whether the named charge is gated. Preserve the early exit for writers such as tally_void that name no adhoc charge. Add negative ordinary-reference and own-reference controls. If the intended contract deliberately excludes this combination, narrow and justify the universal promise instead; the present code and words disagree.

**N1 — executed source assessment; database results predicted: disposition of round 5.**

| R6 plan item | Disposition | Evidence |
|---|---|---|
| 1, written-off count and prospective amount | **Fixed for the reported cases** | Downward cut at top-level negative write-offs; effective subtree remaining; positional up-walk. W1–W6, probes 01–03. |
| 2, tree's own charge | **Fixed for the r5 finding; partly fixed for the stated general rule** | New comparison precedes the charge lock in the positive branch. W7b/c address my r5 S1. S1 above is the remaining negative/ordinary combination. |
| 3, NaN charge | **Fixed** | A1 explicitly excludes numeric NaN in addition to requiring positive amount. W8a and M217 distinguish that change from zero/negative rejection. Probe 01. |
| 4, K-22 alternative | **Fixed as documentation** | R9 names all three changes, requires separate tests, and does not claim the alternative is implemented. My r5 S2 is addressed. |
| 5, tests and words | **Fixed for the enumerated omissions** | W3/W4 partial and multiple postings; W5 recovery descendants; W9 deep nsf/adjustment; CR19/M218 restoring row lock; S10m/M219 index; corrected 28 count, whole-tree cap attribution and lock-order warning. N3 records test limits. |

My r5 **B1** is addressed: W1b restores the missing outstanding $5 after a recovery take-back; W1c/d close reposting and billing; W2 excludes a positive credit write-off from negative write-off accounting. My r5 **S1**'s exact positive mismatch is addressed; my r5 **S2**'s unsafe two-term alternative is no longer advertised as sufficient. My r5 **N1–N4**'s remaining integration and temporal limits persist as explicit contracts, with the corrected count/index wording and new coverage described here. N5 was probe delivery; the r6 delivery is below.

The plan's notes are handled accurately: the microsecond coincidence is explicitly residual, marking billed without a line is an application contract, and -23's whole-tree reversal cap is the current enforcement behind the earlier -22 write-off rule. No claim that a timestamp proves transaction identity, or that a charge-status edit itself performs a compensating ledger entry, is warranted.

**N2 — predicted: arithmetic, ancestry and depth.**

Probes **01** (W1–W9 and earlier cases), **02** (additional controls) and **03** (real depth-limit insertion) carry these predictions.

For a valid finite-valued tree, `net + written_off` equals the sum of entries left after removing each top-level negative-write-off subtree. The selected subtrees are disjoint: stopping the descent at the first negative write-off prevents nested double counting. `ledger_entry_remaining` includes all corrections beneath the cut, irrespective of their labels. Consequently a positive insertion inside a selected subtree changes net and outstanding write-off by opposite amounts; outside it, the insertion adds its amount to held value. The new up-walk chooses precisely those cases. This is the useful justification for zero prospective addition, not the word “recovery.”

Concrete boundaries:

- **Recovery taken back:** W1 gives net 0/off 5, refuses repost and line, admits a second recovery to net 5/off 0, and still refuses repost. The departure from the plan's original test list is correct. Probe 02 also attempts an excess recovery after that: the base whole-tree cap must refuse it.
- **Positive write-off:** W2 gives net 2/off 0, not negative outstanding write-off. Its remaining $3 restoration adds $3. Probe 02 takes back the positive write-off with a negative recovery, then restores that take-back; the final positive row lies beneath a positive write-off but no negative one, so it counts its amount.
- **Partly taken-back posting:** W3 gives net 0/off 3, then net 5/off 0 after restoring $2 and recovering $3. A full repost cannot consume a partial $2 capacity.
- **Two roots of one charge:** W4 holds the written-off second root while refusing restoration of the first root, both before and after recovery. Root sums retain both postings.
- **Below a recovery/take-back:** W5's positive adjustment is inside the negative cut and still passes through the standing-charge and route checks. W9's deep positive adjustment/nsf outside a cut reaches those same checks. Zero prospective addition does not bypass the tail.
- **Nested write-offs:** W6 counts the outer subtree once (net 2/off 3), then returns to net 5/off 0 when the inner write-off is recovered. The base checks each affected ancestor, so zero prospective addition is not permission to over-recover a write-off.
- **Depth 1000:** the down-walk seeds the root at depth 1 and includes depth 1000; the up-walk includes its starting entry at depth 1. The existing lineage guard refuses a 1001-entry chain. Probe 03 tests a cut at 998 with descendants through 1000, then a first negative write-off exactly at 1000, and refusal at 1001. No trigger is disabled. This is an expensive probe, not an executed timing result.

The -22 regression battery and nested-cap cases are supplied as probe 05 against -26/-23. The reasoning depends on the existing immutable, acyclic, same-customer lineage and whole-tree caps. General ledger NaN remains the separately documented money-stream issue; this round's fix is specifically the gated charge's amount.

Both new walks pin search_path and disable sequential scans, hash joins and merge joins, joining on the lineage link. Their body/settings/grants are in the invariant manifest. Probe 02 removes a setting from each and expects invariant refusal. S10m in probe 01 tests the nonunique lines index's removal. These are source/catalog checks, not EXPLAIN or production timing evidence.

**N3 — executed source assessment and shell self-test; SQL and race outcomes predicted: test quality.**

W0 creates nine independent charge fixtures. W1–W6 assert concrete net/off values rather than only a total that could hide a negative component. W7 tests the original mismatch and the matching positive reference; W8 tests NaN; W9 tests the previously lost deep path without the invalid void_reversal fixture. S10m drops the actual index inside the expected-refusal subtransaction and checks the invariant's index diagnostic.

One check remains narrower than its label: **W3g “not one cent more” posts a new root at $0.01 against a $5 charge.** It is refused by the exact-charge-amount predicate before the aggregate bound. It is not evidence that the bound catches a one-cent incremental restoration. Probe 02 requires the precise diagnostic to make that distinction observable. Relabel it or add a valid incremental descendant with available parent capacity but no charge capacity. W4c/f already exercise the latter principle at $5, so this is a coverage note, not a new arithmetic blocker.

**U1l:** agree with the change. A direct adjustment beneath a negative write-off adds zero under -26's positional rule, but -23 prohibits a non-recovery directly naming a write-off. Matching that rule is correct. **M214 at U1l:** agree with the first-failure anchor. Reverting prospective addition to a type test makes -26 refuse it first with A13, changing the expected diagnostic. This catch tests diagnostic ordering; W5a is the valid deeper adjustment that demonstrates why the positional rule matters.

| Mutation | Source assessment of named first check |
|---|---|
| M198 / U1f | Charging a recovery's amount again rejects the valid direct recovery. |
| M205 / U3a | Removing the entire amount guard first exposes the negative-charge fixture, before NaN. |
| M211 / W1b | Old label sum loses the recovery take-back's outstanding balance. |
| M212 / W2b | Counting positive write-offs makes outstanding write-off negative. |
| M213 / W6b | Descending through a negative write-off double-counts the nested one. |
| M214 / U1l | Correct re-anchor for the diagnostic change described above. |
| M215 / W5a | Parent-only ancestry misses the negative write-off above the recovery take-back. |
| M216 / W7b | Removing the new positive reference comparison admits the original mismatch; does not cover S1. |
| M217 / W8a | Removing only NaN exclusion leaves U3a/b intact and exposes NaN. |
| M218 / CR19 | Removing restoration FOR SHARE permits the stale pre-waiver read. |
| M219 / S10m | Removing this index's manifest entry loses the dropped-index refusal. |

CR19's A updates the charge row without taking the fee advisory lock; B restores its taken-back posting. Thus the new wait targets the charge row, unlike a race where another fee writer also owns the fee mutex. The verdict requires waiting, the A13 diagnostic and absence of B's ledger row; producer/monitor/readback failures are classified separately. Probe **10-A/B** provides a manual schedule. I did not execute CR19 or certify the reported 216 first-failure catches. The executed **28-case self-test** validates producer classification, not real scheduling. The existing timed race startup and limited independent readback of A remain limitations, not new r6 regressions.

Migration and manifest generation are unchanged. The second-apply count comparison remains narrower than full catalog/content identity. Frozen Python files retain live-layout path assumptions. I did not run them or reproduce strict apply, the 398/143/170 database checks, migration counts, mutations or the 56-step CI claim.

**N4 — executed writer/source assessment; database outcomes predicted: locks and residuals.**

The revised paragraph no longer recommends taking the fee mutex before an eventual ledger close-head lock. For an ordinary positive fee descendant, the earlier accounting-freeze BEFORE trigger takes the close head; -26 takes the fee mutex and charge FOR SHARE; -23 takes the tree lock afterward. A negative take-back/write-off may take the tree without the fee mutex. Updating a charge first may hold its row before asking for the fee mutex. These inversions require whole-transaction retry; they are not removed by r6. Probe **06-A/B** preserves the charge-row/fee-lock deadlock schedule. Probe **07** covers the isolation restrictions.

The final mirrored `void_invoice` implementation holds its invoice, then close head/tree, then disposes its adhoc charges and writes its invoice_void reversal. Its reversal does not name an adhoc charge and does not need the new helper grants. Charge marking and void disposition do not alter the decision/bill/type columns watched by A1. Lines retain charge-then-invoice locking, so the documented void/line inversion remains. Probes **04/05** retain the integrated -21/-22 writer checks; probe **01** retains void/rebill, application-role and earlier invariant coverage. I found no new explicit stored writer in the mirrored source that requires the newly prohibited positive cross-charge reference. This is source tracing, not a claim that all future application transactions obey the contract.

The lock paragraph accurately describes these hazards. Arbitrary transactions touching several charges can still choose conflicting orders; “retry gives the right outcome” means rerun all work with fresh reads, not retry the final INSERT inside stale application state. Marking a posted charge billed without its line and compensating a subsequent waiver remain application responsibilities.

**R1, R6, R7, R8 and R9 are not blocking on their stated scope.** R1 retains UTC-day/core evaluation alignment. R6 retains explicitly ungated bookkeeping stage changes. R7 retains the core evaluator, enrollment/reporting integration and unrecognizable-reference limits; it does not excuse S1, where a recognized fee tree explicitly names a different charge. R8 now accurately acknowledges two transactions starting in the same microsecond; caller arrival, short decision transactions and missing occupancy history remain stated limits. Probes **08-A/B** and **09-A/B** retain later-arrival and exact-arrival boundary/retry checks, without claiming to reproduce a coincident transaction-start tie. R9 leaves the conservative K-22 default in place and describes the alternative as a new tested policy change. K-22 remains pending; this review does not settle it for Kyle.

The design/ruling split remains appropriate: recorded eligibility and fail-toward-protection shapes are database rules; calculating protections, required onboarding settings and rule data are core work. The r6 changes do not change the monthly-fee decision model, notice/disconnect subject grain, supervisor evidence requirement or field-tool boundary. Probe 01 retains their implemented regression checks.

**N5 — executed: probe delivery; every SQL outcome remains predicted.**

All probes are in `tests/v5.4.2-26/review/codex-r6-probes/`. Run as owner on fresh disposable clones with frozen r6 strictly applied, TEMP revoked from PUBLIC/tally_app/tally_core. No role creation/alteration. Each numbered probe gets a separate clone; A/B companions share one. Every file ends in ROLLBACK and caught errors print SQLSTATE and message with RAISE NOTICE. No COPY probe is used.

| Files | Purpose and order |
|---|---|
| 01-frozen-regressions.sql | Frozen r6 battery with caught-error notices. |
| 02-extra-boundaries.sql | Full r6 battery, then S1, positive-write-off descendant, excess recovery, W3g diagnostic and plan-setting drift. |
| 03-depth-bound.sql | R6 fixtures through U0; real 997–1001 depth boundaries. Potentially expensive. |
| 04-battery-21.sql / 05-battery-22.sql | Separate-clone integrated frozen regression batteries with notices. |
| 06-A.sql / 06-B.sql | Charge edit/restoration deadlock: start A; at prompt start B; once B waits on A, resume A. |
| 07-isolation.sql | RR/SERIALIZABLE path refusals, including restoration. |
| 08-A.sql / 08-B.sql | Start A; at prompt run B to completion; resume A. Later arrival, both acts/grains, fresh retry. |
| 09-A.sql / 09-B.sql | Start A; enter its printed transaction timestamp at B's prompt; complete B; resume A. Exact arrival and retry. |
| 10-A.sql / 10-B.sql | CR19: start A; at prompt start B; confirm B waits on A; resume A to commit waiver; B must report A13 and row absence. |

06–09 reuse my previously supplied schedules with the frozen prerequisite changed to r6; their retained earlier fixture checks are not presented as the new 398-check battery. Multi-session probes commit fixtures so the other session can see them; 07 also commits its isolation setup. The final test transactions roll back. Drop the disposable clones afterward. Only this review and these probe files were written by this reviewer.
