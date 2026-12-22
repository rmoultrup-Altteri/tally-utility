# Codex review — v5.4.2-34, round 4

**Verdict: ready.** Source-only assessment, 2026-12-22. No blocking finding remains from round 3, and I found no new blocking defect in r4. Three nonblocking should-fix items follow: qualify the operational documentation, finish the promised coverage inventory, and remove the remaining duplicate test identifiers. Database conclusions are **predicted**, not executed results.

## N1 — executed: freeze, scope and evidence

Read the brief, then checked its checksum and all nine frozen checksums before reviewing the implementation. All ten match:

| File | md5 |
|---|---|
| review-brief-34-r4.md | 73bd8471dfe80002252be6c47a076c63 |
| patch-34-frozen-r4.sql | a83b618fa181f57c7eafbd05ae4aaa63 |
| battery-34-frozen-r4.sql | 631cc07b35357bd3403f9903281e7212 |
| communications-34-frozen-r4.sh | 7b165762bcdb5b0a52bc60c20fdd55fb |
| fill-manifest-34-frozen-r4.py | 912401f40190b686886ea6ad0fc23e22 |
| mutations-34-frozen-r4.py | b8140377f53164d60547fc5b6a758933 |
| battery-26-for-34-frozen-r2.sql | f250b5656cc8a92b0526320c9e50d12f |
| collections-26-for-34-frozen-r2.sh | 8689f6e9610fda9f12eeabdf5d75fc87 |
| battery-33-for-34-frozen-r2.sql | 12bef3d28d13df126023dc6795aa4996 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |

Reviewed the earlier briefs/reports and their author-run summaries, r4 plan and changes, design, inventory, relevant DECISION-LOG entries, AC-61/66/68, supplied Kyle rulings, PATCH-LESSONS and mirrored dependencies. Worked alone. Did not read `opus-r4.md` or `fable-r4.md`. No docker, psql, CI, battery, race, mutation runner, or manifest filler was run, including their self-test modes. No roles or databases were created or changed.

The brief's strict applies, 270 battery checks, 36 race checks, port passes, 108 mutation catches and 60 CI steps remain **author-reported evidence**. Counting source definitions does not reproduce those results.

The following probes are supplied for the author; none was executed:

| Probe | Evidence supplied |
|---|---|
| [00-frozen-functional.sql](codex-r4-probes/00-frozen-functional.sql) | Frozen r4 battery, preserving its checks and adding full SQLSTATE/message NOTICEs in each catch handler. Supports the named closure controls below; this is not independent coverage. |
| [01-decision-and-load-boundaries.sql](codex-r4-probes/01-decision-and-load-boundaries.sql) | Both directions of broad/meter coverage, direct successor control, decision-before-notice versus notice-before-decision, eligible-successor timestamp model, and oldest-first loaded notice/step ordering. |
| [02-backfill-shapes.sql](codex-r4-probes/02-backfill-shapes.sql) | Owner call without a session user; pending bill with a sending stamp and zero attempts; sent bill with one attempt; void bill; repeated call before and after a recorded outcome. |
| [03-catalogue-and-invariants.sql](codex-r4-probes/03-catalogue-and-invariants.sql) | Trigger ordering, relevant function definitions, privileges, policies, foreign keys and all installed zero-argument invariant functions. Source/catalogue audit, not a concurrency reproduction. |
| [04-notice-left-day.sql](codex-r4-probes/04-notice-left-day.sql) | Isolated door-hanger UTC-day negative case with a valid same-day positive control. |

Run each as the owner on its own fresh clone with frozen r4 applied strictly and clone TEMP revoked from PUBLIC/tally_app/tally_core. Every file ends in `ROLLBACK`; every catch handler prints SQLSTATE and the complete message using `RAISE NOTICE`. Setup failures are fatal, not findings. The owner-only temporal/legacy fixture edits are identified and their guards restored before observations. There is no COPY probe and no reliance on `LAST_ERROR_SQLSTATE`. Probe 01's timestamp model is explicitly **not** an executed or executable two-session race.

## B — blocking

None found. In particular, the old-end extension and the omitted covering-decision retry from Codex r3 B1/B2 are closed in source, with the controls in probes 00/01 outstanding for author execution.

## S1 — predicted behavior; executed documentation review: qualify R16 and AC-66's second reason

**Sources:** patch 157–168 and 1030–1064; `APPLICATION-CONTRACTS.md` 480–483; prior Fable r3 S1. **Probe:** 01, C1–C9.

The accepted operational decision is sound: keep decisions short, one subject at a time; send unresolved historical mailings to the decision-run operator; do not falsify the mailing instant. No schema change or second decision clock is required to accept that residual. Two categorical claims nevertheless exceed what the code establishes:

1. **“Refused under both decisions” needs a noneligible-successor qualification.** The original decision is refused by A4 when the successor stamp precedes the mailing. If the successor is eligible, covers the mailing day and passes the other checks, the same mailing can be accepted citing that successor. Fable r3 already reported that result. A blocked successor is refused by A3; a covering block can cause A10. Those cases explain the unrecordable true fact, but they are not every successor. Probe C7/C8 models the relevant visible timestamps: old decision refused, eligible successor accepted. Acceptance does not establish that the successor was visible when the letter actually left, nor justify changing which decision the historical letter used.
2. **“Never write a disconnection notice and a decision covering it in one transaction: the decision is always refused” conflates insertion orders and timestamps.** A decision inserted first, then its notice at `now()`, is not refused by the retry: no notice existed when the decision's BEFORE trigger ran. Conversely, a notice with `sent_at >= transaction start` followed by a covering decision meets the retry on every identical attempt. A genuinely earlier mailing with `sent_at < transaction start` does not meet that predicate. Probe C1/C2 and C9 distinguish these cases; C10–C12 cover historical loading.

Keep the conservative core composition rule if desired, but identify it as a caller rule rather than universal database behavior. Suggested substance: “A notice mailed during an open superseding/covering transaction may become unrecordable under its original decision; a blocking successor may make it unrecordable under either. An eligible successor can pass the stored-time checks without having been visible at mailing. The operator resolves the historical attribution. Do not compose a notice at this transaction's instant followed by a covering decision: retrying the same composition cannot succeed.”

Also update the stale `COMMENT ON FUNCTION enforce_decision_after_notices` at patch 1057–1058: it still describes only direct successors and says “always checked against the decision live at its mailing.” The body covers more decisions, and R16 expressly limits what transaction-start stamps prove. The projection comment at 887–888 likewise still says a pre-34 value absent from the record is kept, although r3 made the aggregates exact (void bills excepted).

These are documentation corrections, not a newly opened admission path or a request to revisit Ryan's settled operational choice.

## S2 — executed source review: item 7's coverage inventory is only partly closed

**Sources:** plan item 7/As built; patch 1252–1314; battery N2 cases; mutation definitions M50–M52, M86, M108–M110. **Probes:** 00, 03, 04.

The additions are useful: B3v/M121 independently exercises INSERT failure reason; R4-7a/M122 exercises N1b kind; M119/M120 cover the two legacy-outcome refusal terms. The three documented equivalence accounts are sound within enforced states (N3 below).

However, the promised **N2 conjunct inventory with equivalence accounts** is still absent. In particular:

| N2 predicate | Existing evidence | Remaining accounting |
|---|---|---|
| Door-hanger kind | N2c2 isolates a letter at the correct premises | No independent kind mutation in the frozen list |
| Door-hanger location | R3-4c / M110 | Present |
| Not a copy | N2c3 / M52 | Present |
| Door-hanger UTC day | Predicate exists | No isolated frozen battery case or mutation found; probe 04 supplies a negative and positive control |
| Door-hanger tenant | Predicate exists | No independent mutation or written equivalence account |
| Final-read meter/location | N2f; R3-4b / M86 for NULL-meter logic | M86 is specifically the NULL expression regression, not independent coverage of every meter/location term |
| Final-read tenant | Predicate exists | No independent mutation or written equivalence account |
| Final-read purpose, day, active status | N2f4/M50, N2f3/M51, R3-8a/M108 | Present |
| One visit per hanger | R3-8b/M109 | Present |

Do not infer that the tenant tests are independently necessary merely because they appear in the trigger: other subject checks can make them redundant. The missing deliverable is the explicit dependency account or an isolated test/mutation, not an instruction to fabricate distinguishable cases where none exist.

For **“the load-window conjunct when a communication is cited”**, the actual N1b control flow matters: `tenant_load_window_open` is called only inside `IF NEW.communication_id IS NULL`. A cited communication proceeds to matching/day validation regardless of that helper. M102/M103 cover widening/removing the uncited exemption; M116 covers the separate loaded-communication live-check distinction. There is no further cited-row load-window conjunct to remove in N1b as written. Record that branch explanation explicitly instead of leaving the plan line apparently outstanding.

These omissions limit the coverage claim, but do not demonstrate a broken N2 guard. The readiness verdict does not certify that every conjunct has been mutation-tested.

## S3 — executed source review: T2e/T2f identifiers remain duplicated

**Sources:** battery 372–373 and 623–626; mutation M31 at 136; `classify()` in the mutation runner. **Probe:** 00 preserves the current labels.

The r4 rename removes the reported B3 collisions. Two other duplicate identifiers remain:

- `T2e a supervisor approves` and `T2e an end date before the day of a sending ... is refused`.
- `T2f the database stamps the approval ...` and `T2f ... an end date on or after that day is admitted`.

M31 names `T2e`. The classifier matches the identifier followed by whitespace or a colon, so either T2e failure can identify its catch. M31's actual edit removes the sending-floor check, and the later T2e is the plausible intended first failure; I am **not** claiming the author's M31 result was false. The identifiers nevertheless fail to name a unique check, just as the earlier B3c collision did.

Rename the later pair (or the approval pair), update M31 and check identifier uniqueness as a source check. My static count found **270 literal checks**, with duplicate identifiers exactly `T2e` and `T2f`. No runner was invoked to obtain that count.

The plan also asked to narrow R3-5b's label, but the frozen file still says “retirement never moves the end later” (battery 898). Its input remains today+60 → today+61, which exercises the future-day ceiling as well as extension. R4-1b/c now cover the previously missing past-end cases, so the behavioral gap is closed; the promised label edit is not.

## N2 — predicted: closure of the r4 plan, items 1–9

“Closed” means the source addresses the reported defect under the stated contracts; the linked probes are unexecuted.

| Item | State | Evidence and limits |
|---|---|---|
| 1 Retirement | **Closed** | Explicit `NEW.effective_end > OLD.effective_end` refusal and in-effect start floor, patch 402–424. R4-1b/c/d, M111/M112; unchanged T2b, T2e and exclusion remain. Probe 00. |
| 2 Retry coverage | **Closed** | Direct predecessor OR same tenant/act/customer/bill/location with equal meter or either meter NULL. R4-2a, M113/M114, CM20 source; both coverage directions in probe 01. |
| 3 Future setting loads | **Closed** | Open-window key rows beyond `clock_timestamp()` refused, patch 1230–1235. R4-3a/b, M115; probe 00. |
| 4 Loaded notice step | **Closed** | Live check skipped only for an existing non-load notice; R4-4a/M116. Positive oldest-first loading and later-superseded refusal in probe 01. |
| 5 Backfill | **Closed** | Both refusal queries and insertion skip represented bills; projection remains enabled, patch 1785–1836. R4-5a–e, M117–M120; pending/sent/void owner controls in probe 02. |
| 6 Open-decision window | **Closed as an accepted residual; wording needs S1** | AC-66 supplies the existing short, one-subject transaction contract; operator escalation is stated. No new stamp introduced. Probe 01 is a timestamp model only; prior authors' races remain their evidence. |
| 7 Checks/mutations | **Partly closed** | INSERT failure reason, kind and backfill cases added; three equivalence accounts accepted. N2 inventory still incomplete; S2. |
| 8 Header/brief | **Partly closed** | True-instant language, app-role correction, wider coverage, R15 extension, R16/R17 and idempotent backfill documented. S1 qualifies overstatements; S3 identifies further label collisions. |
| 9 Residuals | **Closed as scope assessment** | None of R1–R17 requires a blocking schema change; individual assessments below. R16 wording is S1. |

**Retirement details.** NULL old end contributes an unknown comparison, not a refusal by itself; the explicit new-NULL, start and today tests still apply. A future-start version can retain the intended start−1 empty bracket. An already effective version cannot use that empty bracket, extend a previous end, change its start/approval, or move back to draft. Ordinary same-status edits still cannot change a previously set end. T2e protects every recorded sending's day. R3-5c/e and R4-1e retain the valid shortening/empty-bracket/already-ended retirement controls. This is not a claim that every unused day of an open bracket is immutable: retirement deliberately may shorten the bracket, as settled in the plan. It does close the two round-3 rewrites at issue without restoring the future-end retirement dead end. Probe 00.

**Coverage and retry details.** A4 is covered by the direct-predecessor branch. For A10, `collections_cover_blocks` considers the same tenant, act, customer, bill and location, then the broad subject or the relevant meter(s). The r4 predicate includes that set; dropping the deployment restriction only makes it conservative. It also need not require the new outcome to be blocked: a decision changing which row is latest can affect the historical answer. A retry in a fresh transaction moves the decision's stamp past an already committed notice. Repeating the same notice-first composition is different and cannot resolve equality; see S1. Historical loaded notices normally have earlier sent instants, and probe C10–C12 exercises that case. No mirrored function inserting collections decisions was found in `tu.sql`; the direct writer is `tally_app`, not `tally_core` (catalogue probe 03).

**Loaded steps.** Loading the decision, its notice and its step before the successor allows the live check to evaluate the then-current decision. Loading every decision chain first and only then its old steps is not that ordering. Probe C11/C13 distinguishes them. AC-68's heading and the review's oldest-first premise support the chosen order, but AC-68's existing bullets mostly discuss programs and ledger loads; an explicit communication/step-before-successor example would help importers. The r4 change does not make ordinary non-load late logs live again.

**Setting dates.** The new open-window branch checks the clock, so it admits past loads and refuses a scheduled future row. After closure the existing nested writer stamps the clock; UPDATEs to history remain append-only. No new normal future-row route was found. This does not change the shared load helper's transaction-start/day semantics or turn NULL go-live into a closed window. Those are existing load-contract limitations, not claims that this one trigger proves wall-clock cutover for arbitrarily long transactions. Probe 00 and catalogue probe 03.

**Backfill.** The owner calls an invoker function; no recorder is required for its approximate load rows because only `a_enforce_communication` is disabled. The AFTER projection still runs. A pending bill already carrying `sent_at` becomes sent and gets count 1; a sent one-attempt bill stays at 1; a void bill returns before any projection UPDATE and keeps its sealed scalars even when the migration adds one communication. The latter is the deliberate void exception, not universal equality between record and voided invoice. Probe 02 directly measures these shapes, repeat calls and skipping an already represented bill with a delivery outcome. No legitimate pending/stamped bill with an open delivery block was established: -05 refuses the stamp while blocked and refuses opening a delivery block after a stamp. Its transition gate remains in force; it need not be disabled for migration. Definitions are included in probe 03. Legacy malformed/unrepresentable histories still require the named migration/refusal handling; the helper is not a repair service for arbitrary owner-created inconsistency.

## N3 — predicted: the three equivalence accounts hold

**Probe evidence:** 00 for the existing matching/kind controls; 03 for installed foreign keys and function bodies.

1. N1b demands the same invoice. Both `communications(invoice_id,tenant_id,customer_id)` and `dunning_events(invoice_id,tenant_id,customer_id)` reference the invoice's composite key. A persisted step's nonnull invoice thus determines both subject values on both rows. Removing just the explicit tenant or customer comparison changes the earliest diagnostic, potentially, but does not create a valid different-subject step. This reasoning is about enforced rows, not an owner fixture with disabled constraints.
2. `enforce_communication` refuses a nonnull decision for any kind other than `disconnection_notice`, including loads: the `ELSIF` is not behind `NOT NEW.is_load`. Other kinds therefore cannot join a decision in the retry query. Removing its kind filter alone does not change the admitted population. Backfill inserts `bill` rows without a decision and does not invalidate this account.

There is no need to invent three mutations whose behavioral changes are impossible under those dependencies. Keep the constraints and the owning guards independently covered and pinned. These accounts do not prove unrelated N2 conjuncts redundant.

## N4 — executed source audit; runtime conclusions predicted: tests, locks and compatibility

**New mutation targets.** All twelve M111–M122 additions have plausible source-level target relationships. M117 targets R4-5c, not the second-call check: removing the insert skip first duplicates already represented fixture bills when the helper is called there. M114 removes `NEW.meter_id IS NULL`; R4-2a is the meter-notice → broad-decision case that reaches it. Its prose label is less clear than the edit, but the target is not reversed. The opposite broad-notice → meter-decision case is supplied in probe 01, C4/C5. R4-1b also overlaps VG2 if the old-end guard is removed; it matches the specific T2f error, so a later exclusion error correctly fails the check. R4-1c separately tests extension into the unoccupied gap.

R3-5b's label remains broader than its individual input (S3). R4-4a sets up a loaded notice and checks the step after supersession; it does not by itself prove valid oldest-first loading (probe C11 does). R4-5c/d test an already-sent zero-attempt bill, not the pending or void variants (probe 02 does). No reported full mutation catch count was reproduced. The remaining identifier ambiguity is S3, not evidence that the reported 108 catches were all invalid.

**CM20 source.** Uses the existing staggered helper and a committed-notice barrier; setup/B failure or barrier failure is BROKEN; a successful older decision is the named damage. The expected retry branch and unknown-error branch remain distinct. It extends temporal coverage to the covering subject; it is not a new proof of every arbitrary transaction composition. CM17–CM20 and the other races were not run. Probe 03 exposes the relevant definitions for the author's installed-schema check.

**Lock order.** The new retry runs after -26's subject-lock guard and only reads communications/decisions; widening the read does not add a version, customer or invoice row lock. The lock excludes meter from its key, so broad and narrow subjects share the same mutex. No new reverse lock edge was found in r4. The setting change still takes the tenant row before writing history; the dependent visit takes its collections locks before the tenant SHARE lock. The migration projection adds invoice locks under the owner/table-DDL operation, not a new application writer taking subject locks after invoice locks. This is a source audit, not deadlock-freedom certification. Multi-writer transactions retain the 40P01 whole-transaction retry contract. Probe 03.

**Manifests, executed static checks.** Both Python files parse as Python; neither was imported or executed. The mutation list contains 108 definitions. All 30 non-invariant function bodies defined by the patch have their computed body md5 present in the frozen text. The carried -26 and -33 invariant bodies are identical to `tu.sql` outside their marked lists. The -34 list sizes are TRIGGERS 34, CONSTRAINTS 76, TABLES 7, FUNCS 35, POLICIES 7, COLUMNS 83, INDEXES 11; -26 has TRIGGERS 31/FUNCS 32, -33 INDEXES 3. These checks do not validate PostgreSQL's actual catalogue rendering; probes 00/03 do that when run.

**Earlier patches/ports.** The frozen -13/-26/-33 ports are unchanged in r4. Their adaptations still preserve their original subjects: an issued pending bill for -13; dated turn-off readings and explicit notice-setting fixtures for -26; actual lapse communication and earlier wording approval for -33. The new -26 dunning live flag is the substantive changed integration point, and probes 00/01 cover its ordinary versus loaded paths. -05's delivery gate, the void seal, image/retention guards and -33's fill/validation ordering remain in source. Probe 03 calls all available invariants, not only the three refilled ones. I do not claim executed port compatibility or a full runtime role/isolation matrix from source inspection.

## N5 — executed scope assessment; database implications predicted: residuals R1–R17

| Residual | Assessment |
|---|---|
| R1 Consent scope | Nonblocking; schema represents both possible scope policies. |
| R2 Completion/calendar | Nonblocking core interpretation over stored sendings/outcomes. |
| R3 Notice sequences/jurisdiction/language duty | Nonblocking deferred rule data. |
| R4 Bill-message language variants | Nonblocking declared scope. |
| R5 Oral results/dispute duties | Nonblocking declared integration work. |
| R6 Annual/new-customer duties | Nonblocking; record storage is distinct from duty scheduling. |
| R7 Object retention | Nonblocking schema boundary; object service must still retain the content. |
| R8 Envelope matching/breach workflow | Nonblocking separate workflow. |
| R9 UTC days | Nonblocking stated coordinate choice, including the evening-arrival edge; probe 04 isolates the day rule. |
| R10 Unsent overdue bill/status cleanup | Nonblocking separate work; does not remove the sent-field fence. |
| R11 Approval does not bind viewed hashes | Nonblocking disclosed approval-workflow limitation. |
| R12 Customer location versus bill location | Nonblocking disclosed subject-model limitation. |
| R13 Latest failure remains after later delivery | Nonblocking stated projection semantics; consumers must read confirmation too. Probe 00. |
| R14 Load identity/electronic grandfathering | Nonblocking under the recorded Kyle/Ryan window policy. Probe 00. |
| R15 Load exemptions/open NULL-go-live window | Nonblocking shared load contract; explicit extension accurately mentions hand-written setting history. Future setting dates now refused. Probes 00/03. |
| R16 Open-decision interval | Nonblocking under accepted AC-66 short transactions and operator resolution. “Both decisions” and “always” need S1's qualifications; probe 01 models the boundary, not commit visibility. |
| R17 Two setting changes in one transaction | Nonblocking disclosed policy/history consequence. Clock-stamped intervals are not a promise that intermediate values were visible to other transactions. Probe 03 exposes writer/reader definitions. |

Readiness here is a source-review verdict. The author still needs to run the supplied probes and investigate any unexpected SQLSTATE, setup failure or readback rather than treating the predictions as passes.

---

## Author's run of the probes (2026-12-22)

Each probe ran on its own fresh clone of `tally` with `patch-34-frozen-r4.sql` applied strictly (TEMP revoked). Outputs: `codex-r4-probes/*.out`. All five ran to the end with no ERROR (00 frozen functional, 01 decision and load boundaries, 02 backfill shapes, 03 catalogue and invariants, 04 notice-left day). In 01 the retry refused 40001 each covering shape, a notice cited under its superseded decision was refused [A4], and a step citing a loaded notice under a superseded decision was refused [A4].
