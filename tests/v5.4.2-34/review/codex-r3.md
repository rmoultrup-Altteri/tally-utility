# Codex review — v5.4.2-34, round 3

**Verdict: not yet.** Source only, 2026-12-22. Two predicted blocking findings, two should-fix items, and notes below. No database behavior is represented as executed by Codex.

## N1 — executed: scope, freeze and evidence

Checked the brief's checksum first, then all nine frozen checksums, before reviewing source. All match:

| File | md5 |
|---|---|
| review-brief-34-r3.md | faa2d14afa061dad3cf0dae9bc57c383 |
| patch-34-frozen-r3.sql | 09f439855632e3addbccafe3e3c93c67 |
| battery-34-frozen-r3.sql | e901a5cf57ce8e4ba6fc42d85c8c2865 |
| communications-34-frozen-r3.sh | b82bdfc225499a7c176a0296a1e1aadc |
| fill-manifest-34-frozen-r3.py | 912401f40190b686886ea6ad0fc23e22 |
| mutations-34-frozen-r3.py | ca2bb4b0921c44f297ea477a91f10cbf |
| battery-26-for-34-frozen-r2.sql | f250b5656cc8a92b0526320c9e50d12f |
| collections-26-for-34-frozen-r2.sh | 8689f6e9610fda9f12eeabdf5d75fc87 |
| battery-33-for-34-frozen-r2.sql | 12bef3d28d13df126023dc6795aa4996 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |

Reviewed the prior briefs and reports, r3 plan/design/inventory, relevant DECISION-LOG entries and supplied rulings, PATCH-LESSONS, frozen changes and their mirrored dependencies. Did not read Opus's or Fable's r3 report. Worked alone. No docker, psql, CI, battery, race, mutation runner, or manifest filler was executed. The reported strict applies, 254 battery checks, 35 race checks, port results, mutation results and CI results remain the author's evidence.

All database conclusions below are **predicted**, supported by these independent probe files:

| Probe | Purpose |
|---|---|
| [00-frozen-functional.sql](codex-r3-probes/00-frozen-functional.sql) | Frozen r3 battery, with full SQLSTATE/message notices added to its catch handlers; closure controls and three pinned invariants. |
| [01-retirement.sql](codex-r3-probes/01-retirement.sql) | B1: past end extended on retirement; before/after sending; retired immutability and empty-bracket controls. |
| [02-decision-boundaries.sql](codex-r3-probes/02-decision-boundaries.sql) | B2: direct-successor retry control versus a later covering block on another subject; original-time recheck; log control; core-role visibility and privilege readback. |
| [03-backfill.sql](codex-r3-probes/03-backfill.sql) | S1: legacy zero-attempt bill with a sending stamp; backfill/count readback and grants. |
| [04-catalogue-and-invariants.sql](codex-r3-probes/04-catalogue-and-invariants.sql) | Actual trigger order, definitions, ACL/RLS and all zero-argument `assert_*_invariants` functions. |

Each is run by the owner on its own fresh clone with frozen r3 applied, with clone TEMP revoked from PUBLIC/tally_app/tally_core first. They end in ROLLBACK, create no roles, and print SQLSTATE and message for every caught error. Setup errors are fatal, not findings. No COPY probe is included. Probe 02 is an executable **single-transaction equal-time case**, not a purported two-session race. Probe 04 is a catalogue audit, not a concurrency reproduction.

## B1 — predicted: retirement can extend an end date already in the past

**Source:** frozen patch 370–391; battery 873–885 (`R3-5b`). **Probe:** 01. **Plan:** item 5, departure 2.

The deleted condition is not implied by the remaining conditions. For an already effective version, `NEW.end <= today` does not imply `NEW.end <= OLD.end`.

Concrete boundary: start = today−30, old end = yesterday, status = approved. Retire it with end = today. T2f permits today; T2b exempts every approved→retired end change; T2e only prevents shortening past a sending. There is no comparison refusing this extension.

Probe 01 first attempts a reminder dated today against this wording: predicted **23514 [L2b]**, because the wording ended yesterday. It then retires the wording with end today: predicted **accepted**. The same reminder dated today is now predicted **accepted**, because retired wording may be cited within its bracket. No guard is disabled in this sequence.

This changes the days for which frozen wording is authorized. It is a regression from r2's fixed-end rule, not just a misleading comment. The exclusion helps only if another version already occupies the newly claimed day; an unoccupied gap remains extendable.

`R3-5b`, labelled “retirement never moves the end later”, starts with end today+60 and attempts today+61. It tests the *future-day ceiling*, not the *previous-end ceiling*. It therefore cannot establish the claimed implication.

**Correction:** retain the explicit no-extension rule when an old end exists, while allowing retirement to shorten it and retaining T2e. Add a past-end→later-past-end/today case, alongside the future-end→today positive case. The original dead end and empty-bracket problem are addressed, but item 5 is only partly closed.

## B2 — predicted: the retry orders direct successors, but not A10's covering decisions

**Source:** frozen patch 1000–1027 and 708; `tu.sql` 56556–56577, 56638–56645, 56696–56716. **Probe:** 02. **Plan:** item 2, departure 1.

The notice's new as-of check covers both A4 (direct supersession) and A10 (other decisions covering the same service). The retry protects only rows with `NEW.supersedes_id` equal to the notice's cited decision.

A meter-specific eligible notice decision and a location-wide blocked notice decision are distinct subjects under -26. The location-wide block nevertheless applies to the meter through A10. A first location-wide decision has no `supersedes_id`; a successor of an existing location-wide decision names that broad predecessor, not the meter-specific decision cited by the notice. Neither shape reaches the new retry for that notice.

Probe 02 uses the exact equality boundary already considered significant by R3-2d/M85:

1. Record an eligible meter-specific decision, then its notice, at this transaction's `now()`.
2. Try a direct successor of that decision. Predicted **40001 [N1a]**: the positive control for r3's new protection.
3. Record a first location-wide blocked decision after the notice. Predicted **accepted**, with the same `created_at` as the notice's `sent_at`.
4. Recheck the original notice at its original mailing instant. Predicted **23514 [A10]**. An otherwise identical notice recorded after the block is also predicted refused.
5. Log the original notice. Predicted accepted: treating the step as a log fixes its old refusal, but does not repair the contradictory historical eligibility.

The corresponding cross-transaction schedule is an earlier-begun broad-decision transaction writing after a newer notice transaction commits. Both use the same location lock; that orders execution, but the narrow retry predicate still does not repair the older transaction-start stamp. This schedule is a source prediction, not an executed race.

Thus the same mailing coordinate can change from eligible to blocked after its notice was recorded. The issue is broader than a direct successor: **every decision that can change the notice's A10 answer needs the temporal ordering protection**, including a first covering block. -26's disconnect ordering check already uses location coverage rather than only the direct predecessor.

**Correction:** extend the retry's coverage to the relevant notice subjects under the shared lock, using the same coverage semantics as A10. Add the equal-time probe and an older-start, later-write race for a broad/meter decision. Keep the notice's as-of check and the step's log semantics; neither needs reverting.

## S1 — predicted: accepted backfill can still leave delivery columns unequal to the record

**Source:** frozen patch 1757–1779. **Probe:** 03. **Plan:** item 6, departure 3.

The new rejection catches too many legacy attempts, a failure, and a confirmation. It does not require a bill with non-null `sent_at` to have exactly one attempt. In particular, zero is accepted. The insertion then disables `z_project_bill_sending`, creates one original bill communication, and does not update the invoice's attempt count.

Probe 03 plants a legacy issued bill with non-null `sent_at`, an intact bill image, and `delivery_attempts = 0`, using only the owner fixture's temporary suspension of the new invoice fence. After restoring that fence, it calls the real backfill. Predicted readback: **one original communication, zero attempts**. This is immediately after backfill, before any later event could refresh the projection.

Zero is also the old column default. A non-null sending stamp is already sufficient for this migration to infer one sending, so retaining zero silently contradicts the r3 claim that delivery columns are exactly the record's. This does not revive the old multi-attempt loss: the refusal of counts above one is an improvement. With the supplied “no existing bills” premise, this is should-fix rather than a current-data blocker.

**Correction:** either refuse this inconsistent legacy population by name, or explicitly reconcile the derived count to the single inferred sending as part of the migration. Test the accepted one-attempt case and zero-attempt boundary as well as excessive attempts, failures and confirmations.

Leaving `backfill_bill_sendings()` in the schema is acceptable under its owner-only, invoker-rights grants. It is a one-shot migration helper, not an idempotent maintenance API: a second call can append duplicate inferred sendings. The patch marker prevents the patch's normal second application from calling it again. Document that operational restriction. Probe 03/04 cover grants; no additional application authority is evident in the source.

## S2 — executed source review: mutation coverage is improved, but item 9 is not complete

The source contains 96 mutation definitions. Neither the runner nor its `--anchors`/`--selftest` modes was executed. Parsing its Python syntax and reading its definitions does not reproduce the catch total.

The major additions are present: UPDATE failure/confirmation comparisons, INSERT attempts/confirmation, four isolation pins, format-need locking, N1b load branches, N3's pre-go-live positive branch, decision/copy/invoice binding, active final read, one-visit index, location, setting stamp/lock and decision boundaries. M11→CM13b, M102→N1e and M110→R3-4c are reasonable target corrections from the source; no contrary named-first-catch result is claimed.

Remaining specific gaps:

- **INSERT `delivery_failed_reason`** has no independent mutation/check parallel to B3d/B3e and M95/M96. The UPDATE test does not exercise that INSERT comparison.
- **Backfill failure and confirmation branches** have no independent mutations. M91 changes only the excessive-attempt term, leaving the other two OR terms intact. R3-6a plants excessive attempts, not these other legacy populations. The accepted zero-attempt boundary in S1 is absent too.
- **N1b binding** adds decision, copy and invoice mutations, but not an independent kind mutation; not every tenant/customer conjunct promised by the plan is mutated either. Some subject equalities may be redundant through other checks/composite keys, but such redundancy needs an explicit equivalence account rather than a claim that each was measured.
- **N2** still lacks independent coverage of every subject/date conjunct promised in the earlier review; M86 addresses the null-meter expression, M108 active status and M110 the hanger's location. These are useful, distinct additions, not a complete conjunct inventory.
- **B1's old-end ceiling and B2's cross-subject ordering** have no checks. M87/M88 cover different retirement directions, and M84/M85 exercise a direct predecessor only.

The claim that restoring r2's monotone projection is equivalent should be scoped to coherent, nonvoid bills with representable starting history and enforced writers. It is not a demonstration that the backfill itself establishes those starting invariants (S1). No new mutation runner is supplied here; the author should add the missing behavioral tests and matching named mutations to the next freeze.

## N2 — predicted: closure of r3 plan items 1–10 and the three departures

“Closed” here is a source assessment with the linked probe controls, not a database execution claim. Probe 00 provides the named battery cases; 04 provides runtime catalogue/invariant checks. Race conclusions remain conditional on author execution.

| Item | Assessment | Evidence and limits |
|---|---|---|
| 1 Faithful late log | **Closed** | Only a shutoff notice step with a communication loses the live check. N1b binds tenant, customer, invoice, kind, original-not-copy, decision and UTC day. A2/A3/A5/A6 remain; E2c still refuses a void invoice. R3-1a–c2, probe 00; probe 02 log control. A10 belonged to the mailing check, not a later repetition at log time. |
| 2 Notice as of mailing | **Partly closed** | `p_at = sent_at` and `created_at > sent_at` refusal address the two late-recording defects. Direct-successor `>= now()` correctly includes equality. R3-2a–d, CM18; **B2 leaves covering decisions unordered**. |
| 3 Setting history | **Closed for the reported defects** | Post-live direct rows refused at depth 1; nested recorder rows stamped at the clock; missing-notice visits share-lock the tenant before the read. R3-3a–e, CM17/17b/17c. Probes 00/04. See lock discussion below. |
| 4 Meterless final read | **Closed** | `NOT coalesce(..., false)` prevents NULL from admitting another premises' meter. R3-4b, M86; probe 00. |
| 5 Retirement | **Partly closed** | Future end can shorten; future-start retirement has an empty bracket. T2t/R3-5, probe 01. **B1: an old past end can extend**. |
| 6 Exact projection/backfill | **Partly closed** | Normal projection assigns record aggregates exactly under invoice lock; excessive legacy attempts/outcomes refused. R3-6, probe 00. **S1: accepted backfill does not necessarily establish count equality**. Owner-only function departure otherwise acceptable. |
| 7 Race harness | **Closed for the reported producer and B-before-A-statement defects** | CM10 uses `seqleg`, with seven literal cases distinguishing the expected regression from infrastructure/unrelated errors. `staggered` checks B's committed row before A's statement; CM14 matches `[N1a]`. No harness execution here. |
| 8 Missing checks | **Closed for the named cases** | R3-8a/b isolate active-read and one-visit requirements; R3-3 and CM17 cover setting, R3-1/R3-2 and CM18 cover direct late-log/successor cases. Probe 00. Newly identified B1/B2 require further cases. |
| 9 Mutations | **Partly closed** | Substantial expansion and corrected targets; remaining omissions in S2. |
| 10 Header/notes | **Closed as documentation** | Per-statement lock-order qualification and 40P01/40001 retry language; loads' issue-date exemption and indefinitely open null-go-live window disclosed in new R15. |

The three departures are therefore: **(1) retrying the decision is sound for direct supersession, but its coverage is too narrow for A10; (2) dropping the old-end ceiling is incorrect; (3) retaining an owner-only migration helper is acceptable, but its accepted population still has S1's mismatch.**

For a committed direct successor with stamp S, A4 refuses an old-decision notice whose sent_at is at or after S; a sent_at before S is deliberately the late-mailing case. A notice predating its own decision is refused separately. Caller-supplied backdating is the design's stated trust boundary, not something the timestamp comparison authenticates. Probe 00 contains those exact positive/negative controls.

## N3 — executed source audit; runtime conclusions predicted: locks, roles, manifests and earlier patches

**Setting lock order.** The visit reaches the tenant SHARE lock after -26's locks. The tenants recorder writes configuration history; -33's cutover closure writes the closure table and reads cutover history. Neither inspected path takes a collections subject lock or the visit's invoice lock after taking the tenant row. Onboarding uses the same nested recorder. -33's closure is not a second writer of this notice-setting key. I found no new reverse edge in these single-operation paths. Probe 04 returns the definitions and trigger ordering for confirmation.

The SHARE lock also waits behind unrelated updates to that tenant row, so a long settings transaction can delay every missing-notice visit for the utility. That is a deliberate serialization cost. A visit already citing a notice takes no setting lock, because its acceptance does not depend on the setting. Arbitrarily composed transactions can still deadlock; the header now says so. This is not a proof that all schedules are deadlock-free.

**RLS/core qualification.** The new communications policy uses the same tenant identity as collections decisions, and the patch grants `tally_core` SELECT on communications. With a valid same-tenant session identity, the relevant notice is predicted visible (probe 02). However, the brief's parenthetical “tally_core, which records decisions” does not match the frozen source's grants: `tu.sql` 56474–56475 grants SELECT/INSERT to `tally_app`, SELECT to `tally_core`; the core role is explicitly not a member of the app role (27338–27355). Probe 02 measures actual effective privileges and a direct core insert; probe 04 records ACLs. Do not silently add INSERT here: identify whether the deployed writer is the app role or a separate service path. No r3 role regression is established by that documentation discrepancy.

**Manifests, executed read-only source checks:**

- -34: TRIGGERS **34**, CONSTRAINTS 76, TABLES 7, FUNCS **35**, POLICIES 7, COLUMNS 83, INDEXES 11.
- -26: TRIGGERS **31**, FUNCS 32; -33: INDEXES 3.
- Both carried invariant bodies are identical to the mirrored definitions outside their marked lists.
- All **30** non-invariant function bodies defined by this patch have their computed source md5 present in the frozen text.
- Both frozen Python files parse as Python syntax; neither was imported or run.

These facts check source consistency, not PostgreSQL's rendering of constraints/ACLs or successful installation. Probes 00/04 supply the outstanding runtime checks. The fill script explicitly adds the new decision trigger to its older-table list; its carried-function comparison still requires list-only changes.

**Earlier patches and ports.** The r3 carry of `enforce_dunning_event` changes its live argument for the communication-backed log; the remaining invoice-stage/void logic is retained. The -05 delivery gate, sealed-void projection return, -21 image/retention checks and -33 fill/validation ordering remain in source; probe 00 includes their integration controls and 04 runs the available invariants. No blanket compatibility pass is claimed.

The unchanged port adaptations preserve the earlier test subjects: -13 needs an issued pending bill rather than an unrecorded sent bill; -26 supplies turn-off reads on the visit day and exercises the setting; its race uses current-day reads; -33's historical notice uses wording whose fixture approval is dated earlier. No r3 weakening of those ports was found in the inspected diffs. Their reported totals were not reproduced.

**Harness limit:** `staggered` now proves B committed before A's statement, but the launch-and-sleep sequence still does not independently verify that A's transaction began before B's. For a robust older-start test, capture and compare transaction-start timestamps or acknowledge A's BEGIN before launching B. This is a remaining schedule-confidence limitation, not evidence that the reported CM18 run was wrong.

## N4 — executed design assessment: residuals R1–R15

None of the revised residuals is intrinsically blocking for this record patch. They do not excuse B1/B2 or S1.

| Residual | Assessment |
|---|---|
| R1 Consent scope | Nonblocking: the representation supports the unsettled scope choice; duplicate/withdrawal behavior follows Ryan's later call. |
| R2 Completion and calendar | Nonblocking: interpretation/calendar belong to the core and rule data. |
| R3 Notice sequence, jurisdiction, language duties | Nonblocking declared later rule-data work. |
| R4 Bill-message language variants | Nonblocking declared scope. |
| R5 Oral results/dispute duty links | Nonblocking integration work outside this patch. |
| R6 Recurring notice duties | Nonblocking: recording a mailing and scheduling a duty are distinct. |
| R7 Object retention | Nonblocking schema boundary; retention of referenced bytes remains a platform duty. |
| R8 Envelope match/breach record | Nonblocking declared separate workflow. |
| R9 UTC days | Nonblocking accepted coordinate choice; the evening visit/hanger boundary remains real. |
| R10 Pending-to-overdue status | Nonblocking separate lifecycle cleanup; no exemption from the sending fence. |
| R11 Approval's viewed hashes | Nonblocking disclosed approval-workflow limitation. |
| R12 Customer/bill location binding | Nonblocking disclosed model limit; not authority to weaken explicit notice/visit bindings. |
| R13 Sticky latest failure | Nonblocking with readers considering confirmation; exact aggregates still need coherent initial data. |
| R14 Load identity | Nonblocking under the settled grandfathering/load-window policy. |
| R15 Load issue-date exemption/null go-live | Nonblocking stated -33/load behavior. The former setting-timestamp residual has been removed and its reported defect addressed. |

Before readiness: repair retirement's old-end ceiling and the notice ordering protection for covering subjects, run probes 01/02 on the revision, and add their regression cases. Reconcile or refuse the zero-attempt backfill case and complete the specific missing test/mutation branches. Author execution is still required; this review supplies source findings and probes, not invented runtime results.

---

## Author's run of the probes (2026-12-22)

Each probe ran on its own fresh clone of `tally` with `patch-34-frozen-r3.sql` applied strictly (TEMP revoked). Outputs: `codex-r3-probes/*.out`.

| Probe | Result |
|---|---|
| 00 frozen functional | ran to the end, no ERROR |
| 01 retirement | **B1 held**: a reminder today is refused [L2b] against wording that ended yesterday; retiring that wording with end today is accepted; the same reminder is then accepted. Controls held (a retired end cannot move again; the empty bracket is accepted). |
| 02 decision boundaries | **B2 held**: the direct successor is retried 40001 (control); a first location-wide block recorded after the notice is accepted; the original notice rechecked at its mailing is refused [A10], and so is the same notice recorded after the block; the original notice can still be logged. `tally_core` cannot insert decisions directly (42501), as the source predicted. |
| 03 backfill | **S1 held**: a sent bill with zero attempts is backfilled (one sending, attempts 0). |
| 04 catalogue and invariants | ran to the end, no ERROR |
