# Codex — v5.4.2-32, review round 2

Verdict: **not yet**.

**Executed** means source inspection or independent calculation over saved files. **Predicted** means a database outcome awaiting the author's probe run. No database was accessed; no Docker, psql, CI, repository test script, mutation harness or load-rule script was run. I did not read Opus's or Fable's round-two review. The reported 146/146, 142/142, 16/16, CI results and timings are not independently reproduced.

## Frozen inputs — executed

Checked first; all seven matched:

| File | md5 |
|---|---|
| patch-32-frozen-r2.sql | 99f8a61ffb810af838b4de11981960b3 |
| battery-32-frozen-r2.sql | 468f962647dd6f5670da9c79f488d1c4 |
| mutations-32-frozen-r2.py | 529bd3709b2dcc28084e11ae1296afb0 |
| load-rules-32-frozen-r2.sh | b067eaef74ca1ce2c891cfc43bca8c20 |
| expected-32-frozen-r2.py | eb6d3342001792566e9b61bfcb306d7f |
| patch-32-r1-to-r2.diff | fd8c67bdbaf7f15134873dd04a7c81f7 |
| battery-32-r1-to-r2.diff | f8905d18a342ea4d32dbcccba8f6cd63 |

## Blocking items

### B1 — Missing companion memberships need a check at the bill's recorded instant, too — predicted

Locations: frozen patch `sales_tax_places_as_of`, `sales_tax_premise_gaps` (especially its current `recorded` CTE and `area_place_not_recorded` branch); contract draft bullets “SILENT: which places”, “Before billing” and “Recording a premise”.

The new missing-companion report fixes today's incomplete premise. It does not fix the same incomplete premise as known at a bill's earlier instant. The draft explicitly permits a fixed recorded instant for the lookup, but its per-bill stops cover an unknown list, an unknown limit and an excessive total. None catches a **known, incomplete membership set** with a total below the limit. “A clean report never replaces the bill's own stop” needs a concrete completeness stop as well.

Concrete path:

1. Record a commercial premise in Abbott's second area `6109625` alone. The area's complete list names Hill County and district `5109536`. All three utility levies exist: 1%, 0.5%, 0.5%. Fix the bill's recorded instant here.
2. Later record the two omitted memberships, valid for the same billing date.
3. Run both reports now: predicted empty. The premise is now complete; all utility levies agree with their references.
4. Read the bill's earlier instant: predicted places `{6109625, TX}`, local total **1%**, known area list, known **2%** limit. The lookup does not raise, and all specifically stated per-bill stops pass. The same read at infinity selects the two companions and totals **2%**.

Thus a core implementing the draft literally can still bill $1 local tax on $100 where its own complete-area facts and utility levies require $2. This is the temporal counterpart of Opus/Fable r1 S2/S1, not a request to manufacture missing memberships or to require every residential bill to equal the cap.

Probe: [01-fixed-instant-missing-companions.sql](codex-r2-probes/01-fixed-instant-missing-companions.sql). It prints the initial gap, both clean current reports, the fixed-instant selection/total/list-known/limit, and the current-selection control. It uses a clearly marked, rolled-back timestamp simulation of two later committed inserts. No database result is claimed executed.

Required resolution: make the contract require that every true companion key of the area, read at the **same date and recorded instant as the bill**, is represented by a within membership/selected place at that coordinate; otherwise stop the bill. Supply a supported validation path, or make the lookup refuse incomplete coverage at that coordinate. The current administrative report can keep its API. Add this regression and a corrected-instant control. Merely repeating the general warning about current reports does not specify the missing check.

## Should-fix items

### S1 — Forney's date remains disclosed but unreproducible — executed

The saved city page really does contain **Forney Crime Control and Prevention District**, code `5129612`, rate `.002500` (line 1572). This resolves the full-name part of my r1 S1. The 2025 Q2/Q3 rate files still are not saved; the expected script still supplies `2025-07-01` as a literal. L10 and the inventory now correctly identify it as the first quarter reportedly observed, rather than independent proof of the legal effective date.

Retain this qualification and obtain the evidence when available. I did not reproduce the reported download refusal or verify the date. This is not a new blocker: the missing evidence is now candidly disclosed, and the independent derivation explicitly refuses to count its fallback date as confirmation.

### S2 — Battery S1 checks grants, not execution as the core — executed

S1's label says the application and core “run” the functions. Its query checks `proacl`, `has_function_privilege` and `prosecdef`. The battery switches to `tally_app`, but never to `tally_core`. A function's execute grant alone does not establish that its invoker can read its dependencies under RLS.

Rename the label to the narrower claim or add actual core calls, including a missing-identity case. [02-regressions.sql](codex-r2-probes/02-regressions.sql) includes those calls for the author; their outcomes remain predicted. This is a coverage/wording item, not a demonstrated permission defect.

## Notes

### N1 — Independent row derivation — executed

I copied my r1 `codex-r1-probes/figures.py` into `/tmp/codex-32/`, adjusted the comparison for r2's county-code and known-list columns, and ran it with `python3 -I`. No repository Python was imported or executed. The retained source is [figures-r2.py](codex-r2-probes/figures-r2.py); execute only a copy under `/tmp/codex-32/`. Its comparison precedes the supplemental digest and total checks.

County identities are joined by published county names to the independently derived FIPS identities, corroborated against the saved Census county file. The Comptroller codes come from the quarterly rate file, not an arithmetic conversion of FIPS. Area companions come from the saved combined-area page. The **known** column is checked against Ryan's explicit Itasca decision; a sum reaching 2% is not used to infer completeness.

| Comparison | Independently checked | Result |
|---|---:|---|
| Cities, full rows | 1,227 | No differences |
| Counties, FIPS/rate/Comptroller code | 125 | No differences |
| Transit authorities, full rows | 10 | No differences |
| Districts | 512 | Only the old derivation's shortened Forney name; saved city page resolves it |
| Combined areas, including companion and known columns | 112 | No differences |
| Companion-charge entries | 71 | Exact match; these are area/key entries, not 71 distinct jurisdictions |
| Areas marked known | 111 | Exact set: all except Itasca |
| Known-area totals from source rates | 111 | Each exactly 2%; Itasca without inference is 1.5% |
| Rate facts represented by source rows | 1,935 | Unchanged |
| Residential true, cities / districts | 782 / 26 | Unchanged |

Independent digests match the revised battery:

- All city/county remittance triples: `2677871aab9be124a7c6a7043902c904`.
- Area/companion pairs: `9efb32d824fa5fbeb818a94e35373a31`.
- Known area codes: `112e4497e82e079aa6dafeddf8695ca4`.
- County FIPS/code pairs alone: `260758f388c99c86e28afb99e86ee9c8`.

Relative to r1 the row changes are 125 county code facts, 111 completeness facts, and removal of Itasca's inferred companion: net **235** facts. That arithmetic agrees with the author's 6,609 → 6,844 counts; it is not an executed database count.

The independent comparison also finds exactly L9's ten areas, with exactly their omitted companions: `6011604`, `6089601`, `6105040`, `6109625`, `6163637`, `6212610`, `6227070`, `6227677`, `6246656`, `6246674`. Johnson City/Blanco ESD1 `6016627` remains page-only. Shoreacres remains absent as a taxing city from the quarterly file while the city page gives `2101259` at 2% and the residential list includes it. These disclosures match the saved extracts; they are not legal adjudications of which source is right.

### N2 — Round-one disposition — executed source assessment; runtime confirmations predicted

| Round-one findings | R2 disposition |
|---|---|
| Codex B1; Opus S4, database totals/extra facts | Addressed in source: reverse actual-fact check covers every loaded fact kind, not just charging facts; total reads actual tables. Probe 03. |
| Codex B2; Fable S6; Opus N1, Itasca | Addressed: no inferred Hill County key and no completeness fact. Ryan's December 30 decision is followed. Probe 02. |
| Codex B3; Opus/Fable B1 | Addressed: independent dated completeness fact and explicit refusal before answer branches. Probe 02. |
| Opus S1; historical missing limit | Addressed for the stated report scope, namely premises with chargeable local levy rows: left limit join and `limit_not_known`. Probe 02. |
| Opus S2; Fable S1, missing companions | Addressed for current membership state. B1 above is the remaining fixed-instant gap. Probes 01/02. |
| Fable S2, NULL/non-area helper arguments | Explicit checks added; NULL is 22004, non-area 22023, unknown coverage P0002. Probe 02. |
| Fable S3, county remittance code | Addressed; 125 independently matched codes. |
| Fable S4, report instant tests | X18 and R9 now plant timestamps after transaction start; R9 precedes K. See N4. |
| Opus S4/Fable S5, later reapply/start dates | Header narrowed to changes after the anchor day; place start dates compared. Probe 03 covers baseline replay, extra facts and later facts. |
| Opus S3/S5, Shoreacres/ten lists | L8/L9 and inventory explicitly disclose the source choices. Independently confirmed above. |
| Opus S6; Codex S2/N4, contract | Unknown list/limit stops, county code, current-report qualification, recording companions and non-membership remedies added. B1 remains. |
| Codex S1, Forney | Name resolved; date evidence remains S1 above. |

The deferred round-one observations—free-text companion keys on later platform loads and cross-axis city consistency—are still explicitly deferred in the plan. They are not silently claimed fixed. Naming variations and the operational city dating convention remain documented. No new row discrepancy was found.

### N3 — Lookup, reports, load and earlier behavior — executed source inspection; predictions in probes 02/03

The helper checks list availability **before** its state/self shortcuts. The lookup is PL/pgSQL, materializes its inside set, and calls the helper in its area suppression predicate, including for the area itself. I found no source path that bypasses that check for an otherwise valid area-only premise. Probe 02 supplies custom/generic-plan calls and direct state-helper calls; no plan was executed here.

The premise report materializes `area` and `answerable` before the charged lookup, with a separate unknown-area output branch. The reference report uses `CASE` to avoid calling the refusing helper when the list is unknown. Probe 02 tests a mixed utility, earlier dates, a closed completeness fact, an instant before recording, and an instant before the close was known. Expected result: the unresolved premise is reported without preventing the other premise's over-limit result, and unknown Itasca does not silence the missing county levy.

Treating an outside companion as missing is consistent with the asserted complete list: either the area's assignment, companion membership or platform fact needs correction. It is not inherently an alarm that cannot be cleared. Probe 02 demonstrates the predicted ordinary void-and-replace remedy; it does not recommend fabricating an inside assertion when the actual area assignment is wrong.

For the load, the reverse check has both place and fact validity anchored to October 1 and no `value=true` restriction. It therefore also considers an extra false companion key. The existing schema's fact-within-place guard supplies the surrounding range invariant. Expected probe 03 outcomes: clean replay accepted; extra companion, extra Shoreacres rate, extra Itasca known fact and extra false key refused; later companion and known facts accepted. It embeds the **exact frozen load DO statement**, without the patch's outer COMMIT. It is not a substitute for executing the author's entire load-rule suite.

The reapply promise intentionally excludes corrections in force on the anchor day. Matching facts with earlier starts are intentionally retained (load-rule P8); exact place-start comparison does not imply exact fact-start comparison. I found no additional mismatch between this policy and the revised header.

The patch adds invoker functions with explicit grants and retains the existing report's signature. It delegates historical membership ambiguity to `premise_places_as_of`; it does not replace that reader. Probe 02 checks installed ACLs and owner/app/core calls. No additional role/RLS bypass was identified by source inspection, and no runtime security certification is claimed.

The older-test diff bounds only battery -30's planted state rate at the new quarter boundary; it does not delete its assertions. The -32 source changes do not edit the earlier race protocols described in the brief. I found no source evidence contradicting the author's timing explanation, but I cannot verify the cause of those failures from this review. No whole-suite regression or performance result is claimed.

### N4 — Tests and mutations — executed source assessment

The new coverage addresses the concrete r1 gaps: K tests unknown versus empty lists, both temporal coordinates and closed words; X15 tests missing/outside/voided companions; X17 tests missing limits; load P13/P14/P16 plant extra actual facts. P12's parent fixture now uses the listed April 2012 date, separating parent mismatch from the new date comparison.

X18 and R9 now target the `now()` versus infinity distinction with later recorded timestamps. R9's placement before K avoids the previously reported refusal-first catch for that mutation. The harness still requires the expected first battery label, or an APPLY message fragment; LOAD cases match the first failure label. This is stronger than merely accepting any failure, but is not proof that every label has only one possible cause. I found no further demonstrated wrong-reason catch in the inspected definitions; I did not execute the 142 mutants.

K3's first UNION test alone does not isolate an area-only premise, but K3b/K3c actually remove the county and do. S1's separate claim-width issue is above. The B1 fixed-instant completeness scenario is absent: current missing-membership checks and separate historical lookup tests do not jointly exercise it.

The shared expected script and load generator are not independent evidence of source interpretation. N1 supplies a separate derivation of the changed rows and catches the remaining Forney date limitation explicitly.

### N5 — Contract and L1–L10 — executed document assessment; behavioral predictions limited to the linked probes

Kyle's October 14 answer 1 supports jurisdiction-as-place, effective-dated utility rows and operator approval. Ryan's December 29/30 decisions support combined areas, the over-limit stop and Itasca's explicit uncertainty. The revised draft follows those decisions except for B1's missing fixed-instant completeness instruction.

- **L1:** acceptable separation of identity and remittance code; counties now have their code too.
- **L2:** acceptable explicitly conventional city dates, not proven incorporation dates.
- **L3:** quarterly coverage is acceptable; the source now contains the necessary unknown-list refusal and report branch. Probe 02 awaits execution.
- **L4:** resolved as uncertainty, with no inferred companion loaded. Not independently blocking.
- **L5:** the identity exceptions remain disclosed; a later reviewed successor is still appropriate for a new Brock identifier.
- **L6:** keep utility approval of residential reach. The saved sources do not independently settle it; this review adds no legal conclusion.
- **L7:** the current-state qualification is now accurate, but it does not by itself resolve B1. The current report API need not be changed if the bill's completeness check is explicit and supported.
- **L8:** source conflict candidly stated. Following the quarterly file is the disclosed choice, with confirmation outstanding; no additional blocker asserted.
- **L9:** exact ten-area discrepancy independently reproduced; the named page actually supplies the additional companions. Not an invented fill-to-cap adjustment like r1 Itasca.
- **L10:** name supported; first-observed date not independently reproducible. S1 remains, not a separate blocker.

For `limit_not_known`, “every state” means every state represented by chargeable local rows in this report. The source comment and X17c explicitly exclude a premise with none; the contract's per-bill missing-limit requirement is broader and must still be implemented. Recording 100 for a state with no limit is the documented convention, not a claim that this patch supplies all states' facts.

## Probe handoff — predicted, not executed

Each SQL file is for the **owner on its own fresh clone of tally with frozen r2 applied**, starts a transaction, ends in `ROLLBACK`, and reports SQLSTATE and message with `RAISE NOTICE` for every caught error. No role is created, dropped or altered. Timestamp simulations are marked. Run each with stop-on-error so a setup failure is not mistaken for a behavioral result, and append outputs before marking predictions executed.

Only this review and files in `codex-r2-probes/` were authored in the repository. Temporary derivation and probe-construction files are under `/tmp/codex-32/`. The unrelated `codex-r2.log` seen in status was not edited.
