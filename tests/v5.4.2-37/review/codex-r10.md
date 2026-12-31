# Codex — v5.4.2-37, round 10

**Verdict: ready.** No blocking or new should-fix finding in the r9-to-r10 changes. This is a source-review verdict under the brief's restricted blocking scope: the two permanent 7.45 rows and their notes, and the new table's key and columns. **No database result was executed by me.** All database outcomes below are predicted and have probe files.

## N1 — executed: provenance and scope

Checked the brief's md5 first, together with every entry in both tables: **38 matches, zero differences**. Brief: `b4fabfc062f13af4a4f043795deffc4f`. Rechecked all 38 at completion.

Worked alone. Read the four supplied diffs and corresponding frozen source, the r10 plan, relevant r9 reviews, the design, source inventory and DECISION-LOG, the supplied TAC 7.45 and 7.460 texts, Kyle's December 30 cut-off/pledge answers, and July 10 Family 10 bankruptcy ruling. This assessment compares the patch with those supplied sources and project rulings; it is not a fresh survey of current law. Neither `opus-r10.md` nor `fable-r10.md` was read.

No Docker, psql, CI, races, database connection, terms runner or mutation runner was executed. No roles or databases were created or changed. The brief's 410 checks, generic-plan results, races, 238 caught mutations and 89 CI steps remain **author-reported**, not independently reproduced. Only this review and the two files in `codex-r10-probes/` were written.

## B — executed source assessment: none

### Both permanent 7.45 rows and every sentence of their notes

Evidence: frozen patch lines 3002–3003; law YAML and seed; supplied TAC opening paragraph, (2)(D), (4)(A), (C), (E), (F), (H); TAC 7.460; Kyle's December 30 answers; DECISION-LOG r8–r10 entries.

| Note content | Assessment against the supplied sources and rulings |
|---|---|
| Termination notice, five working days, unavailable staff, excluded debts; residential illness, freezes and pledges | Correct references and customer-class distinction. Small-commercial terms retain the notice, staffing and debt protections. |
| Residential effective date December 5, 2023, with no earlier row | Accurately describes the deliberately limited historical coverage and the supplied 7.460 amendment date. |
| Pledged amount through the later endpoint; uncovered amount through billing-period end | Matches Kyle's pledge interpretation, including the December 30 clarification. |
| A short pledge protects nothing until made up or accepted | Matches that interpretation; it does not silently give the unpaid remainder the agency's later pay-by date. |
| Delinquent the day after due; counting begins the next working day | Matches Kyle's explicit answer 1, rather than counting the delinquency day itself. |
| Due January 25, delinquent January 26; January 27–29 and February 1–2 counted; February 3 first cut-off | Dates and weekdays check out. The residential February 2 medical-request endpoint agrees with answer 1. |
| Notice wait can overlap; cut-off on its fifth **working** day | The missing word is fixed in both notes. A January 27 mailing reaches its fifth working day February 3; the residential sentence explicitly requires both counts to clear. |
| Residential payment plan or medical hold stops the notice too | Matches answer 3. |
| Broken plan does not shorten the twenty-day medical hold | Matches answer 5, which supersedes D9-2. The terms retain shortening by agreement. |
| Freeze forecast is the high over the 24 hours following cut-off | Matches answer 4. The law row retains the preceding day's high condition; the low remains separately labeled additional protection in the standard tariff. |
| Bankruptcy citation; residential senior-delay citation | Appropriate references, not claims that every open bankruptcy bars every later collection indefinitely. The r10 header now expressly assigns that determination to the core. |
| Municipal standards can displace 7.45; row nevertheless binds everywhere as a protective reading | Transparently distinguishes the supplied opening paragraph from the project's conservative implementation. It does not claim that the text itself has no municipal qualification. |
| Small-commercial payment-plan paragraph is residential; commercial plan effect belongs to the utility's rule | Correct under (2)(D) and its explicit cross-reference in (4)(C). No residential plan requirement has been reintroduced into the small-commercial stop lists. |
| Medical, freeze and pledge provisions name residential customers only | Correct class distinction in the supplied provisions. |

Offline extraction confirms that **only `source_note` changes in those two seed documents**; all nine `terms_source` documents are unchanged from r9. Probe 01 independently pins both complete notes and retains K1's term checks. Their applied-database results are **predicted**.

### New table's key and columns

No new-table DDL changed in r10. In particular, `agency_pledge_acceptances` still has one row per pledge, a tenant-qualified pledge foreign key, acceptance day, reason, recorded time and actor (patch lines 4113–4126). These express the recorded acceptance decision without a missing identity or date exposed by this round's rulings. The rule tables retain their class/ground/date scope. Runtime schema/guard confirmation is **predicted**, covered by probe 01 V, L and H.

## S — executed source assessment: none

The r9 bankruptcy over-refusal, missing “working” in the notes, and incomplete endpoint definitions are addressed. No additional should-fix issue was found in the changed source. This does not erase the disclosed L1–L13 limitations or the existing question about refused certified letters.

## N2 — predicted: bankruptcy boundaries and unchanged protections

Evidence: patch lines 3769–3789; DECISION-LOG's r10 entry; July 10 Family 10; probe 01 D2r1–16 and added `R10-*` controls.

The new exclusion is specific to `bankruptcy_automatic_stay` and compares the **activation event's recorded time** with the notice's sending time. It excludes activations at or before sending; a later activation still spends the notice. That agrees with the decision log's precise word “after.” The header's shorthand “began” must be read with this recorded-event definition, not as a switch to the effective filing date.

Expected added probe results:

| Case | Expected result at the citing guard |
|---|---|
| Bankruptcy activation one microsecond before, or exactly at, sending | Admitted |
| Bankruptcy activation one microsecond after sending | `23514 [R2p]` |
| Bankruptcy opened before notice, ended before or after sending | Admitted |
| Bankruptcy opened and ended after sending | `23514 [R2p]` |
| Old active payment plan or listed military deployment | `23514 [R2p]` |
| Listed moratorium activated exactly at sending | `23514 [R2p]` |
| Deployment or moratorium absent from the notice-stop list | Admitted |

The existing D2r15/16 contrast additionally covers the old open bankruptcy versus old listed moratorium; D2r6–11 retain medical and plan endpoint controls.

**“Admitted” here is not a finding that the customer may lawfully be cut off.** The schema does not decide whether adequate assurance was supplied, whether the debt remains protected, or whether another hold applies. R10 removes r9's unconditional stale-notice veto for an already-open bankruptcy and explicitly leaves the underlying protection to the core. Within that division of responsibility, I find neither a new forbidden eligibility decision implemented by r10 nor a remaining unconditional refusal of every honest new notice during a long-running bankruptcy. Transaction timestamps and concurrent visibility remain the disclosed L7/L13 limitations; these probes do not establish race behavior.

## N3 — executed source assessment; database checks predicted: counting definitions

The expanded table comment (patch line 2408) is consistent with the relevant source branches and examples:

- `after_due`/`after_delinquent` consume their full count; cut-off follows the last day. The notice wait instead permits the next act on its last counted day. The grammar-only comparator edit preserves this distinction.
- `day_of_month` identifies the first permissible day. Sealy now says 21, matching the r10 recorded interpretation of delinquency on the 20th; Stinnett remains 10, with its unrepresented hour still disclosed. This is a project interpretation, not a new claim that the inventory alone mandates an extra day everywhere.
- Medical filing counts forward after due/delinquency, and backwards before cut-off; cutoff count zero means requests through actual cut-off. The standard Texas tariff, CPS and PA fixture agree. The comparator treats fewer days before cut-off as more protective.
- A receipt-based hold's final day is the later receipt date plus its duration. `require_medical_hold_terms` uses that lower bound; L6 still discloses that a bill-issue-based end is not checked there.
- `good_for` includes sending day plus its stated days. The expiry branch uses `>`; probe 01 Q6/Q9 tests the last good day versus the following day. Brenham and PA's sixty-day examples introduce no different endpoint convention.

Probe 02 asserts the unchanged forward-count comparisons, backward medical counts, and fixed-day ordering. Expected: equivalent/sufficient/later-window comparisons have empty objection arrays; `*SHORT` and `EARLIEST_ZERO_VS_ONE` cases object in their named part. With law day 21, tariff day 20 objects and 21/22 do not. These are direct comparator tests, not claims that the synthetic full documents qualify for tariff insertion. Probe 01 F2, D/N, M and Q supplies the integrated guard checks. Actual working-day evaluation and local-day eligibility remain the core's responsibility.

## N4 — executed: other changes and offline verification

- Both JSON schemas pass Draft 2020-12 schema checks; all **17 examples** independently validate. This establishes file-format validity, not database-validator parity.
- Seed SQL and both schemas are embedded verbatim. All nine seed terms and notes match the law YAML. YAML SHA-256 is `ee50e13717d657e8607e1b95ae61274fbebb5ac266b67332c0511fd59353b8be`, matching the source annotation.
- All five frozen Python files parse with `ast.parse`. No project runner was imported or executed.
- The two operational function-body changes are the comparator's refusal grammar and R2p's bankruptcy predicate. `assert_disconnect_guard_invariants` also changes to pin their new hashes; offline body hashes match those pins.
- The other twelve frozen artifacts outside patch, battery, mutations and battery-19 are byte-identical to r9. Mutation additions target the bankruptcy exception and preservation of other holds; no mutation was run.
- The battery-19 diff replaces two fixed transaction-time cutoffs with `now()`, while retaining the explicit historical cutoff test. This is test-source maintenance, not a change to the balance function. I do not claim the ported battery was run or passed.

## N5 — executed probe inspection; predicted execution

1. [01-battery-and-bankruptcy-boundaries.sql](codex-r10-probes/01-battery-and-bankruptcy-boundaries.sql): complete frozen r10 battery, full caught-error notices, transaction-local UTC, both permanent-note pins, and eleven additional R2p controls. Removing these documented additions reproduces the frozen battery exactly. Expected: every check passes and the final completion marker is followed by `ROLLBACK`.
2. [02-count-definitions.sql](codex-r10-probes/02-count-definitions.sql): nineteen asserted comparator cases, including fixed-day and backward-medical-window boundaries. Expected: the specified objection arrays, no caught errors, final assertion marker and `ROLLBACK`.

Run each **as owner `tally`, on its own fresh scratch clone with frozen r10 already applied**. Probe 01 preserves the supplied battery's application-role switches. Its synthetic enrollment fixtures temporarily disable enrollment triggers inside rolled-back experiments; they test the citing guard, not ordinary enrollment creation. No role DDL is used.

Every exception handler prints SQLSTATE and the complete message using `RAISE NOTICE`, including the intentional `P0098` rollback sentinel. Both files end in `ROLLBACK`. Neither uses COPY, external includes or psql variable interpolation; the sole psql directive is `\set ON_ERROR_STOP on`. Checked quote/dollar delimiters, executable-body parentheses, owner context for the added helper, and diagnostic coverage. Dynamic `$q$` fragments were checked for quoting, not required to balance parentheses independently of the strings they are joined with. **These are lexical/source checks, not PostgreSQL compilation.** A probe stopping halfway, or producing an unexpected error, proves no passing result.
