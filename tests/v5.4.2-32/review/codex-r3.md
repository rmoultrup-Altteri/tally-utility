# Codex — v5.4.2-32, review round 3

Verdict: **not yet**.

**Executed** means source inspection, hash verification, or calculation over source text. **Predicted** means a database outcome for the author to test with the accompanying probes. I executed no database operation, Docker command, repository test script, mutation harness, or CI. I did not read `opus-r3.md` or `fable-r3.md`. The brief's reported passes and timings are not independently reproduced here.

## Frozen inputs — executed

Read the brief, then checked all seven hashes before reviewing the implementation. All match:

| File | MD5 |
|---|---|
| patch-32-frozen-r3.sql | 5352f413e7fc095bf489fa0a62fd3c06 |
| battery-32-frozen-r3.sql | d216ca167d67797c110cc408c776467c |
| mutations-32-frozen-r3.py | 902e86713f1435760fa608ea5feee298 |
| load-rules-32-frozen-r3.sh | ab590dadfd39bc4b708018b90e14420b |
| expected-32-frozen-r3.py | 4cca9c7d839d90b316c7efa9b945c09e |
| patch-32-r2-to-r3.diff | 60d386508b4ed58a859c6eeae52a5c2e |
| battery-32-r2-to-r3.diff | 84e48381cf6b5f8968ad225b5b96db3c |

## Blocking items

### B1 — L15 prevents withdrawing certainty during the quarter, when the corrected list is not yet known — predicted

Locations: frozen patch lines 114–117, 180 and 2243; `sql/tu.sql` lines 26465–26467 (`place_facts_no_overlap`), 26527–26535 (`enforce_place_fact`), and 26409–26421 (`enforce_place`); battery K13/K15 versus E1–E5.

The quarter-end decision is right. The problem is making the positive assertion irrevocable until that end. Every loaded true `sales_tax_also_charged_known` fact is born with `effective_to = 2027-01-01`. The existing fact guard permits closing only a fact whose old end is NULL. A false successor cannot overlap the true fact either.

Concrete path in [01-withdraw-certainty.sql](codex-r3-probes/01-withdraw-certainty.sql), with all guards enabled:

1. Set up a complete Abbott second-area premise with the area's, county's and district's utility levies. Its selection is complete and its reports are clean.
2. Suppose the platform learns that the published companion list is unreliable from November 15, but does not yet know the replacement. Try to end the known-list assertion on that day: predicted **23001**, “never edited — close it … once”.
3. Try setting its value false: predicted **23001**. Try inserting a false successor for November 15–January 1: predicted **23P01**, overlap.
4. The positive assertion remains. Predicted: the lookup still answers with the old list, and neither report identifies the uncertainty.

L15's instruction to correct `sales_tax_also_charged` facts covers a **known replacement**. It cannot express “this list is no longer known to be complete”. Removing all companions asserts a known empty list; keeping them asserts the old complete list. Inventing an impossible companion to force refusal is not a valid representation of uncertainty. This is the same distinction that justified Itasca and the quarter-end stop. The decision log says that what is not known is never billed on; disclosure of L15 does not supply the missing transition.

There is a related concrete lifecycle obstruction in the same probe: close every open fact on Amarillo's area and attempt to retire that area on November 15. The only remaining fact crossing that date is its pre-ended completeness word. Predicted: the place-close guard refuses it with **23001**. A companion-list edit cannot shorten that fact or retire the area. This is an additional consequence of B1, not a separate blocker.

Required resolution: retain the automatic January 1 expiry **and** provide a supported, historically correct way for the platform to withdraw certainty earlier and subsequently restore it. Add a guarded-write regression for the shipped bounded word, including the earlier recorded-instant control and quarter-end control. Do not merely allow arbitrary end edits: `end_as_known` currently interprets an end whose close is not yet known as open, so a naive shortening change can lose the original quarter boundary on historical reads. A reviewed representation/reader change must preserve both boundaries. Also cover an early area retirement, or explicitly provide its supported correction path.

Probe 01 includes positive controls: a known companion correction, the December 31/January 1 boundary, and a bounded next-quarter successor. No result in this item is claimed executed.

## Should-fix items

### S1 — Carry L3's post-quarter reference-report warning into the core contract — executed source assessment; behavior predicted in probe 02

The header now explicitly says that an expired area list can make `tax_levy_reference_gaps` request a tax the area silences. The contract draft describes the lookup stop but omits that operational consequence. Add a short instruction that missing-levy rows during unknown area coverage are provisional: establish the area's renewed list before interpreting such a row as evidence that the utility must add that tax.

This matters because the contract otherwise describes the reference report as finding missing utility rows. The final section of [02-regressions.sql](codex-r3-probes/02-regressions.sql) isolates a recorded district silenced by Amarillo's area: predicted absent from the missing-levy report on December 31, present on January 1 without a renewed list. This is conservative reporting, not a new billing bypass; the required lookup refusal remains. The header's qualification is adequate, but the core-facing draft should carry it too.

### S2 — Forney's first-observed date remains an evidence gap — executed

Codex r2 S1 remains open at the same, nonblocking severity. The inventory and L10 still say the 2025 third-quarter file establishing the first-observed date was read but not saved. The full name was resolved in r2; the unsaved date evidence was not. Preserve this qualification and retain the dated source when available. I did not fetch external sources or independently establish the legal start date.

## Notes

### N1 — Round-two disposition — executed source assessment; database confirmations predicted in probes 01–03

| Round-two item | Round-three disposition |
|---|---|
| Codex B1: incomplete coverage at the bill's recorded instant | Addressed in source. The lookup builds its selected IDs at the requested coordinate, checks true companion facts at that same coordinate, and raises before returning an incomplete answer. P18 and its current-read control are present. Probe 02 reproduces the earlier/later instant distinction. |
| Codex S1: Forney evidence | Still S2 above. |
| Codex S2: execution as core rather than ACL inspection alone | Addressed by battery S2–S2d. Probe 02 also exercises actual app/core calls, cross-tenant reads and missing identity; every temporary helper is explicitly granted first. |
| Opus B1: 100 rejected | The upper bound is now 101; V8 inserts 100 and V8b rejects 101. Probe 02 supplies a report control with a historical 100 limit. |
| Opus S1: forward coverage silently unbounded | Addressed by the quarter-bound load and section E, in accordance with Ryan's decision. This answer opens B1 above. |
| Opus S2: tax-axis filter untested | X19 and its mutation now isolate a regulatory-only county. Probe 02 includes lookup and report controls. |
| Opus N1: fact starts retained | The header now explicitly distinguishes exact place matching from value matching with an existing fact's start retained. It does not claim exact start matching for preexisting facts. |
| Opus N2: no identity looks clean | L14 and the contract's utility-user requirement disclose this. Probe 02 checks both reports without identity. |
| Opus N3: an area still names a closed district | L12 discloses platform correction. The new lookup also explicitly refuses missing coverage. Probe 02 closes a district through guarded writes and checks the report and lookup together. |
| Opus N4: state/date mutations affect display names | The name-resolution join retains both predicates. This round does not add a second-state/successor-name fixture; those mutation gaps are not claimed closed. |
| Fable B1/S2: two San Antonio authorities impossible to record | The vocabulary repair removes the transit exclusive group, and section Q covers both authorities in the area and city. L11 and the contract disclose an omitted authority in the city. Probe 02 covers both complete and incomplete cases. |
| Fable S1: planner ordering of kind and refusing helper | The kind is now the first arm of the CASE. The lookup obtains an actual area ID before calling area helpers. Probe 02 lowers helper costs and uses a generic plan. |
| Fable N5: “must match” ambiguity | Addressed by the header's explicit value/start distinction, as above. |

The r2 probe output confirms that the old probe 02 stopped at its own ungranted helper. I have not treated its unexecuted role calls as prior evidence. The r3 replacement removes the obsolete attempt to ordinarily close a pre-ended known-list fact; that operation is now isolated as B1 in probe 01.

### N2 — Published rows and expiry digest — executed

An independent `python3 -I` source-text comparison, run from `/tmp` without importing or running repository scripts, finds the five embedded published blocks byte-identical between frozen r2 and r3:

| Block | Rows |
|---|---:|
| Counties | 125 |
| Cities | 1,227 |
| Transit authorities | 10 |
| Districts | 512 |
| Combined areas | 112 |

The independently calculated digest of the 111 known-area codes paired with `2027-01-01` is `e62ebb7b0fba1aff46439f7d1d0e26fb`, matching L10b. Thus the earlier independent r2 row comparison still applies to these unchanged literals. This is a change check, not a fresh legal validation or a claim to have recounted installed database rows. The existing Itasca, Shoreacres, ten-area companion-source choices, city-date convention and Forney qualifications remain material.

### N3 — Agreement between lookup and report; rule boundaries — executed source assessment, runtime predictions in probe 02

For the shipped companion kinds and ordinary guarded current records, I found no new disagreement between `missing` and the lookup. Both require within membership on the tax axis, and both match the full kind/code key. The report uses current facts and excludes missing/unknown premises before invoking the refusing lookup; the lookup uses the bill's recorded coordinate. Those different coordinates are intentional, not interchangeable.

The report's `recorded` CTE does not repeat all of `premise_places_as_of`'s place-date and state checks. On guarded records, the membership guard requires its whole range to fit its place, the place-close guard prevents stranding live citations, and the state-change guard protects memberships. Probe 02 exercises the ordinary closed-district route, regulatory-only and outside memberships, void-and-replace correction, and a mixed utility whose other premises still need reporting. It does not certify arbitrarily corrupted owner-written rows or every possible future free-text companion key. Future list validation remains the previously disclosed platform responsibility.

No new role/RLS bypass was identified in source. The new functions remain invoker functions with explicit app/core grants and no PUBLIC execution. The lookup's required-argument checks and helper validation precede their substantive reads. Probe 02 covers NULL/helper refusal, unknown area with only the area recorded, custom/generic-plan controls, installed ACL inspection, both roles, cross-tenant reads, and missing identity. These remain predictions, not a runtime security certification.

### N4 — Vocabulary repair, replay and earlier behavior — executed source assessment; replay predictions in probe 03

The schema search finds the copied exclusivity group used by the membership exclusion and historical ambiguity reader; the franchise reader specifically tests `municipal_status`. Removing the transit group is consistent with stacking, while the precondition refuses old copied transit groups rather than silently reinterpreting them. The predicate covers historical/voided rows too, which is conservative for historical reads. The description append is conditional on a non-NULL group, so the source does not append it on every replay.

[03-reapply.sql](codex-r3-probes/03-reapply.sql) embeds the exact frozen r3 body, removing only its outer transaction delimiters. It predicts a successful full replay with unchanged places, facts and vocabulary in both directions; acceptance after a bounded next-quarter word; refusal of an extra false companion at the anchor; refusal of an unbounded loaded word; and refusal of a membership recorded under a simulated pre-patch transit group. The simulation records the membership through its real guard after restoring the old vocabulary inside a savepoint.

Against a schema built from nothing, the source ordering supplies the old transit vocabulary and the guards before this repair. I found no new construction-order dependency. I did not build `tu.sql` or execute earlier batteries, so the brief's clean-build/regression claims remain the author's evidence. B1 is the concrete new lifecycle regression found here. Performance figures and CI concurrency behavior were not reproduced or certified.

### N5 — Test scope and mutations — executed source assessment

The revised tests directly target the r2 omissions: P18 fixes the recorded-instant coverage gap, X19 isolates the axis, S2 calls as core, Q exercises stacked transit authorities, and E tests expiry/renewal. V8's historic interval avoids the loaded current limit. The mutation harness still distinguishes the first expected battery label, an apply-error fragment, or a named load-rule failure; accepting any nonzero exit is not its criterion. I found no additional demonstrated wrong-reason catch in the inspected r3 changes. I did not execute or independently certify the reported 162/162 mutations.

The important coverage gap is B1: K13 and K15 operate on an artificial Itasca word while the fact guard is disabled; K12 initially creates that word open-ended. They test how readers interpret false/ended facts, not whether a loaded bounded true word can be withdrawn by supported writes. E tests only natural expiry and the next successor. These passing cases do not establish mid-quarter revocability. Add that guarded-write case without relabeling its rejection as a successful test of the intended lifecycle.

The source rows, expected script and digests share a derivation; their agreement is not independent source interpretation. N2 establishes that r3 did not change the published literals independently checked in r2. No stronger claim is made here.

### N6 — Contract and L1–L15 — executed document assessment; behavioral controls in probes 01/02

The contract now specifies the previously missing fixed-instant completeness stop, forbids fallback after refusal, requires the utility's own levies and a known limit, and makes utility identity explicit. These follow Kyle's October 14 jurisdiction/approval decisions and Ryan's December 29/30 decisions. Its remaining operational omission is S1. Its early-uncertainty transition is blocked by B1 even though the reader already has an unknown-list state.

- **L1/L2/L5:** acceptable disclosed identity and operational dating conventions; not newly validated legal incorporation dates.
- **L3:** the quarter cutoff follows Ryan's explicit decision. The header correctly describes stale outside-area references, provisional reference-report alarms and new areas not caught before loading. Carry the report warning into the contract (S1).
- **L4:** Itasca remains explicitly unknown; no inferred companion was restored.
- **L6:** residential reach remains a utility-approved levy choice; this review does not settle the source uncertainty.
- **L7:** current reports cannot replace checks at the bill's instant. The new lookup check answers the previous blocker.
- **L8/L9/L10:** the disclosed source conflicts/choices remain unchanged; Forney's date evidence remains S2.
- **L11:** disclosure is sufficient for this patch. The schema can now represent both authorities; the residual is incomplete premise assignment outside areas, explicitly acknowledged in the December 30 decision and contract. This is distinct from r2's inability to record a correct assignment at all. Probe 02 supplies the control.
- **L12:** acceptable platform correction of a stale companion key, with explicit lookup refusal; probe 02 covers a closed district.
- **L13:** requiring complete area membership even for a residential bill is consistent with validating the geographic record before applying levy reach. It is stated, not a silent tax assumption.
- **L14:** adequately disclosed in the contract; probe 02 checks missing identity.
- **L15:** blocks for the unknown-replacement and early-retirement cases in B1. A known companion correction alone is not a complete remedy.

## Probe handoff — predicted, not executed

Run each SQL file as the **owner on a separate fresh clone of `tally` with frozen r3 applied**, using stop-on-error. No probe creates, drops or alters a role. Each begins a transaction and ends in `ROLLBACK`. Every caught error prints SQLSTATE and message with `RAISE NOTICE`. Every `pg_temp` helper is granted to **both** `tally_app` and `tally_core` before any role switch.

| Probe | Purpose |
|---|---|
| [01-withdraw-certainty.sql](codex-r3-probes/01-withdraw-certainty.sql) | B1 with guards enabled; known-correction and quarter-boundary controls |
| [02-regressions.sql](codex-r3-probes/02-regressions.sql) | Repaired role probe; temporal completeness, report agreement, closed district, San Antonio, 100, planner control, L3 false alarm |
| [03-reapply.sql](codex-r3-probes/03-reapply.sql) | Full frozen-body replay and load/precondition controls |

The probes report observations rather than converting every predicted result into an assertion. A setup error is not a behavioral result; append the actual outputs before changing any predicted mark to executed. Timestamp and old-vocabulary simulations are explicitly marked and rolled back.

Only this review and `codex-r3-probes/` were written. The preexisting untracked `codex-r3.log` was not edited.
