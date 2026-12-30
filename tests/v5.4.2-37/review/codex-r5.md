# Codex review — v5.4.2-37, round 5

**Verdict: not yet — stopped on checksum drift.** All 37 checks matched initially and at an intermediate recheck. The final recheck, after drafting this review, found that `law/disconnect/disconnect_rules.yaml` no longer matches the brief:

- Expected: `8b836e1a32b8e4c70f6de90cdb395d66`
- Actual: `6576f954c96cdf21a085a6247db8f812`

The other 36 checks still match. I stopped immediately, did not read the changed YAML contents, and have not assessed or approved the changed review set. A matching freeze is required before the requested review can be completed.

The completed source analysis below is retained as **pre-drift work**, not a final approval: it found no blocking implementation item, judged the r4 findings answered within the stated limits, and identified one should-fix testing gap. All database outcomes are **predicted, not executed**; the probes have not been run.

## N1 — executed: provenance and scope

Before reviewing implementation, checked the brief against `review-brief-37-r5.md5` (`6befbbcf38fd2f9b4acd4aded981c947`) and every entry in its two tables: **37 matches, zero differences**. An intermediate recheck also matched all 37. The final recheck failed on the YAML file identified above; the review stopped there.

Read the r5 plan first, then the diffs; consulted the r1 brief, the three r4 reviews, the design, source inventory, relevant DECISION-LOG and PATCH-LESSONS material, and GBM's December 2 batch 6 rulings. Worked alone. Did not read `opus-r5.md` or `fable-r5.md`.

No Docker, psql, CI, race, terms runner, mutation runner or manifest generator was executed. No database or role was created or changed. The author's 355 checks, generic-plan run, races, terms results, mutation catches and CI results remain author-reported evidence.

Executed offline checks:

- Parsed all five frozen Python files with `ast.parse`, without importing or executing them. The frozen mutation list contains 192 entries; its numbering ends at M193.
- Parsed both JSON schemas and confirmed their text and the seed SQL are embedded verbatim in the frozen patch. The old `later_of_billing_period_and_pay_by` enum spelling has no remaining occurrence in the frozen patch.
- Compared the four carried invariant function definitions with the latest definitions in `sql/tu.sql`: identical outside their manifest arrays. The initial comparison script used too broad an end marker for the last lateness definition; comparison bounded at the function terminator passes.
- Compared all eight older frozen battery/race ports with r4: byte-identical.
- Used `bash -n` only on the four frozen shell files; syntax checks pass. No shell script was run.
- Checked the probes' SQL quote/dollar delimiters, parentheses outside strings, function/DO body delimiters, absence of psql substitutions, and final `ROLLBACK`. These are lexical checks, **not PostgreSQL compilation**. YAML/schema runtime validation was not performed.

Only this review and the three SQL files in `codex-r5-probes/` were written.

## Probe evidence

Each file is entered **as owner on its own fresh disposable clone with frozen r5 already applied**, with TEMP revoked from PUBLIC, `tally_app` and `tally_core`. Each ends in `ROLLBACK`; none runs COPY or changes roles' definitions.

1. [01-review-probes.sql](codex-r5-probes/01-review-probes.sql) retains the complete frozen battery and its assertions, adds full SQLSTATE/message notices to exception handlers, and inserts independent observations before Q changes the standing tariff. Added observations roll back individually. Historical cash timestamps are supplied by the owner through enabled cash guards; subsequent restoration entries and cut-off attempts use `tally_app`. Invoice fixtures retain the battery's explicitly owner-only history construction. The additional 81-case pledge comparison is an assertion.
2. [02-ledger-time-mutation.sql](codex-r5-probes/02-ledger-time-mutation.sql) runs the complete frozen battery with precisely `AND l.created_at >= n.sent_at` removed from the ledger branch. All original behavior assertions remain. H5 alone is changed to **expect** the body invariant to detect this deliberate drift. The mutation and fixtures roll back together. This is a hand-selected probe, not execution of the mutation runner.
3. [03-isolation-probes.sql](codex-r5-probes/03-isolation-probes.sql) calls the existing rule, pledge and subject-lock isolation gates under READ COMMITTED, READ UNCOMMITTED, REPEATABLE READ and SERIALIZABLE. Each transaction rolls back. These are gate probes, not race simulations.

An added observation's `SETUP FAILED` establishes nothing about the intended action. Look for `SETUP COMPLETE` followed by `ACCEPTED SQLSTATE=00000` or `ACTION SQLSTATE=... message=...`. The synthetic rollback exception is also identified and printed. The inherited battery's final success text certifies its assertions, not the correctness of every added observation's outcome.

## B0 — executed: checksum gate failed at final recheck

The brief requires stopping when any checked file differs. The YAML mismatch above prevents final approval of this review set. This is a provenance stop, not a newly identified implementation defect. I made no attempt to inspect, repair or reinterpret the changed file.

## B — predicted implementation findings before drift: none

Before the provenance stop, I found no unresolved r4 blocking defect and no new defect that requires a schema, format, key, column or seeded-row change before the mirror.

## S1 — predicted: test the ledger branch's own before/after-notice boundary

**Source:** `patch-37-frozen-r5.sql:3643–3649`; `battery-37-frozen-r5.sql:1082–1094`; mutation definitions M157, M178, M179 and M193.

D2p17, “nor one returned before the notice went out,” uses `bounced('40 days')`. That helper creates a terminal payment fixture with a chosen status timestamp and **no posting or return ledger entries**. It proves the status branch's time condition. It does not prove the newly added `l.created_at >= n.sent_at` condition.

D2p22/D2p23 exercise current ledger returns; D2p35 exercises a current return fully undone. None supplies a still-effective ledger NSF recorded before the notice while the payment remains `posted`. M178 removes the whole ledger match, M179 makes it unconditionally true, and M193 removes the remaining-amount condition. Those are useful tests of other predicates, but not this boundary.

Predictions supplied for the author:

| Probe | Prediction |
|---|---|
| 01 / T1: posted payment, real NSF 20 days ago, N1 sent 12 days ago | ACCEPTED |
| 01 / T2: same shape, NSF one day ago | 23514, [R2o] |
| 01 / T6: T1 with only the ledger timestamp predicate removed | 23514, [R2o] |
| 02: complete original behavior battery with that one predicate removed | Behavior checks still pass; H5 detects the altered function body |

Add the T1/T2 behavior pair and a targeted mutation. The frozen code has the right comparison; the gap is that an over-restrictive regression could survive behavior tests. D2p17's label should not be read as covering both return representations.

## N2 — predicted: disposition of every r4 action item

The evidence below is in probe 01's retained battery unless another added observation is named. These are source conclusions awaiting the supplied probes, not claims that I ran the named checks.

| r4 finding | r5 disposition and evidence |
|---|---|
| Codex B1: ledger return with payment still posted | Answered: R2o now reads descendants of the payment's arrival entry. D2p22 and D2p23 cover full and partial returns; D2p24 the standing payment; D2p35 the undone return. |
| Codex S1; Opus S4; Fable S5: returned refund | Answered: incoming-payment branch excludes `payment_method='refund'`. D2p26 uses the refund's actual cash path. |
| Codex S1: irrelevant child service, premises or line | Answered: restricted child scope includes service and premises; a line restriction further narrows service. D2p29–D2p32, with relevant-return controls D2p14/D2p15/D2p22. |
| Opus S3: payment restricted to parent of notice's bill | Answered: the parent is explicitly matched. D2p27 refuses, paired with D2p28. |
| Opus S1; Fable S1: two evening sendings too close | Answered: R2k compares the larger of the unshifted gap and the gap with both sendings shifted. D2n11 refuses two evenings apart, D2n12 accepts three; D2n9 retains evening-to-noon acceptance. |
| Opus S2; Codex S3: evening close floor and copies | Answered: floor uses the earliest possible sending day, bounded below by the tariff's start, and excludes copies and loads. Q1d–Q1g cover copy, evening, noon and another class; added C2 covers a load. |
| Codex S2; Opus N1/N2; Fable N3: drafts and discarded drafts | Answered: an unissued void no longer suppresses the service fallback; R2l's competing-service test requires evidence of issuance by the notice. N4k and D2p21 cover the individual changes; added C1 combines a discarded gas draft, fee-only live child, service result and cut-off. |
| Fable S4; Opus N3: issued child with NULL first-issue time | Answered using the existing long-ago convention. D2p33 exercises the NULL timestamp; D2p7 retains the refusal of genuinely later issuance. |
| Opus S5; Fable S2/S3: pledge meaning and attribution | Answered in the rule-table comment, acceptance-table comment, seeded source note and Texas example: pledged and uncovered amounts have distinct ends; the interpretation is attributed to Kyle. See N4. |
| Opus Q5; Fable S6: uncovered branches | The identified reversed-with-code, customer and notice-kind branches gain D2p25, D2p31 and D2p34. Q1g adds the class boundary. The two omitted close-floor clauses have the plan's structural explanation; I found no contrary reachable shape in this review. S1 above is a separate gap in the newly added ledger branch. |

The remaining r4 notes have explicit dispositions rather than silent omissions: verbal pledges protect nothing until writing arrives; any bank's return is recorded as NSF; acceptance withdrawal remains additive; the order-meter visit limitation remains; unrestricted money still has conservative customer-wide scope. The close-floor indexing observation remains an unmeasured performance note, not a correctness finding. I found no r4 action item half-implemented.

## N3 — predicted: boundaries considered, including the known refusal

**R2o's ledger net.** `ledger_tree_ids` excludes its root. Adding `l.amount` to the descendant sum therefore neither doubles nor omits the original NSF amount. A full undo leaves zero; a remaining partial return stays positive. Probe 01 retains D2p23/D2p35 and adds T3, an old return corrected before N1, predicted ACCEPTED. Added T7 attempts an undo after the payment reaches terminal NSF status and is predicted to refuse with 23001; the still-posted correction case is therefore the relevant ordinary path; this review does not assume a terminal payment can be reopened.

**Restoring an old correction.** Probe 01 T4/T5 makes the classification boundary visible: an NSF recorded before N1, corrected before N1, then restored afterward. With the new positive row typed `adjustment`, T4 is predicted ACCEPTED; with it typed `nsf`, T5 is predicted 23514 [R2o]. The former is a correction restoring an older event, not evidence of a newly recorded bank return under the plan's stated contract. I do not count it as a proven bypass. If the application intends a later correction restoring an old return to require fresh notice too, that needs an explicit extension: the current predicate uses the NSF event's original recording time, not the time its subtree most recently changed. A new bank return must follow the plan's NSF contract. This distinction should survive into the application contracts rather than being inferred from a positive amount alone.

**Just after midnight.** Added L1 uses 01:00 UTC on day D and 06:00 UTC on D+2. In December Eastern time these are the evening before D and just after midnight on D+2, three local dates apart. Both are in the early-UTC band, so the computed gap is two and the probe is predicted to refuse with 23514 [R2k]. This is precisely the r5 plan's declared L1 limitation, not an undisclosed regression. A later second notice repairs the sequence. The ordinary evening/evening and evening/noon cases have the retained positive and negative controls above.

**Close floor and bills.** Added C2 is predicted ACCEPTED: a loaded notice does not hold TA open. Added C1 is predicted ACCEPTED with `{gas,water}` from `disconnect_services`, followed by a gas cut-off supported by the fee-only child. The retained tests separately reject an actually issued-and-voided gas child and accept an issued child lacking its imported timestamp. These distinguish “never issued” from “issued at an unknown old time.”

I found no new path around the changed rules within the documented event representation and limits. The supplied isolation probe predicts READ COMMITTED acceptance and 25000 refusals at the other three named isolation levels. It does not establish concurrent execution safety. L7/L8/L10 and the absence of a cash-return/decision lock handshake remain limits, not newly claimed guarantees.

## N4 — executed source comparison: meaning and mirror cost

The changed format now consistently names `later_of_billing_period_and_pay_by_date`. `protects` identifies the end for **the amount pledged**. Uncovered money has the billing-period end. The acceptance comment also says what acceptance changes and explicitly excludes verbal-only protection. Kyle's identity and ruling date are present in the permanent law row's source note and the example. This resolves the r4 ambiguity without a second mandatory field.

The r4 plan still supplies the business-day movement of the pay-by date; the r5 comments supply the no-agreement fallback and the received-date billing period. These belong in the mirror's application contract. The two interpretations awaiting Kyle are now honestly identified as interpretations: acceptance's effect on the uncovered balance, and a return restricted to another bill. I accept the brief's instruction that neither holds this patch. I found no wrong reason in “Left as they are.”

The permanent choices worth preserving are the enum spelling, the pledged/uncovered distinction, the attribution in the seeded row, and one final acceptance per pledge. A later uncovered-amount option can be additive only if its absence continues to mean billing-period protection. An acceptance-ending record and another short-pledge option are also additive. No additional pre-mirror format or column correction is identified here.

## N5 — predicted: pre-drift answers to the brief

1. **Every r4 finding answered?** Yes, with the explicit dispositions in N2 and N4. The new test gap is S1.
2. **Anything broken, loosened, or an honest act refused?** No new undisclosed case found. The midnight minimum-wait refusal is the acknowledged L1 case, with an executable probe supplied.
3. **A path around a changed rule?** None established within the stated contracts. N3 records the correction-classification boundary so the author can inspect the actual results and preserve the intended contract.
4. **Tests weaker than their labels?** D2p17 covers status timing only. The new ledger timing predicate needs its own pair and mutation. The other changed checks inspected have corresponding causal predicates; the reported pass counts were not reproduced here.
5. **Costly after the mirror?** The pledge enum and permanent meaning/source note mattered, and r5 resolves them. No blocking permanent-record change remains. S1 can be fixed entirely in tests.
