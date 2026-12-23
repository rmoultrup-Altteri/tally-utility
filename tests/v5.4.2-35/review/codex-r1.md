# Codex — v5.4.2-35, round 1

**Verdict: not yet.** Source-only review. No database behavior below was executed. B1 needs a fix; B2 needs either an enforceable replay contract or an explicitly accepted, accurately bounded residual.

## N1 — executed: checksum gate and review boundaries

Before examining implementation, I checked the brief against `review-brief-35-r1.md5`, then every entry in both tables: **46 of 46 matched**, including the brief (`d087d0d106d7d349c7ae8707e0720eaf`). Reviewed the frozen sources, the law files in place, the design/inventory, DECISION-LOG, AC-70, relevant PATCH-LESSONS, and the specified Kyle rulings in gas-billing-memory. No other reviewer's files were read. No docker, psql, CI, races, mutation runner, or database-backed manifest generator was run. No clone or role was created.

“Executed” here means a local source check, never a database test. All SQL evidence is supplied in [codex-r1-probes](codex-r1-probes/), for the author to run as owner on separate fresh clones with frozen r1 applied and clone TEMP privileges revoked. Each SQL file ends in ROLLBACK. Caught errors print SQLSTATE and message. Probe 06 prints COPY's own verbose error and `\errverbose`; it does not infer success from LAST_ERROR_SQLSTATE.

## B1 — predicted: an early citation check can be invalidated by a consolidated child's subsequent edit

**Evidence:** frozen patch lines 2348–2355 and 2387–2391 collect live children using `parent_invoice_id` and `status <> 'void'`; they include draft children. Lines 2440–2443 queue the completeness check only on insertion of the decision. No check is queued by a child's line change or attachment. Existing invoice immutability protects an issued invoice's own fields, not a draft child's service set (`sql/tu.sql`, `enforce_invoice_immutable`, particularly its draft/held early return).

[Probe 01](codex-r1-probes/01-consolidated-after-immediate.sql) constructs an issued consolidated parent with gas lines and a live draft gas child. As tally_app, it writes the eligible decision and both gas citations, flushes constraints, changes the child's line to water, and flushes constraints again. Predicted result: the eligible parent decision remains with zero water citations even though the exact service query used by R4 now requires them. All mutations occur in the same transaction; no concurrent timing or privileged trigger alteration is needed. The probe prints the resulting service and citation count before rollback.

This violates R4's commit-time requirement and the brief's explicit “bill whose lines change after” case. It is not covered by L2 (amounts), L4 (one service may carry the fee), or L7 (senior delay does not propagate to parents).

**Required:** make the service set relied upon by a checked decision stable, or arrange revalidation for every mutation that can change it. Cover child attachment, draft-line service changes, and removal/void of the only fee-supporting child, including after `SET CONSTRAINTS ... IMMEDIATE`. A concurrency fix also needs the decision/child writers to participate in the same ordering mechanism; a second uncoordinated SELECT is insufficient.

## B2 — predicted: the calendar does not meet the stated “past read repeats for ever” contract

**Evidence:** frozen patch lines 1782–1813 only compare a correction's stamp with the row it supersedes. Lines 1992–2006 select by caller-supplied knowledge instant. Lines 2526–2527 install `stamp_log_created_at`, whose existing superuser branch preserves supplied timestamps (`sql/tu.sql:37336`). There is no calendar history-load window or watermark.

[Probe 02](codex-r1-probes/02-calendar-history.sql) reads Thanksgiving at November 1, then inserts an owner history row stamped October 1 on a tenant already live since 2025, and repeats the identical read. Predicted result: open becomes closed. It is a first exception entry, so the correction timestamp check is irrelevant. This is an ordinary supported owner history-write path, not disabling a guard. The probe uses two distinct read statements and rolls everything back.

Separately, the timestamp-start/commit-visibility limitation already described in PATCH-LESSONS `history-stamped-at-xact-start` still applies to the source design. That lesson explicitly acknowledges the in-flight-writer limitation; preventing inverted correction timestamps does not establish immutable historical answers. I have not executed a concurrent reproduction and do not present one as measured evidence.

**Required:** distinguish settled recorded history from a replay of what a reader actually saw. If accepting the existing temporal limitation, state it in R1, the patch's limits and the application contract, and bound operational owner backfills. If exact replay is required, retaining only a wall-clock instant is insufficient under this implementation. Do not claim that switching one timestamp to `clock_timestamp()` alone solves commit visibility.

## S1 — predicted: the due-law close floor counts bills the reader excludes

**Evidence:** `payment_due_rule_close_floor`, frozen patch lines 2177–2183, expands a standing request to later bills at the same premise without filtering their services. `invoice_due_date_as_of`, lines 2080–2083, does require the request's service for later, unrelated bills.

[Probe 03](codex-r1-probes/03-close-floor-service.sql) creates a standing gas request for customer c5, whose last gas bill is December 16, and a water-only December 22 bill. Predicted results: the water bill retains its printed January 6 due date; the gas law floor nevertheless advances to December 22; closing that gas law on December 22 is refused. This is an unnecessary restriction on law maintenance, not an undercharge/overcharge claim.

Use a shared definition of covered bills, or explicitly justify any conservative superset. Audit the other differences too: the floor does not apply the reader's request-deadline test, and it reasons about historical coverage using bill creation time while the reader has no corresponding bill-created-at predicate. I have not elevated those additional differences to independently demonstrated findings.

## S2 — predicted: unknown-form tests establish missing-number rejection, not unknown-kind rejection

**Evidence:** frozen patch comparators at 1559–1691 derive numeric fields without whitelisting tariff kinds. Battery F1/F2/F3 unknown-form cases omit the numeric field the existing implementation reads.

[Probe 05](codex-r1-probes/05-comparator-unknown-form.sql) supplies an unknown due kind with `days:15`, an unknown fee amount kind with `percent:1`, and an unknown plan-penalty kind with `percent:1`. Predicted result: all three return an empty violation array under the corresponding numeric caps/minimum.

The v1 schemas exclude these documents, so this is **not a demonstrated stored-tariff bypass today**. Nevertheless, the direct comparator tests and their mutation claims overstate forward-safe refusal. Either explicitly reject unknown kinds before extracting numbers, or narrow those test labels and document reliance on the schema version. Add unknown-with-number cases, not just unknown-without-number cases.

## S3 — executed source finding; predicted database consequence: qualify the blanket Texas late-fee delegation

The investor-owned/cooperative late-fee YAML delegates every class using §7.315(d)(1)(A). That provision supports inclusion of late charges and prompt-payment provisions in filed tariffs; it is not by itself a finding that no other provision constrains either form. [Section 7.45(4)(B)](https://www.law.cornell.edu/regulations/texas/16-Tex-Admin-Code-SS-7-45) separately addresses a 5% prompt-payment discount within ten days, with an existing-order/ordinance exception. The model explicitly distinguishes `forfeited_discount` from `penalty`, but the seeded delegation does not distinguish their legal treatment. The inventory itself lists this provision.

[Probe 04](codex-r1-probes/04-iou-prompt-discount.sql) measures the consequence: an investor-owned residential tariff with a 10% forfeited discount and no evidenced exception is predicted to be admitted. The database cannot establish the legal conclusion. Resolve and record whether the prompt-discount provision constrains this modeled form, including its percentage basis and timing; do not mechanically apply a blanket 5% penalty cap.

Two source-note corrections also deserve attention:

- Kyle's November 5 answer 18 says the §182.005 Title 2 exclusion does not reach gas. The residential IOU due-row note presents universal coverage as a protective choice instead. Its data reaches the protective result, but the rationale should reflect the actual ruling rather than suggest an unmodeled gas exclusion.
- The late-fee YAML admits borrowing July 12, 2004 from §7.45 without reading §7.315's history. The published [§7.315 history](https://www.law.cornell.edu/regulations/texas/16-Tex-Admin-Code-SS-7-315) gives adoption in 2002 and later amendments. This does not justify automatically moving the row to 2002 without historical-text review; it does require distinguishing the chosen supported-history boundary from the cited section's effective date.

The statutory-site request did not return the chapter text, so the ch. 182 comparison used the repository's saved official text plus Kyle's ruling. I do not claim a comprehensive current-law certification.

## S4 — executed: two test/reproducibility labels need narrowing

Battery V4 says the registered schemas match the committed files' “ids and hashes.” Its expression checks an ID and the *format* of a schema hash; it never compares that hash to a file-derived expected value. I independently parsed and compared all six embedded JSON schemas to the six frozen law schemas: they match. That source check does not strengthen V4's assertion. Have V4 compare actual expected digests, or rename it and point to the separate lawfiles check.

The frozen Python copies retain `Path(__file__).resolve().parents[2]`, intended for their original directories. In the review directory that resolves to `tests`, not the repository root. `terms-35` also looks for sibling `battery-35.sql`; mutations and manifest filling target live paths. These files are review snapshots, not directly runnable frozen reproductions as placed. Document staging/path overrides before citing their results as runs of this frozen bundle. I only AST-parsed them; I did not execute them.

## N2 — executed source comparisons; predicted regression behavior: earlier patches and the five ports

I extracted the carried -26 and -33 invariant definitions and stripped only their marked manifest arrays. Both remaining definitions are identical to their latest definitions in `sql/tu.sql`. The six embedded schemas also equal their standalone JSON documents. All three frozen Python sources parse with Python's AST parser.

The five port diffs add profiles, fixtures and citations. Their only removed executable lines are the two plan-term constructors replaced with constructors that include citations. No original assertion is deleted. The -26 battery explicitly flushes the new deferred trigger before testing TRUNCATE, so a pending-trigger error does not mask the intended retention error; it also adds an end flush. These are faithful source-level adaptations, not evidence that the ports ran successfully.

For author-run regression evidence, [probe 90](codex-r1-probes/90-frozen-battery-diagnostics.sql) is the frozen battery with diagnostic notices added to exception handlers. Its H checks include -17, -26, -33 and -34 invariants. I found no separate source-level weakening of those existing invariant bodies or the version-guard comment requirement. I do not promote the author's reported 229 checks, 131 mutations, 14 race legs or CI result to reviewer-executed results.

## N3 — predicted: role, isolation, shape and lifecycle review

The following are predictions to confirm using [probe 06](codex-r1-probes/06-savepoint-copy-load-roles.sql), [probe 07](codex-r1-probes/07-isolation.sql), and probe 90; none is a measured pass:

- R4's `recorded_txid` compares the stamped `txid_current()` with that same top-level identifier. Savepoints are not independent transactions. Probe 06 records the decision and citations across released savepoints and checks equality.
- The new trigger declarations are ENABLE ALWAYS, including the deferred check. Probe 06 attempts an uncited COPY under replica mode with immediate constraints and prints the actual COPY error. Regular INSERT/INSERT SELECT and multi-row citation coverage are in probe 90. B1 is the uncovered post-check mutation shape.
- The five tenant-record tables have forced RLS, tally_app SELECT/INSERT and tally_core SELECT; the vocabulary is read-only to both. Probe 90 exercises tenancy and grants; probe 06 directly checks a core-role write refusal. PUBLIC is revoked in source. Owner bypass of RLS does not remove the ALWAYS business triggers; the owner's timestamp exception is B2.
- Citation locks use -17's READ COMMITTED guard and shared rule-row advisory lock, followed by rereading validity. Calendar/event writers have their own READ COMMITTED checks. Probe 07 supplies REPEATABLE READ and SERIALIZABLE calendar cases; probe 90 supplies ordinary rule-citation cases. The frozen race source has RR citation/calendar/event legs. No non-RC execution was performed here.
- R5's terms guard follows -33's enrollment lock; activation rechecks the cited rows against the current start date. Probe 90 P cases cover missing pairs, wrong applicability, changed pending start dates, and fixed activated terms. Probe 06 attempts a superuser history activation after go-live. The exemption itself does not delete -33's existing load-window guard.

Source tracing shows the expected order: collections subject before cited rule rows; enrollment before plan rule rows; delay request advisory lock before proof's rule citation. I found no specific new opposite-order cycle in those single-subject paths. This is not a deadlock-free certification of arbitrary multi-subject transactions. In particular, B1's child writers are outside the completeness handshake. The supplied frozen races test selected wait directions, not that missing handshake or immutable historical reads.

## N4 — predicted: delay reader and L1–L7 disposition

Probe 90 S cases are the executable evidence requested for named/standing requests, proof and end events, corrections, printed-date lower bound, wrong tenant/premise, late requests and rule floors. The source uses the lineage root for coverage/end comparisons, the correction's own invoice day for the delayed date, and `greatest` with the printed date. The customer's class, actual fee amount, program exemption and utility-error penalty exclusion remain application responsibilities under AC-70; this patch is not a fee engine.

- **L1:** the UTC/local-day split is explicit; no additional blocker found in source.
- **L2:** checking cited rules rather than the charged sum matches the stated boundary.
- **L3:** missing water law is an intentional stop, not permission to omit water citations. B1 defeats the promised completeness boundary after an early check.
- **L4:** one fee-supporting service is the settled design; the other services still need pairs. Probe 90 D cases cover the intended mixture.
- **L5:** [probe 08](codex-r1-probes/08-l5-law-gap-and-successor.sql) closes the old due-law row and then issues another bill covered by an existing request. With a genuine gap, P0002 is predicted. It then supplies a hypothetical successor with no delay: the same reader is predicted to return the printed date. Thus the header's “never answers no delay” explanation is conditional on an actual coverage gap, not a universal property of close/issue ordering. The successor is synthetic, not a proposed Texas legal row. Document that distinction; do not fall back on a caught P0002. No race was run.
- **L6:** the protective late-request/correction policy is explicit and tested in the frozen battery; no separate objection.
- **L7:** parent delay propagation is explicitly deferred. That does not waive R4's already-promised parent service coverage.

The immediate next step is author execution of probes 01–08 and 90, retaining their full errors/results, followed by a frozen revision addressing B1 and settling B2. A setup failure is not confirmation or refutation of a finding; the probes are unexecuted review artifacts.
