# Codex — v5.4.2-34, round 1

**Verdict: not yet.** Source-only review, 2026-12-22. Four predicted blocking findings follow. No database result below is represented as executed.

## Evidence and scope

**N1 — executed (source checks): freeze verified before review.** All eight frozen files and the brief match:

| File | Verified md5 |
|---|---|
| patch-34-frozen-r1.sql | b46b87e9cc0902036cad56dd2d334a67 |
| battery-34-frozen-r1.sql | 05c92a539e48797ca07cce4d0c08b431 |
| communications-34-frozen-r1.sh | 3fe6058677a2d5241121efd899b189d3 |
| fill-manifest-34-frozen-r1.py | daa8f0c2ab7a95728797d0cca75f5ef0 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |
| battery-26-for-34-frozen-r1.sql | 35e85bcf850e44f3d7fdad3b3df33b36 |
| collections-26-for-34-frozen-r1.sh | 3c877f7b180b5cc0859160b533e26495 |
| battery-33-for-34-frozen-r1.sql | b2e1cc3f9b7111239d548837b0b022c5 |
| review-brief-34-r1.md | 60739c71211b0af0d1cf879543f233bb |

Read the design, inventory, the December 21 DECISION-LOG entries, the applicable supplied Kyle rulings, PATCH-LESSONS index and relevant sections, mirrored functions, frozen tests and port diffs. No `opus-*.md` or `fable-*.md` was read. No docker, psql, ci.sh, battery or race was run. The reported strict applies, 158 checks, 18 race checks and earlier CI results remain the author's evidence, not my reproductions.

Probes, all **unexecuted**, run as owner on a fresh disposable clone with frozen r1 applied and end in `ROLLBACK`:

- [01-functional.sql](codex-r1-probes/01-functional.sql): B1–B3, S1–S2, retirement, loads and explicit invariant calls.
- [02-consent-time.sql](codex-r1-probes/02-consent-time.sql): B4 temporal unit fixture. This plants timestamps as owner, restores the guards, then exercises the real election guard as `tally_app`. It is **not a two-session reproduction**.
- [03-controls.sql](codex-r1-probes/03-controls.sql): direct/replica/role controls, pre-delivery gate, void, multi-row and writable-CTE sends, S3, lapse controls and historical-bill readback.
- [04-concurrency-audit.sql](codex-r1-probes/04-concurrency-audit.sql): read-only function-source audit and missing race specifications. **Not an executable race reproducer.**

The executable probes print SQLSTATE and message for every caught error. Setup errors remain fatal through `ON_ERROR_STOP`; an unsuccessful setup is not evidence of a product finding. No COPY probe is included, and no inference uses `LAST_ERROR_SQLSTATE`.

## Blocking

### B1 — predicted: a later manual setting changes the rule for an earlier arrival

**Source:** patch 812–834, 874–878; `tu.sql` 13050–13092. **Authority:** December 21 DECISION-LOG: the setting is read as of arrival so a later change does not reopen past visits.

The reader selects the greatest `effective_from <= arrival`, breaking ties with `seq`. The existing history-source guard expressly permits direct `manual`/`backfill` rows and backdated `effective_from`. -34 adds a type check, but no rule preventing a later history row from changing the requirement for an already recorded arrival, and no synchronization with visit recording.

Probe B1 first attempts an otherwise valid execution without a notice under the unset/required default. It then adds a manual false setting dated yesterday and retries the same execution. Predicted: first refusal `[N2a]`, then admission. A later manual true row dated before the same arrival changes the reader's answer again, while the recorded visit still has no notice.

**Fix:** make this setting's historical authority agree with the ruling. Protect past decisions against later history insertion, including manual/backfill rows and long-running transactions; coordinate the setting writer and visit reader. Do not merely validate the JSON boolean or exclude one `change_source` label. Retest both enabling and disabling, including simultaneous writers.

### B2 — predicted: a valid notice cannot be logged after its decision is superseded

**Source:** patch 757–799; `tu.sql` 57022–57033. **Authority:** design N1: the communication is the act; the dunning row logs that act.

-34 validates the communication against the live decision, then requires the dunning row to cite that communication and decision. But -26's unchanged `enforce_dunning_event()` still excludes `shutoff_notice_sent` from `v_log`. It therefore calls `collections_act_check(..., p_live = true, ...)` again when logging the notice.

Probe B2 records a valid notice under DN, records successor DN2, then logs the already recorded notice under DN. Predicted: `[A4] is superseded`. Changing the log to DN2 cannot repair the flow: N1b requires the communication's DN. This prevents a faithful delayed log and its stage projection.

**Fix:** carry forward the dunning guard's semantics as well as its manifest. Distinguish the already checked notice act from its log, retain subject/communication binding, and settle which date the log records. Add the notice → successor → log case, including a successor that blocks further acts.

### B3 — predicted: a third-party copy's delivery becomes the customer's bill confirmation

**Source:** patch 655–666 and 689–701. **Authority:** B3 and L5; copies are separate recipient records.

The attempt-count query excludes `copies_communication_id IS NOT NULL`. The failure and confirmation queries do not. A copy's own event does not trigger projection, because `communication_project_bill()` excludes copies, but a later primary event refreshes the bill using **all** its bill communications' outcomes.

Probe B3 sends a bill and a copy to the landlord, records delivery of only the copy, then records `vendor_accepted` on the original. Predicted: the bill acquires `delivery_confirmed_at` despite having no delivered original. The analogous bounce contaminates `delivery_failed_reason`. The delayed refresh makes the answer depend on an unrelated later event.

**Fix:** consistently select the same recipient population for attempts, failures and confirmations. Add copy-only delivery/bounce followed by a primary refresh, and verify the original remains unconfirmed/unfailed.

### B4 — predicted: an older transaction can elect email after a committed withdrawal

**Source:** patch 1070–1075, 1142–1161, 1173–1177. **Authority:** P3 / Kyle R-6; PATCH-LESSONS `as-of-now-is-not-committed`.

The election tests consent at `pg_catalog.now()`, the election transaction's start. An election transaction E can begin before withdrawal W, touch the customer only after W commits, and still exclude W from `customer_consent_live()` because W's `recorded_at` is later than E's start. A row lock does not change that timestamp predicate. CM5 starts the withdrawing transaction first, so it does not cover this order.

Probe 02 models exactly that visible timestamp relationship with owner-only fixture stamps. Predicted: email election admitted; consent at E's start is true while consent over all visible history is false. It does not prove the real lock schedule; run that schedule separately before closing this finding.

**Fix:** enforcement must consult current visible consent under the customer serialization rule, rather than historical consent at transaction start. Preserve explicit historical reads for callers asking historical questions. Also address REPEATABLE READ election: that guard has no isolation pin, and a withdrawal while the customer is already on mail need not rewrite the customer row. Add older-election/newer-withdrawal and the reverse timing cases.

## Should fix

### S1 — predicted: L6 checks insertion order, not both directions of event chronology

**Source:** patch 621–631. **Probe:** 01, S1.

Record delivery at day 2, then receive a delayed bounce report timestamped day 1. The second insert has no check against the existing delivery. Predicted: both remain, describing a delivery after a bounce. The existing E1e/E1j and CM4 test the opposite report order only.

If L6 is meant to constrain `occurred_at`, check the reverse arrival order too, under the same customer lock. If the intended rule is only “never insert a delivery once any failure is recorded,” say so explicitly; that is a materially weaker statement about outcomes.

### S2 — predicted: withdrawal's unconditional paper fallback was narrowed without a recorded ruling

**Source:** patch 1173–1177. **Probe:** 01, S2. **Authority:** design P3 and Kyle's coda R-6: withdrawal always succeeds and forces mail.

Two concurrent or repeated grants of the same scope/channel are representable. Withdraw one after electing email: the remaining grant prevents the fallback UPDATE. Predicted: withdrawal succeeds and election stays email. The function comment describes this exception, but the design/ruling does not.

Either make the operation represent withdrawal of the customer's channel election and force mail as specified, or obtain and document an explicit grant-specific withdrawal interpretation. Include overlapping `all`/`bills` grants, repeated grants and wrong-scope/channel controls.

### S3 — predicted: several battery checks can pass without testing their labels

**Source:** battery 315, 549–551, 591–592, 608–609. **Probe:** 03, S3, plus direct invariant calls in 01.

V5/H4/H5 use `invariant() IS NULL OR true`. The expression is unconditionally true and is not a reliable way to require evaluation of the invariant. Probe S3 disables a required trigger inside a savepoint and compares the battery expression with a direct invariant call. Predicted: the former succeeds while the latter reports `0LP01`. Use standalone calls or `PERFORM`.

P4b checks only that *some* preferred-language history exists; the new customer INSERT already creates such a row. It does not prove the subsequent change to Spanish was logged. Assert old/new values, effective time and row-count change. N3g casts `now() - 5 days` to session-local `date` while the contract says UTC; use the explicit UTC conversion. These are source-level test deficiencies even if the author's current session makes the checks pass.

### S4 — executed (source audit): concurrency coverage is incomplete; do not certify the lock order from CM1–CM9

**Evidence:** patch 644–675, 232–306, 1142–1161; race CM1, CM4, CM5, CM8, CM9. **Probe/audit:** 04 (source output and schedules only).

Three gaps require actual races:

1. `project_bill_sending()` computes aggregates **before** its invoice UPDATE acquires the bill lock. Sendings acquire the bill lock earlier; outcomes acquire the customer lock earlier. CM1 races two sendings and CM4 two outcomes; neither covers a sending versus an outcome on the same bill. Compare the final projection with the actual record after a waiter resumes.
2. T2e's version-end check reads communications, but the version-update guard does not pin READ COMMITTED. A sending holds a version SHARE lock and does not rewrite the version. Race a version-end UPDATE with an older REPEATABLE READ snapshot against the sending, including the wait case.
3. Election's snapshot and transaction-start issues are not covered by CM9, which pins only communication, outcome, consent and format-need inserts. Include election itself.

The header's “every writer retries 40P01” is a reasonable deadlock recovery rule, not evidence of consistent ordering or fresh reads. -26 takes a subject lock before the bill in dunning; -33 takes enrollment/predecessor locks before the customer. Test composed transactions that take these resources in reverse order, and retry whole transactions. A retry rule does not repair stale aggregate computation or timestamp filtering. I am not claiming these schedules were executed or that every such interaction has been proved safe.

## Other requested conclusions

### N2 — predicted: retirement preserves bytes but releases the historical bracket

**Source:** patch 184–185, 291–303. **Probe:** 01, N2.

The exclusion is deliberately `WHERE status = 'approved'`. Retiring an approved version permits another approved version to overlap its former bracket. This does not edit the retired wording or change a communication's explicit variant link. It meets the literal “two approved versions” requirement, so I do not call it a blocker. If CI-094 is intended to identify one historically authorized wording by template/date alone, the design needs a stronger invariant. The probe makes that distinction reviewable.

### N3 — executed (source audit); controls predicted: design coverage and earlier patches

The source has the required seven tables, approval stamping, frozen variants and bill-message updates, append-only records, channel vocabulary, explicit format/language, customer subject checks, N1/N2/N3 links, preferences and mail default. This is substantial implementation of the intended design; B1–B4 prevent a ready verdict.

- **-05 / B1:** the bill-send guard contains the exception gate, held/draft/void exclusions and image-hash equality. The older invoice transition gate remains. Probe 03 C4/C5/C8/C9 covers the principal refusals and sealed void path; these are not executed compatibility results.
- **-13:** the port changes the fixture's status from sent to pending under replica mode. Its tests need an issued bill, not a delivery fact; the frozen file has no remaining status-sent assertion to weaken. No expectation or refusal was removed in the diff.
- **-21 / retention:** application UPDATE/DELETE grants are absent on the record, and ALWAYS append-only/no-truncate triggers are present. Template tables lack application DELETE grants. Probe 03 covers representative app, core and owner-replica operations; 01 explicitly calls the retention/seal invariants. Arbitrary owner DDL is not an application boundary.
- **-25:** no dispute guard body is replaced. The communication checks a named dispute's tenant/customer. The dispute invariant is called explicitly in 01. This is not a proof of all dispute workflows.
- **-26:** the port adds readings and an explicit setting-off fixture to keep earlier tests about their original rules, with new off/on/off checks. Its old expectations are preserved. B2 is the substantive integration error; merely refilling the manifest cannot catch it.
- **-33:** the fill reads no communication when the user setting is empty; N3 validation follows -33's guard. The fill intentionally turns an otherwise missing notice reference/date into a supplied pair, and overwrites an explicit date with the cited communication's UTC date. That is the design's normalization, not by itself a protection bypass. Probe 03 N6 tests both a wrong-kind notice (including rollback of -33's earlier status move) and a valid filled lapse. The -33 port retains old no-reference/same-day/no-date refusals and adds the actual communication link.
- **Customers / imports / -15 / -19:** source search found no mirrored SQL customer-creation path explicitly writing electronic delivery in these patches. Omitted delivery method uses the new mail default. Explicit electronic creation is deliberately refused, including owner creation; consumers importing an explicit legacy election need a documented workflow. External import/API code was not certified by this SQL review.
- **Bill lifecycle writers:** the mirrored void, hold/release and dunning functions inspected do not directly write the newly protected delivery columns or set status to sent. The depth fence admits nested invoice updates; I found no existing nested writer that sets these fields from caller data. Probe 03 includes direct app writes, replica mode, multi-row and writable-CTE cases. COPY and a complete runtime role/isolation matrix remain unexecuted/uncovered, not assumed passing.

### N4 — executed (source checks): invariant carry-forward is faithful, with runtime verification outstanding

A read-only Python comparison of the frozen carried functions with `tu.sql`, stripping only marked lists, found **both -26 and -33 bodies identical outside lists**. All **29 function-body md5s** listed in -34's own invariant matched the effective source bodies. This did not run the fill script or connect to a database.

The added trigger/column entries follow the port's additions. The new invariant checks exact triggers on the seven new tables, pins its named older-table triggers, table grants/RLS/policies, columns and communications indexes. It is not an exact inventory of every trigger or default on every older table; do not describe it that way. The owner-only final calls and the probes remain necessary to verify catalog rendering, ACLs and every refilled list on the target PostgreSQL version.

### N5 — executed (source inspection); load behavior predicted: section M backfill exists

Patch **1287–1301** explicitly inserts a bill communication for each invoice with non-null `sent_at` and matching nullness of `pdf_url`/`pdf_sha256`. It disables enforcement and projection for that migration, marks the rows `is_load`, leaves recorder null, states that the address was not recorded, and restores both triggers ALWAYS. The backfill is not missing.

It includes statuses other than sent, does not recompute old delivery projections, and skips a half-populated image pair. That is migration approximation requiring a pre-apply population audit, rather than proof that old projections already equal the new record. Probe 03's final readback inventories the chosen clone; it cannot replace a pre-apply fixture test with historical rows.

For ordinary later loads, `tenant_load_window_open` restates the -33 cutover/closure rule. Probe 01 N3 covers open-window owner loads with/without a recorder and a closed-window load. Unlike the internal migration, ordinary `is_load` inserts still require a session's active same-tenant user. I found no explicit permanent superuser bypass in that load predicate. This is not a proof against a simultaneous cutover writer.

### N6 — executed (design review): residuals and test priorities

R1–R9 are not intrinsically blocking for this storage patch: consent scope can represent R1; service/delivery interpretation and calendars remain R2; jurisdictional sequences and language duties remain R3; bill-message language variants R4; oral/dispute duty completion R5; recurring duties R6; object retention R7; envelope matching/breach workflow R8; UTC coordinates R9. None authorizes the concrete deviations above. UTC should be stated to consumers and tested without depending on the database session timezone.

Prioritize mutations and new cases for:

1. Removal of the current-consent check and withdrawal fallback; wrong customer/scope/channel and multiple grants; old-start election timing.
2. Copy exclusion independently in each projection query; sending versus outcome refresh.
3. Setting-history authority and the setting/visit handshake.
4. Removal of N1b's subject binding and the distinction between notice act and log.
5. T2e, approval/variant freeze and both sides' isolation requirements.
6. N3 fill/validation order, rollback of -33's status move, and ON CONFLICT/writable-CTE shapes.
7. Each invoice delivery-column fence independently, owner replica loads, and explicit invariant drift calls instead of `OR true`.

The race harness's separate PASS/FAIL/BROKEN classification and row readbacks are useful source features. Its selftest was not run. Green existing races do not substitute for the missing interleavings in S4.

---

## Author's run of the probes (2026-12-22)

Run on a fresh clone of `tally` with `patch-34-frozen-r1.sql` applied strictly (`psql -X -q -At`, NOTICE lines kept). Outputs are in `codex-r1-probes/*.out`.

- `01-functional.sql` (exit 0): **B1 reproduced**: the execution refused without a notice (23514 [N2a]) is admitted after a backdated manual setting row. **B2 reproduced**: logging a shutoff notice step after its decision is superseded is refused by -26 [A4]. **B3 reproduced**: a copy's `delivered` leaves the bill's `delivery_confirmed_at` empty until an unrelated event on the original refreshes the projection, which then takes the copy's time. **S1 reproduced**: a `bounced` dated before an already recorded `delivered` is accepted. **S2** (as stated): withdrawing one of two email grants leaves the election `email`. **N2 reproduced**: version 1 retired, version 2 approved, both from 2020-01-01. **N3**: an owner load needs a session user; after go-live it is refused [M]. **N4**: all fourteen invariant functions pass.
- `02-consent-time.sql` (exit 0): **B4 reproduced**: an election by a transaction whose start predates a committed withdrawal is accepted; the customer is left on `email` with no live grant.
- `03-controls.sql` (exit 3): C1–C13 as the review expected (direct writes refused [B2]/[B3]; held, void and gated bills refused [B1]; multi-row and CTE sendings project correctly; replica mode refused). The probe then stopped on `permission denied for function observe`, its own call after C13, not a finding.
- `04-concurrency-audit.sql` (exit 0): catalogue reads only, as labelled.
