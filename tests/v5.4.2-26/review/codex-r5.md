**Codex — v5.4.2-26, review round 5**

**Verdict: not yet.** The original restoration escape is closed, but the new written-off balance ignores corrections beneath recoveries. Source tracing predicts that one $5 charge can again leave $10 standing. The positive-restoration branch also misses one charge-reference check. All database outcomes below are **predicted**, with executable probes supplied for the author.

**N0 — executed: freeze verification and review boundary.**

Checked the brief and all eight frozen files before reviewing anything else. All matched:

| File | Verified md5 |
|---|---|
| review-brief-26-r5.md | 68b023540f5c3de944c7e04ae64d18ce |
| patch-26-frozen-r5.sql | 4e873173d9e41c6edbc3aa66381383b5 |
| battery-26-frozen-r5.sql | 30e19fee083d94455528963861283d56 |
| collections-26-frozen-r5.sh | 626f76ff1296b5e3483a40de582311bc |
| mutations-26-frozen-r5.py | b613635ab39759a1eff9ede924d8a675 |
| migration-26-frozen-r5.py | 607a7f540c80a24dc6cb76f4a6871152 |
| fill-manifest-26-frozen-r5.py | 1477cb9fa34c59472d081011bf9f77fc |
| battery-21-for-26-frozen-r5.sql | 6374028ac799c67b2f5ff37f69a6b115 |
| battery-22-for-26-frozen-r5.sql | a2db5166491b92abe67e91afcbdc052f |

Read the r5 plan first after verification, the original brief, my r4 review and author-run evidence, the changed source and its base ledger/void contracts, design, inventory, relevant decision records and PATCH-LESSONS. Did not read opus-r5.md or fable-r5.md. Ran only the permitted frozen shell script with `--selftest`: exit 0, every emitted case passed. No docker, psql, race execution, mutation runner, manifest generator, migration runner or CI execution. The reported 354/207/143/170/56 database-suite results remain the author's results, not reproduced here.

**B1 — predicted: undoing a write-off recovery releases the route and permits $10 from a $5 charge.**

Evidence: `patch-26-frozen-r5.sql:1235–1243`, `:1411–1413`, `:1432–1434`; base `sql/tu.sql:43140–43160` and `enforce_ledger_reversal`'s whole-tree caps. Probe: **02-tree-boundaries.sql**, first two cases.

`collections_late_fee_written_off` sums only rows whose labels are `write_off` or `write_off_recovery`. A recovery can itself be taken back by an ordinary negative adjustment. That adjustment changes what remains recovered under -23's implementation of -22's cap, but is absent from the new helper.

All rows below have the same tenant/customer, date, transaction timestamp, and ordinary valid reversal links. No owner bypass is needed for the writes:

| Step | Row/link | Charge net | Helper's written off |
|---|---|---:|---:|
| 1 | P: late_fee +5 | 5 | 0 |
| 2 | W: write_off -5 under P | 0 | 5 |
| 3 | R: write_off_recovery +5 under W | 5 | 0 |
| 4 | U: adjustment -5 under R | 0 | **0** |
| 5 | P2: new late_fee +5 for the same charge | 5 | 0 |
| 6 | R2: write_off_recovery +5 under W | **10** | **-5** |

At step 4, W's remaining subtree is -5: its recovery has been undone. The helper nevertheless reports no written-off balance. P2 passes A13. At step 6, `v_add = 0` for a recovery; the guard sees `5 + 0 + 0 <= 5`, and admits R2. The base ledger cap also permits R2: the recovery descendants under W net to +5, and each posting root individually remains within its own $5. The defect is the aggregate charge bound across roots, not a failure of the per-tree base cap.

The independent line case in probe 02 stops after step 4 and bills the charge as a line: predicted admission despite an outstanding write-off. A later recovery would then hit A14, but that does not repair the already incorrect route release.

Fix the outstanding write-off calculation using effective descendants, not just the recovery labels. Walk each posting tree once with explicit write-off ancestry; do not naively sum every write-off subtree, which double-counts nested write-offs. Revisit the prospective change as well: a correction under a recovery can move money between net and outstanding write-off without being labeled `write_off_recovery`. Add both route tests, recovery take-back/restoration, nested write-offs, partial variants, and cross-root cases. This directly invokes PATCH-LESSONS `a-row-is-not-its-subtree`. It is not residual R7: the database recognizes this gated charge and all of its lineage.

**S1 — predicted: a positive descendant under fee A can name a different gated fee B.**

Evidence: `patch-26-frozen-r5.sql:1388–1414`, compared with the checks at `:1393–1401` and `:1417–1428`. Probe: **02-tree-boundaries.sql**, `reference_mismatch`.

Post CD1 for $5 and take it back completely. Waive CD4. Insert a +$5 adjustment under CD1's take-back, with `reference_type='adhoc_charge'` and `reference_id=CD4`. The positive branch recognizes CD1's root and reaches its shared tail. It never compares the new row's charge reference to that root or checks CD4. Predicted result: admitted row naming waived CD4, while its money and checks belong to CD1.

The negative branch rejects the analogous mismatch (U2d), and the positive branch rejects a gated reference under a *non-fee* tree (U2j). Neither covers a positive row under a *different fee's* tree. Add that case and require a gated reference to match the fee root on this path too. Classed should-fix because the example consumes CD1's legitimate capacity rather than demonstrating another aggregate overcharge; it nonetheless contradicts A15's explicit reference-integrity promise.

**S2 — predicted: the advertised K-22 alternative is not safe as a two-predicate edit.**

Probe: **08-k22-alternative.sql**. It starts from frozen r5, changes only the two predicates identified by M196/M197 inside its rolled-back transaction, and leaves all other guards intact.

Removing the written-off term from the line check and the posting/restoration bound permits post +5, write off -5, repost +5. The next recovery +5 also passes: `v_add` is still zero, so the new bound sees `net 5 + add 0 <= amount 5`. Predicted net: $10. This counterexample needs no reversal of a recovery and is separate from B1.

Kyle's alternative remains a localized policy change in principle, but **not the small, safe two-term change described in the plan**. When the bound measures net only, the prospective recovery must count its positive amount. Also settle and test what happens to recovery after rebilling/reposting: the new route must consume capacity rather than silently letting old recovery duplicate it. Update the tests and pinned manifests together. Do not present M196/M197 alone as proof that changing this rule is safe.

**N1 — executed source assessment; predicted database behavior: disposition of the r5 plan and my r4 findings.**

“Fixed” below means the identified source omission is addressed; it does not certify unexecuted SQL.

| Plan item | Disposition | Evidence and remaining limit |
|---|---|---|
| 1: shared posting/restoration tail | **Fixed for r4's escape; partly fixed overall** | `v_what` paths converge on charge standing and route checks. U1a/U1j/U1m and probe 02 cover line/waiver/deep restoration. New write-off arithmetic has B1. |
| 2: charge, not label; billed charge | **Partly fixed** | U2a–c reject ordinary mislabeled lines/root rows; U2g–i cover marked-billed routes. Positive fee-tree reference mismatch remains S1. |
| 3: amount above zero | **Fixed** | A1 rejects zero/negative gated amounts; -23's final immutable-charge guard freezes amount afterward. U3a/b; probe 01. A positive root and the base whole-tree caps supply the lower bound, so a separate negative-root predicate is unnecessary. |
| 4: lock-order contract | **Fixed for the named documentation omissions** | Header names charge edits, marking billed, take-back/repost, tree lock and void/line inversion; requires whole-transaction retry. It is not a deadlock-freedom theorem. Probe 03 preserves the charge-row inversion schedule. |
| 5: producer evidence | **Fixed for my r4 S1's enumerated defects** | Required verdict readbacks, refusal absence in `one`, checked monitor calls, CR15b/d readback, real producer self-tests. See N3 for remaining limits. |
| 6: missing checks | **Fixed for the listed gaps** | CR14b, CR16/16b, CR17, CR18/18b; U6a–d. B1 and S1 identify additional untested shapes. |
| 7: lookup index | **Fixed functionally in source; measurement not done** | Partial `(adhoc_charge_id)` index and invariant entry exist; generator includes it. Probe 02 tests dropping it. No timing or EXPLAIN claim. |
| 8: words and instant tie | **Fixed for stated cases** | Updated column comment and equality branch with execution-created-at exception. Probe 09 A/B tests the exact arrival tie for both acts and grains; 04 retains later-arrival retry. |

My r4 **B1** is addressed by the common tail (probe 01 U1a and probe 02). My r4 **S1** is addressed for the reasons above. My r4 **S2** is addressed as an explicit retry/ordering contract, not by removing the possible deadlock. My r4 **N1**'s prior partial items now have the dispositions in this table; **N2–N4**'s writer, temporal and pinned-helper limits still apply; **N5**'s specifically requested coverage was added; **N6** was probe delivery, with the new delivery below. Earlier author-run results establish the old defects, not the correctness of this freeze.

The plan's notes are retained: helper/trigger lists deliberately bind later streams; post-commit waiver/void requires the core's take-back; history loads are not exempt from standing-charge/route/isolation checks. There is still no guarantee that a charge's status remains unchanged after a posting is admitted, including a same-transaction subsequent status edit. Those are documented integration contracts, not a substitute for B1's arithmetic.

**N2 — executed source assessment; predicted outcomes: branches, writers and locks.**

Probes **01, 02, 03, 05, 06, 07** carry the corresponding regression, boundary and role paths.

The root lookup follows `ledger_tree_root`, not just the immediate parent. Positive adjustments, positive `nsf`, positive `void_reversal` and recoveries under fee roots all enter the common tail regardless of depth. Probe 02 exercises these types and a six-level chain, including refusal after switching to a line. Negative take-backs/write-offs return through the non-adding branch unless they carry a mismatched gated reference. A recovery is still constrained to name a write-off and obey its cap by the base AFTER trigger. Missing charge on the restoration path now fails closed.

Plain partial write-off/recovery arithmetic is correct: post 5, write off 3, recover 1 gives net 3 plus off 2. Taking back 2 then writing off 3 leaves held 3 and prevents another full 5 posting. Two posting roots are summed together, so a taken-back root cannot be restored/reposted while another holds a full written-off 5. Probe 02 covers those sequences. These correct shallow cases do not establish correctness for corrections beneath a recovery (B1). Recovery after waiving the charge is refused as the specified fail-closed R7 rule (probe 01 U1m).

The A12 marked-billed clause excludes the line's own bill, checks the other bill is not void, and keeps the independent existing-line check. That fits void-and-rebill: the sealed `void_invoice` implementation releases billed charge links and sets pending or void_pending_rebill according to its disposition. The latter requires disposition before rebilling. Probe 01 T3 and probe 05 retain the actual void path.

In the final mirrored writer, `void_invoice` posts `invoice_void`, under the original invoice charge tree; it does not name an adhoc charge. Nested IFs keep that writer out of `collections_is_late_fee_charge`, for which tally_void has no grant. Its ordinary negative reversal returns without reading the fee charge. Credits/payment/netting/suspense paths use their own source/reference contracts; I found no new explicit stored writer of an adhoc-charge reference in those paths that this patch accidentally rejects. This is source inspection, not certification of future application billing SQL. The full integrated -21/-22 probes and earlier-invariant calls remain supplied.

Step 3 is accurate for an ordinary positive fee descendant: close head in the earlier BEFORE freeze guard, fee advisory lock, charge FOR SHARE, then the base AFTER tree lock. A negative take-back does not take that fee lock on its own. A writer that later reposts must follow the transaction-level contract; do not interpret “calls the fee lock first” as permission to move it ahead of an already-required close head. `void_invoice` already owns its bill before close-head/tree/charge disposition, and the header now acknowledges its inversion with line writing. Arbitrary multi-charge transactions can still invert one another's order. Whole-transaction retry remains necessary. The revised text names the reported writers and hazards; it does not prove every caller follows that protocol.

**N3 — executed source assessment and shell self-test; database expectations predicted: test quality.**

- **U section:** U1a/j/m test the shared route/standing tail; U1b–g exercise a whole write-off and its direct recovery. U1l is narrower than an example of a valid alternative correction: an adjustment naming a write-off directly is independently illegal under the base recovery rule. It does isolate the earlier A13 diagnostic, but cannot replace a valid deeper correction test. U2d covers negative mismatch and U2j positive non-fee-root mismatch, leaving S1. U3a/b and U6a–d directly test the sign, caller-supplied aborted-visit later_blocks, and resolved-bill location log. Probe 01 replays these with caught-error diagnostics.
- **CR14b, CR18/18b:** opposite route directions and restoration directions are now explicit, with relevant B-row readback. **CR16/16b:** exercise charge-row waiting with a waiver; despite the header's parenthetical “voids,” both actual A statements waive. That is adequate for FOR SHARE coverage, but not a separate concurrent void test. **CR17:** verifies effective RR refusal, not which duplicate pin supplied it. Agree with dropping the mutation of only the restoration's own pin: -23 retains the same protection. Keep the shared helper's pin.
- **CR15c/d:** tests equality and the retry, with decision readback. Like CR15, the schedule still uses timed waits; it can become inconclusive under slow startup. The manual 09 A/B schedule supplies an explicit barrier and the exact timestamp, without claiming it was run.
- Every call to **`verdict`** now supplies a readback; successful B writes need a row, expected refusals need absence, failed readbacks are BROKEN. `one`, `expect` and `waiting` use checked producers. This closes the enumerated r4 defects. Do not expand that to proof that *every participant* committed its intended state: A is generally checked by exit status; CR15/c's expected-refusal branch checks execution exit status and decision absence, without independently reading back the execution. The self-test covers producer classification, not real database scheduling or full `two`/`late_sync` orchestration.
- **Executed self-test:** all **28 emitted cases** passed (25 `st_case` calls plus three `waiting` cases), not the documented 30. Correct the count. Literal outputs and statuses now drive the real functions; this is substantive progress over preformatted verdict strings.
- **M194–M210:** shared route/standing tests (194/195), direct write-off terms (196–198), reference branches (199–202), billed/sign rules (203–205), row-lock races (206/207), tie (208), caller later_blocks (209), restoration mutex (210). Their named checks target useful individual changes, but none tests B1's recovery subtree or S1's positive other-fee root. Re-anchors M142/166/168–171/184–186/188 follow the rewritten branches; a green result is not coverage of omitted cases. I did not run the mutation classifier or claim 207 catches.
- The partial index is present and pinned, but its addition does not satisfy the plan's original request for a realistic timing measurement. Treat that as an unmeasured performance choice, not a measured improvement. The invariant still calls its index list “unique” although this entry is nonunique; cosmetic wording only.
- Migration is unchanged. Its second-apply count comparison remains narrower than a full content comparison. The relocated frozen Python files retain live-layout path assumptions; do not directly execute them as though moving the file preserved fixture resolution. No new apply/migration result is asserted.

**N4 — executed scope assessment; predicted database boundaries: residuals and integration.**

R1 (UTC dates and same-local-day evaluation contract), R6 (core-authored ungated stage changes), R7 (evaluation/enrollment/reporting limits and unrecognizable fee references), and R8 (caller-supplied arrival, no occupancy history, short decision transactions and later_blocks audit) remain explicit scoped residuals, not new blockers. Probes 01, 04 and 09 preserve their implemented boundary checks. The equality exception identifies same-instant executions by `created_at`, not transaction identity; it should be described in precisely those terms, as the brief does. The probes do not establish that equal timestamps prove shared transaction identity.

A waiver after posting needs a compensating take-back by contract; a waiver after write-off prevents recovery by design. The supervisor/configuration/field-tool work still matters before operation. Neither that contract nor R7 licenses B1, whose recognized charge is overcounted, or S1, whose recognized reference is mismatched.

Pinned earlier helpers and the exact trigger set intentionally make later streams update -26's manifest when they replace a helper, change the relevant grants or add a trigger. Probe 01's S10 cases retain those drift tests. The new helpers are included by the generator's discovered-function list; the new index is explicitly listed. Catalog invariants cannot detect B1's incorrect data semantics.

**N5 — executed: probe delivery; all SQL execution remains the author's.**

All files are in `tests/v5.4.2-26/review/codex-r5-probes/`. Run as owner on fresh disposable clones with frozen r5 strictly applied (`search_path=''`, `check_function_bodies=on`), TEMP revoked from PUBLIC, tally_app and tally_core. No role creation or alteration. Each numbered case gets a separate clone; A/B companions share one. Every file ends in ROLLBACK and every caught error prints SQLSTATE and message. No COPY probe is used. Setup errors invalidate a probe; they are not confirmations.

| Files | Purpose / order |
|---|---|
| 01-frozen-regressions.sql | Frozen r5 battery, adding caught-error diagnostics. |
| 02-tree-boundaries.sql | B1, S1, partial and multiple-root write-offs, deep positive paths, index drift and writer inventory. Starts with the frozen battery through U0, before any U1/U2 changes. |
| 03-A.sql / 03-B.sql | Charge-row/fee-lock inversion. Start A; at its prompt start B, let B block, then resume A. Expected 40P01 in one session. |
| 04-A.sql / 04-B.sql | Old transaction, later arrival, both acts and both grains; future arrival refusal and fresh retry. Run A, at prompt run B to completion, then resume A. |
| 05-battery-21.sql / 06-battery-22.sql | Separate-clone integrated regression probes, with diagnostics; their frozen test sources are unchanged since r4. |
| 07-isolation.sql | RR/SERIALIZABLE boundaries, including RR restoration. |
| 08-k22-alternative.sql | S2: the proposed two-term change, transactionally rolled back with its test data. Not the frozen patch's unchanged behavior. |
| 09-A.sql / 09-B.sql | Exact timestamp tie. Start A; copy its printed transaction-start timestamp into B's prompt, run B to completion, then resume A. Both acts/grains and fresh retry. |

03/04/09 commit fixtures so their companion can see them; 04/09 B commits the execution. 07 also uses committed setup for isolation tests. Their final test transactions roll back, and the disposable clones must be dropped afterward. 03–07 reuse my r4 probe fixtures with the prerequisite changed to frozen r5; 09 adapts that schedule to the equality boundary. I created no clone and executed none of these SQL files. Only the review and these probe files were written.
