# Codex — v5.4.2-33, round 1

**Verdict: not yet.** Source-only review. Five predicted blocking defects need author-run confirmation and correction. No database statement, Docker command, battery, race, CI script, mutation runner or manifest generator was executed. No Opus or Fable review was read.

“Executed” below means an actual filesystem/source check, never a database test. “Predicted” means source-derived behavior awaiting execution. All database predictions have accompanying SQL in `codex-r1-probes/`; each file is independent, starts as owner `tally` on a fresh clone with frozen r1 applied, and ends in `ROLLBACK`. The author must revoke clone TEMP from PUBLIC, tally_app and tally_core first. App-role sections use owner-created invoker helpers. Caught SQL errors print SQLSTATE and message with RAISE NOTICE. Probe 07 prints COPY errors themselves with verbose diagnostics and `\errverbose`; it does not trust LAST_ERROR_SQLSTATE.

## N1 — executed: freeze verified before substantive review

All nine actual MD5s matched:

| Frozen file | Actual MD5 |
|---|---|
| review-brief-33-r1.md | 81ee9558bd9bb56cc5b871436bb41c07 |
| patch-33-frozen-r1.sql | cf068809ec3dd58bb5e66759a217c8ae |
| battery-33-frozen-r1.sql | 09763b6e3f335392335a69312ab013bd |
| enrollments-33-frozen-r1.sh | 2e69bb60fee1981373e612f93ae2228e |
| mutations-33-frozen-r1.py | 7e22fbc5277ae5ac82273c617fd1e6ea |
| fill-manifest-33-frozen-r1.py | 478074accd2249746c3bcdfe5482b089 |
| battery-19-for-33-frozen-r1.sql | c0abba774bd2378562c2bc6be77b1452 |
| battery-25-for-33-frozen-r1.sql | 629297005e69f48f1e4844afe2101057 |
| battery-26-for-33-frozen-r1.sql | d74235db2ed1bd3c84b1f02bf034e1fc |

The brief hash was compared with `review-brief-33-r1.md5`. Authority consulted: design S/F/P/M, inventory and DECISION-LOG 2026-12-16; GBM Kyle R-07/K-07, R-38 attachment 2 and CCK-15; PATCH-LESSONS index and relevant depth-fence, projection, cross-role, lock/isolation and test-specificity sections. Source references below use frozen patch line numbers unless otherwise stated.

## B1 — predicted: ON CONFLICT can change status without retaining an event

**Evidence:** lines 519–534 perform the projection UPDATE inside the BEFORE INSERT trigger (installed at 541). Nothing makes those effects conditional on the proposed event actually being inserted.

As tally_app, reuse an existing event's primary key for a different enrollment's activation and specify `ON CONFLICT (id) DO NOTHING`. Predicted result: zero event rows inserted, but the other enrollment becomes active. Reuse the key again for completion: it becomes completed and loses protection, still without its own history. Reusing an enrollment's own activation-event ID for its completion likewise leaves only an activation event while ending the protection.

This violates S1/S2 and Ryan's requirement that leaving active is a **recorded** status change. Ordinary app INSERT permission suffices; no trigger creation, disabled trigger, superuser or concurrency is needed.

**Probe:** [01-conflict-without-event.sql](codex-r1-probes/01-conflict-without-event.sql). Expected distinguishing evidence is `row_count=0`, changed status/flag, and absent corresponding event.

**Correction required:** tie projection changes to an event that survives insertion, while preserving multi-row and writable-CTE serialization. Do not merely move everything to AFTER without rechecking the same-statement issues identified in PATCH-LESSONS. Add conflict-skipped activation, termination and renewal regressions.

## B2 — predicted: app-controlled is_load permanently bypasses the protection gates

**Evidence:** lines 451–458 compare only caller-supplied `effective_date` with cutover; line 463 skips the entire lifting block for `is_load`. There is no trusted loading authority, loading-session boundary, or requirement that the enrollment itself belongs to historical load data.

For a utility live for 400 days, an operator can end a normally activated, 30-day-old moratorium by marking the end `is_load=true` and dating it at cutover. The end predates the enrollment's creation/start, yet the allowed status move is active→expired. Predicted result: current protection disappears without supervisor, evidence or forward-only dating. A calendar load also skips the end-date and notice rules, although M2's prose principally describes exceptions to supervision and retroactivity.

The battery's M2g/h only try a load **dated** after cutover. They do not establish that the exception is spent after go-live. M2e deliberately permits historical imports after cutover; that legitimate use needs a trusted boundary rather than accepting an ordinary operator's label.

**Probe:** [02-load-bypass.sql](codex-r1-probes/02-load-bypass.sql), including a normal-path refusal control and a calendar expiry without notice.

**Correction required:** distinguish authorized history import from ordinary app events, prevent historical imports from rewriting a live enrollment's current protection, and state exactly which gates historical data may bypass. This requires tightening M2's design as well as its implementation; a date comparison alone is not authorization.

## B3 — predicted: future-dated endings remove protection immediately

**Evidence:** lines 476–488 compare end/notice dates with the event's supplied date and reject only dates before today. Lines 533–534 update status immediately. `recompute_do_not_disconnect` reads active status, not the event's effective date (`sql/tu.sql:11858`).

A protection whose last protected day is today+30 can be expired today with effective_date=today+31 and notice_sent_on=today+10. Both dates pass, but the current flag becomes false today, before even the asserted notice. Similarly, an operator can breach a plan today for an installment due in 60 days by dating the breach 60 days ahead. P4 checks “already due” only against that future date.

This contradicts S4's last protected day, R-07's notice-before-loss rule and the meaning of an effective date. The code follows S5's lower bound literally; the design omitted the upper bound needed by an immediate projection.

**Probe:** [03-future-effective.sql](codex-r1-probes/03-future-effective.sql). Read back the current flag and retained future dates together.

**Correction required:** either refuse not-yet-effective lifting events on this immediate path, or represent scheduled changes separately and apply them when due. Validate a purported sent notice against actual recording time too. Include future completion/cancellation and future installment-breach cases in the regression coverage.

## B4 — predicted: pending type edits invalidate payment-plan and medical-link facts

**Evidence:** lines 250–253 freeze type only after pending; lines 270–275 revalidate an agreement only when the link is inserted or changed. There is no reverse check on an agreement's type change. The plan-row guard checks type on plan-row writes, not on enrollment retyping.

Three ordinary app paths are left open:

1. An active medical hold names a pending payment arrangement. Retype that arrangement to budget_billing: the immutable link now names the wrong kind of enrollment.
2. A pending medical hold names a valid plan. Retype the hold itself to budget_billing without changing its link: a non-medical enrollment retains an agreement.
3. A pending payment arrangement has terms/installments. Retype and activate it as budget_billing: plan rows remain attached to a non-plan, and activation no longer takes the P3 schedule branch.

These violate P3/P6 without any race. The unlocked agreement SELECT at line 272 also needs a concurrency design when fixing the reverse dependency; merely rechecking the source row is insufficient.

**Probe:** [04-pending-facts.sql](codex-r1-probes/04-pending-facts.sql), first three cases.

**Correction required:** preserve dependent facts on changes to either endpoint. Reject incompatible retyping or require an explicit valid correction workflow; lock mutable referenced enrollments and coordinate their writers. Revisit isolation on this lifecycle path, which currently lacks the event/plan READ COMMITTED guard.

## B5 — predicted: replica-mode history loads can supersede protection with a non-protective type

**Evidence:** the manifest explicitly pins `enrollment_supersedes_chain` and `enrollment_customer_immutable` as ORIGIN-only (`O`), while the new event/lifecycle guards and recomputation are ALWAYS. The event's renewal branch reads only the predecessor's status, without independently verifying customer/tenant/type equality. Superseded is excluded from `v_lifting`.

As owner in `session_replication_role=replica`, insert a budget_billing successor naming an active elderly_disabled predecessor, then activate it through an event with an operator app.user_id. Predicted result: the protective predecessor becomes superseded, the only successor is non-protective, and the customer loses protection without S4. This uses the history-load mode explicitly exercised by the ported -26 battery, not ALTER TABLE DISABLE TRIGGER.

The same mode also admits changing an active enrollment's customer because the inherited immutable-customer trigger is ORIGIN-only. The probe prints both customers' flags so the resulting projection drift is visible.

**Probe:** [05-replica-renewal.sql](codex-r1-probes/05-replica-renewal.sql).

**Correction required:** make the structural prerequisites relied on by ALWAYS event handling hold during replica loads too; validate renewal identity/type and immutable customer in that execution mode. Do not count the current happy-path replica activation test as coverage of those prerequisites.

## S1 — predicted: the implemented renewal lock order differs from the stated rule

The header/design say enrollment → predecessor → customer. At lines 522–524, successor UPDATE invokes `enrollment_recompute_dnd` and locks the customer **before** the explicit predecessor FOR UPDATE.

A possible cycle is: A owns successor and customer; B owns predecessor and waits for customer; A requests predecessor. This is within the stated 40P01 retry policy, so I am not claiming an unhandled deadlock or making it an additional blocker. But the documented ordering is false, and existing ER2/ER2b hold A after its whole event statement, rather than pausing at these intermediate points.

**Probe/evidence:** [06-invariants-and-lock-source.sql](codex-r1-probes/06-invariants-and-lock-source.sql) prints the installed function definitions and trigger catalogue and describes the proposed interleaving. It is a source/catalogue diagnostic, **not a live two-session reproduction**. No deadlock was measured.

Acquire the predecessor before the successor UPDATE if retaining the stated order, then test both interleavings. M34's passing race without FOR UPDATE is evidence about that race, not a universal proof that the predecessor lock is redundant.

## S2 — predicted: an enrollment can renew itself

The inherited chain validator checks matching identity/type but not self-reference (`sql/tu.sql:11827`). A pending enrollment can name itself as predecessor. On activation the subsequent predecessor read sees that same row active, and the nested event supersedes it. The operation finishes with no active successor, contrary to S6's stated gate.

**Probe:** final case of [04-pending-facts.sql](codex-r1-probes/04-pending-facts.sql); expected final status superseded and protection false. Reject self-reference, and assess cycles when both endpoints are pending.

## S3 — predicted: invariant checks miss column grants and required-column drift

The table ACL manifest/check uses only `pg_class.relacl` (684–687); no `pg_attribute.attacl` comparison exists. The constraint list/check does not pin column nullability on the reviewed PostgreSQL schema shape. Predicted examples: granting `UPDATE(reason)` on events to tally_core, or dropping NOT NULL from `payment_plan_terms.current_bills_required`, leaves `assert_enrollment_guard_invariants()` passing.

The former contradicts “refuses an added grant”; the latter loses P1's explicit required choice. An added column grant alone does not bypass the append-only trigger, and this is catalogue-drift detection, not an ordinary app DDL exploit.

**Probe:** [06-invariants-and-lock-source.sql](codex-r1-probes/06-invariants-and-lock-source.sql), with rollback-to-savepoint isolation and positive controls for an added table grant and an added trigger. Extend both the manifest generator and invariant to the missing catalogue properties.

## S4 — predicted: test assertions and coverage (source inspection executed)

- V5 passes `'INSERT, UPDATE, SELECT'` as one privilege argument. That checks whether **any** listed privilege is available, not all three. Split it into individual predicates. Probe 06 prints the same expression for read-only tally_core alongside its individual privileges.
- F2a's label promises pending “dates and type” correction, but its UPDATE changes dates and expiry_type only. It never changes program_type. That omission is directly relevant to B4.
- The -19 port collapses E1/E3 into one event-path failure and still checks only SQLSTATE 23514. A different event guard could satisfy that assertion. The new -33 C1b is stronger because it requires `CI-062`; retain that specificity in the port too.
- Missing adversarial shapes include B1–B5, self-renewal, column ACL drift, same-subject multi-row events, dependent writable CTEs, failing COPY, and the alternate lock acquisition interleaving. Probe 07 supplies role/shape/carried-rule diagnostics; the other probes supply the specific counterexamples.
- The mutation classifier explicitly rejects BROKEN/infrastructure failures and requires the first named failure. Behavioral mutations remove the initial -33 invariant call, avoiding the obvious “body hash caught every mutation before the behavioral test” trap. I found no established false-positive catch from source alone; **68/68 caught was not reproduced or independently certified**. M34 is explicitly omitted, not counted as a caught mutation.
- The manifest generator removes/fills uniquely anchored arrays and asserts one match; there is only one newly defined invariant in this patch. It is maintenance tooling for the live path, not a safely runnable frozen-copy entry point. It was read, never run.

## N2 — predicted: ordinary paths and earlier patches

**Probes:** [06-invariants-and-lock-source.sql](codex-r1-probes/06-invariants-and-lock-source.sql) and [07-roles-shapes-and-carried.sql](codex-r1-probes/07-roles-shapes-and-carried.sql).

The normal-path structure follows the design: explicit allowed-move table; final states; activation/start equality; session recorder stamping; supervisor plus evidence for ordinary protective cancellation/event expiry; reason/cause checks for completion/breach; activation-time plan validation; tenant RLS and append-only events. Breach/completion without supervisor are intentional S4 decisions, not accidental omissions. A platform administrator as themselves does not satisfy the tenant_admin gate; acting through the utility's own authorized Tally User follows the design. App identity authenticity remains the established app.user_id trust boundary, not a new authentication mechanism here.

Direct status writes reach a depth-one refusal even for owner; tally_core and earlier owner roles have to satisfy their existing privileges first. Probe 07 enumerates existing tally roles rather than assuming the new app/core grants cover every writer. It also exercises multi-row and dependent CTE transitions, owner COPY, missing-user backfill forgery, renewal and final-state controls. Repeatable-read event and serializable plan probes target 25000; normal fixture transactions use READ COMMITTED. These are predictions to run, not an exhaustive proof of every isolation/statement combination.

The depth fence is not caller provenance by itself. In the supplied mirrored source I found no earlier trigger that UPDATEs enrollment status and accidentally gains this privilege at depth two; the dispute/agency-pledge enrollment triggers reject retired types and do not write status. The app's inability to create code remains essential. B1 works despite that fence because it invokes the authorized trigger and suppresses the event row afterward.

-19's attestation function, -24/-25's retired-type fences and -26's recompute function are not replaced by this patch. Their ordinary event-path compatibility is represented by probe 07. Probe 06 calls the carried invariants individually, reporting every caught state/message. Their actual passing status is unverified. Catalogue integrity alone would not establish the semantic protection properties violated by B1–B5.

The three port diffs preserve the intended checks: -19 activates through events and retains certificate removal/verification checks; -25 inserts the retired type pending so its own fence remains reachable; -26 retains flag assertions, adds the required supervisor/evidence on cancellation, and retains replica-mode activation. The -19 refusal-specificity issue above is the qualification. There is no new demonstrated cross-role read-permission regression from these port changes.

A search of `sql/tu.sql` found the old index name only at its CREATE INDEX, not a mirrored ON CONFLICT consumer. The exclusion constraint is intended to retain one-active enforcement while permitting the renewal swap; probe 07 tests a legitimate renewal and refuses a second independent active. This does not certify application code outside the reviewed source. Normal renewal's no-flip assertion is present in S6d; I did not execute it.

M1 inserts its approximate rows before installing the event guard, with null recorder/from_status. For subsequent writes the guard overwrites from_status and requires an active session user, so the null/null backfill shape is not itself an apparent app bypass; probe 07 includes the missing-user attempt. It does not cure the distinct M2 authorization defect.

## N3 — predicted design assessment: residuals R1–R7

None of the **stated residuals themselves** is newly blocking for this bounded patch:

| Residual | Assessment |
|---|---|
| R1 UTC days | Accepted existing coordinate; B3 is premature application, not a timezone complaint. |
| R2 untyped payloads | Explicitly inventoried outside this patch; typed plan/link facts still must hold (B4). |
| R3 notice reference/date | Acceptable placeholder for a later notice relation; it does not excuse a future “sent” notice (B3). |
| R4 dunning linkage | Explicit later integration; no need to rewrite -26's pinned table here. |
| R5 medical consequences | Deferred jurisdiction/core rules; the represented agreement must still be a valid plan (B4). |
| R6 activation by any utility user | Consistent with the chosen toward-protection rule; it is not authority to lift protection through load/renewal loopholes. |
| R7 platform type metadata | Existing platform-owned classification boundary, not permission for ordinary operators to change an enrollment's dependent meaning. |

The runtime probes for the distinctions in this table are 02–05 and 07. No new Texas legal conclusion was researched or asserted: this review follows the supplied inventory's jurisdiction/scope decision. The release blockers are defects in the included promises, not demands to expand into the deferred waves.

## Author's run of the probes (2026-12-17)

Each probe ran on its own fresh clone of `tally` (TEMP revoked) with frozen r1 applied strictly; outputs are `codex-r1-probes/NN-*.out` (`psql -X -q -At`, NOTICE kept).

- **B1 confirmed:** `ON CONFLICT (id) DO NOTHING` with a reused event id: row_count 0, yet the victim moved to active, then to completed (protection false) with no event of its own; the anchor ended completed with only its activation event.
- **B2 confirmed:** an operator's `is_load` expiry dated at cutover ended a live moratorium activated 30 days ago (an ordinary expiry by the same operator was refused [S4a]); a calendar load skipped the end date and notice.
- **B3 confirmed:** an expiry dated today+31 with a notice dated in the future was accepted today and the flag went false now; a breach dated 60 days ahead for an installment not yet due was accepted.
- **B4 confirmed:** all three retypes accepted (the hold's pending target retyped to budget_billing; that target activated as budget_billing with plan rows attached; the hold itself retyped with its link kept).
- **B5 confirmed:** in replica mode a budget_billing successor superseded an active elderly_disabled predecessor (protection false), and an active enrollment's customer was rewritten (old customer's flag left true).
- **S2 confirmed:** an enrollment naming itself as predecessor activated and then superseded itself (protection false).
- **S3 confirmed:** a column UPDATE grant and a dropped NOT NULL on `current_bills_required` both pass the invariant; the controls (added trigger, added table grant) are refused 0LP01.
- **S4 (V5):** the combined privilege check is true where the separate ones are not, as predicted.
- **N2 confirmed:** direct status writes refused for owner and app; other roles lack privilege; multi-row and writable-CTE moves serialize; the missing-user forgery is refused [S1c]; -19, -24, -25 fences hold; the exclusion constraint refuses a second active (23P01); RR/serializable refused 25000; every earlier invariant passes with -33 applied.
