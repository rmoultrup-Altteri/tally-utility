# Codex — v5.4.2-35, review round 3

**Verdict: not yet.** One predicted blocker: the r3 issue-day change is not used in the comparisons that select subsequent bills for a standing delay. No database test was executed.

## N1 — executed: checksum gate and source checks

Before reviewing implementation, checked the brief against `review-brief-35-r3.md5` (`fbab0c21f0043d1669a7517036005455`) and **all 45 entries in both tables: all 46 checks matched**.

Source comparisons also found: all six embedded schemas equal the standalone schema texts; all three seed scripts occur verbatim in the patch; all three frozen Python files parse; the battery has 286 distinct check labels. These are source checks, not observed database or validator passes.

Read my r2 review, the r3 plan and diffs, design, inventory, DECISION-LOG, AC-70, relevant PATCH-LESSONS, frozen implementation/test sources and port diffs, and the cited Kyle rulings in gas-billing-memory. Neither other reviewer's r3 review was read. No docker, psql, CI, races, mutation runner or manifest generator was run. No database or role was created or changed. Only this report and `codex-r3-probes/` were written.

**Executed** below means source inspection/comparison. **Predicted** means database behavior awaiting the author's run. Each probe is for the owner on a separate fresh clone with frozen r3 applied and TEMP revoked from PUBLIC, tally_app and tally_core. Each ends in ROLLBACK and prints SQLSTATE and message for caught errors. Probe 03 prints COPY's own verbose error and `\errverbose`; it does not infer success from LAST_ERROR_SQLSTATE. A setup failure does not confirm a finding.

## N2 — executed: disposition of my r2 findings

| R2 item | R3 disposition |
|---|---|
| B1, owner restamping first issuance | Closed **as an explicit trusted limitation**, not an enforcement fix. L10 now discloses the post-go-live consequence, and AC-70 forbids that operational correction after go-live. This meets the alternative contract disposition requested in r2. The exception remains unbounded in source; do not describe it as a newly enforced cutoff. [Probe 02](codex-r3-probes/02-owner-history-limit.sql) retains the paired refusal/admission and application-role control. |
| S1, frozen Python reproduction | Closed in the brief: it gives live paths and an external-worktree staging contract for the frozen bytes. The scripts still depend on their staged paths and other repository files; they are not independently runnable from `review/`. I did not execute them. |
| S2, §7.45 scope pinpoint | Closed in the class vocabulary, payment-due YAML and embedded seed. The pointer is now the opening paragraph. The separate mirrored -25 citation is explicitly tracked outside this patch. |

The r1 findings previously closed in r2 remain accounted for: issued/unvoided child filtering, qualified calendar replay contract, shared delay coverage, known-form numeric extraction, withheld IOU/cooperative protected-class late-fee rows, and corrected V4 label. B1 below is a further hole in the changed shared coverage helper, not a reopening of the unrelated-service filter.

## B1 — predicted: a forward-dated named bill excludes a subsequent bill from its standing delay

**Source:** `patch-35-frozen-r3.sql:1986–1987`. Both selection predicates still compare raw `invoice_date` against `qr.invoice_date`. Only the values returned after those predicates succeed use `least(invoice_date, UTC(first_issued_at)::date)`.

[Probe 01](codex-r3-probes/01-standing-request-issue-order.sql) supplies this case, where D is today:

1. Bill A is printed D+3 but first went out D−1. Its customer requested `this_and_later` on D−1, with accepted proof. There is no end event.
2. Another gas bill B for the same customer and premise goes out on D, printed D, due D+15.
3. A is the positive control: its own delay is applied. For B, both raw-date comparisons are false (`D < D+3`), so the helper returns NULL and the reader skips the standing request.

**Prediction:** B keeps D+15 instead of D+25. A correction of B printed D+1 also misses the request; the probe prints its helper result and due date separately. Owner timestamps model the earlier sending of A; no trigger is disabled or function replaced. The defect is in normal coverage selection, not in an attempt to change a protected timestamp as an application role.

This is the same issue-day distinction r3 introduced to recognize a bill already in the customer's hands. A standing request must cover the later-issued bill even when A was dated ahead. The source promises every later bill, and [§182.003](https://tcss.legis.texas.gov/resources/UT/htm/UT.182.htm) includes subsequent bills. Neither L6's correction exceptions nor L7's consolidated-bill limitation describes this ordinary same-premise case.

**Required:** use a consistent issue-day coordinate on both sides of the standing-request ordering tests, including the correction fallback, while retaining the stated backfill/lineage policy. Add the regular-bill and correction cases to the battery. Recheck the proof and close-floor callers because they share this predicate. S4h and S8i–j exercise an end or a request around a forward-dated bill; they do not exercise a forward-dated *named* bill followed by an earlier-printed subsequent bill.

## N3 — executed source review; database outcomes predicted: the other r3 changes

[Probe 90](codex-r3-probes/90-frozen-battery-diagnostics.sql) is the complete frozen r3 battery with only a run preamble and diagnostic notices added. Removing those additions reproduces the frozen text exactly. Its checks are supplied for execution, not reported as reviewer-observed passes.

- **R4 and Ryan's r3 ruling:** D6c/D6d pair the old fee barred by tightened law with the compliant fee recorded too late. D7b2a–c cover the new per-service handling. The source increments `v_fee` only for a charging tariff that passes both the recording-order test and comparison with its cited law, then rejects zero qualifying services. All services still require their citation pairs. [Probe 06](codex-r3-probes/06-historical-law-and-plan-lifecycle.sql) also retains the older-bill/older-law positive control. No new uncarried-fee path identified in this change.
- **R5 history loads:** the return for an uncited load remains; a load with citations now reaches the in-force checks and comparator. P6a–d cover closed/forbidden cited rows and future-start distinctions. The existing -33 M2/M3 fences remain upstream; probe 03 attempts an uncited load after go-live.
- **R5e recovery:** -33 moves status before -35's activation trigger, but a refusal must roll that statement back. Probe 06 explicitly attempts the refused activation, checks that the plan is still pending, performs an ordinary no-op terms update, and retries activation. This supplements P6f, which rewrites before its first activation attempt. I found no source reason this pending plan becomes permanently unactivatable.
- **Ordinary terms edits:** after setup, an unchanged citation with NULL `rules_cited_on` intentionally loses the old early return. That edit now judges the rows by today and can refuse a withdrawn row. P6e/f cover refusal/rewrite; probe 06 uses `current_bills_required=current_bills_required` rather than writing the timestamp. Once stamped, unrelated edits preserve the citation day. Active terms remain protected by -33's earlier row guard.
- **Invariant expansion:** the column comparison now includes `format_type`, and non-NULL column ACLs on all six rule tables enter the unexpected-column comparison. H9e2/e3 exercise the added cases. This is a source inspection, not a live-catalog certification.

## N4 — executed source review; database outcomes predicted: remaining requirements and paths

Probe 90's F1–F3 groups cover due-day boundaries, fee amount/cap forms, monthly and yearly ceilings, repeating full-balance fees, once-per-balance, exemptions, NULL/unknown forms, and plan penalties. The schema layer remains essential to delegated/no-limit branches; the comparators are not standalone validators for arbitrary JSON. Calculation of money, classification, utility-error applicability and selecting charged lines remain AC-70 obligations.

Probe 90's C/S/D/P/H groups cover calendar corrections and missing coverage, delay proof/end timing, printed-date floors, correction lineages, services/general lines, consolidated children, citations, plan floors, tenancy and invariants. B1 qualifies R2/R3 coverage. Request creation explicitly refuses a NULL first-issue stamp; ordinary backfilled bills retain their older printed-day coordinate. No additional change to that policy is requested here.

[Probe 03](codex-r3-probes/03-savepoint-copy-load-roles.sql) adds released savepoints, a COPY with immediate constraints under replica mode, a post-go-live history load, and a tally_core write control. [Probe 04](codex-r3-probes/04-isolation.sql) supplies REPEATABLE READ and SERIALIZABLE calendar controls. The source uses top-level `txid_current()` for same-transaction citations and ENABLE ALWAYS on the three added older-table guards. These probes and the battery are selected checks, not a measured exhaustive role/isolation/statement-shape cross-product. No new path around the fee-pair or ordinary plan-pair requirements was identified; the documented owner/setup boundaries remain.

## N5 — executed: earlier patches and the five ports

Compared the carried -26 and -33 invariant bodies against their latest definitions in `sql/tu.sql`, excluding manifest arrays: **both bodies match**. The -34 change is its promised comment correction. The new decision constraint trigger's WHEN remains limited to eligible late fees; plan/event guards sort after -33's guards. Probe 90's H group supplies invariant confirmations for the author to run; probe 06 supplies lifecycle controls.

The five port diffs preserve original assertions and add the profiles, tariffs and citations required by -35. The only deleted executable lines are the two plan-term constructors replaced with constructors carrying citations. Battery-26 flushes the new deferred check before its TRUNCATE test and at the end. The -26 race helper's `return 0` preserves successful non-late-fee calls after the conditional citation branch. These are faithful source adaptations; I have not observed their execution or claimed all earlier operational paths pass.

## N6 — executed source review; database outcomes predicted: locks and L1–L11

The shared rule-row lock/reread remains -17's; calendar writes and delay events pin READ COMMITTED. Citation checks delegate that pin to `rule_row_cite`; plan edits and activations first take -33's enrollment locks. The relevant source orders remain subject/enrollment before rule rows, and request advisory lock before proof's law rows. [Probe 07](codex-r3-probes/07-proof-law-locks.sql) inventories the proof's two-row case and floors. It is single-session evidence to run, not a wait or deadlock test, and its setup also holds the old row's exclusive close lock.

No new definite lock-order inversion found in the r3 changes. I do not certify deadlock freedom: multi-row caller transactions still need `40P01` retry. The race source retains observed-blocker checks and distinguishes broken monitoring from demonstrated damage; its r2-to-r3 diff is empty. The reverse proof-waits-on-close/retry scenario remains an execution-coverage gap explicitly acknowledged in the plan; no successful retry is claimed here.

- L1–L4 remain explicit UTC/calculation/service boundaries; the r3 no-fee ruling is represented by D6d.
- L5 is correctly qualified as a law gap versus a successor with its own answer. [Probe 05](codex-r3-probes/05-calendar-and-law-gap-limits.sql) supplies both sequential cases; this does not reproduce a race.
- L6–L7 retain the stated lineage/consolidation limitations. They do not excuse B1.
- L8 requires retaining computed dates and allows owner calendar history; probe 05 retains the identical-coordinate before/after example.
- L9 withholds unread protected-class IOU/cooperative fees, including an explicit no-fee tariff. K checks in probe 90 cover this boundary.
- L10–L11 are trusted operational restrictions, not new database fences. L10 disposes of my r2 B1 as noted above. No additional blocker assigned to these declared limits.

## N7 — executed: law sources and test limits

The 17 seed documents retain the designed scope, withheld classes and historical support boundaries. The [official chapter 182 text](https://tcss.legis.texas.gov/resources/UT/htm/UT.182.htm) supports the modeled age/premises conditions and 25-day delay; the saved Kyle answer 18 supplies the chosen proof requirement and gas-system interpretation. The [RRC chapter 7 publication](https://www.rrc.texas.gov/media/ykpcxhmr/chapter7-all-effective-april8-2024.pdf) supports the corrected opening-paragraph pointer, due-day minimum, residential deferred-plan terms and §7.315's inclusion of late charges in filed schedules. Its §7.45 history includes July 12, 2004; the publication identifies itself as effective April 8, 2024. This is source comparison, not certification of all subsequent amendments or of §7.315's borrowed historical start date, which the YAML expressly qualifies.

No new law-row finding. District/county minimums and governmental rows remain deliberately unread/absent; Kyle's prompt-discount question remains withheld rather than guessed. K/F checks are in probe 90. The reported strict applies, 184 mutation catches, validator agreement, race passes and CI passes remain the author's results, unverified here. The missing regression needed for this verdict is probe 01's ordering case.
