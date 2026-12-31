# Codex — v5.4.2-32, review round 4

Verdict: **ready**.

**Executed** below means source inspection, MD5 verification, or a calculation over source text. **Predicted** means a database outcome for the author to check with the accompanying probes. No database commands, Docker, CI, test scripts, or mutation harness were executed. I did not read `opus-r4.md` or `fable-r4.md`. Reported runtime results in the brief remain the author's evidence.

## Frozen inputs — executed

Read the brief and checked these seven hashes before inspecting the implementation. All match.

| File | MD5 |
|---|---|
| patch-32-frozen-r4.sql | 503d03fca27875c0e364b67c3bd1213e |
| battery-32-frozen-r4.sql | 95812c9dfdf6cf2bccd35e96fbd799c6 |
| mutations-32-frozen-r4.py | da5382a10b1b84cd0bedf46c67883297 |
| load-rules-32-frozen-r4.sh | 5b01beae83a2f2ec6035e5dc80a77311 |
| expected-32-frozen-r4.py | 4cca9c7d839d90b316c7efa9b945c09e |
| patch-32-r3-to-r4.diff | d6a6ce37142b3902716c53becd0e04b5 |
| battery-32-r3-to-r4.diff | a6dff9d0e5e5730d5aa6c9b699b18900 |

## Blocking items

None. Round-three **B1 is answered in source**, with confirmation predictions in probe 01 below.

## Should-fix items

### S1 — Retain Forney's first-observed source when available — executed

Round-three S2 remains open at the same nonblocking severity. The inventory still says the 2025 third-quarter file was read but not saved; L10 retains that qualification. The saved city page supplies the full name, not independent evidence of the first-observed quarter. Preserve the qualification and retain the dated file when available. No external retrieval or legal-date validation was performed.

### S2 — Make the date cast's scope explicit and test invalid-calendar recovery — executed source assessment; runtime risk predicted

Location: frozen patch 2368–2373, `combined_area_list_known`; battery K13/K13b.

The CASE protects the cast from strings that do not match YYYY-MM-DD. It does **not** put the place ID, fact kind, recorded instant, or effective range inside that ordered evaluation. Those are separate AND predicates. Consequently, the source does not guarantee that a castable-shape but invalid date is evaluated only for an applicable word.

A particularly useful regression is a word containing `"2027-02-30"`, closed through the guard on November 1, followed by a valid November word. The intended current result is known; evaluating the old word's cast before its range filter can instead raise. A different text fact with an invalid date-shaped value is another isolation control. This is an evaluation-order/recovery concern, **not a demonstrated wrong tax answer**: no r4 runtime was available, and an error is fail-closed.

[04-date-values.sql](codex-r4-probes/04-date-values.sql) distinguishes:

- Non-date text: predicted false from the helper, P0002 from the lookup, and an unknown-list report row.
- An applicable invalid calendar date: predicted 22008, including possible termination of the whole premise report.
- The invalid historical word followed by a valid successor, and a read before either word starts: diagnostic outcomes to record under custom and generic plans. An out-of-scope 22008 here would confirm the recovery concern.
- An unrelated text fact under sequential-scan controls: intended results remain true for Abbott and false for Itasca. This is a control, not a claim that a cross-kind error has already been reproduced.

Put the relevant scope checks in an ordered CASE before the cast, or reject invalid calendar dates at the supported write boundary. Add the applicable-invalid-date and closed-invalid-predecessor cases to the battery. K13b's `"soon"` does not cover either. Keep the documented distinction between unknown-list P0002 and a malformed value's date error; callers must not turn either error into a fallback answer.

This does not block these frozen published rows: their cutoff is the valid literal `2027-01-01`, and no new valid-input billing bypass was identified.

## Notes

### N1 — Start from round-three B1: withdrawal, restoration, historical cutoff — executed source assessment; database outcomes predicted in probe 01

The change addresses the mechanism of B1 rather than weakening the close guard. The loader inserts an open `sales_tax_also_charged_known_before` text fact with value `"2027-01-01"`. The reader requires both the fact's as-known effective interval and `p_on < value::date`. The existing `end_as_known` can hide a close recorded after the requested instant without hiding the value's quarter boundary.

[01-withdraw-restore.sql](codex-r4-probes/01-withdraw-restore.sql) predicts, using the guarded lifecycle writes:

1. A complete Abbott second-area premise initially selects state, area, county and district.
2. Closing the word on November 15 succeeds. November 14 still answers; November 15 refuses with P0002 and the premise report lists `area_list_not_known`.
3. Immediately before the close's recorded instant, the helper remains true for December 31 but false for January 1. At the close instant, November 15 is no longer known.
4. A December successor restores the answer from December 1, leaves November 15–30 unknown, and still expires on January 1.
5. Closing all open facts of an otherwise unreferenced area permits retiring that area inside the quarter.
6. Closing a fact on its own first day remains refused. That residual is now explicit in L15 and in Ryan's December 30 r4 decision.

Battery W1–W8 supplies the missing guarded-write regression from round three. Its historical control uses the already-loaded word, not a newly inserted word whose creation would also be after the chosen instant. No guard change was needed in `sql/tu.sql`.

### N2 — Every round-three finding has a disposition — executed document/source assessment

| Round-three item | Round-four disposition |
|---|---|
| Codex B1; Opus N1/Fable S1 mid-quarter withdrawal and early area closure | Addressed by the new representation and W tests; N1/probe 01. |
| Codex S1; Opus S1/Fable S2 quarter-end reporting warning | Addressed. The contract explicitly says outside-area billing continues against old data, new districts are absent, and unknown-area missing-levy rows are provisional. |
| Codex S2 Forney date evidence | Remains S1 above. |
| Opus S2; Fable N9 omissions outside areas are general | Addressed by L11 and the contract's general rule, with Houston and San Antonio examples. |
| Opus S3 report date/full-key coverage | Addressed in source tests X20/X20b and their named mutations; probe 02 adds controls. |
| Opus N2 fixed-instant refusal | The contract now says to reread at a later instant after correction. |
| Fable S3 word and companion list must be published together | The load rules in the patch header now require one transaction. |
| Fable S1 remaining first-day limitation | L15 and the decision log expressly retain it; it is not a newly introduced guard restriction. |
| Opus N3/N5 state companion and fractional limits above 100 | Explicitly left out by the r4 plan as harmless residuals; r4 does not claim to fix them. |
| Codex role/identity confirmation | Prior author output confirms the role calls; blank identity is corrected to 22P02, not an empty result. |

The other r3 observations about privileges, transit stacking, source dependence, current versus historical reports, and performance were not new requests for implementation. This review does not promote their earlier execution results into new r4 executions.

### N3 — Next-quarter load, reapply, and short answers — executed source assessment; predictions in probes 01/03

E5 now performs the actual representation's renewal: close the old word at the date it names and insert a successor whose value names the next cutoff. E5b checks renewed selection and E5c checks expiry again.

Probe 01 predicts the same January/April boundary and that an instant preceding the successor's recording cannot use it. Its final, separately labelled timestamp simulation shows the reason for the atomic-load instruction: a word recorded before one of its companions can yield a three-place answer at the intervening instant, and four places after that companion is recorded. This is the disclosed platform-write responsibility, not an enforced cross-row publication constraint or a live concurrency test.

[03-reapply.sql](codex-r4-probes/03-reapply.sql) embeds the frozen r4 executable body, omitting the outer transaction delimiters. Predictions:

- Baseline replay succeeds and preserves places, facts and vocabulary in both directions.
- Replay after next-quarter renewal and a mid-quarter withdrawal succeeds, preserves the facts, and does not resurrect the withdrawn list.
- An extra false companion at the anchor, a corrupted cutoff extending beyond the published quarter, and a membership recorded under the old transit group each cause the intended refusal.

The replay comparison still operates at the load's October 1 anchor. Removing the special `until` column does not remove comparison of the cutoff: it is now part of the ordinary JSON value equality. P7 includes both renewal and withdrawal; P17 changes the cutoff value and expects a named mismatch. There is no r4 promise to upgrade a database already carrying a development r3 application; the specified target is a fresh tally clone plus frozen r4.

### N4 — Roles, RLS, NULLs and earlier behavior — executed source assessment; predictions in probes 02/05

The r3-to-r4 implementation diff changes the completeness representation and its reader, not the invoker/grant arrangement, membership reader, levy selector, or transit-group repair. No new privilege or tenant-isolation bypass was identified in that diff.

[02-regressions.sql](codex-r4-probes/02-regressions.sql) carries forward the r3 controls for app/core execution, cross-tenant visibility, NULL and non-area arguments, generic/custom plan behavior, fixed-instant membership completeness, closed districts, tax-axis and outside membership, stacked transit authorities, the 100 limit, and provisional reference-report alarms. It also adds X20-style report controls. Runtime outcomes remain predicted; the author-run r3 output is supporting prior evidence only.

The blank-identity labels now correctly predict **22P02**. [05-never-set-identity.sql](codex-r4-probes/05-never-set-identity.sql) separately tests a genuinely never-set identity, then a blank one, in a new connection. RESET is not treated as recreating a never-set custom setting. The contract requires a user of the utility; the patch header correctly distinguishes these cases. The contract could additionally mention blank identity, but omitting that error detail does not conceal a clean-looking success.

I found no new source dependency on money's -37 or an alteration of the earlier close-once guard. I did not build the schema or rerun earlier batteries, CI, races, or performance tests. Those broad regression claims remain unverified in this source-only review.

### N5 — Test claims and mutation reasons — executed source assessment

W exercises the actual loaded open word through guards; this is the material improvement over r3 K13/K15's reader-only fixtures. E5 is now consistent with the new loader. K13 covers the exclusive cutoff and K13b covers the lexical rejection branch. S2 describes the remaining calendar-error coverage gap.

X20/X20b isolate the report's companion start date and full kind/code key. The added mutations target those predicates and name those checks. The cutoff mutations target K13 and the lexical fallback targets K13b. The harness compares the first named failure, a specified apply-error fragment, or a named load-rule failure; it does not treat every nonzero exit as a successful catch. I found no additional demonstrated wrong-reason catch in these r4 changes.

The reported 193 battery checks, 164 mutations, 18 load rules and CI results were not independently run. The mutation script references ordinary battery/load paths, so its frozen source alone is not proof of which files a past execution used; the brief supplies that execution provenance. The observations in my probes print results/errors for the author to compare and do not silently claim to be an executed pass/fail suite.

### N6 — Published rows and terminology — executed

An independent isolated Python source-text comparison found all five embedded data blocks byte-identical between frozen r3 and r4:

| Block | Rows |
|---|---:|
| Counties | 125 |
| Cities | 1,227 |
| Transit authorities | 10 |
| Districts | 512 |
| Combined areas | 112 |

This is a change check, not a new legal/source validation or an installed-row count. The shared derivation of expected rows, loader and digests remains a limitation of their independence.

No old standalone `sales_tax_also_charged_known` identifier remains in the frozen r4 patch. The inspected current design, contract and frozen support files use the new text word; historical plans/reviews naturally describe the former boolean. `sales_tax_also_charged` itself correctly remains boolean.

### N7 — Contract and L1–L15 — executed document assessment; behavioral controls in probes 01–05

The contract follows the unchanged jurisdiction/utility-approval decisions and Ryan's r4 withdrawal decision. It requires the sales-tax lookup, the utility's own levies, a known limit and no fallback after refusal. The fixed-instant restart instruction and quarter-end warnings answer r3's operational omissions. S2 is the additional error-handling precision worth retaining.

None of L1–L15 blocks this frozen revision:

- **L1/L2/L5:** disclosed identity, approval and operational dating conventions; not independent legal-date verification.
- **L3:** area expiry is retained. Outside-area stale references and provisional area alarms are now explicit in the core contract.
- **L4:** Itasca remains unknown; no inferred companion is reintroduced.
- **L6:** residential reach remains a utility-approved levy decision; the source uncertainty is not newly resolved.
- **L7:** current reports do not replace the bill's fixed-instant checks.
- **L8/L9/L10:** prior source choices remain unchanged; Forney's retained evidence gap is S1.
- **L11:** the omitted-membership limitation is now stated generally.
- **L12/L13:** stale companion keys require platform correction; complete geographic coverage is required even when a home's levy reach differs.
- **L14:** never-set identity and blank identity are distinguished in the header and probes.
- **L15:** the old quarter-long withdrawal obstruction is gone. The inherited first-day limit is expressly accepted in the r4 decision and disclosed.

## Probe handoff — predicted, not executed

Run each file as owner on its **own fresh clone of tally with frozen r4 applied**, using the brief's clone/TEMP precautions. Probe 05 additionally requires a new connection with `app.user_id` never set. No probe creates or alters a role. Every pg_temp helper is granted to app/core before switching roles; every caught error prints SQLSTATE and message with RAISE NOTICE; every file ends in ROLLBACK.

1. [01-withdraw-restore.sql](codex-r4-probes/01-withdraw-restore.sql): B1 confirmation, renewal, retirement, first-day residual, and isolated non-atomic-load timestamp simulation.
2. [02-regressions.sql](codex-r4-probes/02-regressions.sql): roles, RLS, historical selection, earlier controls and report key/date checks.
3. [03-reapply.sql](codex-r4-probes/03-reapply.sql): frozen-body replay, row preservation, withdrawal/renewal and rejection controls.
4. [04-date-values.sql](codex-r4-probes/04-date-values.sql): malformed text/date behavior and scope/recovery diagnostics.
5. [05-never-set-identity.sql](codex-r4-probes/05-never-set-identity.sql): never-set versus blank identity.

