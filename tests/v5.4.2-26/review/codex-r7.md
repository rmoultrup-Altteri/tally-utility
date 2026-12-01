# Codex — v5.4.2-26, review round 7

**Verdict: ready.** No B (blocking) or S (should-fix) item identified. The r6 negative-reference finding is fixed for a resolved tree. The requested sign/depth coverage and combined snapshot read are present. Item 1 is recorded as Ryan's accepted R10 contract, not closed by enforcement. I found no worse money state through that exception than the recorded excessive written-off balance and consequent refusal.

This is a **source-only verdict**. All database outcomes below are **predicted**, with probes for the author in `codex-r7-probes/`. I did not reproduce the reported SQL, migration, race, mutation or CI runs. A setup error or a different refusal does not confirm a prediction.

**N0 — executed: freeze verification and review boundary.**

Before substantive review, verified the brief against `review-brief-26-r7.md5`, then all eight frozen files. All nine matched:

| File | md5 |
|---|---|
| review-brief-26-r7.md | cdd2443a3862cd21828b49a6057b49c8 |
| patch-26-frozen-r7.sql | c9408956a11886e8236de4b6a90f4349 |
| battery-26-frozen-r7.sql | be35e4e1982532a530c4c77a7ba3d573 |
| collections-26-frozen-r7.sh | 7d8261eb0cf1b231e2aaf441d25891c5 |
| mutations-26-frozen-r7.py | df6e02d5ee3c0678583a95177cea56dd |
| migration-26-frozen-r7.py | 607a7f540c80a24dc6cb76f4a6871152 |
| fill-manifest-26-frozen-r7.py | 1477cb9fa34c59472d081011bf9f77fc |
| battery-21-for-26-frozen-r7.sql | 6374028ac799c67b2f5ff37f69a6b115 |
| battery-22-for-26-frozen-r7.sql | a2db5166491b92abe67e91afcbdc052f |

Read the r7 plan first after verification, the original brief, my r6 review and relevant author-run evidence, the three r7 diffs, frozen sources, mirrored ledger/void helpers, design/inventory, DECISION-LOG, relevant GBM ruling material and PATCH-LESSONS. Did not read `opus-r7.md` or `fable-r7.md`. Ran no Docker, psql, CI, races, migration, manifest generator or mutation runner. The permitted frozen shell `--selftest` exited 0 with **28 cases passing**. Counted **420** battery check calls in source. Independently recomputed the changed ledger guard body's md5: `e9fdca68fbc621956d59100e823a26b6`, matching its invariant entry.

**N1 — executed source assessment; database outcomes predicted: round-6 disposition.**

| Plan item / earlier item | Disposition | Evidence |
|---|---|---|
| 1: child before parent | **Recorded as residual R10**, per Ryan's December 1 call | Patch header 327–339 and guard's unresolved-root return; probe 02. The parent-first controls remain X1d–f. No request to reinstate the dropped blanket refusal. |
| 2: negative row naming an ordinary charge / my r6 S1 | **Fixed within the resolved-tree contract** | Negative branch at 1554–1573 compares the supplied charge with the root's charge before asking whether the supplied charge is gated. X2a/b; probes 01/02. |
| 3: missing walk sign/depth checks | **Fixed as test coverage** | X3–X6, M223–M226, and X1d's earlier depth catch; probe 01. The walks themselves did not change. |
| Separate arithmetic reads | **Fixed** | One `SELECT ... INTO v_net, v_off` at 1580; both helpers and their transitive table-reading arithmetic helpers are STABLE. Probe 02 checks the catalog and combined statement. |
| W3g label / my r6 N3 | **Fixed** | W3g now demands the exact-amount diagnostic; W4g tests a valid one-cent descendant with parent capacity but no charge capacity. Probe 01. |
| R9 billed-line alternative | **Recorded correctly** | R9 now includes refusal of recovery while the alternative policy's billed line stands. It remains a proposed policy change, not current behavior. |
| Depth-1000 write-off | **Recorded correctly** | R7 states that recovery would be entry 1001. Probe 03 includes that exact recovery attempt, not merely a generic adjustment at 1001. |
| R7/R8 order; scratch ownership | **Fixed / followed** | Header now puts R7 first. This review's SQL lives only in `codex-r7-probes/`; no shared race logs. |

My r6 N1/N2 arithmetic and prior-fix assessments remain applicable: r7 changes neither walk nor the positional prospective addition. My N4 lock/core contracts remain explicit; r7 does not purport to remove lock inversions or implement the core evaluator. N5 was probe delivery, renewed below. There is no unresolved r6 S item outside the accepted R10 exception.

**N2 — executed source tracing; database outcomes predicted: references and writer compatibility.**

For a negative row naming an adhoc charge and a visible lineage, the new branch reads the root. If that is a late-fee posting with an adhoc-charge reference, equality is required regardless of whether the supplied charge is ordinary or gated. Equality returns successfully; mismatch raises A15. Outside such a tree, naming a gated late fee still raises A15. The positive branch retains its unconditional root-charge comparison.

X2a specifically reproduces my r6 S1 with an ordinary charge; X2b is the matching-reference control. U2d retains the other-gated-charge case. Probe 02 additionally admits an ordinary negative correction outside any late-fee tree. The root lookup and ledger SELECT introduce no new privilege requirement for tally_app; the helper was already granted by -23.

`void_invoice`'s final mirrored implementation writes a single `invoice_void` reversal per statement (`sql/tu.sql:43634`), not an adhoc-charge reference. Such negative rows still return without calling the new lookup or the late-fee helpers. A positive non-fee correction with no charge reference likewise retains its existing early return. I found no newly rejected stored writer. Probes 04/05 retain the frozen -21/-22 regression batteries; probe 01 retains -26's integrated writer and invariant checks. Their results are not claimed as executed here.

R10 is a real qualification to the reference rule: probe 02 also lists a positive ordinary-reference descendant before its take-back, then a negative ordinary-reference child whose immediate parent is visible but whose ancestor is not. Neither has a discoverable root at its BEFORE check. Predicted result: the mismatched references persist, with only $4 remaining from the original $5 posting. An unresolved **ancestor**, not just an absent immediate parent, is sufficient. This falls within the stated child-before-entry contract and “-26 does not judge it” limitation; it does not credit or debit the ordinary charge. No renewed S1 is asserted for that accepted exception. Conversely, an unresolved row explicitly naming a gated late-fee charge still encounters A15; R10 is not a promise to admit every out-of-order reference shape.

**N3 — executed source assessment; database outcomes predicted: snapshot and R10's money boundary.**

The combined statement calls `collections_late_fee_net` and `collections_late_fee_written_off`; both call `ledger_entry_remaining`, which calls `ledger_tree_ids`. All four are SQL STABLE, with no volatile table-reading descendant in this arithmetic path (`patch:1274–1335`, `tu.sql:42935–42975`). Thus the new statement has one snapshot for both figures. This addresses the specific two-read over-count concern. It does not make a negative correction take the fee mutex or eliminate the documented deadlock/retry contracts. Probe 02 verifies the declarations and exact combined SELECT; I did not simulate a concurrent commit between expressions.

Probe 02's R10 reproduction starts with a $5 root and inserts, in one statement: +5 restoration R1 under an unseen -5 take-back U, -5 write-off W1 under R1, +5 restoration R2 under U, -5 write-off W2 under R2, then U under the root. Predicted final figures: **net 0, written off 10**. Each ordinary recovery, a new posting, and a bill line is refused. This is the accepted stuck state, not an overcharge.

I also traced and supplied attempts to exceed that boundary:

- Two unoffset +5 restorations before their common -5 take-back: -26 misses the unresolved children, but -23 refuses the completed tree's ancestor cap.
- A taken-back first root and a second standing $5 root: listing descendants before a new restoration does not hide the restoration that finally connects to the existing negative parent. That positive connecting row reaches A13. The charge remains at $5 across its roots.
- The same connecting shape after the charge is billed on a line: the visible positive connection reaches A14. The ledger remains zero.

The reason the cap helps here is more specific than “each root is capped.” A positive connecting row outside a negative-write-off subtree is charged at its amount by -26; its final subtree can contribute no more than that amount under -23. A negative connecting row's completed subtree cannot add positive money. Inside a negative-write-off subtree, restoring money exchanges net with outstanding write-off; ordinary visible recoveries still pass the charge's status, aggregate and route checks. The out-of-order shape can inflate the sum of outstanding write-offs without increasing a completed root beyond its cap. I found no sequence defeating the charge-wide bound through the tested connecting shapes; this source assessment is not an executed exhaustive search or a proof about unrecognizable, unlinked fees covered separately by R7.

R10's operational loss is not necessarily bounded to $5: repeating written-off restoration siblings can inflate the written-off figure further. Its text says “above its amount,” not “at most twice,” which is appropriate. Preserve the parent-before-correction and oldest-first contracts at the mirror; a green battery does not replace them.

**N4 — executed test-source assessment; SQL/mutation outcomes predicted: W and X checks.**

W3g now describes what actually refuses its new $0.01 root: a posting must equal the charge amount. W4g is the requested aggregate-bound check: UF4 has room for a one-cent restoration while the other recovered posting already holds the charge's $5. Its diagnostic requires “never more of it than its amount.” These are distinct checks.

X0 sets up independent charges and one ordinary charge. X1d uses one INSERT with parents first, so its second restoration must see the first restoration's depth-four write-off. X1e/f verify the admitted prefix and its concrete net/off values. X2 tests both refusal and admission for the changed branch. X3 places a positive correction beneath a **positive** write-off after a fresh posting; X4 counts a **negative** write-off below a positive one. X5 measures the depth-four cut. X6 requires a positive row whose negative write-off is beyond a three-entry up-walk, and verifies its resulting net/off pair. These fixtures match their labels.

| Mutation | Named check | Why the source predicts a behavioral catch |
|---|---|---|
| M221 | X2a | Reinstating the gated-charge-only comparison admits the ordinary mismatch. |
| M223 | X3d | Treating a positive write-off as a negative cut makes the $2 addition zero and admits $7 from $5. |
| M224 | X4b | Stopping descent at a positive write-off hides the nested negative write-off; expected off=2 becomes 0. |
| M225 | X1d | A three-level down-walk misses XW1 at depth four, so the second restoration is admitted instead of raising A13. |
| M226 | X6b | A three-entry up-walk misses the negative write-off; it charges another $5 and wrongly refuses the valid restoration. |

**Agree that M225 belongs at X1d, not X5b:** X1d occurs first and already needs depth four. The expected-refusal failure precedes the later arithmetic assertion. The sign conditions each now have a targeted check. The depth mutations shorten the walk to three; they test adequate reach, not removal of the safety upper bound. Probe 03 separately addresses 1000/1001.

Static AST/literal inspection, without importing or running the mutation module, found exactly one replacement anchor each for M200, M201, M202, M221 and M223–M226. M200/U2b and M201/U2d remain earlier branch checks. The classifier still requires the named check to be the first failure and rejects infrastructure failures. I do not certify “221/221, each first” from source alone. Similarly, the brief's strict-apply, migration, 35 race results, earlier-battery totals and 56-step CI results remain author-reported, not reproduced by this review.

**N5 — executed residual assessment; covered SQL outcomes predicted.**

No listed residual is blocking on its stated scope:

- **R1:** UTC dates and the core's local-day weather/evaluation contract remain explicit.
- **R6:** recording order drives stages; ungated bookkeeping steps can resume collections. The source does not promise a monotonic stage ladder.
- **R7:** core evaluation, enrollment approval work, recognizable charge references, compensating waiver/void entries, and billed-with-line discipline remain integration contracts. The new depth-1000 sentence is accurate and fails closed; probe 03 exercises it. It is not evidence that a recovery can always be represented at any depth.
- **R8:** caller arrival, short decision transactions, later-block reporting, missing occupancy history and the same-microsecond tie remain expressly limited. No r7 change strengthens those guarantees.
- **R9:** K-22 remains open. The current recovery-only policy is unchanged. The documented alternative still needs all three arithmetic changes and separate tests; its new billed-line case correctly retains the cross-route refusal. No alternative was applied or tested here.
- **R10:** accepted as a writer/load-order contract, with the boundary and reference qualification in N2/N3. The written-off imbalance is not being reported again as an unaccepted defect.

The design/ruling split remains intact: database record integrity and fail-toward-protection shapes, core evaluation of the actual protections, supervisor evidence for the field exceptions, and an external field-tool boundary. The r7 diff changes none of those decisions.

**N6 — executed: probe delivery; all database outcomes predicted.**

Run each file as owner on its own fresh disposable clone with frozen r7 strictly applied, with TEMP revoked from PUBLIC, tally_app and tally_core immediately after cloning. Fixtures then exercise application paths under tally_app where the frozen batteries do. No roles are created or altered. Each file ends in ROLLBACK; every caught error prints SQLSTATE and message via RAISE NOTICE. There are no COPY or two-session probes in this delivery.

| File | Purpose |
|---|---|
| `01-frozen-regressions.sql` | Frozen r7 battery with caught-error notices; expected 420 checks. |
| `02-r10-and-boundaries.sql` | Same battery, then R10 imbalance and recovery refusals, base cap, unresolved-ancestor references, two-root and billed-line attempted bypasses, ordinary-charge control, snapshot-helper catalog checks. |
| `03-depth-bound.sql` | Previously author-run r6 fixture prefix and real guarded chain, valid against unchanged r7 arithmetic; adds the exact recovery from a depth-1000 write-off. Potentially expensive. |
| `04-battery-21.sql` | Frozen -21 regression battery with caught-error notices. |
| `05-battery-22.sql` | Frozen -22 regression battery with caught-error notices, including its admitted out-of-order recovery shape. |

Only this review and these probes were written by this reviewer. No frozen or application source was modified.
