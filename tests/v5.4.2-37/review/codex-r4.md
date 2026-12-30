# Codex review — v5.4.2-37, round 4

**Verdict: not yet.** One predicted blocking defect: R2o can miss an agency payment actually returned on the ledger while its status remains `posted`. Three narrower predicted refusal defects concern the payment's scope, draft children, and copies holding a tariff open. Database results below are **predictions, not executions**.

## N1 — executed: provenance, scope and offline checks

Before reviewing source, checked the brief against `review-brief-37-r4.md5` (`ad434ffab2c0ef3e9249e73e625104cf`) and all entries in both tables: **37 matches, zero differences** (brief, 16 frozen files, 20 law files). Read the r4 plan before the diffs, the r1 brief, the three r3 reviews, design, source inventory, relevant DECISION-LOG/PATCH-LESSONS material, and Kyle's December 2 batch 6 rulings in GBM. Neither other reviewer's r4 review was read. Worked alone.

No Docker, psql, CI, race, mutation runner or terms runner was executed. No database was created or changed. The author's 333 checks, 173 mutation catches and CI/race results have **not** been reproduced by this review.

Executed offline checks:

- Parsed the five frozen Python files with `ast.parse`, without importing or running them.
- Parsed both JSON schemas and verified their exact text is embedded in the frozen patch; verified the seed is embedded verbatim.
- Compared the four carried invariant functions against the latest definitions in `sql/tu.sql`: bodies outside their manifest arrays are identical.
- Compared all eight older battery/race ports with frozen r3: byte-identical.
- Checked probe quote/dollar delimiters and function-body parentheses, and that both files end in `ROLLBACK`. SQL-format fragments were treated as fragments. This is not PostgreSQL compilation. YAML/schema runtime validation was not performed.

Only this review and files in `codex-r4-probes/` were written.

## Probe evidence and how to interpret it

Both files are **unexecuted**, entered as owner on a fresh scratch clone with frozen r4 applied and TEMP revoked from PUBLIC/app/core:

- [01-review-probes.sql](codex-r4-probes/01-review-probes.sql): preserves the frozen battery's assertions, adds full SQLSTATE/message notices to its exception handlers, and inserts independent observations before Q changes the standing tariff. Each observation rolls back its changes. New cash/payment/ledger operations run as `tally_app` with guards enabled. Owner-only invoice/status/backdate fixture construction is identified separately. Includes the pledge comparison matrix, permission/recorder/append-only checks, multi-row and writable-CTE acceptance cases, ON CONFLICT, and owner COPY.
- [02-isolation-probes.sql](codex-r4-probes/02-isolation-probes.sql): exercises the shared rule, pledge and subject isolation gates at READ COMMITTED, READ UNCOMMITTED, REPEATABLE READ and SERIALIZABLE; every transaction rolls back. These are gate tests, not simulated races.

`CODEX ... ACCEPTED SQLSTATE=00000` is an observation, not an assertion that acceptance is correct. The cash helper prints `SETUP COMPLETE` with the payment's status and received amount before the attempted cut-off. A setup rejection does not establish the finding. The inherited final battery success message certifies its original assertions only.

COPY has a savepoint, prints its own error through `\errverbose`, restores strict error handling, and rolls back to its savepoint. It never relies on `LAST_ERROR_SQLSTATE`. There are no psql variable substitutions inside quoted SQL or DO bodies.

## B1 — predicted: a real ledger NSF does not invalidate the notice until the payment's terminal label is written

**Evidence:** `patch-37-frozen-r4.sql` lines 3625–3636, especially the status predicate at 3629. Compare `sql/tu.sql`'s `enforce_ledger_reversal`, `enforce_payment_immutable`, and `payment_position_as_of`.

R2o reads only payments whose current status is `nsf`, or `reversed` with a return code. Existing cash accounting permits an NSF ledger entry beneath a payment's posting entry while the payment remains `posted`; its money position reads the ledger, not that label. In particular, a partial return cannot take the ordinary terminal NSF transition while some of the posting still stands. The new check does not read those returns.

Probe 01 creates a real $20 agency payment restricted to the notice's bill 01, posts it, and records a genuine NSF ledger return after N1 was sent. It does not forge a terminal payment, disable a cash trigger, or use replica mode. Predictions:

| Observation label | Predicted result |
|---|---|
| `B1 control no return` | ACCEPTED; `posted`, received 20 |
| `B1 full NSF on ledger, payment still posted` | **ACCEPTED**; `posted`, received 0 |
| `B1 partial NSF on ledger, payment still posted` | **ACCEPTED**; `posted`, received 10 |
| `B1 full ledger NSF through order execution and visit` | **ACCEPTED**, including the field visit |
| `B1 control full NSF and terminal status` | 23514, **[R2o]** |

The last pair differs in whether the payment's status is moved after the same full return. A returned payment should not leave the old notice usable merely because that bookkeeping step has not occurred. This is a path around the new rule, not a request that the database judge whether an outstanding pledge is sufficient.

Read the actual bank-return evidence, including a return while the payment remains posted, and use the relevant return's recording time. Preserve the distinction between a bank return and a misposting, and account for corrections beneath a return rather than treating any historical `nsf` token as permanently conclusive. The existing cash lineage is relevant; a second caller-maintained boolean would repeat the problem. Add a behavior test using real payment/ledger operations before relying on the mutation count.

## S1 — predicted: R2o includes returned money that could not have supported the service's notice

**Evidence:** frozen patch lines 3628–3633. The predicate does not distinguish incoming payments from outgoing refunds, does not inspect `restricted_to_line_item_id`, and treats every restricted child of the parent as relevant, regardless of its service or premises.

Probe 01 supplies three cases, with ordinary application cash operations:

1. **`S1 outgoing agency refund returned to utility`:** the original incoming agency payment still stands. An outgoing refund to that agency is returned to the utility. It is a negative payment with `payment_method='refund'`, allowed agency lineage, and terminal `nsf` status. Prediction: **23514 [R2o]**. This returned refund restores money; it is not the agency's incoming payment bouncing.
2. **`S1 returned payment restricted to unrelated water child`:** the notice supports gas at d5. The returned payment is restricted to a water-only child at d1, including that child's particular line. Prediction: **23514 [R2o]**. The gas debt and its warning are unaffected. The paired relevant-gas-child control should correctly refuse with R2o.
3. **`S1 water-only restriction on mixed bill does not concern gas`:** a payment is restricted to the water line of a mixed bill, while the execution stops gas. Prediction: **23514 [R2o]**. Matching only the invoice erases the narrower direction.

Invoice layouts in these diagnostics use the battery's owner-built fixtures; they are not complete ordinary invoice-issuance workflows. The refund case uses ordinary cash writes throughout after the inherited fixture setup.

Restrict the bank-return rule to incoming money relevant to this notice/service/premises, honoring both bill and line restrictions. Where no restriction exists, the plan's conservative account-wide treatment can remain explicit. Kyle's fresh-notice ruling is not a reason to invalidate a gas warning because an outgoing refund came back or a payment was reserved exclusively for another service elsewhere. These are unnecessary refusals, not unsafe cut-offs.

## S2 — predicted: an unissued gas draft disables the fee-only fallback for an existing notice

**Evidence:** frozen patch lines 3615–3620. The candidate child must be issued by `n.sent_at`; the inner search for another child carrying this service has **neither an issued-status test nor an issue-time bound**.

Probe 01's `codex_fee_cons()` starts with a fee-only child, issued before the notice, and a notice decision specific to gas meter e5. It does not change the notice's service after sending. Predictions:

- `S2 control fee-only child, no draft gas`: **ACCEPTED**.
- `S2 fee-only notice invalidated by an unissued gas draft`: **23514 [R2l]**.

The only added child is a gas **draft**. No original charge was voided or paid, and the draft has never charged the customer. Nevertheless its line defeats the inner `NOT EXISTS`, so the still-owed original child cannot support its own notice.

Apply the historical service-support test consistently: preserve issued/voided historical service evidence so a fee cannot revive a cancelled gas warning, but do not let a later, never-issued draft pretend that the old notice was for gas charges it never contained. D2p10 tests that a draft cannot *keep a dead notice alive*; it does not test this opposite direction. This remains an owner-built state-reader diagnostic, not a demonstrated ordinary consolidation workflow.

## S3 — predicted: a later contact copy holds the tariff open

**Evidence:** `disconnect_tariff_close_floor`, frozen patch lines 2868–2873. Its new communications join includes copies. R2c, by contrast, expressly excludes them from serving as the customer's notice; copies also carry no independent cutoff fact.

Probe 01:

- `S3 control close TA three days ago`: **ACCEPTED**.
- `S3 copy mailed today holds tariff open`: sends a legitimate copy of N1 to the customer's existing contact today, then attempts the same close. Prediction: **23514**, “cannot close on”.

The original customer's notice remains on its original sending date; the copy does not restart its wait or become a new warning. It should not prevent recording an otherwise permissible tariff change. Exclude copies from the new sending floor. Review the same distinction for imported communications: R2n refuses them as usable notices; this probe does not claim an executed import reproduction.

This is not L10's accepted concurrent-close or late-rule-entry limitation. It is an overly broad set of sendings in the close-floor query itself.

## S4 — executed: the new test coverage is useful, but does not establish the whole returned-payment rule

This item assesses test **source**, not test results.

- D2o14/15 genuinely distinguish paired candidate-day/rule arithmetic from mixing the earliest day and shortest wait. D2o12/13 pin 09:59 and 10:00. D2n9 isolates the earlier sending's allowance; D2t4 now distinguishes the two services' ordering. These directly address the principal r3 misses.
- D2p5–12 test service, issue time, premises, draft, paid/void and fee fallback boundaries. D2p20 isolates the nonpayment qualification. The missing opposite draft direction is S2.
- **Every D2p13–19 returned-payment fixture is manufactured by `bounced()` with payment triggers disabled.** These tests establish that the reader recognizes selected terminal row shapes. They do not establish the normal payment/ledger lifecycle, partial returns, refunds, or line restrictions. They cannot catch B1 or S1.
- D2p19 tests a reversed payment **without** a bank code. There is no corresponding positive reversed-with-code test in that group. Probe 01 adds both using ordinary cash writes; predictions are R2o with the code, acceptance without it.
- L2 covers ordinary acceptance, a withdrawal, dates, reason, uniqueness, recorder and tenancy. DR10 tests the event-first lock order. Neither the race's success nor its mutation catch is reproduced here. Probe 01 adds the other statement/role shapes; probe 02 adds isolation-gate checks.
- F2k tests selected protection-end comparisons. The short-pledge rank is tested at some boundaries by F1b/F1c, not as a complete matrix; probe 01 adds all nine pairs.
- Q1b tests a real sending, not a copy. Its mutation therefore does not settle S3.
- V1 still says “the twelve tables” and enumerates the pre-acceptance set. Later L2/H checks exercise the new table, so this is a stale inventory label, not evidence that the table is wholly untested.

Add real lifecycle assertions for B1 and the scope controls in S1. Retain exact first-failure/guard matching: reaching H5's fingerprint failure is not a behavior catch.

## N2 — predicted: disposition of r3 and the notice-date changes

Probe 01 retains the frozen tests named below. All behavioral conclusions await execution.

| r4 plan response / r3 finding | Source disposition and probe coverage |
|---|---|
| 1 — Codex B1 / Opus S3, candidate sending date and tariff | Addressed: each candidate date obtains its own tariff and elapsed interval, then `bool_or` chooses a complete admissible alternative. D2o11–16. |
| 2 — Opus S3, days between steps | Addressed for the stated UTC/day approximation: latest earliest-possible sending day is carried separately as `v_since`. D2n7–10. |
| 3 — Codex B2 / Opus S1 / Fable S2, consolidated support | Original defects addressed: qualifying support is service-specific, here, issued by sending, and live/unpaid for nonpayment. D2p5–12/20. S2 identifies a new false refusal in the fallback's negative subquery. |
| 4 — Codex S1 / Fable S1, independent service order | Addressed: `v_gone` and `v_since` reset per service. D2t4. |
| 5 — Opus S2 / Fable S3, closing under sendings | Sending floor added, Q1b/c. S3 identifies an overbroad inclusion. L10 deliberately retains late insertion into a gap and the concurrent-close limit. |
| 6 — Opus N4 / Codex N5, services of consolidated bills | Addressed for the named cases: child existence no longer disappears for drafts; live charges and voids are localized. N4g–j. |
| 7 — prior test gaps | Substantial targeted additions, including D3h–j. S4 describes the limits of the new evidence. |

The main r3 findings have an answer in code; this does **not** mean every r3 note was fixed. The plan deliberately retains late-recorded-visit refusal (L11), per-step/after-the-fact step attribution (L12), class judgment in the core, and the evening execution's extra day. I found no new reason to reject those stated tradeoffs. Opus's captured-versus-expected-meter note is not separately resolved by r4: the visit guard still uses the expected meter. Do not describe that note as independently closed by the new tests.

R3f's OR means one candidate day with an applicable sufficient rule is enough; a missing alternative does not veto it. R2g still uses UTC calendar elapsed days, and exact working-day counting remains the core's. These are deliberate limits, not claims that the database implements a local calendar.

## N3 — predicted: pledge format, acceptance and fences

The pledge end ordering is appropriate: `later_of_billing_period_and_pay_by` dominates either end; the two individual ends are incomparable. For fixed scope/end, the short-pledge rank

`no_protection < when_made_up_or_accepted < protects`

is appropriate **when these mean respectively never protected merely as a short pledge, protected after the customer's make-up payment or a recorded acceptance, and protected unconditionally despite being short**. `when_made_up_or_accepted` is an OR, not a requirement for both. Probe 01's matrix requests confirmation of that ordering; the retained F/K checks cover the Texas row.

The Texas residential example and seed now encode Kyle's later-of end and conditional shortfall rule. Preserve these semantic details in the consumer contract before the mirror: “billing period” is the period containing `received_on`; the protection concerns the pledged amount and does not silently shelter all uncovered arrears past that period; the agreement's pay-by roll and absent-pay-by fallback are core rules. Those meanings are more precise than the enum names alone. The r4 plan expressly supplies the fallback and business-day handling; their absence as separate tariff fields is not by itself a defect.

`agency_pledge_acceptances` has a reasonable one-per-pledge key. The pledge UUID is already globally unique; the composite FK also checks tenant. The actor/time stamps precede the acceptance guard; the reason is nonblank; the row is append-only with no truncate path. The event and acceptance use the same `cash_source_lock_key('agency_pledge', id)` and READ COMMITTED gate. Acceptance-after-event is refused; acceptance-first does not prohibit a subsequent legitimate withdrawal. Such a withdrawal must still end protection when the core reads the pledge. The acceptance row is evidence, not a new independent live hold.

Evidence requests: retained L2/H assertions, added forged-recorder, multi-row, CTE, ON CONFLICT, replica-owner, core, delete/update/truncate and COPY observations in probe 01, plus probe 02. Expected outcomes include 23505 for duplicate acceptance, R7c for event-first CTE, app recorder stamping, core permission refusal, and rejection by the isolation gates outside READ COMMITTED. No two-session behavior was executed or certified. I found no new lock-order inversion in the acceptance body.

R2o does not share this pledge/event lock: it reads payments. Its current terminal-status time is not a substitute for actual return evidence (B1). The retained D2p17 tests before-sending status time only; it does not establish all possible ledger/status timing combinations. No exhaustive concurrent-return claim is made here.

## N4 — executed: answers and mirror cost

1. **Every r3 finding answered?** The seven planned responses are present; see N2 for explicit retained limits and the unclosed meter note. The bounced-payment answer is incomplete (B1), and S1–S3 need correction.
2. **Regressions or honest acts refused?** S1–S3 are predicted new refusals. The main unsafe consolidated and mixed-date examples from r3 now have targeted fixes/tests.
3. **A path around a new rule?** B1, through ordinary payment/ledger writes and an old notice. Role, isolation and statement-shape probes are supplied; none was run.
4. **Kyle's rulings?** Pledge terms and acceptance evidence now say the intended distinction, with core semantics documented as above. The agency-bounce guard is not yet equivalent to the ruling. The plan explicitly defers candidate-held-money protection and agency-review holds; this patch should not be presented as completing all of batch 6.
5. **Tests weaker than labels?** In particular, the returned-payment tests cover terminal fixtures rather than the cash lifecycle. See S4.
6. **Cost after mirror?** The v1 enums, replacement of `part_award_counts`, immutable Texas seed, and one-per-pledge acceptance contract merit settling now. I found no definite need to change the new acceptance key or columns. The identified implementation fixes can principally be reader/guard changes with added tests; do not introduce another status flag merely to make R2o easier. Preserve the precise pledge semantics in the contract so a later reader does not interpret the same stored terms differently.
