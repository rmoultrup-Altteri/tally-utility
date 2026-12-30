# Codex — v5.4.2-32, review round 1

Verdict: **not yet**.

Source-only review. **Executed** means a source inspection or my independent Python calculation, never a database experiment. **Predicted** means a database result awaiting the author's execution of the linked SQL probe. I did not run Docker, psql, CI, or any repository test script, and did not read the other reviewers' reviews. The brief's reported apply, battery, load-rule, mutation, CI and performance results are **not independently reproduced** here.

## Frozen inputs — executed

All six checksums matched before any substantive review:

| Frozen file | Verified md5 |
|---|---|
| patch-32-frozen-r1.sql | c2ecaee14d48e5a31ca55ddad8fb9da0 |
| battery-32-frozen-r1.sql | a54278bcd867c67fc1e00ffd7f3dee75 |
| mutations-32-frozen-r1.py | e90d94fc35be2886b2f8300e4ae02b1e |
| load-rules-32-frozen-r1.sh | 70d187eedd69139c5e5d16686ca42b92 |
| expected-32-frozen-r1.py | 2ce6416fe20659aeb810fb90ad0d2ccf |
| older-tests-32-frozen-r1.diff | b59cc2a9c0ff2739c50898913330f0e5 |

## Blocking items

### B1 — The load verifies required facts, but permits extra facts that change its answer — predicted

Location: frozen patch, load precondition and postcondition, approximately lines 2187–2248. In particular, the combined-area total is computed from **p32_facts**, not the actual accepted facts in `public.place_facts`. Existing facts are compared only when they join an expected `(kind, code, fact, key)`. There is no reverse check for unexpected charging keys.

Concrete path: on the required fresh post-r1 clone, insert an effective-2026-10-01 `sales_tax_also_charged=true` fact on Amarillo/Randall area `6191606`, keyed `special_purpose_district:5191508`. Replay the exact frozen load statement. Prediction: it reports success and leaves this fact in place; `combined_area_admits` returns true for the district, and the area's 2% plus the district's 0.5% is 2.5%, despite the advertised postcondition of exactly 2%. This uses normal owner inserts, without disabling a guard. A second case adds a 2% reference rate to Shoreacres, which the frozen list expressly treats as having no sales tax; that also escapes the comparison.

Probe: [01-extra-facts-load.sql](codex-r1-probes/01-extra-facts-load.sql). It embeds the **unaltered frozen load DO statement**, not a replacement implementation, and includes a control where the extra area fact begins in 2027 and must remain allowed. Vocabulary and functions are already installed by the required frozen apply.

Fix: compare the relevant actual fact set at `2026-10-01` in both directions, including absent city tax/code/residential facts and extra true area charging keys. Validate totals against the accepted actual facts. Preserve later facts and unrelated fact kinds. Add planted-database cases; mutating only expected rows does not exercise this hole.

### B2 — Itasca's extra county tax is not established by the supplied sources — executed source finding; predicted billing effect

Location: frozen patch area `6109616`, L4, and the `p32_facts` citation special case. Both saved published lists omit Hill County from this combined area. The patch adds `county:48217=true` because 1.5% otherwise falls short of the 2% limit. The independent derivation reproduces the omission. A ceiling alone does not establish a missing charge, and the area's explicit suppression mechanism makes a general countywide argument insufficient without resolving this particular overlap.

This is not a finding that Hill County legally cannot charge. It is a finding that the saved evidence does not establish the affirmative answer being installed. The note “to be confirmed” does not keep this answer from affecting the lookup.

Probe: [03-itasca.sql](codex-r1-probes/03-itasca.sql). With approved utility levies and recorded memberships for Itasca's area and Hill County, prediction: the lookup selects both, permitting 2% rather than the 1.5% supported by the area's listed charge alone. The probe also prints the inference's citation. The source discrepancy itself is already executed evidence; the probe does not adjudicate tax law.

Resolve with authority for this overlap, or represent the unresolved coverage explicitly and stop its use until resolved. Do not force a source correction merely to make every area equal the ceiling. **L4 blocks** because this is operational charging data, not just a caution attached to a reference rate.

### B3 — Unknown historical area coverage silently becomes “no other taxes” — predicted

Location: frozen patch `p32_facts` dates and `combined_area_admits`, lines 2256–2268; lookup lines 2272–2290. Combined places exist from their published dates, but their charging masks begin only on 2026-10-01. The helper treats no matching fact as false, without distinguishing an explicitly complete empty mask from a period for which no mask was loaded.

Concrete path: record a premise in Abbott's second area `6109625`, Hill County `48217`, and ESD1 `5109536` from 2026-07-01. Record utility levies of 1%, 0.5%, and 0.5% from that date. Read 2026-09-15 at infinity. Prediction: the lookup returns the area and state only; following the draft contract selects 1% of local levies, although all three utility rows and memberships are present. On 2026-10-15 it selects 2%. The earlier reference report has no published rate facts with which to flag the omission.

This does **not** assert that October's published rates prove September's rates. That lack of evidence is exactly why the historical read must not confidently suppress the other utility levies. L3 says earlier data is not claimed, but neither the function nor the contract refuses that unsupported coordinate.

Probe: [02-historical-mask.sql](codex-r1-probes/02-historical-mask.sql). The primary reproduction uses ordinary inserts and needs no guard disabled. A separate, rolled-back timestamp simulation covers an area/membership known before its mask facts were recorded: the same empty-mask behavior is predicted at the earlier recorded instant.

Fix: record complete coverage of a mask as a dated, recorded fact, or provide another explicit availability boundary and refuse unsupported reads. Zero companion rows must remain distinguishable from unknown coverage. Do not backdate today's mask without evidence. Add tests for both the valid-time and recorded-time boundaries, and state the requirement in the contract. **L3 blocks in combination with this behavior**, not because loading a single quarter is inherently wrong.

## Should-fix items

### S1 — Preserve evidence for Forney's date and full name — executed

The supplied source directory contains the Q4 2026 rate file, whose code `5129612` is named “Forney Crime Control” and has rate 0.25%. It is absent from the district page. The expanded name “Forney Crime Control and Prevention District” and 2025-07-01 start are hard-coded in the frozen expected script. The earlier Q2/Q3 2025 files cited for the first appearance are not saved there.

My derivation reports the name difference and explicitly marks the date unverifiable; it does not count its disclosed fallback date as independent confirmation. Save the cited evidence and identify whether the date means first observed quarter or an independently published effective date. The two Melissa districts are different: their 2025-04-01 dates are actually present in the saved residential levy list.

### S2 — Document that the over-limit report is a current-state report, not a fixed-instant billing proof — predicted

The report reads memberships at infinity and levy ends directly; `tax_levy_as_of` reads a supplied recorded instant. A closure recorded after a billing snapshot can remove the district from today's report while that snapshot still selects the old levy. This is beyond L7's expressly listed customer-type, own-row and missing-limit qualifications.

Probe: [05-report-snapshot.sql](codex-r1-probes/05-report-snapshot.sql), using a rolled-back timestamp simulation. Prediction: the report becomes empty while the fixed-instant bill lookup still selects 2.5%. The draft already separately requires the core to sum and stop each bill, which is the necessary protection. Keep that requirement and explicitly say a clean report cannot replace it; include this case in the contract/tests. I do not require changing the report's API for this patch.

## Notes and answers to the brief

### N1 — Independent published-figures check — executed

I authored `/tmp/codex-32/figures.py`, ran it with `python3 -I`, resolved joins against the saved source files, and saved an identical copy as [figures.py](codex-r1-probes/figures.py) **before reading the frozen expected script**. I did not read or run `build-patch-32.py`, or import any repository Python. Subsequent additions checked cross-source rates and corroborated my county-name/FIPS derivation against the existing published Census county file. They did not change the derived rows.

The method uses Census/USGS identities, exact decimal arithmetic, the rate file's separate jurisdiction columns, Census county identities to distinguish duplicate city names, and the combined page's explicit grouping. Old city names join through USGS identity; residential spelling corrections and short fire-control names are normalized independently. Rates come from the quarterly file, avoiding the city page's inconsistent quarter coverage. Repeated district-page county entries use the first full name, retaining their common code/rate/date.

| Comparison | Independent count | Frozen count | Result |
|---|---:|---:|---|
| Active Census cities | 1,224 | 1,224 before additions | Match |
| Cities including Brock, Bloomington, Mustang | 1,227 | 1,227 | Every USGS code, Census code, name, assigned start date, tax code, rate, residential answer matches |
| Taxing cities | 1,175 | 1,175 | Match; 52 cities have no tax/code/residential facts |
| County rates | 125 | 125 | All match; FIPS derivation corroborated |
| Transit authorities | 10 | 10 | All codes, names, dates and rates match |
| Districts | 512 | 512 | Rates, types and residential answers match; Forney name/date qualification below |
| Combined areas | 112 | 112 | All codes, names, parent cities, dates and rates match; Itasca companion exception below |
| Rate facts, including state | 1,935 | 1,935 | Match, including state 6.25% |
| Residential true: cities / districts | 782 / 26 | 782 / 26 | Match |
| Companion charging entries | 71 | 72 | Sole extra entry is Itasca/Hill County |
| Assigned city dates: 1900 / 2025 | 1,220 / 7 | 1,220 / 7 | Match the stated dating convention |

**Every final row difference:**

1. District `5129612`: source-derived display name `Forney Crime Control District` (rate-file abbreviation expanded only by “District”); patch name `Forney Crime Control and Prevention District`. Date `2025-07-01` is an explicitly unverified assumption in my script, not a confirmed equality. Rate 0.25%, type crime control, residential false agree. See S1.
2. Area `6109616`: source companion list empty; patch companion list `county:48217`. Its name, parent `02410124`, date `2023-01-01`, and rate 1.5% agree. See B2.

No other final row differences or unresolved city joins remain. Cross-checks find no conflicting rates between the district/transit/area pages and rate file. Johnson City/Blanco County ESD1 `6016627` is page-only; its rate/date/companions are present there, and inclusion makes 112 areas rather than the rate file's 111. Every companion listed in the rate-file area rows is also present on the corresponding saved area page.

This establishes transcription agreement, not independent legal verification of the saved extracts or incorporation dates. The 1900/2025 dates are the declared inventory convention, not dates published as incorporations. Bloomington's USGS record is July 2025; the assigned January date is deliberately conventional. L2 should remain explicit. Forney is the distinct unsupported claim of a source-derived start.

### N2 — Lookup, reference report, roles and guard — predicted; source inspected

[04-behavior.sql](codex-r1-probes/04-behavior.sql) supplies independent fixtures for the following predictions:

- Two within areas, or a city and an area on the tax axis, are refused by the existing exclusive-group exclusion. A regulatory-only city is not charged.
- An outside area does not suppress; an inside area suppresses its unlisted district. The underlying lookup carries the existing historical ambiguity checks; the new wrapper does not invent a second selection rule.
- Missing required lookup/report arguments raise 22004. The invoker functions retain tenant filtering/RLS; the probe checks grants, owner/app results, and loss of visibility without an application identity. These are pending results, not a claim that role isolation was executed.
- The reference report still reports a district missing a levy when at least one unsilenced premise needs it. It stops asking once all remaining within memberships are silenced. The differing-rate branch remains intact. The new outside filter corrects the old false positive rather than suppressing a genuine within membership.
- The vocabulary guard is restored to ALWAYS. The disable/update/enable sequence is inside the patch transaction; no new definer function or broad public execute grant is introduced. The probe checks installed guard state and ACLs.

The broad first-apply/reapply and rollback claims in the brief remain the author's results. Source inspection shows date-anchored checks, transactional failure, and existence-based inserts, but B1 is a specific exception to completeness. Probe 01 tests the relevant reapply path and a later-fact control. I have not supplied a substitute database performance measurement or claimed all planted-database cases passed.

### N3 — Tests and older-test changes — executed source assessment

The battery's digest checks and patch lists share the frozen expected script. They cannot prove the published interpretation; the independent check above closes most of that gap and exposes its two qualifications.

The mutation harness does check the named first failure and rejects mismatched edit anchors. The revised outside-place case R8 places the premise outside the transit authority without relying on an area that already silences it, so the earlier vacuity is addressed in source. I found no additional demonstrated wrong-reason catch in the inspected mutation definitions. I did **not** execute or certify the reported 96/96 result. For `APPLY:` mutations the harness matches an error-message substring, and load-rule refusals use fragments rather than SQLSTATE: those are weaker provenance checks than the battery's refusal helper.

The important remaining gaps are adversarial **extra** actual facts (B1) and unknown mask coverage (B3). P12 tests suppression when a new positive fact is not yet recorded, but does not distinguish an incomplete initial mask from a complete mask legitimately naming nobody. The digest/2% checks also bless the Itasca inference because it is embedded in the shared expected data.

The older-test diff bounds battery -30's planted Texas rate at 2026-10-01, the new reference interval's start; the municipality fixture remains open. This is a targeted fixture adjustment, not an unexplained removal of assertions. The CI diff registers -32, its source check and pending-only load rules. Money's -37 entries are outside this review's change ownership. No runtime regression claim is made from this diff inspection.

### N4 — Contract and L1–L7 — executed document assessment; predicted behavior tied to probes

Kyle's answer 1 supports jurisdiction-as-place and operator approval of rates. Ryan's December 29 decisions support including combined areas and stopping an over-limit bill. The draft correctly retains utility-owned levies and a per-bill stop; it does not authorize solving uncertain overlap data by filling up to the ceiling.

- **L1:** not a blocker. Keeping USGS identity separate from the remittance code is consistent with the loaded sources and draft instructions.
- **L2:** not independently a blocker under the explicitly stated operational inventory convention. Do not describe those dates as proven incorporation history. B3 is the distinct historical charging problem.
- **L3:** a quarterly reference load is acceptable; silently treating earlier mask coverage as empty is not. B3 blocks.
- **L4:** blocks as B2. Resolve the overlap's authority before making the inference operational.
- **L5:** not independently a blocker. The USGS extract and the rate file substantiate the deliberately exceptional identities; the design calls for a reviewed successor if Brock receives a city-specific identity.
- **L6:** the uncertainty remains substantive, but the utility's own approved area levy can express its rate and residential reach. The draft must keep those operator decisions; it must not infer residential reach from the combined-area source. No extra blocker beyond the identified unsupported mask decisions is asserted here.
- **L7:** acceptable only with the independent per-bill stop already in the draft. Add S2's current-state versus fixed-instant qualification. A clean report is not proof about an earlier billing snapshot.

The contract's unconditional instruction to use the lookup needs an explicit unknown-coverage failure rule (B3). Its instruction that a clerk correct the premise is a typical remedy, not the only possible one: B1 illustrates bad reference facts, and a utility can also have an incorrect levy. Do not prescribe a membership change when that is not the error.

## Probe handoff — predicted, not executed

Each `.sql` file starts a transaction on an **owner-run fresh clone of tally with frozen r1 applied**, ends in `ROLLBACK`, and prints `SQLSTATE` and message with `RAISE NOTICE` for every caught error. No role is created, dropped or altered. Probe 04 temporarily switches to the existing app role; probes 02 and 05 clearly identify their timestamp simulations. Probe 01 embeds only the exact frozen load statement to avoid committing a replayed whole-patch transaction. Run each on its own fresh clone and append the outputs before treating any predicted result as executed.

The only authored repository files are this review and the files in `codex-r1-probes/`. The independent script and its development/output files also reside under `/tmp/codex-32/` as requested.
