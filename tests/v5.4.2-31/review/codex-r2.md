# Codex — v5.4.2-31, review round 2

Verdict: **ready** (source-only review; runtime conclusions **predicted**).

No blocking item. Round 2 resolves my round-1 B1 and S1, and adds the regression cases requested in S2. The additive citation rule is acceptable within the explicitly limited provenance guard; it is not proof of correct rate selection. One nonblocking test-coverage item remains below.

## Scope and frozen inputs — executed

Read the round-2 brief, then checked all seven MD5s before inspecting the patch. Every hash matched:

| File | MD5 |
|---|---|
| patch-31-frozen-r2.sql | 50d6a59402a881494ff6b1c9ccabdfc4 |
| battery-31-frozen-r2.sql | a69b3e7e1eb608a884bcbf35097a6c08 |
| mutations-31-frozen-r2.py | d35294887272710c957744d4679ecb86 |
| preconditions-31-frozen-r2.sh | adbc7c11ee8c5134353f8cd921d34fcf |
| franchise-31-frozen-r2.sh | f468cf7ccbdb673e6b8ec69ba50c08a8 |
| older-tests-31-frozen-r2.diff | ea9939ed5efbdcb8c66d5388b0368b70 |
| r1-to-r2.diff | d286d7a31c98856c238773ab7511658a |

Read all three round-1 reviews, the author's Codex probe results, the round-2 patch/diff/test sources, design, contract draft, plan/outcomes, relevant Kyle decisions, AC-15/18/19/31/47, and selected DECISION-LOG entries after grepping its headings. Used targeted grep extracts of `sql/tu.sql`; did not read it wholesale. Did not read either other reviewer's round-2 file.

**No database execution.** No Docker, psql, CI, battery, mutation runner, precondition runner, race runner, or other script under tests was run. Round-1 output is author-executed evidence, not my execution. The brief's round-2 apply/reapply, dump/restore, 129 checks, 103 mutations, three races, two preconditions and 82 CI steps remain author-reported. This review does not certify those counts.

All database predictions in this review are handed off in [01-r2-regressions.sql](codex-r2-probes/01-r2-regressions.sql). Its O/F/C/Q/G/S/K sections reproduce the frozen author's battery with error-notice instrumentation; those sections are **not independent tests**. X1–X26 are my additions. None has been run by me.

## Blocking items

None.

## Should fix

### S1 — executed source inspection: narrow the coverage claim or add the remaining boundary cases

The plan's item 10 calls for correction elections before and after the bill **for both tables**. The frozen battery has before-period fee and levy cases (K1/K2), but the after-period positive case K4 and intervening-row negative K5 exercise fees only. It also never directly pins the deliberate additive choice with a correction citing a bill-period row outside the elected date.

Likewise, S17 tests a hidden invoice only with a fee citation; S15 supplies one positive older-table fixture, not seven. G1e/G1f cover voided and ended profiles, but not a profile starting later or the two-active-systems case specifically called out in the review brief.

These are bounded coverage gaps, not identified SQL defects. The predicates are shared or explicit. Recommended additions are supplied as **predicted** probes:

- X1–X8: bill-period citations on a different elected date; an after-period levy election; a levy between bill and election refused.
- X9–X11: hidden-parent refusal for all seven old names plus levies; inverted period for levies. For six older names, X10 deliberately uses an absent source id to verify the *early parent guard*, not full successful citation of that table.
- X12–X17: future profile, start/end boundaries, void after entry, and two active systems with only one matching fee row.

Keep the distinction between branch coverage and all-table interoperability when describing results. This does not reopen round-1 S2: both specific scenarios it requested now have permanent checks.

## Notes and answers

### N1 — executed source comparison; database outcomes predicted: round-1 disposition

| Round-1 finding | Round-2 disposition and probe coverage |
|---|---|
| Codex B1; Opus B1, elected-date refusal | Closed by the `OR k.span @> $6` branch, with `$6 = v_snap.valid_at`, and the correction contract/resolver comment. K0–K6; X1–X8. |
| Opus B1, a citable row need not be the row read; Opus N1, missing city/type/service comparisons | Closed as a stated limit, not new enforcement: L5 and the draft citation bullet expressly say what is unproved. K fixtures and X2–X5 distinguish selected and merely citable rows. |
| Opus B2; Fable S1, first-day silent zero | Closed in the contract, design and DECISION-LOG: missing status or a city's missing fee row stops; recorded outside the city does not. This is an application requirement, not an implemented SQL billing stop. |
| Codex S1; Fable S5, invisible invoice | Closed by the unconditional `IF NOT FOUND` immediately after the invoice read, before source dispatch. S17; X9–X10. |
| Codex S2, missing correction/hidden-parent tests | Closed by K0–K6 and S17. Remaining coverage refinements are S1 above. |
| Opus S1; Fable S2, failed/testing meters | Closed by the explicit three-status population. G1 includes active, failed and testing, with inactive/removed counterexamples. |
| Opus S2, services without meters; Codex N3, report population | Closed as L3 and the contract's explicit report limitation. G1/G5 exercise the advertised population and tenant scope; the report is not the billing stop. |
| Fable S3, unsupported system hides a gap | Closed by the dated, nonvoid profile EXISTS in the report. G1e/G1f; X12–X17. Insert-time admission remains intentional. |
| Opus S3, wrong first day | Closed as L2 plus the contract's hold-for-repair instruction. X22–X23 pin the same-day-close refusal; no template-wide void mechanism is promised. |
| Opus S4, draft invoice date moves | Closed as L5 and the instruction to settle the date before citing. X24–X25. No revalidation on date change is claimed. |
| Opus S5, omitted admin/state/place coverage | F34/F34b and G1 now cover admin and normalization. Place-predicate removal is justified by existing invariants, discussed in N3; X18–X21. |
| Fable S4; Opus N3, inverted dates | Closed for the two new tables with a named 23514 before constructing the range. S18; X11. |
| Fable S6, positive older citation / known close / admin / ACL | S15, S14, F34/F34b and O3b supply these checks. S15 remains representative, not seven positive fixtures. |
| Opus N2, deadlock retry | Closed in the draft contract by naming 40P01 alongside 40001. No concurrency execution or proof is claimed here. |
| Fable N4, close in flight | Explicitly included in L4. S10/S14 illustrate recorded-close semantics sequentially; they do not simulate an in-flight transaction. |
| Fable N5, earlier-charge correction on a current bill | Remains a calculation-contract scope question: the base says a credit enters as the charge it corrects, not that every current-bill credit elects an earlier fee date. No new exception or earlier-period calculation machinery is promised. |
| Fable N6, another utility's id looks clean | Stated in the function comment and contract; G5. Caller must run the report for its own utility. |
| Fable N7; Opus N4, stale names | Resolver comment corrected and O3c added. AC-14/15/19 edits remain explicitly scheduled for the mirror in the contract draft. |
| Fable N8; Codex N4, older-test queue handling | The frozen diff retains draining deferred checks before ALTER and then restoring deferred mode. It neither disables nor removes the coverage check. C2 exercises the corresponding successful succession/check pattern; no reapply/restore result is inferred. |

The other round-1 notes about tenant isolation, row shapes, dates and lookup semantics are not new unresolved findings. Their representative checks are carried in the probe's O/F/C/Q sections. They are predictions here, regardless of who executed similar round-1 checks.

### N2 — executed contract/source review; predicted database examples: keep the citation rule additive

I would keep the additive rule for this patch. AC-19 asks the application to cite the rows it actually used, while the database guard establishes a necessary visibility condition. L5 now makes that distinction explicit. Tightening only corrections to `valid_at` would add a stronger date restriction, but still would not establish actual use or correct city/type/service. It is not required to close the prior refusal of a legitimately selected row.

The important separation is: **the calculation follows the elected rate date; the citation guard admits a broader set**. X2 predicts that May's lookup returns May's row; X3 predicts that June's row is nevertheless citable. This is intentional under the contract, not evidence that June may price the correction. Do not describe a successful citation as validation of the elected pricing rule.

The correction drafting choice is consistent with the supplied authority: AC-31 elects the rate date, not the premise's physical location; AC-47 requires the same recorded instant for place and levy reads. Keeping the city on the bill's own day and reading rates at the election does not change that recorded instant. The first-day exception when the election equals period end is stated explicitly in the draft and DECISION-LOG; it preserves the jurisdiction's D6-1 reference-day rule. Ryan's first-day missing-record stop remains intact. I found no additional contradiction requiring a new decision.

At the mirror, make AC-15's broad “every lookup / one pair” wording point explicitly to this franchise reference-day exception, alongside the already scheduled name update, so the contract does not depend on readers discovering the more specific rule elsewhere. This is a documentation integration note, not a demand to change frozen SQL.

### N3 — executed source inspection; predicted database behavior: report assumptions and older-table compatibility

The removed place predicates are redundant under ordinary writes, not merely untested conveniences. In `sql/tu.sql`, `enforce_premise_place_membership()` checks normalized state and whole-membership coverage (around lines 26741–26748); `enforce_service_location_state_vs_places()` refuses a different state under any nonvoid membership (26785–26794), including ended memberships; `enforce_place()` refuses a close beneath a nonvoid membership (26397–26421), and place identity edits are restricted. The report excludes voided memberships. X18–X21 probe each relevant route. Deliberately disabling those guards is not a supported counterexample.

The report's profile correlation contains tenant, state, service, system, nonvoid status and date containment. X12–X17 predict the boundary behavior and deliberately retain L3: with two active systems, one system's matching row can answer for the service, because the report does not identify which system serves the premise. This patch fixes “a system the utility does not run,” not that broader modelling limit.

For the seven older tables, the transaction-time predicate remains the earlier one. The new common NOT FOUND guard does intentionally remove the formerly successful path where a restrictive invoice policy hid the parent while exposing the snapshot. That is the fail-closed change requested in round 1, not a supported workflow to preserve. S15 predicts ordinary visible-parent success; X9–X10 predict the newly rejected path. I found no source-supported legitimate path that needs to cite an invisible parent. I have not positively exercised every older table.

### N4 — executed test-source inspection: mutation catches and runtime limits

The new mutation labels align with the actual first checks in source: removing the election disjunct targets K1; replacing the two windows with a continuous span targets K5; omitting the missing-invoice guard targets S17; omitting the inverted-period guard targets S18's named error requirement. Profile mutations target G1f with the matching voided/ended fixtures. G1's exact result checks the changed population and normalized state. F34 is a positive admin case, and O3b inspects function ACLs.

I found no new catch plainly attributable to an unrelated failure. That is a source assessment, not a reproduced 103/103. APPLY-labelled mutations intentionally test schema-registration rejection, and structural checks such as O3b/O3c are not behavioral proofs of all permissions or comments. The harness requires the named first failure, but a first-failure label alone does not establish exhaustive coverage. S1 identifies concrete missing cases.

The race source still checks observed waiting for three named fee/place schedules. Nothing in this review establishes all possible lock schedules, simultaneous fee/levy writes, replay concurrency, strict reapplication or restore equivalence. Those author-reported outcomes require the author's runtime evidence; a rollback-only probe cannot reproduce the patch's own COMMIT or the race runner's committed interleavings.

### N5 — executed limitation/contract review; predicted sequential examples: L1–L5 do not block

- **L1:** acceptable rule-side scope. Calculation, fee-line linkage and liability remain the money/core work; CI-044 stays PARTIAL. No calculation correctness is claimed by these SQL probes.
- **L2:** material but explicitly accepted template restriction. Hold a bill affected by a wrong first day; X22–X23 cover the underlying refusal.
- **L3:** acceptable preflight limitation with the core stop retained. G checks and X12–X17 cover representative report behavior; a clean report does not certify all bills.
- **L4:** remains the transaction-start visibility limitation governed by AC-47. Sequential Q/S probes are not proof that operational coordination is satisfied. Do not infer unconditional refusal of every concurrent close: the citation predicate still depends on whether the resulting known span contains an admitted day.
- **L5:** acceptable description of a necessary-condition guard and draft-date discipline. X1–X8 and X24–X25 make the remaining breadth visible. It would block a claim that the database proves the billed fee is correct; this patch does not make that claim.

## Probe handoff — predicted, not run

Run [01-r2-regressions.sql](codex-r2-probes/01-r2-regressions.sql) as the owner on a **fresh clone of tally with frozen r2 applied**, with TEMP revoked from PUBLIC, tally_app and tally_core as prescribed. The file includes its baseline fixtures and needs no other test file. It creates/changes no role and ends in `ROLLBACK`. Every caught error prints a `RAISE NOTICE` with SQLSTATE and full message; expected refusals also verify state and guard text. It stops on an unexpected failure. Historical stamp changes inherited from the frozen battery are owner-only fixture simulation and roll back.

Only this review and the probe were written. Author's round-2 probe output: **pending**.
