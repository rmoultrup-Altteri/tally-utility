| Round-3 finding (all reviewers, as listed in the r4 brief) | Round-4 disposition | Evidence |
|---|---|---|
| Fable S1 / Opus S3: an operator ends a real plan through an already-due or due-today replacement | **Closed — predicted.** P4b compares the installment with the activation's recorded UTC day and requires it strictly before the breach. The load exception remains explicit. P3f is withdrawn. | Frozen patch 547–560; probe 02; P4h/P4i/P4j, P3g, M2w. |
| Codex B1: moving a passed go-live and loading in one statement precedes the AFTER history row | **Closed by the source repair — predicted, not independently reproduced.** A BEFORE trigger writes the closure fact; M2 reads that fact rather than waiting for AFTER history. | Patch 577–585, 770–798; probe 01's installed-definition diagnostic and probe 03's closure readback; frozen M2t specifically covers the dependent statement under replica mode. |
| Codex S1 / Opus S1 / Fable S2: operator-written history closes or breaks loading | **Closed — predicted.** M2 no longer reads history; the closing trigger filters recorder provenance and compares JSON values without casting typed history to dates. The closure has its own write-once guard. | Patch 577–585, 745–790; probe 01; M2u0/u, M2s0/s, H5m/n/n2. |
| Opus S2 / Fable N1: a past go-live typed and corrected today permanently closes loads | **Closed for post-apply corrections — predicted.** Prior-day recorder evidence or absence of recorder history is required. Apply-time backfill is an explicit exception below. | Patch 777–787; probe 03; M2s/s2, M2o, M2l/m. |
| Existing closures at apply | **Implemented as the stated approximation — predicted, not a reconstruction of exact historical intent.** Same-day corrections can be included by this backfill. | Patch 732–741; probes 01 and 04; r4 plan item 5. No dedicated frozen battery check. |
| Fable N2: pins | **Closed for the enumerated objects — predicted.** Closure table, guards, closing trigger, and the history's three existing triggers/two guards appear in the manifests. | Patch 834–855, 879–961; probe 01; H5o/p, M99/99b. Exact-set qualification in N4. |
| Fable N6: closing edge of go-live | **Closed as a test addition — executed source inspection.** M2v uses yesterday's go-live and requires 23514/[M2]. | Frozen battery 781–783; probe 01 supplies the installed predicate. No claim of executing M2v. |
| Opus N1 / Fable N3, N5: notes | **Closed — executed source inspection.** Header records transaction-time UTC days, the ORIGIN history source guard/trusted replica owner, and future-start activation. | Patch 157–161. |

**Verdict: ready.** Source-only verdict on frozen r4. **B: none identified. S1: one nonblocking coverage improvement.** No new implementation defect was established in the reviewed source. The earlier blocker is addressed by the change in where the closure is recorded, not merely by another history filter.

All database outcomes below are **predicted**. “Executed” means filesystem verification or source inspection only. The four files in `codex-r4-probes/` are unexecuted author-run probes, not passing test results. Catalog diagnostics support source assessments; they do not reproduce concurrent schedules or every statement shape. The brief's run totals remain author-reported.

I read my r1–r3 reports, including the appended author runs. No `opus-*.md` or `fable-*.md` was read. No Docker, psql, CI, race, mutation runner, manifest generator, database connection, or database statement was executed. Only this report and the four r4 probe files were written.

### S1 — executed source finding: add a positive test for an older, real recorder row

The battery creates a4, a6 and a9 with the recorder disabled (battery 216–221). The permanent-closure cases therefore exercise the **no recorder rows** branch. The other history fixtures are recorded today. M2s exercises rejection of same-day evidence, including a misleading manual row, but does not positively establish that an earlier legitimate recorder row matches `to_jsonb(OLD.cutover_date)` and closes the window.

Add a named regression for that positive branch: preserve a recorder-produced JSON value, age that fixture's `effective_from` to an earlier UTC day as owner, move the passed date, and assert the retained closure and ordinary load refusal. **Probe 03 supplies this functional check**, alongside the same-day, future, go-live-day, NULL and pre-recorder controls. Its predicted result is success. This is a coverage gap, not an observed implementation failure, and does not change the ready verdict.

The existing tests' narrower coverage should not be described as positive coverage of both alternatives in the “in force before today” predicate. M86h covers removing the no-recorder alternative; M86b covers weakening the recorded-day inequality. Neither supplies the missing positive older-recorder fixture.

### N1 — executed: frozen inputs, authority and static checks

The brief's checksum was checked first, then all eight frozen hashes, before substantive review. All matched:

| File | MD5 |
|---|---|
| review-brief-33-r4.md | `111faeac8c7ba01e5721d47b11afb656` |
| patch-33-frozen-r4.sql | `c7c6aa96524d0f7f47ad7d7b8d4978be` |
| battery-33-frozen-r4.sql | `cef47931426a6a73860e8d9c9cee43c4` |
| enrollments-33-frozen-r4.sh | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| mutations-33-frozen-r4.py | `cf582998a6ff069a360df10b891e59c1` |
| fill-manifest-33-frozen-r4.py | `c72792f9eeefd8e5bf19a93c60837955` |
| battery-19-for-33-frozen-r2.sql | `554aeeb569ab6daff4f78252d68966cc` |
| battery-25-for-33-frozen-r1.sql | `629297005e69f48f1e4844afe2101057` |
| battery-26-for-33-frozen-r1.sql | `d74235db2ed1bd3c84b1f02bf034e1fc` |

Authority read: enrollment design, source inventory, r2 and r4 plans; DECISION-LOG's December 19 recorded-day ruling; GBM R-07/K-07, R-38 attachment 2 and CCK-15. The later decisions govern where the original design differs. In particular, protective completion still needs supervisor/evidence; new-arrears and late-payment breaches cite evidence; late historical imports use the ordinary path after the load window closes. No new legal interpretation is made.

Filesystem-only checks found all **seven** non-invariant `$fn$` function bodies matching their manifest hashes. Python AST parsing counted **124** mutation tuples without importing or executing the runner. Probe checks are limited to source review, balanced dollar delimiters, final ROLLBACK, error-reporting helpers and absence of role DDL; they are not database compilation.

Strict apply twice, 238 battery checks, 20 race legs, 124/124 mutation catches, port totals 172/351/424 and 58 CI steps were **not reproduced**. They remain the author's reported results. The source-only restriction takes precedence over the brief's general instruction to reproduce results.

### N2 — predicted: recorded activation day and legitimate payment plans

**Probes:** 01 (installed guard, active-event cardinality diagnostic), 02 (functional cases).

The new comparison uses `to_status = 'active'`, not the enrollment's start or the event's effective date. The event guard sets `recorded_at := now()` before processing the move (patch 484), so a normal writer supplies no historical recording timestamp. ALWAYS mode retains that stamp in replica mode. Probe 02 supplies an old timestamp on activation and checks the actual stored stamp, including a replica activation and a renewal.

The lifecycle permits one pending→active transition and no return from a final state. The event takes the enrollment lock before deciding the transition. Renewal activates a **new enrollment**; the nested event on its predecessor is `superseded`, not another activation. Load events use the same transition guard. Thus the source supports one activation event for an enrollment that reaches active through these paths. The literal statement “exactly one per enrollment” needs qualification: an unactivated pending application, a pending application canceled before activation, or a final row imported by M1 need not have an active event. None is an active row eligible for a new breach. Probe 01 reports any currently active row whose count differs from one.

M1's already-active rows receive an approximate activation stamped at patch application. That is the existing migration approximation, not recovered historical activation time. Their missing preexisting plan terms are separately reported by M1. The change does not promise to reconstruct their old schedules or recording days.

For live missed installments the implemented interval is:

`activation recorded UTC day <= installment due day < breach effective day`.

S5 still requires a live exit from active to be effective today. An installment due today therefore does not count today; an installment due on an earlier activation-recording day does. Probe 02 distinguishes those boundaries. Historical load breaches retain `due <= breach`, independently of the new lower bound, as Ryan directed.

A down payment before the plan's start is now admitted; P3f's removal is intentional. A plan entered late remains representable, but a miss before its recording day cannot be counted through `missed_installment`. DECISION-LOG explicitly accepts that cost. It is not a new reason to demand a supervisor on every renewal. The evidence-backed other breach causes remain subject to P4c; this patch still does not prove a cited bill or payment exists (R8).

### N3 — predicted: closure timing, provenance and allowed corrections

**Probes:** 01 (installed functions, modes and privileges), 03 (functional boundaries), 04 (backfill selection model).

The repair separates two facts: M2 reads the current go-live and an append-only closure; the closing trigger reads trusted history to decide whether to create that closure. The write happens BEFORE the tenant update, after -12's alphabetically earlier `a_enforce_tenant_cutover_date`. This removes the AFTER-recorder dependency identified in Codex r3 B1. Frozen M2t specifically targets the dependent-statement case under owner/replica; my probe 01 exposes the installed ordering and mode but is not a second execution of M2t.

The recorder's actual implementation (`sql/tu.sql:46605`) takes `to_jsonb(NEW)` and writes the cutover field's JSON value. Comparing that value to `to_jsonb(OLD.cutover_date)` is consistent with its representation. `effective_from` defaults to transaction-time `now()`, and the closing predicate explicitly converts it to UTC before comparing days. The live closing trigger does not parse an arbitrary JSON string as a date. The backfill does parse old values, but restricts itself to recorder `trigger` rows with the documented date representation. The owner remains trusted; the ORIGIN-only source guard is expressly documented.

The “earlier matching value” test is existential rather than a latest-row lookup. With complete recorder history, the permanent closure is significant: once a past value legitimately closes loading, later corrections should not reopen it. That is why an older matching row is not, by itself, a reason to reopen the window. For tenants without any recorder-origin cutover rows, the explicit fallback represents dates older than the recorder. Manual/backfill rows are not treated as recorder evidence.

Probe 03 verifies the normal positive earlier-recorder branch and the fallback, and expects no closure for a same-day correction, an unpassed date moved later, a date moved on go-live day, or no go-live. These are the legitimate cases specifically requested by the brief. It also checks that later permitted edits retain the original closure row.

Statement-shape assessment, from source and the catalog diagnostic in probe 01:

- An explicit UPDATE that changes `cutover_date` targets the column on which both tenant triggers are declared. An unchanged assignment has no closure effect because the function compares OLD and NEW.
- The reviewed existing tenant BEFORE functions do not secretly assign a different cutover value when another column is updated. `set_updated_at` changes the timestamp; -12 validates and returns NEW. Thus the column-specific declaration has no identified gap in the installed source reviewed here.
- The UPDATE branch of an upsert targeting `cutover_date` is covered by that UPDATE trigger declaration. This is a source prediction, not an executed upsert test.
- COPY into tenants is an INSERT, not an edit of an existing tenant's passed cutover. The lack of an INSERT closing trigger matches the same-day onboarding/correction policy; the current-date leg of M2 remains separate. No COPY was run or included in these probes.
- The closing trigger and closure immutability triggers are ALWAYS. The guard has no owner exemption. Replica-mode behavior here is represented by the catalog diagnostic and the author's frozen M2t, not by a new claim of measured replica execution.

For the depth fence, the only new runtime INSERT into `tenant_load_window_closures` in the reviewed patch is the closing trigger's insert. The other INSERT is migration backfill before its guard is installed. The mirrored pre-r4 source has no writer of this new table. I found no installed alternative app-reachable trigger writer to this table. Depth alone is not caller identity: the conclusion depends on the existing no-code/no-TEMP application boundary and the installed trigger set. Probe 01 reports those privileges and definitions; it does not certify arbitrary future owner-created code.

**Backfill qualification:** item 5 deliberately omits the same-day correction exception. Probe 04 models that SELECT with harmless synthetic history: a passed old date corrected today qualifies, while today/future/manual/null controls do not. Probe 01 checks the actual qualifying-history/closure correspondence after apply. Neither simulates applying the patch to a separately prepared pre-r4 database. The potential conservative closure of a pre-apply same-day correction is the stated migration approximation, not hidden by the “closed” entry in the first table.

### N4 — executed source assessment; predicted catalog results: pins and tests

**Probe:** 01. The closure table joins the manifest's table, column, constraint and policy sets. Its trigger set is covered by the symmetric exact-set comparison. Both new guard functions' bodies are pinned. The history's three existing triggers and two guard functions are listed, and H5o/p plus M99/99b target the required tenant-trigger mode and history immutability trigger.

Scope qualification: the invariant's unexpected-trigger half enumerates `c_tabset`. That includes the closure table, but not `tenants` or `tenant_configuration_history`. Required named external triggers are checked for presence/definition/mode; arbitrary **additional** triggers on those external tables are not covered by this exact-set half. That is consistent with pinning the enumerated dependencies, but should not be described as an exhaustive rejection of every added history/tenant trigger. The filler gathers the existing history triggers; the runtime assertion is narrower for unexpected additions. No resulting application-level defect is asserted.

The new negative battery checks match SQLSTATE and guard text. P4h's whole fixture is inside the refusal helper's subtransaction; a P4b refusal rolls back the provisional renewal. P4j's aging is explicit owner fixture preparation, followed by the boundary admission check. Aging EP by 40 days also matters to P4b3: the other plan's installment must satisfy the date bounds so the named check isolates plan identity. M38 removes the live date conjunction; M39 removes plan membership, and the updated fixtures separate their intended catches.

M86d changes the closing trigger's enabled mode and names replica M2t; M86b/c distinguish recorded-day and go-live-day equality. M88/b/c/d distinguish lower-bound removal, lower-bound equality, same-day missed installments and the load exception. I found no established wrong-reason catch in these changed mutations by source inspection. That does not independently certify the reported 124 results.

Behavioral mutations still remove the initial enrollment-invariant call, preventing a changed function hash from substituting for the named behavioral failure. The classifier requires the named first failure and rejects BROKEN/infrastructure failures. APPLY mutations use the expected apply-error phrase. The filler and runner resolve their live maintenance paths; reading their frozen copies is not a reason to execute them from the review directory.

Besides S1, two nonblocking limits remain: M2t covers the owner/replica case rather than repeating both r3 actor variants, and no dedicated frozen check exercises the apply-time backfill approximation. The source repair is shared; these are verification limits, not claims that those other paths fail. H5k's redundant extra event index remains an index-set drift test, not evidence that its particular redundant index loses an event.

Minor wording maintenance: the invariant COMMENT and nearby comments still say “three new tables”/“four tables” after adding the closure table. The implementation's arrays include it. The header's “in force before that day” could say “in force before today,” matching the function and r4 plan precisely.

### N5 — predicted: earlier properties and concurrency

**Probe:** 01 supplies all thirteen carried-invariant calls, installed definitions, trigger modes and privileges. Probe 02 supplies normal renewal/completion readbacks. These are not two-session race probes.

The r4 diff does not replace -12's cutover validator, -19's attestation, -24/-25's retired-type guards or -26's recomputation helper. The ported -19 refusal still names CI-062; -25 starts pending to reach the retired-type fence; -26 supplies supervisor/evidence for cancellation and retains its replica activation. That replica event does not set `is_load`: replication mode and the historical-load flag are different dimensions. No new earlier-patch incompatibility was established in the reviewed changes; full earlier-battery success remains author-reported.

-12 remains first on a tenant cutover update. Its source still restricts app changes to a platform administrator, pins changed-date updates to READ COMMITTED, upgrades the tenant row to FOR UPDATE, checks migrated/recorded meter-test bounds and refuses NULL where test history requires a boundary. The new closing trigger does not rewrite NEW or weaken those checks. Probe 01 prints the installed -12 function and both tenant triggers; it does not rerun the complete meter-test boundary battery.

Within the event function the explicit order remains enrollment FOR UPDATE → predecessor FOR UPDATE → successor projection/customer recomputation. The new P4b read is an activation-history read after the enrollment lock; it introduces no second mutable enrollment lock. The closure function runs while updating the tenant, writes that tenant's closure, and does not acquire enrollment/customer locks itself. The reviewed source retains the local ordering fixes from earlier rounds.

The answer to “lock order followed everywhere?” is **not an unconditional transaction-wide yes**. -12 already requires taking the tenant first when combining cutover changes with other writes. Enrollment INSERT/UPDATE can already recompute and lock a customer before a later event in the same transaction; multiple plan writers can upgrade shared locks. Mixed-object transactions must still follow the documented whole-transaction 40P01/40001 retry policy. R4 does not prove deadlock freedom for arbitrary caller statement order.

The unchanged race script retains the relevant enrollment/renewal, plan/activation and retype/link directions, with waiting and readback checks. I did not execute it. Its reported 20 legs do not establish every tenant-change/enrollment interleaving or a new replica two-writer schedule. No measured concurrency result is claimed in this review.

### N6 — executed scope assessment: residuals R1–R8

| Residual | Disposition | Probe boundary |
|---|---|---|
| R1 UTC days | Accepted transaction-time UTC coordinate, including transactions spanning midnight. No wall-clock/utility-timezone guarantee is inferred. | 01 definitions; 02/03 date boundaries. |
| R2 untyped payloads | Remains outside this patch. Typed plan and link checks remain represented in the lifecycle/plan functions. | 01 definitions; 02 ordinary plan creation. |
| R3 notice reference/date | Accepted interim reference/date representation. A reference is not proof of delivery. | 01 installed S4/S5 predicates; no new notice-delivery claim. |
| R4 dunning linkage | Deferred; r4 does not add event linkage to the pinned dunning table. | 01 carried invariant diagnostic. |
| R5 medical consequences | Still jurisdiction/core work; this patch represents the agreement link, not its downstream policy effects. | 01 lifecycle and attestation definitions. |
| R6 any utility user may activate | Retained toward-protection choice, including historical/future starts. | 02 ordinary operator activation; 01 stamp/transition source. |
| R7 platform type metadata | Retained trusted classification boundary. | 01 table ACL and invariant diagnostics. |
| R8 cited breach evidence | Retained reference supplied by recorder, as Ryan chose. No proof of an actual unpaid bill/payment is claimed. | 01 P4c definition; 02 only the typed missed-installment branch. |

None requires broadening this patch's agreed scope. The accepted cost of ignoring pre-recording misses is stated separately in N2; the accepted apply-time closure approximation is stated separately in N3.

### Probe handoff — all unexecuted

Run each independently as owner `tally` on a fresh disposable clone with frozen r4 strictly applied and TEMP already revoked from PUBLIC, tally_app and tally_core. The helpers are owner-created SECURITY INVOKER functions; no role is created or altered. All files end in ROLLBACK. Every caught error prints SQLSTATE and message with RAISE NOTICE. There are no COPY probes or external includes. Setup failures stop the file.

| File in `codex-r4-probes/` | Purpose / expected result |
|---|---|
| [01-catalog-and-carried.sql](codex-r4-probes/01-catalog-and-carried.sql) | Thirteen invariants should report 00000; print installed definitions/modes/ACLs; active-event and qualifying-backfill mismatch queries should be empty. Catalog/source diagnostic, not concurrency execution. |
| [02-recorded-day.sql](codex-r4-probes/02-recorded-day.sql) | Before-recording and due-today misses refused P4b; due-on-recorded-day historical fixture admitted; load equality admitted; one stamped activation per normal/load/renewal/replica plan; supported supervisor completion. |
| [03-closure-boundaries.sql](codex-r4-probes/03-closure-boundaries.sql) | Real earlier recorder and pre-recorder fixtures close; same-day correction/future/today/NULL cases stay open; separate-statement load results match those facts. |
| [04-backfill-selection.sql](codex-r4-probes/04-backfill-selection.sql) | Pure query fixture demonstrates the documented same-day backfill approximation and its controls; does not apply a migration. |

---

## Author's run of the probes (2026-12-19)

Each probe file run as owner `tally` on its own fresh clone of `tally` (TEMP revoked), with the live patch applied strictly twice; the live patch was `cmp`-identical to `patch-33-frozen-r4.sql`. Outputs are beside each probe as `codex-r4-probes/NN-*.out`. No `ERROR` line in any output.

| Probe | Result |
|---|---|
| 01 | As predicted: all thirteen carried invariants accept. |
| 02 | As predicted: an earlier down payment and an installment due today are refused [P4b]; due on the recorded day and before the breach accepted; a load's due-on-breach accepted; one database-stamped activation per new plan; a normal renewal keeps both moves; a protective completion with supervisor and evidence accepted. |
| 03 | As predicted, including S1's positive branch: an older real recorder row closes the window; the pre-recorder date closes it; a same-day correction, a future move, today and NULL stay open; one closure kept; loads refused on the old and pre-recorder cases [M2], accepted on the others. |
| 04 | As predicted: the backfill selects only the past-date `trigger` correction. |
