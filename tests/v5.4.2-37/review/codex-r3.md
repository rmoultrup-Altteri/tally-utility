# Codex review — v5.4.2-37, round 3

**Verdict: not yet.** B1 and B2 are predicted blocking defects in notice admissibility. S1 rejects an honest multi-service act. These are source findings, not reproduced database results.

**N1 — executed (source verification): provenance and limits.** Checked the brief's md5 first (`49c2f7e74af47a0cbfbfa0a2e7e45c6c`) and all 36 entries in its two tables: **37 matches, zero differences**. Then read the r3 plan before the diffs, the r1 brief, r2 reviews, design, inventory, relevant DECISION-LOG and PATCH-LESSONS material, and Kyle's December 2 rulings in GBM. Neither `opus-r3.md` nor `fable-r3.md` was read. No Docker, psql, CI, races, mutation runner or terms runner was executed; no database was created or changed.

Executed offline checks: AST parsing of all five frozen Python files; JSON parsing and exact embedded-text agreement for both schemas; exact embedded seed agreement; validation of all 16 hashed YAML examples against their JSON schemas. The carried collections and lateness invariant bodies match tu.sql outside their manifest arrays. The r3 ports of -19 and -33 add `wait_until` to fixture documents without changing assertions. These checks do not reproduce the author's 286 checks, 137 mutation catches or 89 CI steps.

Database evidence is supplied in two **unexecuted** files, both entered as owner on a fresh clone with frozen r3 applied and TEMP revoked from PUBLIC/app/core:

- [01-review-probes.sql](codex-r3-probes/01-review-probes.sql): the complete frozen r3 battery, preserving its assertions, with full SQLSTATE/message notices added to error handlers and additional observations before Q. Observations undo their changes. The file ends in ROLLBACK. Owner-only fixture backdating/status construction is identified; the decisions being tested use ordinary application guards. COPY prints its own error with `\errverbose`; it does not use `LAST_ERROR_SQLSTATE`.
- [02-isolation-probes.sql](codex-r3-probes/02-isolation-probes.sql): the shared rule gate and visit subject lock at each isolation level, each transaction rolled back.

`CODEX ... ACCEPTED` reports what happened, not what should happen. A rejection during setup does not confirm the target finding; inspect its full message. The inherited battery success message certifies only its original assertions. Probe quotes, dollar delimiters and parentheses were checked offline; the files have **not** been PostgreSQL-compiled or run. No runner imports were used for the offline checks.

**B1 — predicted: the evening allowance combines one day's elapsed time with another day's tariff.**

Evidence: frozen patch lines 3603–3622. R3f selects the tariff containing `v_day`, the UTC sending date. Before 10:00 UTC, it adds a day to the elapsed interval without looking up the tariff for that earlier date. The resulting pair need not describe any possible local sending date.

Probe 01, `B1 mixed dates`:

1. Let U be twelve UTC days ago. The utility's tariff changes from **10 calendar days to 5** on U; its previous notice decision predates the change.
2. Send at **01:00 UTC on U**, naming **U+4**.
3. In Texas, the sending was on U−1: the ten-day tariff applied, and the notice gave only five days. On a clock already on U, it gave only four days under the five-day tariff. Neither interpretation is sufficient.
4. Today's execution meets its current five-day elapsed wait, but should reject this originally short notice. Prediction: **ACCEPTED**, because R3f selects five and computes four plus one.

The noon control predicts **23514 [R3f]**. The reverse change, **5 to 10**, predicts an erroneous permanent R3f refusal of a notice sent on local U−1 naming U+4, although that is five local days under the rule then in force. Both controls are in the probe.

This is not merely the accepted L1 approximation that leaves precise local counting to the core. The header promises to refuse a notice short on every US clock; the accepted example is short under either candidate date and its corresponding rule. R2g waiting longer does not cure its original wording.

Use one consistent sending date for both rule selection and interval measurement. If retaining the broad US-day approximation, evaluate complete `(candidate date, applicable tariff, elapsed days)` alternatives; do not combine the earlier date with the later tariff. Resolve missing-rule alternatives explicitly. This leaves r3 plan items 2–3, and Fable r2 S1/S2, only partly closed.

**B2 — predicted: another service's unpaid child keeps a void gas child's notice alive.**

Evidence: frozen patch lines 3559–3567. The consolidated-family branch of R2l groups children by tenant and premises, but not by the service currently being evaluated. `bool_and(void OR paid)` becomes false when *any* issued child there remains unpaid, even if it charges only water. R2b checks the notice's original service citation; it does not recheck what surviving charges support that service now.

Probe 01, `B2 gas child void, water child unpaid`: use the frozen `cons()` fixture for a parent notice covering gas at d5; void gas child 05; add issued, unpaid **water-only** child 06 at the same premises; decide gas meter e5's execution using that notice. Prediction: **ACCEPTED**. No live gas child supports the old notice. Its water debt must not preserve the warning for a gas charge that was voided.

The paired control leaves child 06 as gas: predicted acceptance is appropriate because another gas child remains owed. Frozen D2p3 supplies the one-child refusal control. These are **status-reader diagnostics constructed as owner**, not evidence of a complete ordinary payment/void workflow. The production predicate has no service distinction for any route that reaches the demonstrated billing state.

Determine which issued children support **this service at these premises**, then apply the void/paid test to that set, with an explicit result when the service's last supporting child is gone. Keep other grounds' paid-bill treatment distinct. Do not make an unrelated unpaid service or general fee revive the gas notice. Opus r2 S1 / r3 plan item 6 is closed for its one-child example, not for the several-child rule.

**S1 — predicted: the first notice of the next service is ordered after the previous service's last notice.**

Evidence: frozen patch line 3511 resets `v_prior` for each service, but not `v_gone`; lines 3638–3649 compare `v_first < v_gone` unconditionally and leave the previous service's last sending in `v_gone`. The old comparison depended on `v_prior`'s wait and did not impose this cross-service order when `v_prior` was NULL.

Probe 01's two `S1` cases copy frozen D2t2 and change only water notice NW's age:

- Gas sent twelve days ago, water **thirteen** days ago: predicted **23514 [R2k]**, although both independent one-step tariffs are satisfied.
- Water **eleven** days ago: predicted acceptance.

The frozen D2t2 uses equal sending dates and misses the regression. Reset `v_gone` at the start of each service, or require a previous step before enforcing its order. `service_type` is the right citation key; the remaining failure is loop state, not a reason to remove that column. Classified S because production water law authorization is still absent under L3; synthetic water rows make the defect testable before the format is frozen.

**S2 — executed (test-source assessment): new tests close many r2 gaps, but do not establish the broader claims.**

- D2o7–D2o9 test tariff changes and gaps; D2o10/D2o11 test the sending-hour allowance. None combines a tariff change on the sending's UTC/local boundary with that allowance (B1). D2o10's label says noon, while `ren()` defaults to 18:00 UTC; both are after the boundary, but neither pins 09:59/10:00.
- D2p3 has one child; it cannot detect another service keeping the old notice alive (B2). Its direct status changes do not reproduce payment allocation, a reversal, or an ordinary void/rebill transaction.
- D2t2 now exercises service-qualified citations, and D2t3 exercises service-qualified language coverage. Equal notice dates leave S1 invisible.
- D3d is now a genuine deferred-end check, unlike old D3. D3e targets the visit guard's own wording after early decision checks. DR9 supplies two writers and a wait/readback check. These address Codex r2 B2/S2 and Opus N2 substantially. D3e uses two separate INSERT statements; the added probe exercises one multi-row INSERT.
- The mutation mapping now targets the missing fallback, maximum wait, same-name preference, next-step/latest-sending distinction, visit check, meter replacement, consolidated status branch, medical-law restriction, and service-qualified language reader. A source mapping is not a new mutation execution. The first-failure discipline remains useful; a manifest failure must not substitute for the named behavior.

Add assertions for B1/B2/S1 with the correct desired outcomes. Keep integration tests separate from owner-manufactured status tests.

**N2 — predicted (visit guard and concurrency): the consumption check is now at the right event; no additional definite visit bypass found.**

Probe 01 retains D3/D3b–D3g, adds the multi-row visit and same-execution uniqueness controls, and prints the live trigger/index definitions and lock helper. Probe 02 exercises both isolation gates. These are the evidence requests for the following source assessment, **not a reproduced race**:

- Alphabetical BEFORE-trigger order puts `b_enforce_field_visit`, then `b_enforce_visit_notice_and_read`, then `c_enforce_visit_notice_unused`. The first obtains the order subject lock, then execution subject lock, and fills `expected_meter_id`; the new guard therefore reads the derived expectation.
- The inherited subject mutex includes tenant/customer/location/act and omits meter. Broad and meter-specific decisions at the same premises share the relevant locks. Its READ COMMITTED requirement precedes the new read. Probe 02 predicts acceptance at READ COMMITTED and 25000 at the other three named isolation levels. The new guard is VOLATILE; its query after the earlier trigger's wait is the intended fresh read. DR9 is the author's test of that mechanism, not something I ran.
- Excluding the decision's own execution is necessary for deferred checks; the inherited unique execution-decision index is part of why it is safe. The added same-execution probe predicts 23505. The added multi-row probe predicts the new field-visit R2m refusal on the second row, rolling back the statement.
- A replacement meter installed on or after the earlier visit's day is treated as restored service. The existing second-meter exception requires a deployment that began before, and had not ended by, that day. D3f/D3g exercise these two branches. A NULL expected meter is deliberately broad. The before-day requirement also conservatively denies an independent meter installed that same day; that is the stated r3 rule.
- The new function has no history/load bypass and compares against all already-recorded executed visits, not only visits chronologically before the incoming arrival. Consequently source inspection does **not** certify all out-of-order historical visit imports as accepted. An earlier real visit entered after a later consumption can be rejected to avoid recording two uses; no source claim here treats this as a tested import workflow. Review late-import handling separately if it is a promised product path.

The new guard takes no new lock before the inherited locks. I found no new lock-order inversion in its body. That is a source assessment, not an exhaustive deadlock test.

**N3 — predicted (roles, readers and statement shapes): the new column is wired into the important readers.**

Probe 01 retains V/H permission, tenancy and invariant checks, D2k's update refusal, service/language cases and immediate/deferred checks; it adds core direct insertion, owner replica mode, COPY and multi-row controls. Probe 02 covers isolation. Expected added results: core direct citation 42501; owner replica use of NQ still R3f; COPY of a citation for a nonexistent decision prints its own 23514 R1g error. These are predictions only.

The unique key now includes service; the eligible-decision reader and language reader filter by it. Exemption closure enumerates affected decisions then delegates to that qualified language reader. Notice consumption intentionally follows the communication and meter rather than a tariff step name. The final unknown-step check uses service plus step; step IDs use the restricted code alphabet, so the slash separator is not ambiguous for a real step. Tenant FKs, RLS, append-only rules and same-transaction citation requirements remain relevant fences. `service_type` itself has no vocabulary FK here; blocked/unevaluable decisions retain the existing latitude to record what was found, while eligible decisions are the enforcement boundary. I do not claim every possible ON CONFLICT/CTE or historical-load combination was demonstrated.

**N4 — executed (requirements/format assessment): the known Kyle rulings still need a pre-mirror decision; they are not new findings.**

GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, R-B6-1 through R-B6-4, is more specific than the current `pledge` shape (`protects: billing_period`, `part_award_counts: boolean`). A workable direction is a structured rule separating:

- **Scope:** the received billing period, the pledged amount, and uncovered arrears after that period.
- **End:** the later of that period's end and the agreement pay-by date, with its business-day roll explicitly represented.
- **Shortfall:** customer covers the remainder, or an operator accepts it with a recorded reason. The rule permits that act; the pledge/acceptance record supplies actor, date, amount and reason.
- **Writing/receipt:** written or electronic evidence and the actual received date, distinct from keying time and an agency-review hold.

Do not simply set `part_award_counts=true`: that loses the difference between unconditional protection for a partial award and a documented exception. The law/tariff comparison needs a defined protection ordering for the new dimensions. Update both schemas, their generator and embedded copies, Texas residential seed/example, applicable city examples, terms tests, K/F checks and mutation coverage together.

The held-money ruling also affects which conditions stop orders/executions and the core's source/date for that condition: arrival, not aging. `received_on` for pledges is not a substitute for a held receipt's arrival or its named candidates. R-B6-4's agency-review hold likewise belongs in the collections evaluation, not inside the pledge amount flag.

The bounced-agency-payment ruling touches **notice validity**, not only pledge duration: an unconsumed old notice must not become reusable merely because the bill becomes unpaid again. R2m tracks an actual cut-off, so it cannot by itself encode that invalidating event. Define the link to the returned agency payment and the fresh notice, the five-working-day requirement where binding, and the city's rule/default. Revisit the r3 plan's blanket “payment later reversed makes the notice serve again” contract for this exception. Ordinary reversal behavior is not automatically the agency-bounce rule.

These are the brief's acknowledged unresolved requirements, not additional B findings. They affect immutable v1 formats and seeded terms, so deferring them past the mirror is materially more expensive than adding a later trigger fix.

**N5 — predicted (draft-child diagnostic, not a demonstrated application bypass).**

Probe 01's `N5 draft-only family` changes the consolidated fixture's only child to draft and requests a new notice at the other premises. Prediction: acceptance. In `disconnect_services`, the `child` CTE excludes draft children; an empty CTE restores the parent's own gas summary line, whose NULL location is treated as “here.” Thus the literal plan statement “where a bill has children, only theirs say what is charged and where” is broader than the predicate.

This probe manufactures history as owner. I have not established an ordinary issuance path to a sent parent with only draft children, so this is **not** another claimed production bypass. Either demonstrate the issuance invariant that makes it unreachable, or distinguish “is a consolidated family” from “has a qualifying issued/void child” before selecting parent lines. The frozen tests do not settle that distinction.

**N6 — executed (source disposition of every numbered r3-plan response); runtime confirmations remain predicted in probe 01.**

| r3 plan item / r2 finding | Disposition |
|---|---|
| 1 — Codex B1, Opus S2, Fable S3: renamed/kind-changed step | Addressed for the stated rule: same ID **and kind**, else maximum of kind; explicit missing wait refusal. D2o3–D2o6. Conservative maximum can reject an honest renamed final notice, as the plan accepts. |
| 2 — Fable S2: sending-day tariff | Correct key uses the original notice citation's class, service, ground, system, state and tenant, not today's class; historical effective ranges are half-open and read with current knowledge. **Incomplete at the day boundary: B1.** D2o7–D2o9 do not cover it. |
| 3 — Fable S1: evening sending | Unchanged-tariff case addressed by D2o11. **Incomplete when the tariff changes: B1.** |
| 4 — Codex B2, Opus N2: two visits / own order | Visit guard and own-order exception added; D3d/D3e/DR9. Source closure, with additional unexecuted multi-row/unique controls. |
| 5 — Opus S4: replacement meter | Addressed by deployment-at-prior-visit predicate; D3f/D3g. |
| 6 — Opus S1: consolidated void child | One-child case addressed; **incomplete for multiple services at one premises: B2**. |
| 7 — Fable S4: parent's summary line | Addressed when the family has issued/void children; N4d. Draft-only diagnostic remains N5. |
| 8 — Opus S3: waits to cut-off versus next step | Required enum and last-step rule added. Direction of comparison is protective: next-step wait implies the same minimum before cut-off; the reverse does not. D2n4–D2n7/F1s/F2j. Cross-service ordering regression is S1. |
| 9 — Codex S1, Opus N7: same step ID across services | Column/key and readers changed correctly; D2t2/D2t3. **Still refuses honest differing dates because of S1.** |
| 10 — Opus N5: agreement before hold requested | Earlier-of-request/statement bound added; M1b7. |
| 11 — Fable S5, Codex S2: missing behavior tests | Materially improved; remaining coverage limitations are S2. |

The CPS shorter-agreement example and Pennsylvania stops list are corrected in source. Opus N3/N4/N8 and Fable N3's application responsibilities are recorded in the plan, not database features newly implemented by r3. Opus N6's reversal statement needs the known agency-bounce qualification in N4.

For mixed `wait_until` sequences within one service, the source compares the next step's earliest sending to the previous step's latest, uses a gap only for `next_step`, and independently requires each wait before the act. Distinct sendings on equal days can satisfy `cutoff` order; one sending cannot serve two steps. This is a coherent date-level lower bound under L1/L2, not proof of within-day chronological order or working-day counting. The inherited and added probes are the runtime checks; no execution is claimed.

**Mirror cost.** Keep the service-qualified citation key and the explicit `wait_until` term. B1/B2/S1 primarily require predicate/state fixes and regression tests, not reverting those structures. Resolve N4's pledge/return-event representation before freezing v1. If exact original-step attribution or local sending-day evidence is chosen instead of conservative inference, settle that stored identity/date contract before the mirror as well.
