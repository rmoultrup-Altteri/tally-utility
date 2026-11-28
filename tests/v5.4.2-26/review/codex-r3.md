# Codex — v5.4.2-26, review round 3

**Verdict: not yet.** Source review only. Two predicted money-integrity failures remain in the new late-fee guards. The race classifier fix is incomplete.

## N0 — executed: freeze and review boundary

Before reviewing source, I checked the brief against `review-brief-26-r3.md5` and all eight frozen files. All matched:

| File | MD5 |
|---|---|
| review-brief-26-r3.md | d6d9b90db1da7194c5de15825ae37f7d |
| patch-26-frozen-r3.sql | 1e9d4275dd4f2af62f38de8966d1f5cb |
| battery-26-frozen-r3.sql | 4321888386d2c27a0e72923ee8c89094 |
| collections-26-frozen-r3.sh | 4b12930fad4fc21ed48081bfa83e3a39 |
| mutations-26-frozen-r3.py | 8cbfe2321b15d6de16521b95a66f8716 |
| migration-26-frozen-r3.py | 607a7f540c80a24dc6cb76f4a6871152 |
| fill-manifest-26-frozen-r3.py | c7178c0a1655a1f4c4bdbf62bc8ae9cc |
| battery-21-for-26-frozen-r3.sql | 0b1fc800443eecee12e184eac9eab5d4 |
| battery-22-for-26-frozen-r3.sql | 61b094fb85196e66d008582afad13e34 |

I read the r3 plan first after checksum verification, then the earlier brief, my round-2 review, frozen source and relevant mirrored dependencies, design, inventory, DECISION-LOG and GBM rulings. I did not read `opus-r3.md` or `fable-r3.md`. No Docker, psql, CI, race, mutation or manifest runner was invoked. The only behavioral execution was an isolated, literal-string classifier check, described in S1. I wrote only this report and my probes.

All database outcomes below are **predicted**, not independently reproduced. The author's suite counts remain author-reported. These probes supply the database evidence to request; a fixture/setup failure is not a confirmation:

| Probe | Purpose |
|---|---|
| [01-frozen-regressions.sql](codex-r3-probes/01-frozen-regressions.sql) | Frozen r3 battery with SQLSTATE/message notices added to caught-error handlers. Covers the stated r3 fixes and earlier invariants. |
| [02-partial-ledger-reversal.sql](codex-r3-probes/02-partial-ledger-reversal.sql) | B1: $5 posting, $1 partial reversal, second $5 posting; also full reversal/repost/restoration and the nominal late_fee reversal branch. |
| [03a-rr-reader.sql](codex-r3-probes/03a-rr-reader.sql), [03b-rr-writer.sql](codex-r3-probes/03b-rr-writer.sql) | B2: old REPEATABLE READ snapshot versus committed fee posting and line on another bill. Run A interactively, B at A's prompt, then resume A. |
| [04-boundaries-and-writers.sql](codex-r3-probes/04-boundaries-and-writers.sql) | Chosen pre-block arrival, removal-day boundary, location filtering, effective writer inventory, earlier invariants, and a clearly labeled lock-order schedule. |
| [05-battery-21.sql](codex-r3-probes/05-battery-21.sql), [06-battery-22.sql](codex-r3-probes/06-battery-22.sql) | Frozen integrated earlier batteries with caught-error notices. Includes the void-role paths. |

Run each standalone probe as owner on a fresh clone with frozen r3 applied and TEMP revoked as the brief requires. **03a/03b share one fresh disposable clone and deliberately commit setup/B's competing writes so A can retain an older snapshot. A's attack rolls back; committed fixtures remain until the author drops that clone.** Every SQL file ends in ROLLBACK. The other probes are single rolled-back transactions. No COPY probe or COPY result is claimed. Probe 04's three-second historical-arrival fixture should run more than three seconds after UTC midnight.

## B1 — predicted: a partial ledger reversal unlocks another full fee posting

**Evidence:** frozen patch `enforce_late_fee_ledger`, approximately lines 1144–1155. Its duplicate test excludes a posting whenever *any* row names it through `reverses_ledger_entry_id`. It does not measure whether the original fee remains partly outstanding or has been restored by an undo of the reversal. The mirrored `enforce_ledger_reversal` at `sql/tu.sql:43009` permits bounded partial reversals and reversal trees.

**Probe 02:** the frozen battery leaves CA3's $5 posting LP3. As tally_app, insert an `adjustment` of -$1 naming LP3, then post CA3 for $5 again. Prediction: both insertions pass; LP3 still contributes $4 and the new root contributes $5, for **$9 from one $5 charge and one decision**. The probe prints the remaining amount, the second insertion's outcome and the combined amount. This is an ordinary sequential path, not dependent on an isolation race, changing a label on the fee, or superuser attack privileges.

Probe 02 also supplies a full reversal, repost and restoration case (predicted total $10 for one $5 charge). A fully reversed posting subsequently restored through its reversal tree is the related case: mere existence of a child remains true even when its financial effect no longer cancels the original posting. Item 4's “one undone by a reversal no longer counts” must distinguish partial, complete and subsequently undone reversals.

**Required:** define and enforce how much of a gated charge may stand across its posting roots and their reversal trees. Coordinate new postings with changes to those trees, including restoration after a repost. Merely changing `NOT EXISTS(child)` to a one-time net-zero test would leave the later-restoration path to address. Add partial/full/reversal-of-reversal cases and their races before calling this once-only ledger posting.

## B2 — predicted: the new charge mutexes do not refresh a REPEATABLE READ snapshot

**Evidence:** frozen patch `enforce_late_fee_line` (1075–1113) and `enforce_late_fee_ledger` (1127–1166). Both use the charge advisory lock and then query for an existing line/posting. Neither pins READ COMMITTED or changes a common row version. These paths do not call `collections_subject_lock`: the charge already exists. The mirrored ledger's READ COMMITTED predicate at `sql/tu.sql:43057` covers reversals and specified payment/credit operations, **not a root late_fee referencing an adhoc charge**. The accounting-close head's SHARE lock is not a row-version refresh.

**Probe 03a/03b:** create the normal frozen battery fixtures and commit them. A starts REPEATABLE READ and establishes its snapshot while CC1 has neither line nor posting. B inserts a $5 ledger root for CC1 and a $5 late_fee line on draft bill 0a, then commits. A attempts a second root and a line on a different draft bill, 04. Prediction: A accepts both because its snapshot cannot see B's rows, although B has already released the charge mutex. A prints its accepted rows and rolls them back; B independently prints its committed rows. The two different bills avoid confusing this with a shared invoice-row conflict.

An overlap with A waiting on B's advisory lock has the same stale-snapshot problem; the simpler scheduled interleaving already disproves the universal once-only claim. No unique index in these sources supplies a late-fee charge uniqueness backstop.

**Required:** enforce an isolation/serialization protocol for both new guards, with stale-snapshot tests for line and ledger writes separately. Also re-read the charge under the chosen protocol: both guards currently fetch `c` **before** taking the advisory lock, and ordinary charge status/amount writers do not participate in that advisory mutex. The header's READ COMMITTED rule covers subject locks, not these new charge locks. Do not assume the existing charge-creation check covers later billing/posting.

## S1 — executed on literal inputs: race verdict production still manufactures catches

**Evidence:** frozen race script lines 286–305 (CR7/CR7b), 338–362 (`late_sync`), and `expect()` at 259–261; frozen mutation `classify()` at 509–521.

The common `verdict()` is substantially improved: it separates unexpected session-B errors from wrong success and class-23 guard refusal, and handles failed A or an unobserved wait as BROKEN. But CR7/CR7b still discard psql's exit status and call any output without uppercase `ERROR` successful admission. They discard that original output when printing FAIL. The classifier cannot recover an error that the race has hidden.

I evaluated only the isolated `classify` function and CR7's literal branch predicates, without importing or invoking the runner:

| Input substituted for OUT | Race emits | Classifier |
|---|---|---|
| `FATAL:  terminating connection due to administrator command` | `FAIL CR7: damage: the decision was admitted` | caught |
| `psql: error: connection to server failed: Connection refused` | same FAIL | caught |
| `ERROR:  57014: canceling statement due to statement timeout` | BROKEN | not caught |

`late_sync` has the analogous “no ERROR means success” branches: even its successor setup and final insertion can produce false PASS on a failed connection. `expect()` receives command-substitution text without its exit status, so an unavailable readback can become a value-mismatch FAIL; preceding stderr sometimes rescues the classifier, but that is not a contract. The ten self-tests start with already-labeled BROKEN messages for infrastructure cases; they do not test these actual producers.

**Required:** capture exit status on every psql call, including setup and readbacks; require successful execution before evaluating a value or admission. Preserve unexpected diagnostics under BROKEN. Self-test the producer-to-classifier pipeline with FATAL, lowercase psql connection errors, empty failed readbacks and successful zero-row writes, not only the classifier on ideal labels. This does not allege that the author's reported 177 catches actually encountered an infrastructure failure.

## S2 — predicted: the advertised late_fee reversal branch cannot complete

**Evidence:** the new BEFORE trigger returns NEW for a `late_fee` row reversing another late_fee. The mirrored `account_ledger_reversal_types_only_check` allows reversal links only for `void_reversal`, `nsf`, `write_off_recovery`, `adjustment` and `write_off` (`sql/tu.sql:47086` records the definition). `late_fee` is not in that list.

Probe 02 attempts the nominal positive case and prints its actual refusal. Prediction: the base CHECK refuses it even though A13 approves the parent type. S4f/M172 only test reversing a *non*-late-fee parent: removing A13's parent-type branch changes which guard rejects it, and the named test fails, but no forbidden reversal becomes insertable. Thus M172 is a guard-identity mutation, not evidence that the branch supplies indispensable end-to-end protection.

Keep the established reversal vocabulary unless a deliberate compatible change is needed. Remove or correct the unreachable success branch and the “late_fee … or undoes such a posting” contract, and test legitimate adjustments/void reversals and their effect on the new once-only rule. Do not casually loosen the mirrored ledger CHECK to make this branch reachable.

## N1 — predicted: disposition of all r3 plan items

“Fixed” means the source addresses the named finding; execution confirmation is delegated to the listed probes.

| Item | Disposition | Evidence / remaining limit |
|---|---|---|
| 1 — late-synced execution | Fixed within R8's stated contract | A4 filters successors by created_at <= arrival; A10 applies the same cutoff before selecting latest record_seq. Probe 01 S1a/b; probe 04 chosen-arrival case. |
| 2 — transferred premises | Fixed for the named execution/transfer ordering | Location customer read FOR SHARE after order SHARE, compared to order customer. Probe 01 S2; frozen CR11/11b source covers both directions. Not a proof of universal deadlock freedom. |
| 3 — amount, standing charge, once on nonvoid bill | Partly fixed | S3a–d cover sequential amount/duplicate/void cases; missing isolation fence leaves B2. Probe 01 and 03. |
| 4 — bare ledger fee | Partly fixed | Bare and wrong-amount root postings are guarded; partial reversals and RR escape the once-only claim (B1/B2), and nominal undo branch conflicts with base CHECK (S2). Probes 01–03. |
| 5 — order decisions at execution | Fixed for stated as-of semantics | Order subject acquired before execute subject; covering order blocks checked at arrival through F2h. Probe 01 S5; probe 04 supplies the lock-order limitation. |
| 6 — removed meter block | Fixed for date-grained deployment model | A10 joins meter AND location with [install, removal). Removal date is excluded; location-wide blocks bypass the deployment filter. Probe 01 S6, probe 04 boundary/location checks. |
| 7 — closed bills | Fixed as settled | Reminder leaves resolved/written_off unchanged; from payment_plan it resumes at reminder. Gated escalations can reopen closed stages; ordinary ladder transitions remain forward-only. Probe 01 E2/R6/S7. |
| 8 — order recorded time | Fixed | Non-superuser disconnect INSERT stamps now(); update tuple freezes created_at along with identity. No non-superuser SECURITY DEFINER order-writing path was found in the mirrored source. Probe 01 S8a–d isolates each bound. |
| 9 — classifier | Partly fixed | Common verdict and isolated classifier improved, but actual producers still have S1's counterexamples. |
| 10 — wider invariant | Fixed for the reported drift, with wording limit | Policies/column ACLs are exact sets; required NOT NULLs, volatility, strictness, dunning grants/triggers are checked. Probe 01 S10 catches the round-2 probe-03 cases. NOT NULL checking is one-way preservation, not an exact set despite the final COMMENT's wording. |
| 11 — comments | Mostly fixed | Approver, penalty meaning, trigger columns, build dependencies corrected. Header still says **286** battery checks, brief says **288**. Fix that stale count. |

My own r2 **S1 → fixed (item 8); S2 → partly fixed (S1 above); S3 → fixed for its concrete drift cases (item 10)**. Earlier r1 dispositions in my r2 review remain unchanged; the new B items concern r3's fee guards.

### Plan notes and residuals — predicted database behavior, source judgment

**Arrival / R8.** Yes, a caller can select an arrival before a since-recorded block, bounded by the immutable order and execute decision, the execute day's window and now(). Probe 04 explicitly demonstrates the intended acceptance. The database cannot distinguish an honest delayed sync from a fabricated arrival inside that interval. This is the stated caller-fact contract, not independent evidence of when the crew acted. Same-transaction successors still supersede because equality counts (`<=`, S1b). Only executions should pass p_at under this design; other acts are database-recorded acts, and logs have their separately stated exemption. I do not make R8 itself blocking, but the external field integration must not market this as proof of physical authorization time. Cancellations and ownership still use current state, so r3 is not a general historical replay mechanism for every later change.

**Locks.** Execution's new local order is order-subject → execute-subject → order row → location row. A single decision takes one subject; an order status update takes its row; the reviewed location update triggers do not themselves acquire an order row. That addresses the named isolated races. It is **not deadlock-free against every writer**: a transaction can update location first and then cancel its order while a visit holds the order and waits for that location. Probe 04 records that precise two-session schedule as a schedule, not an executed test. Likewise transactions acquiring multiple subjects in opposite statement order can deadlock. The existing retry-40P01 requirement remains necessary; document transfer-plus-cancellation workflows to follow the common order. A safe deadlock abort is not itself evidence that a protected execution committed.

**Deployment.** Half-open date intervals give a coherent removal-day answer and distinguish the same meter's different locations. A meter-specific old-location decision does not automatically follow the meter. Location-wide blocks always count. The schema has date, not intra-day, deployment coordinates; no claim is made that it distinguishes two swaps within one date or serializes every concurrent deployment correction. Those are limits of the existing deployment contract, not a new finding that this query confuses locations.

**Stages / R6.** The settled rule accommodates both reviewers' examples: Fable's reminder after a payment plan resumes collections; Opus's ungated reminder on a resolved/written-off bill does not directly reopen it. Neither case is now wrong. The off-ladder transitions are explicit exceptions to the ladder. A caller can still record payment_plan_created between a closed stage and a reminder; R6 expressly leaves the underlying ungated facts to the core. The header's “two ungated steps” example is imprecise: from an already resolved bill the detour is payment_plan_created then reminder_sent, not resolved then reminder alone. Probe 01 covers the stage function and normal event transitions.

**Draft bills / R7.** Accept the narrowed void-only rule as a stated scope choice: the cited battery-19 fixture records an ungated draft reminder, while gated decisions already require issuance. Preserving that test alone would not justify a business rule, but here it agrees with the stated split between ungated bookkeeping and gated collection. Probe 01 S12 covers void rejection. Do not claim all dunning requires an issued bill.

**Other notes.** Retaining the no-op invoice UPDATE is appropriate for the stated stale-snapshot purpose. The notice waiting-period contract (later of notice date and recorded day), parent-first enrollment history loads, and active same-utility tenant_admin approval loads remain integration prerequisites. Probe 01 covers the database portions, not the external workflow. R1's UTC-day/local-weather distinction and R7's core evaluation, enrollment termination and missing credit-reporting gate remain explicitly scoped release dependencies. None of R1/R6/R7/R8 alone adds a new blocker in this review.

## N2 — predicted: mirrored writers, void/rebill and credit corrections

Source grants identify **tally_app and the owner/superusers** as invoice_line_items writers; **tally_app, tally_void and the owner/superusers** as account_ledger insert writers. tally_core is a reader; tally_seal, tally_close and tally_dispute do not become writers of those tables merely because they own other sealed functions. Probe 04 prints effective table and column privileges for **all installed roles**, plus source-writing function owners, to verify that inventory against the clone.

The ledger trigger tests its own row's transaction_type before querying another table. Therefore tally_void's `void_reversal` takes the early return rather than acquiring a new need to read decisions or other inaccessible tables. Probes 05/06 retain earlier money/void regression paths; their success is predicted, not reported as measured.

The line duplicate predicate deliberately ignores bills whose status is void, allowing a replacement line once the charge is again in a permitted state. It does not ignore a nonvoid original merely because a credit memo exists. A negative line labeled late_fee/penalty also differs from the positive charge amount and is rejected by the new amount predicate; a correction workflow must use its supported representation. These source predicates do not establish complete end-to-end fee void/rebill or credit-memo correctness. The S section lacks those positive workflows. Ledger correction already has the concrete partial-reversal failure B1; concurrent bills have B2.

The battery-21/-22 dependency on -26 is acceptable for an **integrated post-patch** suite. The -22 fixture adds a bill, decision and charge for its existing $5 January ledger fee without adding another ledger amount; it preserves the close/aging arithmetic. The frozen files are no longer standalone tests of a schema stopped at -21/-22. Their generic `<db-with-patch>` invocation headers should name the new prerequisite.

## N3 — executed source assessment; database expectations predicted in probes: tests and acceptance limits

- **S1a/M156/M157:** owner fixture places a successor one second ahead of now(), which distinguishes the two cutoff predicates but is not ordinary elapsed-time sync. CR10/10b supply committed elapsed-time examples in source; their exit-status handling needs S1. S1b independently checks equal timestamps.
- **S2/S5/S8:** relevant sequential transfer and order-block cases; S8c/d now separate the two lower bounds, correcting R9a/M147's earlier weakness. M158–M163 target those checks individually.
- **S6/M164:** removed-versus-current meter case is useful; probe 04 adds the exact removal-date boundary. It does not certify every concurrent deployment edit.
- **S3/S4, M165–M172:** amount/duplicate/void/parent-type checks are precise on the supplied sequential cases. They do not test partial reversal, resurrection, stale snapshots, or a concurrent charge-status change. M172's apparent catch has the narrower meaning described in S2.
- **S7/M173 and S12/M174:** reflect the settled stage/void rules. The “plan broke” wording in S7c is stronger than its SQL: it writes a payment plan and reminder, not payment_plan_broken. Existing E2 tests cover that event separately; the stage rule intentionally does not require a broken-plan record.
- **S10/M175–M178:** detect policy addition, loss of NOT NULL, column grants and volatility changes. Strictness is in the manifest comparison but has no new dedicated S10 negative case. Preserving existing NOT NULLs is implemented; rejecting additional NOT NULLs is not.
- **CR8e:** source adds the missing SERIALIZABLE cancellation case. **CR9/M179:** broad-block/meter-eligible ordering is added. **CR10/10b:** delayed eligible and blocked successors are covered as elapsed-time cases, subject to the false-PASS issue. **CR11/11b/M180:** transfer ordering both ways; mutation covers removing the read lock on the transfer-first leg. These are not races for the new fee mutexes, nor universal deadlock proofs. Common verdict's wrong-admission proof is command success rather than a stored-row readback; `INSERT ... SELECT` with zero source rows merits an explicit affected-row/readback assertion.
- The classifier's named-first-failure rule is sensible. Moving invariant calls after behavioral checks avoids counting a body hash as the behavioral catch. It does not hide a failure when the invariant is reached. Some invariant calls occur in S10 before R11; documentation should say “after the behavioral checks,” not imply only R11 checks them. Aborting on an earlier failure means later checks were not run; no suite count may be inferred in that case.
- Manifest generation uses one-match assertions for every list and skips the apply-time invariant only while populating empty exact-set lists. That is a reasonable bootstrap. The frozen relocated Python files retain `parents[2]` paths, so direct execution of the review copies is not equivalent to the live paths; none were executed here.
- Migration is unchanged from r2. P1 compares counts, not full definitions; “changes nothing” is stronger than that observation. P4 changes both old fee columns together; P5c plants only a late_fee line. Second apply is a marker-based skip, not an invariant audit. I make no independent strict-apply, migration, 177-catch or 56-step CI claim.

Before another freeze: fix B1/B2, complete the verdict producer handling in S1, resolve the unreachable reversal contract in S2, run these probes with setup errors separated from expected refusals, and add the new money cases to the maintained battery/races/mutations. The reported green suite does not currently exercise the two blocking paths.
