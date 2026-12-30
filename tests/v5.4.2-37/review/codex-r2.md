# Codex review — v5.4.2-37, round 2

**Verdict: not yet.** B1 and B2 are predicted blocking defects. S1 is a remaining multi-service limitation. No database result below was executed by Codex.

**N1 — executed (source verification): provenance and scope.** Before reviewing source, verified the brief against `review-brief-37-r2.md5` (`98a38a34fa49bbd688e33056cf30509e`) and all **36 entries in its two tables**. All matched. Read the r2 plan first after verification, then the design, inventory, relevant DECISION-LOG entries, r1 reviews, GBM rulings/invariants, frozen source, port changes and relevant inherited guards. Neither `opus-r2.md` nor `fable-r2.md` was read. No Docker, psql, CI, race, mutation or terms runner was executed. No database was created or modified.

Python AST parsing succeeded for all five frozen Python files; both JSON schemas parsed. Both embedded schema texts and the embedded seed match their in-place files. These are source/syntax checks, not evidence that the patch applies or its tests pass. The reported 256 checks, 110 mutations and 89 CI steps remain the author's results.

The accompanying probes are:

- `codex-r2-probes/01-review-probes.sql`: the complete frozen r2 battery, retaining its assertions, with full SQLSTATE/message notices added to caught-error handlers, role/statement-shape controls and Codex observations. Connect as owner to a **fresh clone with frozen r2 applied**, with TEMP revoked from PUBLIC/app/core. Role switches exercise the application permissions. Each Codex observation rolls back its own changes, and the file ends in ROLLBACK. Fixture backdating uses the battery's owner helpers. The explicitly marked history/status diagnostics manufacture old states; they are not demonstrations that an application user can rewrite history or payments. COPY prints its own verbose error and does not infer success from `LAST_ERROR_SQLSTATE`.
- `codex-r2-probes/02-isolation-probes.sql`: owner calls to the shared isolation gate at REPEATABLE READ, SERIALIZABLE and READ UNCOMMITTED, each ending in ROLLBACK.

`CODEX ... ACCEPTED` is an observation, **not a passing requirement**. A setup error also prints a rejection: verify its message before treating a prediction as reproduced. The battery's closing success message concerns its original assertions; it does not certify the added observations. The probes have not been executed or database-compiled.

**B1 — predicted: R3f can lose the old notice's wait when a tariff reuses a step ID for a different kind.**

Evidence: frozen patch lines **3506–3512**. The lookup selects old steps of the communication's kind, but enables its fallback only if the *current* step ID is absent anywhere in the old tariff. An ID that exists there as another kind disables the fallback while matching no candidate. `min(...)` is then NULL; `IF v_named - v_day < v_wait` does not refuse it.

Concrete case in `01-review-probes.sql`, observations beginning `B1`:

1. The old city tariff has `n1`: a door hanger with a one-day wait, and `n2`: a disconnection notice with a ten-day wait.
2. Its eligible notice decision cites that tariff. A disconnection notice goes out twelve days ago naming the day three days after mailing. It was too short under its ten-day step.
3. Three days ago the city replaces the sequence with one ten-day disconnection-notice step named `n1`.
4. Today's execution cites the replacement tariff and the old sending for `n1`.

Prediction: **ACCEPTED**, although the original named date was impossible. This uses ordinary rule/decision/communication paths; owner backdating only supplies earlier fixture timestamps. The corresponding control with the new step named `n3` should refuse **23514 [R3f]**, because the fallback now finds old `n2`. A valid original named day should be accepted.

This leaves Codex r1 B1 / Opus r1 S1 / plan item 2 half-closed. D2o and Q7 cover the common unchanged-ID case, not this lookup hole. The 2026-12-29 ruling says a notice originally too short never serves; changing the name/kind of a step does not cure it.

Resolve the old notice's applicable step independently of the current sequence's unrelated identifiers. An empty or ambiguous lookup needs an explicit protective result, not SQL NULL. Preserve the separate execution-day wait: simply substituting today's wait would regress Q7 and Ryan's ruling.

The requested missing/several-citation questions are distinct. The probe also tests an owner-manufactured law-only historical decision (predicted acceptance of NQ), one with no citations (predicted R2b refusal), and a second tariff citation for the same service (predicted uniqueness refusal). The law-only case is **not** claimed to be reachable through a normal eligible r2 notice insert. A notice lacking any decision likewise cannot satisfy the R2b join; the normal sending path already requires a decision. B1 above does not depend on such malformed history.

**B2 — predicted: R2m is checked at the decision rather than at consumption of the notice; its result depends on when constraints are flushed.**

Evidence: frozen patch **3467–3478**, the constraint trigger following `enforce_disconnect_rules_cited`, and inherited `enforce_field_visit()` / `enforce_visit_notice_and_read()` in `sql/tu.sql`. R2m looks for an executed visit on another execution decision. The new check is queued by inserting an eligible **decision**, not by inserting its visit. It excludes only `u.decision_id = NEW.id`; it does not distinguish an order from the execution of that very order.

Three `B2` observations in probe 01 distinguish the consequences:

- **One legitimate order and its own execution, all checks deferred:** insert the same order decision, execution decision, order, door hanger and visit as frozen D3, then flush once. Predicted **23514 [R2m]**: the order decision sees its own carried-out execution as a previous consumption of N1. There is only one cut-off. Frozen D3 instead calls `cut()` twice, and each helper flushes before the visit exists; that control should be accepted.
- **Two scopes checked early, then two executed visits:** create location-wide and meter-e1 order decisions, and corresponding location-wide and meter-e1 execution decisions, all citing N1; flush them before either visit exists. Both physical orders name e1. Insert distinct door hangers and two visits, then flush again. Predicted **ACCEPTED**, with both visit rows present. The two decision subjects do not supersede one another, and the inherited visit guards have no R2m consumption check. The probe asserts that both visits were actually stored before reporting acceptance.

The second case is a single-session demonstration, not an unrun two-session race claim. A location mutex cannot fix a missing recheck after a transaction has already passed the decision check. A later `SET CONSTRAINTS ALL IMMEDIATE` does not requeue a previously fired decision trigger.

This leaves plan item 6 / Opus r1 S2 incomplete and adds a refusal of an honest act. It also exceeds L8's stated justification: the result can be two carried-out cut-offs, not merely an extra bad citation on an otherwise good decision.

Enforce consumption where an executed visit is recorded, with the same location/meter overlap semantics and serialization as the act. Distinguish the authorizing order from a separate prior cut-off. Keep blocked/aborted decisions and unexecuted orders from consuming notices. Add tests for both deferred and early-check schedules, overlapping scopes and two writers; D3b alone only exercises a second decision written after the first visit is already visible.

**S1 — predicted: step IDs are local to tariff documents, but notice citations are read as a global step namespace across services.**

Evidence: frozen patch **3428–3429** selects citations by decision and `step_id` only, inside the loop over services. `collections_decision_notices` has no service or tariff-step identity. Removing the old duplicate-sending prohibition addresses Opus N9's different-ID example, but does not distinguish two unrelated `n1` steps.

Probe 01's `S1` pair supplies a synthetic water law, a separate water bill/notice at d5, and the existing gas bill/notice. Gas `n1` permits mail; water `n1` requires hand delivery. Each service has its proper sending. Predicted result: **23514 [R2b]** when the gas loop reads the water sending as its own `n1` evidence (or the corresponding other-service refusal). Renaming only water's step to `water1` should accept the same substantive evidence.

This is an honest multi-service act refused because two independently authored tariffs chose the natural name `n1`. It needs service-qualified citations or an explicitly enforced naming contract. Classified S because production water authorization is already unavailable under L3; it should be addressed before describing general multi-service sequences as supported. The single-service min/max ordering change itself follows CI-068.

**S2 — executed (test-source assessment): coverage remains narrower than several labels and completion claims.**

- D3 is not a transaction-end test of order + execution + visit: `cut()` flushes each decision first. D3b and M100 do not cover B2's early-check reuse schedule. The r2 race-file diff changes fixture terms; it adds no competing notice-consumption or bill-payment leg.
- D2o/M93 and Q7/M94 do not test changed step kind under an existing ID (B1). The frozen Q tests lengthen the tariff. Probe 01 adds a shortened-tariff pair: the old premature NQ should still refuse, while valid N1 should remain usable.
- N4d directly tests the service helper. N4a/N4b additionally exercise both refusal callers, which is useful. The inherited assertions should not be presented as full consolidated-bill/payment/correction integration.
- D2p manufactures `paid` and `void` statuses. It does not perform partial payment, reversal, or void/rebill accounting. Added status-reader diagnostics predict acceptance for `partial`, and for a bill set `paid` then `overdue`; these establish only what the R2l status predicate reads. Whether a real reversal should revive an old notice needs an explicit expectation and a payment-path test. A corrected bill needs an end-to-end old-void/new-bill test, not only a direct status edit.
- M1b2–M1b5 cover agreement present/absent, future agreement and a prohibiting tariff; F2i covers comparison against prohibiting law. M1d2–M1i2 add later-receipt and close-floor checks. None of these substitutes for replaying real enrollment/payment workflows.

The mutation harness's first-failure discipline is appropriate: a fingerprint mismatch or unrelated refusal is not the named behavioral catch. The 110 reported catches do not establish behavior for omitted scenarios. Add regression assertions from B1/B2 and the service-name pair; do not turn their current predicted outcomes into the desired behavior.

**N2 — executed (source disposition of r1 findings); database confirmations predicted in probe 01.**

The plan addresses every numbered substantive r1 finding, but not every r1 note is a fixed defect. The following distinguishes source closure from runtime confirmation:

| Plan item / r1 finding | Source disposition and probe evidence |
|---|---|
| 1 — Opus B1, senior delay | Addressed: separate residential city/district examples and their stops include the senior delay. K1, F1g2/F1g3 retained. |
| 2 — Codex B1 / Opus S1 | **Incomplete: B1 above.** Ordinary unchanged-ID refusals and the lengthened-rule distinction are covered by D2o/D2o2/Q7. |
| 3 — Codex B2 / Opus S2 service mismatch | Addressed in both callers: NULL disagreement is distinct from empty unknown; consolidated children are filtered by location. N4a–N4d retained. General-only lines retain the documented metered fallback. |
| 4 — Codex B3 / Opus N2 | Addressed for a single service: earliest sending of the next step follows the latest of the preceding step plus its wait. D2l–D2n3 retained; added equal-day and latest-sending controls. Multi-service qualification remains S1. |
| 5 — Fable S1 / Opus S2 paid or void | R2l status refusal added; D2p retained. Debt identity remains L9; payment-path evidence remains S2. |
| 6 — Opus S2 reuse | **Incomplete: B2 above.** D3b/D3c test the sequential case only. |
| 7 — Fable S2 history notice | Explicit `n.is_load` refusal added, independent of supplied wording/day. D2q retained. |
| 8 — Codex S1 / Fable S3 / Opus weather observation | End-of-forecast predicate added in UTC; W2h2/W2h3 cover insufficient/sufficient end time. |
| 9 — Opus N4 station mismatch | Distinct-station check added; W2h4 retained. Selection of the appropriate station remains the core's. |
| 10 — Opus S3 / Fable N4 medical receipt/start | Both receipt dates feed `greatest`; governing day, close floors and end-date minimum use it, with a start-date ceiling. M1d2–M1d4/M1i2 retained. |
| 11 — Fable B1 / Opus N5 shorter agreement | Term and recorded agreement day added; comparison and activation restrictions distinguish permissions. M1b–M1b5/F2i retained. |
| 12 — Opus S4 inconsistent stops | F1c maps the promised protections to order/execution stops, leaving closed-day/weather requirements at execution only. F1q and F1a retained. No additional definite honest-tariff refusal found in that mapping. |
| 13 — Fable S4 district/historical law | District `other` now uses unverified parts; city source note supplies the 1989/2009 history. K1 retained. This review compares supplied source material, not current external law. |
| 14 — Fable S5 missing behavior tests | D2r/D2s/D2t and M98/M99/M110 now isolate missing day, wrong meter and wrong service. |

Other r1 notes: same-transaction extra citations are explicitly retained as L8 (probe `N L8`); return/bounce treatment and superseded notice decisions remain core/Kyle questions; operator-entered/backdated exemptions remain an application authorization issue. The no-meter fallback is disclosed. Opus N9 is partly addressed, with S1 remaining. Opus N8's invariant-coverage concerns, N10's inside-city qualification note and N11's separate race-clone requirement are not demonstrated fixed by this plan; I do not claim fresh reproductions of those r1 observations. They should not be counted as newly proven closed by the mutation total.

**N3 — executed (source comparison): inherited properties and ports.**

All four carried invariant bodies match the latest `sql/tu.sql` definitions outside their manifest arrays. The late-fee tail of `enforce_collections_decision_rule()` retains -36's first-issued-bill handling and prior service/state/date checks. The -19 and -33 r1-to-r2 diffs change fixture documents only: they state `shorter_by_agreement: false` and add the required stops, including the senior delay. Their prior assertions are not removed. The other ports retain the fixture/citation adjustments described in r1; no additional assertion weakening was identified.

Those older synthetic dangerous-condition fixtures isolate their original guards; they do not prove nonpayment integration. B2 shows why D3's integration claim needs more than the existing helper sequence. Probe 01 H5/H6 requests the new/inherited invariants; no runtime result is claimed for the complete older suites or generic plans. Frozen Python copies still use their original relative-path conventions; do not assume moving them into `review/` makes them runnable there unchanged.

**N4 — predicted: permissions, statement shapes, isolation and history controls.**

Probe 01 requests missing-citation refusals for app INSERT SELECT, writable CTE, ON CONFLICT, owner insertion, owner replica mode and COPY; core insertion should fail on permissions. It also exercises explicit savepoint rollback. Probe 02 should print 25000 for each non-READ-COMMITTED setting. These test the gate and selected statement shapes, not every possible SQL schedule.

The additional owner load-activation probe targets the inherited go-live fence; the active-hold date-edit probe targets -33's immutability fence. Existing M cases test ordinary activation. Owner-manufactured incomplete history is separately labeled; it is not confused with a permitted application history load. No superuser-proof guarantee is claimed against disabling enforcement.

**N5 — executed (lock-path inspection): concurrency remains unexecuted.**

Rule citation still takes the shared rule-row lock used by close's exclusive side; medical activation holds the enrollment before rule citation. Open language exemptions are held FOR SHARE in ID order. Weather citations/corrections use the same observation-key lock in shared/exclusive modes. The new max(receipt dates) floor is used on both law and tariff sides. The frozen race source includes the old close/cite, correction/cite, correction/correction, exemption and medical schedules, barriers, and outcome readbacks.

The inherited subject key deliberately ignores meter but **includes act**. Field visits take the order subject before the execution subject. R2m's plain history query is not itself a consumption lock or a visit-time check; B2 must be resolved before asserting one-use behavior. R2l reads current invoice status without taking an invoice lock in the new clause; the frozen races do not investigate a payment/void writer around that read. I make no prediction here about a complete two-session payment schedule. No additional definite lock-order regression was established from source, and deadlock freedom is not certified. Existing retry obligations still matter. Single-session probes and isolation-gate probes are not substitutes for those races.

**N6 — executed (requirements assessment): limits and the scenarios' deferred work.**

- **L1/L2:** UTC dates and calendar lower bounds for working-day rules are explicit database/core boundaries. L2 is not independently blocking for this schema patch: the format preserves the unit, and the core must reject an originally too-short *working-day* named date permanently, not merely wait until an execution interval has elapsed. That obligation applies to old notice-time terms as well as current execution-time terms. B1 is different: it loses even the calendar bound.
- **L3:** absent service/ground rules are a launch restriction; they do not authorize contradictory citations. S1 becomes operational when additional service laws are supplied.
- **L4/L5:** explicit refusal of loaded sendings addresses r1; absence of a heat advisory remains a core assertion.
- **L6:** a bill-issue-based medical hold still lacks a bill key for the database end-date calculation. Keep this explicit in the core contract; it is not newly solved by later receipt dates.
- **L7:** transaction-start timestamps and UTC day anchoring remain disclosed; the weather fix establishes its stated end-time predicate, not complete suitability at the crew's actual local arrival time.
- **L8:** retaining extra unchecked citations does not excuse B2's actual duplicate-consumption path or the one-visit refusal. The justification must be revisited with R2m.
- **L9:** the execution still lacks debt identity. Rejecting a paid/void notice bill is useful but is not proof that the notice covers all debt grounding the cut-off.

The plan's three 2026-12-30 scenario deferrals do not independently block this patch within the stated division: working-day arithmetic belongs to the core; partial-installment/breach notification semantics belong to plan terms or the pending Kyle ruling; an erroneously recorded break is corrected by a new plan with the old notice excluded by the core. Do not describe these as database-enforced protections. The hour-of-day, reconnection/wrongful-cutoff and other recorded residuals remain outside this patch's declared shapes.

Resolve B1 and B2, run the supplied paired probes, and add regression tests that distinguish setup errors from the predicted behavior before changing this verdict to **ready**.
