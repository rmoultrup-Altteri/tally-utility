# Codex — v5.4.2-34, review round 2

**Verdict: not yet.** Source-only review, 2026-12-22. Two predicted blocking findings remain from round 1: setting history can still change the answer for a past arrival, and a faithful late notice log can still be refused. The migration projection also needs correction. No database behavior reported here was executed by Codex.

## N1 — executed: freeze, scope and evidence

Checked the brief's checksum first, then all nine frozen files, before reviewing source. All match:

| Frozen file | md5 |
|---|---|
| review-brief-34-r2.md | dbbd4b6b9f322fafabe43fe84c50493e |
| patch-34-frozen-r2.sql | 6cbaf9a722a2f6ab20b6e88b211f6a36 |
| battery-34-frozen-r2.sql | c74153d31dbe1190e61d2179f5cea534 |
| communications-34-frozen-r2.sh | a39ac1f82e88afe496a4f5b31cd18435 |
| fill-manifest-34-frozen-r2.py | 531f359d912267236d966833f07e5893 |
| mutations-34-frozen-r2.py | 10f0b3f4ab1c9dbf86c1ae8cfdf0d7c2 |
| battery-26-for-34-frozen-r2.sql | f250b5656cc8a92b0526320c9e50d12f |
| collections-26-for-34-frozen-r2.sh | 8689f6e9610fda9f12eeabdf5d75fc87 |
| battery-33-for-34-frozen-r2.sql | 12bef3d28d13df126023dc6795aa4996 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |

Reviewed the r1 brief and reports, r2 plan/design/inventory, December 21–22 decisions, the supplied coda's R-3/R-6 and 5.1 authority, relevant PATCH-LESSONS, frozen source and test changes, and the relevant mirrored guards. Did not read `opus-r2.md` or `fable-r2.md`. No agents were delegated work. No docker, psql, CI, battery, race, mutation runner or fill script was executed. The brief's successful applies, 221 checks, 29 race checks, ports, 65 mutations and CI remain author-reported evidence.

All database predictions below have accompanying **unexecuted** SQL in [codex-r2-probes](codex-r2-probes/):

| Probe | Purpose and limits |
|---|---|
| [00-frozen-functional.sql](codex-r2-probes/00-frozen-functional.sql) | Frozen battery with complete SQLSTATE/message NOTICEs added to catch handlers. Its existing checks support the functional closure assessment; they are not independent new coverage. |
| [01-setting-time.sql](codex-r2-probes/01-setting-time.sql) | B1: ordinary tenant setting update changes the temporal reader for the same earlier instant. No disabled guard; no full visit or race reproduction. |
| [02-late-notice-log.sql](codex-r2-probes/02-late-notice-log.sql) | B2: notice, successor, faithful log in one transaction. Uses frozen battery setup helpers, with guards enabled. |
| [03-legacy-projection.sql](codex-r2-probes/03-legacy-projection.sql) | S1: model the state left by backfill, then record a resend and an older failure. Owner-only fixture writes temporarily disable the specific guards and restore them before observations. This is not a pre-apply migration test. |
| [04-edge-controls.sql](codex-r2-probes/04-edge-controls.sql) | Future-start retirement exception; direct projection call on an unsent bill and an already projected bill. |
| [05-catalogue-and-invariants.sql](codex-r2-probes/05-catalogue-and-invariants.sql) | All installed zero-argument invariant functions, relevant source/ACL/index/default readbacks. Supports source audits, not concurrency certification. |

Each file starts a transaction and ends in ROLLBACK, starts as owner on a fresh clone with frozen r2 applied, and prints SQLSTATE and the full message for caught errors. Probe 00 and the direct-call controls intentionally exercise app-role portions after owner setup. Setup errors are fatal, not evidence for a finding. There is no COPY probe and no reliance on `LAST_ERROR_SQLSTATE`. The author must run the probes; concurrency schedules still need the author's race evidence.

## B1 — predicted: the forward-only setting rule still reaches backward within a transaction

**Source:** patch 1071–1116 (`disconnect_notice_left_required_as_of`, `enforce_notice_left_setting_forward`); `tu.sql` 13013, 13090–13151 (history default and tenant logger). **Probe:** 01. **Round-1 finding:** Codex B1 / Opus S2 / Fable S3; plan item 4, departure 1, R15.

The guard rejects `effective_from < now()`. Both `now()` and a trigger-written history row's default `effective_from` are the transaction start. They are not the instant the setting is written. The reader uses only `effective_from <= arrival` and then sequence order.

Probe 01 creates a live tenant with the default requirement, captures an arrival instant using the database clock, reads the requirement, then changes the tenant's actual setting to false through the ordinary tenant UPDATE. It reads the requirement again for **the identical arrival instant**. Predicted: true, then false. The setting UPDATE is later than the arrival, but its history row's effective time is the earlier transaction start. No manual history insertion, forged actor or special load exemption is needed.

This isolates the temporal defect without claiming an executed field-visit reproduction. A second session's visit during a long setting transaction has the same inconsistency: it can read the old answer, while later historical reads assign the new answer to its arrival. Reversing the setting values reverses which requirement the history asserts.

**Required correction:** establish a setting effective/recording boundary that actually orders the setting change against arrivals, and coordinate writers/readers if the requirement is about committed settings. Updating only the comparison to `clock_timestamp()` would reject ordinary trigger-written rows still defaulting to `now()`; the writer must change with the guard. Add a temporal readback and a setting/visit concurrency case, not just an insert dated two days ago.

Dropping the actor requirement does not explain this defect. A clock-correct forward-only policy could close the historical finding without requiring a session user on every owner/onboarding write. Actor authorization is a separate question; it is not established merely by saying the normal writer is a tenant trigger. **R15 is blocking:** it contradicts Ryan's explicit requirement that a later change not reopen past visits, rather than merely describing delayed visibility.

## B2 — predicted: transaction-start timestamps still reject a valid late notice log

**Source:** patch 562 (`communications.recorded_at := now()`), 977–984 (new `p_at`); `tu.sql` 37336–37347 (`stamp_log_created_at`), 56611–56616 (`s.created_at <= p_at`). **Probe:** 02. **Round-1 finding:** Codex B2; plan item 5, departure 5.

The new as-of cutoff fixes the tested sequence of separate, non-overlapping transactions. It does not reliably represent the ordering of notice and successor. Both timestamps in the comparison are transaction-start timestamps.

Probe 02 creates a notice decision, records its valid communication, records a successor, and then logs the original communication, all in one transaction. At the communication's insertion there is no successor, so its live check passes. At the log's insertion the successor is present, and its `created_at` equals the communication's `recorded_at`. The `<=` comparison therefore treats that later successor as already present. Predicted log result: **23514 [A4], superseded**, with no log row.

There is also an untested schedule with a successor transaction begun earlier but inserting after the communication transaction commits. The single-session probe does not reproduce that schedule; it already demonstrates why the timestamp cutoff is insufficient. -26's decision guard has special ordering protection for disconnect acts, not for notice decisions.

Using the time the communication was successfully checked is conceptually closer to design N1 than using its caller-supplied sent day: the communication is checked live when recorded. But `recorded_at` here is not that check's position in the decision order. Simply changing `<=` to `<` would mishandle decisions actually present at an equal timestamp; it is not a fix.

**Required correction:** preserve the distinction between an already validated act and its later log, or retain an ordering boundary that is consistent with the subject lock and decision sequence. Keep the communication/decision/bill/customer/day binding. Test same-transaction and older-start successor orderings as well as CM10's current sequence.

## S1 — predicted: keeping legacy summary values is not equivalent to backfilling the record

**Source:** patch 793–825 (`project_bill_sending`), 1647–1680 (backfill). **Probe:** 03. **Plan item 19; departure 3.**

A legacy bill with five attempts gets one approximate communication. After a new sending, the record has two communications. `GREATEST(2,5)` leaves the bill at five attempts, although another attempt just occurred. It stays flat until the new count catches up, and thereafter still lacks the omitted legacy attempts. Preserving a floor prevents a decrease; it does not preserve the accumulated count.

The latest-failure claim is also too strong. There is no timestamp or event for the retained legacy failure. The first recorded failure replaces it through `coalesce(v_fail, i.delivery_failed_reason)`, even if this is an older, late-reported event. Probe 03 seeds the legacy state, then shows the count and the failure readbacks. It also observes that the earlier confirmation is retained; that part of the new projection is an appropriate preservation rule.

The section-7 refusal now names half-image sent rows and `status='sent'` rows without `sent_at`: those are genuine source improvements. But the changed projection does **not** provide one authoritative record of the preserved old outcomes, and does not preserve subsequent counting correctly. The plan's suggested single outcome alone would not repair the count either.

**Correction:** retain an explicit legacy baseline/provenance for counts and unknown-time outcomes, or refuse historical populations that cannot be represented faithfully pending a defined migration. Do not fabricate precise failure times. Add a migration fixture with attempts greater than one, both old delivery columns populated, a resend, and a late-reported earlier outcome. Since the author reports no existing bills, I classify this as should-fix rather than a current-data blocker; it is not closed as an equivalence argument.

## S2 — executed source review: CM10 can count infrastructure failure as a mutation catch

**Source:** frozen race script, CM10's `if [ "$st" -ne 0 ]` branch; mutation M48 and `classify()`.

CM10 emits `FAIL CM10 ...` for **every** nonzero psql result, without distinguishing the expected guard refusal from connection failure, timeout, permission error or setup failure. M48 names CM10. The classifier strips the text to its first `FAIL`/`BROKEN` token and accepts a line beginning `FAIL CM10`; an embedded error later on that same line does not prevent the match.

Thus the source does not support the runner's promise that an infrastructure error can never be a catch for this leg. The existing literal selftests exercise the general producers, not this special branch. This does not show that the reported M48 run was false; its run output was not reproduced.

**Correction:** route CM10 through a producer that distinguishes the particular regression from infrastructure/setup errors; require the expected error identity and log readback. Add literal tests of this branch for connection failure, timeout, unrelated guard failure and the expected superseded refusal.

Separately, `staggered()` uses sleeps without proving that B committed before A's statement. Under a slow runner CM11/CM11b can run the opposite order and still pass. Add an explicit completion barrier or observed ordering assertion. The reported failures against r1 are useful evidence for those particular runs, not a general schedule guarantee.

## S3 — executed source review: plan item 17's mutation coverage is incomplete

The 65 mutations are useful, and behavioral mutations remove the three apply-time invariant calls so the named checks have to catch behavior first. The tail placement of V5/H4/H5 supports that design. However, “each” in the plan is not met:

- M05 mutates the direct attempt-count fence, but there is no independent mutation of the UPDATE failure-reason or confirmation comparisons, nor each delivery-field INSERT comparison.
- M18/M25 cover election/version isolation pins, not each record/outcome/consent/format-need pin. CM9 exercises these latter pins, but an exercise is not a mutation.
- Customer locks are mutated for consents and outcomes, but not the format-need lock; the draft-variant locking path is also not independently mutated.
- Load mutations cover communications, elections and the setting, but not all N1b/N3 load exemptions.
- M42–M44 remove whole subject guards, not each tenant/customer equality. N1b's binding conjuncts, several N2 subject/status predicates and the one-visit unique index have no corresponding behavioral mutation. M58 covers only the lapse customer comparison.
- Legacy projection preservation, backfill refusal branches and B1/B2's temporal edges have no named behavioral mutation.

M11's CM16 target is defensible: removing the pre-read bill lock exposes the void/outcome ordering case, even though the mutation's label speaks generally of reading before locking. It should not be presented as independent proof of every projection aggregate. I found no reason to rename it solely because CM13 is the count test.

## N2 — predicted: retirement has an additional future-start exception

**Source:** patch 347–349; **probe:** 04. `GREATEST(today, OLD.effective_start)` permits retirement with an end date in the future when that end equals a future effective start. The design and plan say the end is at or before today. R2-9d uses a past-start version, so it does not test this exception.

This still reserves a closed bracket and does not reintroduce overlapping retired wording, so I do not make it blocking. Document and decide the intended cancellation semantics for a future approved version; otherwise “retired” can reserve a future day and remain citable for that day. The current source comment mentions the exception, but the design does not.

## N3 — predicted closure assessment: plan items 1–20 and Q1–Q2

“Closed” below means the inspected implementation addresses the reported defect, with the referenced probe/check supplied for the author. It does **not** mean Codex executed the database checks. Probe 00 contains all named battery checks; probe 05 provides source/catalogue and invariant evidence for the race-dependent assessments. The frozen races remain unexecuted here.

| Item | Assessment | Evidence / remaining qualification |
|---|---|---|
| 1 Current consent | **Closed, predicted** | Election and fallback use `customer_consent_live_now`; consent queries follow customer locking; electronic changes pin READ COMMITTED. P3, R2-1, CM11/CM11b/CM11c. The historical reader remains separate. |
| 2 Outcomes after void | **Closed, predicted** | Projection locks then returns on void/missing invoice. R2-2b/c and CM16; preserves the record without writing the sealed invoice. Battery covers a return; add a separate delivered-after-void positive control if the plan's literal two-outcome coverage is required. |
| 3 Version isolation | **Closed, predicted** | Every version UPDATE pins READ COMMITTED. CM12; T2e plus CM8 exercise end-date ordering. |
| 4 Setting history | **Partly closed, predicted** | Dates before transaction start are refused; times after transaction start but before the setting write remain retroactively affected. B1 / probe 01. |
| 5 Late notice log | **Partly closed, predicted** | Communication day binding and cutoff added; CM10 covers one schedule. Same-transaction successor still refuses the log: B2 / probe 02. |
| 6 Copy outcomes | **Closed, predicted** | All three aggregate reads exclude copies, as do the projection triggers. R2-6a–c. |
| 7 Projection read-before-lock | **Closed for the reported race, predicted** | Invoice lock precedes status/aggregate decisions. CM13 and CM16. Legacy counting is a separate S1 defect. |
| 8 Notice versus void | **Closed, predicted** | Subject lock through act check, then invoice FOR SHARE and void refusal. CM14. |
| 9 Wording brackets | **Partly closed, predicted** | Retired rows remain in exclusion; approval-day bound and historical retired citation added, R2-9. Future-start exception is N2 / probe 04. Core r1 overlap defect addressed. |
| 10 Final read / notice left | **Closed in source, predicted** | Purpose, active status, UTC date, non-copy and one-visit index are present. N2c/N2f cases; probe 05 index readback. Runtime mutation coverage incomplete (S3). |
| 11 Bill issue lower bound | **Closed, predicted** | Non-load sending compares against first_issued_at or created_at. R2-11. |
| 12 Bill-message approval | **Closed for active messages, predicted** | Draft-to-active validates the session supervisor and stamps approval; non-draft content is frozen. T4e–i, T4a–d. Approval is now activation, not a new separate approve-draft workflow; old approved drafts can still activate. |
| 13 Reuse of communications | **Closed in source, predicted** | Dunning/lapse unique indexes; lapse day not before enrollment start. R2-5d, R2-13c/d; catalogue probe. |
| 14 Outcome chronology | **Closed, predicted** | Both chronological directions checked under customer lock. E1e/j and R2-14b/c, CM4. Equal timestamps are treated as conflicting, consistently with the new comment. |
| 15 Weak tests | **Closed as source changes; behavior predicted** | Standalone invariant calls; P4b old/new/time; UTC N3g; owner approval cases T2c3/d3; separated N2 kind/location cases. Probe 00. |
| 16 Missing cases | **Partly closed** | R2-16a–l and R2-1 add most requested shapes/branches. Replica sent_at is covered, but there is no new independent replica status='sent' case; new temporal/migration edges remain absent. |
| 17 Mutation runner | **Partly closed** | Exists, 65 mutations; S2 producer issue and S3 coverage gaps remain. No execution claim. |
| 18 Small guards / grants | **Closed with justified grant departure, predicted** | Malformed-user early return, wording delete/truncate guards and comment cleanup present. App EXECUTE needed by invoker projection; direct call meets depth-1 fence. Probe 04 and catalogue probe. |
| 19 Backfill | **Partly closed, predicted** | Named refusal for malformed sent rows; retains earlier confirmation and a count floor. Not equivalent to outcome history; resends undercount and legacy failure has no ordering coordinate. S1 / probe 03. |
| 20 Header / residuals | **Closed as documentation, subject to B1** | R9–R14 record the intended limits; R15 records a contradiction rather than an acceptable limit. No residual overrides B1/B2. |
| Q1 Multiple consents | **Closed, predicted** | Exact channel/scope duplicates refused; bills/all may coexist; withdrawal changes to mail when no covering grant remains. R2-1a–f, CM15. |
| Q2 Grandfathering | **Closed under the recorded load-window policy, predicted** | Explicit electronic load-window election, no invented consent, worklist reader. R2-1k/l; P3/M controls and source probe. Open window is the policy marker, not proof that each individual write originated in a legacy system. |

The five departures therefore resolve as: **(1) insufficient temporal protection; (2) acceptable under the explicitly recorded pre-go-live policy; (3) not equivalent; (4) acceptable with the depth fence and existing role assumptions; (5) conceptually appropriate recording boundary, implemented with an insufficient timestamp.**

For departure 4, a direct call can take a lock and attempt an UPDATE; “changes nothing” should mean no protected business-field change, not no possible ordinary update/audit activity. Probe 04 checks refusal on an unsent bill and readback after a real sending. I found no new protected-field authority from retaining the invoker's EXECUTE grant.

For Q2, the exception is deliberately broader than an importer identity check. It remains bounded by the same load-window helper used elsewhere. I found no new explicit branch that admits an electronic change once that helper says closed. This is not certification of concurrent cutover configuration changes or arbitrary alteration of the load-control state. Existing grandfathered elections are not revalidated on unrelated updates, as the ruling requires.

## N4 — executed source audit; runtime conclusions predicted: manifests, ports and locks

Read-only comparisons found the carried -26/-33 invariant bodies **identical outside marked lists** to `tu.sql`. The frozen lists contain exactly:

- -34: TRIGGERS 33, CONSTRAINTS 76, TABLES 7, FUNCS 33, POLICIES 7, COLUMNS 83, INDEXES 11.
- -26: TRIGGERS 30, FUNCS 32.
- -33: INDEXES 3.

All 28 non-invariant function bodies defined by this patch have their source md5 present in the frozen manifest text. This is source consistency, not validation of PostgreSQL's rendered constraints, policies or ACLs. The explicit mail-default check is present. Probes 00 and 05 provide the outstanding catalogue/invariant checks.

The port changes preserve their earlier subjects: -26's helper obtains turn-off reads for the visit's date; its race fixtures use today's turn-off readings; -33 dates the fixture approval earlier so its genuine earlier notice still qualifies; -13 is unchanged from r1. These are fixture adaptations, not demonstrated passing ports in this review.

The new explicit lock edges agree with the stated per-operation order: notice version -> collections subject -> invoice; outcome customer -> invoice; projection invoice before aggregate reads. No new reverse invoice -> customer or invoice -> subject acquisition was found in the inspected guard paths. The new notice lock follows -26's order; -33's enrollment/customer path does not introduce a reverse edge through these new functions. This is a source audit, not a proof that arbitrary multi-statement transactions cannot deadlock. Existing 40P01 retry requirements remain. Probe 05 returns the relevant function definitions and records the unexecuted schedules; it is intentionally not advertised as a race reproducer.

The reported r1 void-seal collision is addressed by the early return. The invoice depth fence and pre-delivery checks remain in source. I found no new earlier-patch regression in the inspected lifecycle writers beyond the notice-log issue B2. Runtime invariants and ports still belong to the author's verification.

## N5 — executed design assessment: residuals R1–R15

| Residual | Assessment |
|---|---|
| R1 consent scopes | Nonblocking representation choice; Q1 settles duplicate/withdrawal behavior, not whether notices need a distinct scope. |
| R2 completion/calendar | Nonblocking for this record patch; interpretation belongs to the core. |
| R3 sequence/jurisdiction/language duties | Nonblocking deferred rule data. |
| R4 bill-message languages | Nonblocking declared scope. |
| R5 oral/dispute duties | Nonblocking declared integration work. |
| R6 recurring notice duties | Nonblocking: storing the communication is distinct from scheduling the duty. |
| R7 object retention | Nonblocking schema boundary; the object service still must implement it. |
| R8 envelope match/breach record | Nonblocking declared separate workflow. |
| R9 UTC days | Nonblocking declared coordinate choice, with the known evening edge; do not silently reinterpret as local dates. |
| R10 bill-status cleanup | Nonblocking separate work; not a license to weaken the sent-field fence. |
| R11 what the approver saw | Nonblocking disclosed approval-workflow limitation. |
| R12 customer location versus bill location | Nonblocking disclosed subject-model limitation. |
| R13 sticky latest failure | Nonblocking for recorded original outcomes; does not resolve the undated legacy failure in S1. |
| R14 load identity | Nonblocking under Q2's explicitly recorded window policy; not evidence of individual legacy provenance. |
| R15 setting transaction start | **Blocking, B1.** Later settings must not rewrite the requirement for an earlier arrival. |

Before readiness: resolve B1 and B2, run their probes on the revised freeze, and preserve regression coverage for both temporal orderings. Correct or explicitly constrain S1's historical-data behavior, and repair S2's special failure producer before relying on the mutation total as proof of named behavioral catches.

---

## Author's run of the probes (2026-12-22)

Each probe ran on its own fresh clone of `tally` with `patch-34-frozen-r2.sql` applied strictly (TEMP revoked). Outputs: `codex-r2-probes/*.out`.

| Probe | Result |
|---|---|
| 00 frozen functional | ran to the end, no ERROR |
| 01 setting time | **B1 held**: for the same arrival instant, required true before the tenant's setting UPDATE and false after (the history row's `effective_from` is the transaction start, before the arrival). |
| 02 late notice log | **B2 held**: notice, successor and log in one transaction; the log is refused 23514 [A4]; the notice's `recorded_at` equals the successor's `created_at`. |
| 03 legacy projection | **inconclusive**: stopped at its own fixture step, `cannot ALTER TABLE "invoices" because it has pending trigger events` (line 333). S1 is not executed. |
| 04 edge controls | **N2 held**: a version starting in the future is retired with end 2027-01-01. A direct projection call on a pending bill is refused [B2]; on a bill already sent it changes nothing (attempts 1). |
| 05 catalogue and invariants | ran to the end, no ERROR |
