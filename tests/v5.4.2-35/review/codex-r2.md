# Codex — v5.4.2-35, review round 2

**Verdict: not yet.** B1 leaves R4j with an undocumented, unbounded owner-history exception. The ordinary application path looks substantially improved. No database test was executed in this review.

## N1 — executed: checksum gate, scope, and evidence convention

Checked the brief against `review-brief-35-r2.md5`: `e1120ec7b3c611a0b0726df9fb1967f0`. Then checked **all 45 entries in its two tables: all matched**, before examining implementation. The six embedded schemas equal the six standalone JSON schemas; all three embedded seed scripts match their standalone files exactly. The three frozen Python files parse with `ast.parse`. The battery has 263 distinct check labels, with no duplicates. These are source checks, not validator or database results.

Reviewed the frozen patch and test sources, law documents, design, inventory, revision plan, DECISION-LOG, AC-70, relevant PATCH-LESSONS, and the specified Kyle rulings in gas-billing-memory. I did not read `opus-r2.md` or `fable-r2.md`. No docker, psql, CI, races, mutation runner, or manifest generator was run. No clone or role was created. Only this review and files in `codex-r2-probes/` were written.

**Executed** means a source inspection/comparison. **Predicted** means unexecuted database behavior. The author should run each probe as owner on a separate fresh clone with frozen r2 applied and clone TEMP revoked from PUBLIC, tally_app and tally_core. Every probe ends in ROLLBACK; every caught error prints SQLSTATE and message with RAISE NOTICE. Probe 02 prints COPY's actual verbose error and `\errverbose`, without treating `LAST_ERROR_SQLSTATE` as evidence of COPY success. Setup failure does not confirm a prediction.

## B1 — predicted: the owner can change the issuance clock R4j trusts after setup has closed

**Source:** frozen patch lines 2455–2462 (`lateness_tariff_on_record`), 2494 and 2517–2522 (the original bill's `first_issued_at` supplies the comparison). In `sql/tu.sql:20610`, `enforce_invoice_first_issued` explicitly exempts a superuser from its write-once check. It checks neither go-live nor `tenant_load_window_open`. `enforce_invoice_immutable` at `sql/tu.sql:38574` does not add `first_issued_at` to its frozen field list. The patch adds no fence to that migration exemption.

[Probe 01](codex-r2-probes/01-first-issued-history.sql) uses the frozen r2 fixture for a utility live since 2025. It creates a tariff now, sets the already-issued June bill's first-issue instant to June as owner, and requires the resulting decision to fail with R4j. An application-role control attempts to change that instant and prints its refusal. The owner then changes only `first_issued_at` to the current transaction's instant and retries the otherwise identical decision.

**Prediction:** the first decision fails with `23514 [R4j]`; the application edit is refused; the owner edit and second decision succeed, with both citations still governed by the original June `invoice_date`. The load window remains closed. No trigger is disabled, function replaced, grant changed, or replica mode enabled. This exercises an existing, explicitly supported migration exception, not the general observation that a superuser can rewrite the schema.

The tariff's own timestamp is better protected: `enforce_rule_row_insert` at `sql/tu.sql:29229` stamps it even for the owner. Protecting that side does not make the bill's comparison instant immutable. The new rule can consequently be reopened by an owner history correction indefinitely after go-live. L8 describes in-flight transactions and calendar history, not this issuance-restamp exception; AC-70 states the late-fee refusal without qualifying it.

**Required:** reconcile the first-issuance migration path with R4j. Preserve a trustworthy original issuance boundary for post-setup decisions, or bound the supported migration exception and explicitly settle its effect on fee eligibility. If unrestricted owner restamping is intentionally trusted, that needs an explicit accepted residual and an accurate contract; it is not covered by the stated seconds-long window. Add the paired rejection/admission regression, including a live tenant and a correction lineage. I am not asking to prevent arbitrary superuser DDL.

## S1 — executed: the frozen Python snapshots still need a reproducible staging contract

My r1 S4 is only partially closed. V4 now accurately says it checks schema IDs and the presence of a hash, referring text equality to lawfiles W4. That correction is good.

The frozen Python files still calculate `ROOT = Path(__file__).resolve().parents[2]`, which here resolves to `tally-utility/tests`. `terms-35-frozen-r2.py` also expects a sibling `battery-35.sql`; mutations and manifest filling target live filenames. The brief describes reported results but does not provide staging/path overrides for reproducing them from these frozen snapshots.

Document the exact layout and dependencies needed to reproduce the frozen bundle without silently selecting live files. This is a reproducibility/documentation issue, not evidence that the author's reported runs failed. I did not execute those scripts. The SQL probes are self-contained and do not depend on this staging issue.

## S2 — executed: cite §7.45's introductory scope paragraph accurately

`payment_due_rules.yaml`'s IOU/cooperative `other` row cites **16 TAC 7.45(1)** for the residential/small-commercial scope. The patch also uses that citation in the customer-class vocabulary. Paragraph (1) is **Continuity of service**; the scope language is in the section's unnumbered introduction. Correct those source pointers, including the seeded document, without changing the intended class split. The [Railroad Commission's chapter 7 publication, page 1](https://www.rrc.texas.gov/media/ykpcxhmr/chapter7-all-effective-april8-2024.pdf) makes the distinction explicit.

This is a citation-quality finding, not a claim that the modeled `other` outcome is wrong. The retained late-fee `other` row now honestly discloses its borrowed 2004 support boundary and incomplete historical reading; that is not a verified effective date for §7.315.

## N2 — executed source disposition; database confirmations predicted: my round-one findings

| R1 item | R2 disposition and evidence |
|---|---|
| **B1: mutable draft child after early check** | The particular counterexample is closed in source: both service queries now require an issued, unvoided child. D7b10/D7b11 in probe 90 test the exclusion. The design now expressly accepts later-issued children not being revisited (L7); this is a narrowed temporal contract, not a new general revalidation mechanism. |
| **B2: calendar replay claimed permanent** | Closed as a contract correction, not an immutable-history implementation. Header L8 and AC-70 require retaining the computed date and acknowledge visibility/backfill effects. Probe 04 retains the owner-backfill example as confirmation of the accepted limitation. |
| **S1: unrelated-service bill raises due-law floor** | Closed in source by `due_date_delay_bill_day`, shared by reader, floor and proof. Probe 90 S10c checks the water-only exclusion; S10d/e add voided/unissued exclusions. |
| **S2: unknown forms with numeric payloads** | Closed for the capped/minimum comparisons reported: extraction now whitelists known amount forms. Probe 90 F1c2, F2l2/F2l3 and F3b2 exercise unknown forms carrying numbers. Delegation and no-limit branches still intentionally rely on schema validation for the document language. |
| **S3: IOU/cooperative late-fee delegation overclaims** | Closed by withholding residential and small-commercial rows pending Kyle's answer. K2/K3/K8 in probe 90 check the withheld coverage. The due-row notes now reflect Kyle's answer 18 and mention §7.45(2)(E). The historical-date caveat remains explicit. |
| **S4: V4 label and frozen reproduction** | V4 closed; snapshot staging remains S1 above. |
| **N2: carried invariants and ports** | Rechecked as described in N5. |
| **N3: roles, isolation, statement shapes** | Revisited against r2; author-run evidence is probes 02, 03 and 90. |
| **N4: delay and L5** | L5 now distinguishes a real law gap from a successor that says no delay. Probe 04 supplies both cases. No claim remains that a close universally causes an error rather than a no-delay answer. |

The plan does not explicitly account for the remaining frozen-runner part of my S4; it should not be silently treated as closed.

## N3 — predicted: requirement and lifecycle checks

[Probe 90](codex-r2-probes/90-frozen-battery-diagnostics.sql) is the frozen r2 battery with **diagnostic notices added to its exception handlers only**, plus an execution preamble. Its assertions and fixtures are otherwise unchanged. It is supplied for the author to execute, not presented as 263 reviewer-observed passes.

- **F1–F3:** the source separates minimum due days, late-fee caps and plan penalties. The comparison branches cover monthly versus one-time amounts, yearly ceilings, repeating full-balance fees, exemptions, flat amounts that cannot be ranked against percent caps, and explicit no-fee/no-penalty terms. The F groups in probe 90 cover boundaries and unknown forms. Utility-error applicability and actual charged amounts remain AC-70 core obligations.
- **R1:** the two calendar tables use a per-utility/day advisory key, a named live predecessor, unique predecessor indexes, and a retry for an inverted correction timestamp. Probe 90 C checks corrections and missing-calendar errors; probe 04 checks L8. No calendar replay guarantee stronger than L8 is established.
- **R2/R3:** the shared helper handles named lineages and standing coverage, including corrections issued later than their original and corrections moved to another premise. End filtering uses the recorded UTC day, not `occurred_on`. The reader takes the later of printed and delayed dates. Probe 90 S3f/g, S4b–g, S8f/g and S10 cover these new branches. The helper defines candidate coverage; the reader additionally filters proof, end visibility and request deadline. The floor intentionally reasons about historical reads, and the proof can lock a conservative superset. These three callers are not literally identical whole predicates.
- **R4:** the original's `invoice_date` is the governing day; its first-issue instant separately controls recording order. Future governing dates are refused. Comparisons at use read the cited historical law, rather than simply substituting today's law. [Probe 05](codex-r2-probes/05-historical-law-and-plan-lifecycle.sql) adds a positive control: an older bill under the old law with a later, tighter successor. Probe 90 D covers multiple services, general lines, corrections, setup and paired citations. B1 qualifies the owner path.
- **R5:** source stamps `rules_cited_on`, preserves it on unrelated term edits, and rechecks pending citations at ordinary activation against the later day. Floors count an activation event, rather than a merely pending or canceled-before-activation plan. Probe 90 P5a–h covers withdrawal, backdating, future starts, comparisons and setup imports. The existing -33 transition graph has no pause/reactivation route; dates and terms are fixed after leaving pending. Probe 05 attempts a date move, repeat activation and pause and reports the errors. A history load remains exempt from the ordinary pair requirement; its M2/M3 controls are inherited, and R5c precedes the load return when a row is cited.

[Probe 02](codex-r2-probes/02-savepoint-copy-load-roles.sql) adds released-savepoint citation assembly, uncited COPY under replica mode with immediate constraints, a post-go-live owner plan load, and a tally_core write control. [Probe 03](codex-r2-probes/03-isolation.sql) supplies REPEATABLE READ and SERIALIZABLE calendar controls. Source uses the same top-level `txid_current()` on both sides of R4h; savepoints are not separately identified transactions. These predictions are not an exhaustive measured role/isolation/statement-shape cross-product.

## N4 — executed source analysis; runtime checks predicted: locks and close floors

The close/citation handshake remains -17's `rule_row_cite`: READ COMMITTED, shared advisory rule-row key, then an in-force reread. Calendar writes and delay events explicitly pin READ COMMITTED. Citation insertion delegates that pin to `rule_row_cite`; plan writes and activations first pass through -33's guarded enrollment locks. The added deferred decision check is scheduled only for an eligible late fee, and all three new guards on older tables are declared ENABLE ALWAYS.

Source order is collections subject before cited rows; enrollment before plan law/tariff; delay-request advisory key before proof's law rows. Proof enumerates distinct invoice days in ascending order. [Probe 06](codex-r2-probes/06-proof-law-locks.sql) supplies a request covering bills under two law rows and prints their floors, advisory keys and held locks. It is a single-session inventory, not a wait/retry test; its fixture closes the old row itself and therefore also holds that row's exclusive lock.

I found no new definite opposite-order cycle in those isolated paths. This does **not** establish deadlock freedom: request creation may already hold the request-day law before proof visits earlier bill days, and caller transactions can close or cite several rows. Day-order traversal alone is not a global lock-order proof. The existing requirement to retry `40P01` remains material. The source race legs LR7–LR9 exercise request/proof versus closes, but I did not run them or infer observed waits from their code.

The late-fee floors use the cited governing date; plan floors use the later judgment date only after activation. The due-law floor now filters candidate services/issuance/voids through the shared coverage definition and historical-end logic. L5 still leaves issue versus close unordered. Probe 04 demonstrates the specified gap/successor alternatives sequentially; it does not claim a reproduced race.

## N5 — executed source comparisons; database regressions predicted: earlier properties and ports

Extracted the carried `assert_collections_guard_invariants` and `assert_enrollment_guard_invariants` definitions and compared them with the latest definitions in `sql/tu.sql`, stripping only manifest arrays: **both remaining bodies match**. The six rule tables' grants are now included in -35's table manifest. The five new tenant record tables have forced RLS in their declarations; app grants are SELECT/INSERT and core grants SELECT. Probe 90 V/H supplies author-run checks for these declarations and the -17/-26/-33/-34 invariants.

The five port diffs add applicable profiles, tariffs and citations. No original assertion is deleted. Their only removed executable lines are the two plan-term constructors replaced with constructors carrying the new citations. The -26 battery's pre-TRUNCATE flush avoids a pending-trigger error masking its retention check, and its final flush covers later decisions. The -26 race helper's added `return 0` preserves its success status for non-late-fee calls after adding a conditional citation branch. These are faithful source adaptations; they are not execution evidence.

The -34 change is its promised COMMENT correction, separating retirement of an effective version from retirement before its first day. I found no separate source change weakening its enforcement. The new plan trigger sorts after -33's row/event guards; the collections trigger's WHEN excludes unrelated notice decisions. Probe 90's H group is the supplied regression evidence to run. Owner timestamp trust in B1 is an existing property newly relied upon by R4j, not a claim that -35 changed -10's guard.

## N6 — executed source review; associated database cases predicted: law and L1–L9

The [official chapter 182 text](https://tcss.legis.texas.gov/resources/UT/htm/UT.182.htm) supports the age threshold, residential/entire-premises conditions, 25-day delay and named/standing choice. Its Title 2 exclusion is consistent with the saved Kyle answer 18 used by this design. The saved §7.45 text and [RRC publication](https://www.rrc.texas.gov/media/ykpcxhmr/chapter7-all-effective-april8-2024.pdf) support the modeled due-day minimum and deferred-plan terms, with the stated scope/order qualifications. The RRC PDF identifies itself as effective April 8, 2024; this is a source comparison, not a certification that no later amendment exists. I do not resolve Kyle's open prompt-payment-discount question. S2 corrects one inaccurate pinpoint citation.

The 17 seeded rows and withheld classes match the r2 design in source. District/county minimum days remain unverified; governmental rows remain absent; city rules remain explicit delegation. Probe 90 K/F supplies the corresponding database checks. No value should be invented to fill those deliberate gaps.

- **L1/L2:** UTC database days and no amount calculation are explicit boundaries; no additional blocker found.
- **L3/L4:** all services need pairs, but one service may support the bill's fee. Probe 90 D7 checks this distinction. The core still chooses the charged lines.
- **L5:** accurately narrowed to gap versus successor, plus voided-bill history; operational readers must stop on P0002. Probe 04.
- **L6:** the protective late-request/correction policy is explicit. Probe 90 S.
- **L7:** parent delay propagation, subsequent child issuance, and independently found service/state membership remain accepted limits of an unfinished parent/child model. Closing r1's specific draft-child case does not finish that model.
- **L8:** acceptable as the revised retention/replay contract, with owner calendar loads acknowledged. It does not describe B1's separately mutable issuance clock. Probe 04 confirms the calendar case; probe 01 addresses the latter.
- **L9:** withholding the protected-class IOU/cooperative rows is the appropriate source-review disposition pending Kyle; it is not permission to infer delegation. Probe 90 K3/K8.

The reported strict applies, validator agreement, 165 mutation catches, 15 race legs and 64 CI steps remain **author-reported**, not reviewer-reproduced. Next: run probe 01 first, retain its full control and outcome diagnostics, settle B1, and run the remaining probes against the frozen revision. An unexpected probe result should be investigated before treating any predicted conclusion as a pass.
