| Round-2 finding (all reviewers, as listed in the r3 brief) | Round-3 disposition | Evidence |
|---|---|---|
| Fable B1: two active enrollments of one type under replica mode | **Closed — predicted.** S6f supplies the ALWAYS event-path check after the swap. | Patch 662–683; probe 11 (ordinary, multi-row, dependent CTE, and payment-plan cases); concurrency qualification in N2. |
| Opus S1 / Fable N3: moving or clearing passed go-live reopens loads | **Closed only for separate statements — predicted; B1 remains blocking.** The new read can precede its AFTER-trigger history writer in a writable CTE. | Probes 12 and 14; B1. |
| Opus S2 / Fable S1: new-arrears / late-payment breach cites nothing | **Closed for non-load breaches — predicted.** Both causes require an alphanumeric evidence reference; any active utility user remains eligible. The load exemption is intentional but depends on fixing M2. | Patch 543–550; probes 11, 14. |
| Fable S1: a plan born overdue, then breached “in the data” | **Closed to the literal r3 rule — predicted.** P3f rejects a first installment before the plan's start, including loads. It does not mean “not overdue when recorded”; see N4. | Patch 631–653; probe 11. |
| Fable S2 / Opus N1: eight r2 guards without named checks | **Closed as a source-coverage finding — executed source inspection.** The listed cases and mutations are present. This does not certify their executions. | ER8b/M79b; M2p/M2q/M89/M89b/M90; S6u/M91; S6x/M92; S6y/M93; S6v/M94; S6w/M95. |
| Opus N2 / Fable N2: enrollment NOT NULL and added event unique index not pinned | **Closed — predicted.** Six enrollment gate columns and the exact event-index set are compared. | Patch 833–838, 892–918; probe 11. |
| Opus N3: plan terms against retype | **Closed as requested test addition — executed source inspection.** ER7c and ER7d exercise both lock orders and verify B's row is absent after refusal. | Frozen race script 434–445; probes 04, 08, 10 cover related single-session guards, not these races. |
| Opus N5: load-renewal supersession dated today | **Closed — predicted.** Nested date is LEAST(renewal start, today). | Patch 667–669; probe 09 now uses a historical successor start. |
| Codex N6; Opus N6/N7; Fable N6: header, residual R8 and notes | **Closed as documentation changes — executed source inspection.** Header limits the future-date statement to exits from active, adds R8, and records the no-end-plan, mutual-pending-renewal and lapse-notice notes. | Patch 94–107, 146–151. No new runtime certification of those notes. |

**Verdict: not yet.** One predicted blocker (B1) and one predicted should-fix (S1). All database outcomes in this report are **predicted**, with author-run probe files below; none was executed here. “Executed” denotes only filesystem checks or source inspection.

Read my r1 and r2 reports, including the author's appended probe runs. Their results remain author-reported evidence, not my executions. No `opus-*.md` or `fable-*.md` was read. No Docker, psql, CI, races, mutation runner, manifest generator or database command was run. Only this report and `codex-r3-probes/*.sql` were written.

### B1 — predicted: the history cutoff is late inside a writable CTE

**Source:** frozen patch 556–568 reads current `tenants.cutover_date` and then historical old values. Its pinned recorder is an **AFTER INSERT OR UPDATE** trigger (manifest line 756). The recorder body in `sql/tu.sql:46606` inserts history when that trigger fires. There is no final load validation after the outer statement's tenant-history work.

The separate-statement repair is sound for the reported shape: move a passed date later; the UPDATE finishes and records the passed old date; the next event sees it and refuses M2. But a dependent writable CTE can perform both operations in one statement:

```sql
WITH moved AS (
  UPDATE public.tenants SET cutover_date = /* future day */
  WHERE id = /* utility */ RETURNING id
)
INSERT INTO public.customer_program_enrollment_events
  (tenant_id, enrollment_id, to_status, effective_date, reason, is_load)
SELECT id, /* previously loaded active protection */, 'expired',
       /* historical day */, 'migration end', true
FROM moved;
```

The predicted sequence is: the tenant row changes; the consuming INSERT's BEFORE event trigger reads that changed row; the outer statement's AFTER history recorder has not yet inserted the old passed date. Both M2 legs are false. The loaded protection expires without the ordinary supervisor/evidence/date gates. The history row arrives at statement end, too late to undo that event. This is a transient missing-row path, not a claim that the recorder permanently omits the row.

**Probe:** [12-cutover-history-shapes.sql](codex-r3-probes/12-cutover-history-shapes.sql). It creates a loaded active protection during the open window, then sets go-live in the past. A savepoint separates a separate-statement refusal control from two CTE attempts: `tally_app` under an existing fixture platform-admin user (move later), and owner under replica mode (clear). No guard is disabled or replaced. Expected distinguishing output is SQLSTATE 00000 for the CTE, `expired` and `protected_now=false`, followed by the newly present passed-date history row. The control should report 23514/[M2]. The author must establish these outcomes; if the CTE instead refuses and retains protection, this prediction is not confirmed.

The platform permission to change go-live is not permission to reopen historical loads: r3 explicitly closes this route even when that date can legitimately move. The probe does not require granting new database privileges or creating a role.

**Required correction:** make the permanent-closure fact available before a consuming event can use the changed tenant value, or add a final validation whose ordering guarantees that the relevant history has been recorded. A tenant row lock alone does not solve a same-transaction CTE. Add the dependent CTE control and attack to the battery and a named mutation; measure the chosen repair, including normal go-live-day changes. This is the existing `projection-checks-lag-in-one-statement` lesson applied to the new history dependency.

### S1 — predicted: ordinary app-written history can close or break the load window

**Source:** the new M2 query accepts every history row with key `cutover_date`; it does not restrict provenance. `sql/tu.sql:13050`'s source guard reserves `onboarding`/`trigger` for nested recorder writes but explicitly admits direct `manual`/`backfill` inserts. The table allows arbitrary JSON strings for this key. The new query casts such a string directly to `date`. Pinning the recorder's body and trigger does not make every row in the table recorder-authored.

**Probe:** [13-manual-history.sql](codex-r3-probes/13-manual-history.sql), as `tally_app` with an ordinary operator, on a genuinely open window:

- Insert a `manual` cutover-history row claiming an old date ten days ago. Predicted insert acceptance, followed by an incorrect M2 refusal for an otherwise valid load.
- Roll that back, insert a `manual` row with old JSON string `"not-a-date"`. Predicted insert acceptance, followed by a date-conversion error (22007) during the load.
- Roll that back and run the identical load without the manual row: predicted acceptance.

The probe prints the role's INSERT privilege and every caught SQLSTATE/message. This is an availability/integrity defect in the new dependency, not a demonstrated path that lifts protection. It is therefore S, not B.

**Correction:** distinguish trusted transition history from user-supplied correction history, including an explicit policy for legacy backfills. Ensure any date consumed as a guard fact has validated representation. Add ordinary-app manual/backfill cases and preserve whatever legitimate correction workflow is intended. Restricting a JSON type to `string` does not validate a date. The relevant standing lesson is `app-written-logs-are-not-guards`.

### N1 — executed: hashes, authority and verification limits

The checksum file and brief were read first; all nine hashes were checked before substantive review and matched:

| File | MD5 |
|---|---|
| review-brief-33-r3.md | `8f66e42106d9d7e61e13a878e44ae64b` |
| patch-33-frozen-r3.sql | `b62b315e9b065ba45f069404b1419e19` |
| battery-33-frozen-r3.sql | `06cce2bb9b7f4be5bb88c2b1a884292d` |
| enrollments-33-frozen-r3.sh | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| mutations-33-frozen-r3.py | `591485d8c435ec1c2171afdd67fd54e8` |
| fill-manifest-33-frozen-r3.py | `33cae8673b4358d3f763f3a35de3f8c2` |
| battery-19-for-33-frozen-r2.sql | `554aeeb569ab6daff4f78252d68966cc` |
| battery-25-for-33-frozen-r1.sql | `629297005e69f48f1e4844afe2101057` |
| battery-26-for-33-frozen-r1.sql | `d74235db2ed1bd3c84b1f02bf034e1fc` |

Authority: the design, inventory, r2/r3 plans, DECISION-LOG's December 16–17 enrollment decisions, r1/r3 briefs, relevant PATCH-LESSONS sections, and GBM's R-07/K-07, R-38 attachment 2 and CCK-15 texts. Ryan's evidence-only breach call and the unchanged completion/load defaults govern this review. No new legal interpretation is asserted.

Filesystem inspection confirmed the five non-invariant `$fn$` function-body hashes match their manifest entries. AST parsing (no import or execution) counted 114 mutation tuples. Probe checks verified balanced dollar delimiters, final ROLLBACK, error-reporting text and no role DDL. Those checks are not database compilation or execution.

Strict apply twice, 220 battery checks, 20 race legs, 114 catches, port totals 172/351/424 and 58 CI steps remain author-reported. They were not reproduced under the source-only restriction.

### N2 — predicted: S6f and concurrency; executed source assessment of race coverage

Within the event operation, the source retains enrollment FOR UPDATE → predecessor FOR UPDATE → successor UPDATE/customer recomputation. The nested supersession follows while the predecessor is already locked. S6f runs after that swap and after making the origin-mode exclusion constraint immediate. The recompute function updates the customer even for a nonprotective type; this supplies the shared serialization row before the S6f read. The event function is volatile and READ COMMITTED-only.

On that source model, concurrent same-customer activations cannot both finish successfully with duplicate actives: a later writer must wait on the customer and then inspect the committed competing activation; origin mode additionally has the exclusion constraint. Deadlock/refusal is possible, and is not a duplicate-active success. Probe 06 prints the installed functions and trigger modes supporting this analysis; probe 11 tests single-session replica, multi-row and dependent-CTE cases, including valid-schedule payment plans. **Neither probe is a two-session concurrency reproduction.** A measured replica-mode two-writer leg would strengthen the suite; S6t/S6t2 are sequential.

“Lock order followed everywhere” is not an unconditional transaction-wide guarantee. An earlier enrollment INSERT/UPDATE can already acquire the customer through recomputation before a later event, and two plan writers can upgrade shared locks. The stated whole-transaction 40P01/40001 retry policy still matters. R3 adds no new explicit lock acquisition to these paths. B1 concerns visibility/order inside one statement, not a deadlock.

ER7c/ER7d correctly use terms-vs-retype in both directions, expect P3d/F2, monitor waiting and read back the forbidden row. ER8b isolates the link half of the isolation pin. Probes 04, 08 and 10 retain the dependency and isolation diagnostics. I did not run the races or claim their observed lock waits.

### N3 — predicted: earlier protections and roles remain; executed port assessment

Probes 01–10 are retained in the r3 directory for the original conflict, date, retype, replica-identity, invariant, role, COPY, completion and renewal matrix claims. They target frozen r3; probe 09's fixture now begins on go-live day instead of reopening an already-passed window, and its historical renewal expects the revised nested date. The deterministic fixture IDs are retained so probe 07's literal COPY rows continue to name its fixtures.

The r3 diff does not replace -19's attestation, -24/-25's retired-type fences or -26's recomputation helper. The unchanged port sources retain their prior intended checks: -19's event refusal names CI-062; -25's retired type is inserted pending so its own fence is reached; -26's cancellation supplies supervisor/evidence and its replica activation remains an ordinary event, not an `is_load` event. Probe 07 supplies the associated behavioral diagnostics; 06 calls all thirteen carried invariants individually and reports failures with SQLSTATE/message.

No new earlier-patch compatibility defect was established by this source pass. This is bounded by the probes and reviewed mirrored paths, not certification of the complete application. The app's no-TEMP/no-code boundary remains essential to the depth fence. Probe 07 retains existing-role direct writes, missing recorder, multi-row/CTE and COPY checks; COPY emits its own verbose error and `\errverbose`, not a stale last-error variable.

### N4 — predicted: plan dates and the load exception; executed scope assessment

P3f uses minimum due date after the count/order checks and compares it with the plan's start. This implements the stated date-consistency rule and admits equality. It does not reject a plan entered today with a historical start and an installment due yesterday. Probe 11 deliberately activates that valid-relative-to-start plan, then immediately records its missed installment. Predicted admission is consistent with the retained historical-start policy; do not describe P3f as proof that every newly recorded plan is current. Any stronger anti-backdating policy would be a separate design decision, not silently added here.

I found no supplied legitimate schedule whose first installment must predate the plan's own start. Historical loads can preserve a historical start and matching schedule. A renewal's transferred past-due debt needs to be represented consistently with its new schedule; the patch does not infer such dates.

P4c's load exemption is expressly in Ryan's decision, so requiring evidence on every historical breach would be a regression. Probe 14 distinguishes a load-only plan's evidence-free breach (admitted) from a load breach after live activation (M3). Probes 12/14 distinguish passed-go-live changes from same-day or unpassed changes. The exemption is acceptable in design; B1 is why its implemented boundary is not yet sufficient.

### N5 — executed source assessment: test strength and mutations

The new negative checks use `refuses_at` with both SQLSTATE and the intended tag. P4e and P4f cover the two causes and missing/blank evidence; P4g is an operator's cited-evidence success. P3f/P3f2 distinguish before-start and equality. M2l–o distinguish passed, cleared, future and same-day changes. M2p/q inspect the load renewal and its retained nested date. H5j/k/l exercise the new pins.

H5k's added unique index `(enrollment_id,id)` is redundant with the primary key: it proves that an extra index is detected, not that this specific index recreates the conflict-skipped-event exploit. Its label says the latter *could* happen; the exact-set assertion is appropriate, but a collision-capable index would be stronger behavioral evidence. No runtime bypass through this redundant index is claimed.

The mutation classifier rejects earlier infrastructure failures and BROKEN outcomes; behavioral mutations remove the initial invariant call so body hashes alone cannot count as the named catch. M32 explicitly removes both the constraint's width and S6f; M85 isolates S6f in replica mode. That is transparent redundancy accounting, not a one-guard mutation. The changed M79/M79b anchors isolate retype and link respectively. I found no established wrong-reason catch in the new mutations from source alone.

The missing tests relevant to this verdict are B1's tenant-change/event CTE and S1's manual history inputs. The reported green totals do not cover them. The M14 host-load rerun remains reported evidence, with no independent timing conclusion here.

### N6 — executed scope assessment: residuals R1–R8

| Residual | Disposition and probe boundary |
|---|---|
| R1 UTC days | Accepted transaction-time UTC coordinate. Probes 03, 08, 09, 14 cover date boundaries. No wall-clock or utility-timezone guarantee added. |
| R2 untyped payloads | Still out of scope. Typed plan/link dependencies remain covered by probes 04, 08, 10. |
| R3 notice reference/date | Accepted interim representation; future effective endings remain refused in probe 03. A reference is not proof of delivery. |
| R4 dunning linkage | Deferred integration; carried invariants/protection behavior diagnosed by 06/07. |
| R5 medical consequences | Still jurisdiction/core work. Probe 04 covers represented link identity, not downstream policy. |
| R6 any utility user may activate | Retained toward-protection choice, including early/historical activation. Probes 07, 09, 11. |
| R7 platform-owned type metadata | Retained classification trust boundary; 06 checks table/column ACL drift. |
| R8 cited breach evidence | Explicitly accepted reference supplied by recorder. Probe 11 checks presence, not whether the cited payment/bill really exists. This is Ryan's selected scope, not an additional blocker. |

None of these residuals excuses B1 or requires broadening this patch. S1 is a defect in the newly chosen history input, not a request for typed evidence records.

### Probe handoff — all unexecuted

Run each file independently as owner `tally` on a **fresh disposable clone with frozen r3 strictly applied**, with TEMP already revoked from PUBLIC, tally_app and tally_core. Helpers are owner-created SECURITY INVOKER functions. Role sections use existing roles only. Every file ends in ROLLBACK; caught SQL errors print SQLSTATE and message via RAISE NOTICE. Setup errors stop the file. The files are diagnostics, not a substitute for the author's battery or races.

| File in `codex-r3-probes/` | Purpose |
|---|---|
| 01-conflict-without-event.sql | Reused retained event ids, activation/completion/renewal history. |
| 02-load-bypass.sql | Original passed-go-live attacks and ordinary refusal control. |
| 03-future-effective.sql | Future lapse/notice and installment breach. |
| 04-pending-facts.sql | Retype dependencies and self-renewal. |
| 05-replica-renewal.sql | Replica identity/customer rewrites. |
| 06-invariants-and-lock-source.sql | Carried invariants, catalog drift, installed lock-source diagnostic. |
| 07-roles-shapes-and-carried.sql | Roles, multi-row, writable CTE, COPY, earlier fences and isolation. |
| 08-new-gates-and-renewal-pairs.sql | Completion, renewal expiry matrix, dependency and rollback cases. |
| 09-load-boundaries-and-nesting.sql | Live/load nesting, historical nested supersession date. |
| 10-retype-link-isolation.sql | Retype/link at REPEATABLE READ and SERIALIZABLE. |
| 11-r3-guards.sql | S6f shapes and plans, P3f/P4c, historical-start boundary, new invariant pins. |
| 12-cutover-history-shapes.sql | B1: separate-statement control, app/platform CTE and owner/replica CTE. |
| 13-manual-history.sql | S1: operator manual-history forgery and malformed date; clean control. |
| 14-history-boundaries-and-load-breach.sql | Same-day/future/passed-and-cleared history, P4c load exception and M3. |

---

## Author's run of the probes (2026-12-17)

Each probe file run as owner `tally` on its own fresh clone of `tally` (TEMP revoked), with the live patch applied strictly twice; the live patch was `cmp`-identical to `patch-33-frozen-r3.sql`. Outputs are beside each probe as `codex-r3-probes/NN-*.out`.

| Probe | Result |
|---|---|
| 01–06, 08–10 | As predicted; no unexpected outcome. |
| 07 | As predicted. Its four `ERROR` lines are the COPY attempts' own verbose errors ([S2b] and [S6b]), refused as intended. |
| 11 | As predicted: [S6f] refuses the replica second active (single, multi-row, dependent CTE, second payment plan); P3f, P4c null and blank refused; P4c cited accepted; the historic-start plan breached at once is admitted (N4); the three new pins raise 0LP01. |
| **12 (B1)** | **Confirmed.** Separate statements: refused [M2]. Dependent writable CTE (tally_app as a platform administrator moving the passed go-live later; owner under replica clearing it): accepted, the loaded protection `expired` (load, dated 2026-06-01), the passed-date history row present only after the statement. |
| **13 (S1)** | **Confirmed.** An ordinary operator inserts a `manual` cutover history row: accepted; it then closes a genuinely open window [M2]. A `manual` row with old value `"not-a-date"`: accepted; the next load fails 22007. Control without the row: accepted. |
| 14 | As predicted: go-live cleared on its own day, and an unpassed go-live moved later, leave loads open; a passed go-live cleared closes them [M2]; an evidence-free load breach after live activation refused [M3]; on a load-only plan accepted. |
