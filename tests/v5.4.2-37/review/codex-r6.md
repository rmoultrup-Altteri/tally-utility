# Codex review — v5.4.2-37, round 6

**Verdict: not yet.** No blocking mirror finding. One should-fix item: the new R2k calculation still rejects an honest three-calendar-day pair across the spring daylight-saving transition. This is a remaining case of the r5 timing finding, not a newly introduced permissive bypass. It needs a function-body change and a regression check, not a new column, key or law-row term.

All database outcomes below are **predicted, not executed**. The two supplied SQL probes are for the author to run.

## N1 — executed: provenance and review scope

Checked the brief against `review-brief-37-r6.md5` first, then every md5 in both tables: **37 matches, zero differences**. Brief md5: `9f5a0772863f4f2a71cbd4ae709553f0`. A final recheck also matched all 37.

Read the r6 plan before the three diffs; read all three r5 reviews, the r5 plan, the relevant design, source inventory and DECISION-LOG material in `application/`, and GBM's December 2 batch 6 rulings. Reviewed the changed functions and their callers, helpers, assertions and mutation targets. Worked alone; did not read `opus-r6.md` or `fable-r6.md`.

No Docker, psql, CI, races, mutation runner, terms runner or database tool was executed. No database or role was created or changed. The brief's battery, generic-plan, race, mutation and CI results remain **author-reported**, not reproduced here.

Offline checks performed:

- All five frozen Python files parse with `ast.parse`, without importing or executing them. The mutation list contains 205 entries, ending at M206.
- Both JSON schemas parse, and both schema texts and the seed SQL occur verbatim in the frozen patch. The YAML's SHA-256 matches the seed's source annotation (`b8982c2af6144246947fff3e05423a9fd419d11cf2b1c96bde694c162cbb5a75`).
- The terms, race, manifest, schema-builder and embed files, and all eight older battery/race ports, are byte-identical to their r5 counterparts.
- Checked probe delimiters, executable-body parentheses, psql directives, caught-error diagnostics and final `ROLLBACK`. Checked preservation of the original battery assertion calls. These are lexical/source checks, **not PostgreSQL compilation**. An initial overly broad lexical check treated a battery SQL string fragment as a complete statement; checking executable bodies while treating those fragments as strings passes.

Only this review and `codex-r6-probes/01-regressions-and-dst.sql` and `02-r2k-calendar.sql` were written.

## B — predicted: none

No unresolved issue identified in the permanent law-row wording, pledge terms, or acceptance table's key and columns. The short-pledge qualification is now explicit in the seeded Texas residential note and in the rule-table comment. The existing `short_pledge` term and the distinction between pledged and uncovered amounts remain consistent with the stated interpretation of Kyle's batch 6 ruling. The two readings awaiting Kyle and the other explicitly deferred questions are not findings here.

## S1 — predicted: fixed offsets are not local calendars across spring daylight-saving time

**Source:** `patch-37-frozen-r6.sql:3740–3745`; `battery-37-frozen-r6.sql` D2n8–D2n16. **Probes:** [01-regressions-and-dst.sql](codex-r6-probes/01-regressions-and-dst.sql), observations DST1–DST3; [02-r2k-calendar.sql](codex-r6-probes/02-r2k-calendar.sql).

The new formula applies the **same fixed offset** to both timestamps for each `h` in `generate_series(4, 10)`. A real US zone can change its offset between the sendings.

For a tariff requiring three calendar days between steps:

| Sending | UTC | New York local time |
|---|---|---|
| First step | 2026-03-07 04:30 | March 6, 23:30 EST |
| Second step | 2026-03-09 04:15 | March 9, 00:15 EDT |

Three local dates have passed. Every constant offset in the r6 range counts only two dates here, so the predicate still raises **23514 [R2k]**. An offline Python date/zone calculation confirms those counts; PostgreSQL execution remains predicted.

This is not the former evening/evening allowance or a working-day question. The r6 header says R2k takes the most any US zone counts, and the r6 plan says the honest midnight refusal has been replaced. This pair falls outside that description. It was also refused by r5: r6 fixes the ordinary cases, but not this transition case. Waiting longer before the cut-off cannot repair the recorded spacing; another second-step sending is required.

**Suggested fix:** count dates using the supported US zones' offsets at each sending, preserving the intended permissive maximum, and add this transition pair with positive and negative controls. This is a should-fix function issue, not a mirror-format blocker. It need not reopen the law or the known limits.

Predicted observations:

| Probe | Expected result on frozen r6 |
|---|---|
| 01 / DST1: pair above | 23514, [R2k], “before the next” |
| 01 / DST2: same first sending, second at March 9 05:15 UTC | ACCEPTED; both the formula and New York count three |
| 01 / DST3: same clock pattern one week later, March 14–16 | 23514, [R2k]; only two local dates |
| 02 / expression extracted from installed function | Counts 2/3 for DST1 (fixed-offset/New York); 3/3 and 2/2 for its controls |

Probe 01 constructs historical fixture timestamps as the owner and restores each affected user trigger's original enable mode before the application decision. The final decision and citations run as `tally_app` with the frozen guard enabled. It separately prints `SETUP COMPLETE` and the action outcome. A `SETUP FAILED` line proves nothing about the action. Probe 02 independently checks the installed expression and its arithmetic; it does not claim to exercise an INSERT or its other guards.

## N2 — predicted: disposition of the r5 findings

All behavior checks named here are retained in probe 01; their outcomes are predictions pending the author's run. Mutation references below identify source definitions, not mutation runs performed by me.

| r5 item | r6 disposition |
|---|---|
| Opus S1: returned payment restricted to a corrected bill's predecessor | Answered in source: compare lineage roots for the notice's bill, its parent and its relevant children. D2p42–D2p45 include the no-return control and all three relationships; M199 targets the family comparison. |
| Opus S2 / Fable S1: an unaccepted, unmade-up short pledge | Answered for the permanent row and rule comment: it protects nothing until made up or accepted. The pledge values and acceptance table need no further permanent change identified here. |
| Fable S3 / Opus N6 / Codex's midnight observation | Ordinary noon/evening and midnight cases answered by D2n8–D2n16; both step endpoints remain the latest prior and earliest next sending. S1 above is the remaining transition case. |
| Opus N1: old ledger return followed by a later NSF status | Answered: the ledger timestamp takes precedence for NSF status when an effective ledger return exists; D2p37/D2p38 and M195/M196 target the distinction. Reversed-with-bank-code keeps its explicit status fallback. |
| Codex S1 / Opus S3 / Fable S2: missing behavior checks | Addressed by D2n13, D2p36–D2p41, D2p46–D2p48 and Q1h, with targeted mutations. D2p37 supplies the old-ledger boundary missing in r5; D2p22/D2p23 retain current-return controls. |
| Inert close-floor clause | Removed. The potentially different floor is below the tariff's first day; the existing date-range restriction already rules out a close there. The retained Q checks cover observable closing boundaries, including the new load exclusion check Q1h. |
| Opus N5 / Fable N6: return/decision race and transaction-start timestamps | Explicitly bounded by L13 and existing L7; no concurrency guarantee inferred or tested here. |
| Opus N2/N4 / Fable N2: terminal return undo and NSF classification | The r6 application's contract list now states both the undo boundary and that the database does not force the `nsf` classification. The old-return restoration-as-adjustment distinction is also stated. |
| Fable S1 notes: no-agreement pledge and weekend movement | The r6 contract expressly supersedes the old -24 no-agreement comment. Weekend movement remains the previously accepted core contract; not a new database requirement. |
| Opus N3 / Fable N3–N4: fee-bill scope, sibling bills and issuance history | Scope is deliberately retained, with the unrelated-bill reading still awaiting Kyle; the new tests cover discarded drafts, later issuance and paid imported bills. No reopening of that stated reading. |
| Fable N5: close-floor wording | L10 now explicitly identifies the earliest possible sending day. |

The timing and lineage changes preserve the existing service, premises, customer, refund, line-restriction and remaining-return predicates. I found no new permissive path introduced by r6 within the stated contracts. This is a source conclusion supported by the retained regression probe, not an execution or race result.

## N3 — executed: small documentation follow-through

The brief and r6 plan summarize Codex r5 as **“ready.”** The saved `codex-r5.md` actually ends **“not yet — stopped on checksum drift,”** retaining its implementation analysis as pre-drift work. Its implementation conclusion was no blocking defect plus one testing gap. Correct the summary when the review record is next updated; this does not invalidate the matching r6 freeze.

The example `law/disconnect/examples/disconnect.tx_residential.yaml:4–5` still states the pledged/uncovered protection without the new short-pledge qualification. Its actual term remains `when_made_up_or_accepted`. Adding the qualification to the example header would complete Fable's request to make the explanation consistent wherever repeated. The permanent seeded note is already corrected; this is a documentation note, not a mirror blocker.

## Probe handling and answers

Both files are entered **as owner on their own fresh disposable clone with frozen r6 applied**, with TEMP revoked as the brief requires. Both end in `ROLLBACK`, contain no COPY, use no psql variable interpolation, and print SQLSTATE and full message for caught errors. Probe 01 retains the complete battery and its assertions, adding diagnostics and independent observations. Its inherited “all checks passed” line certifies the battery assertions, **not** that every added observation was admitted or matched its prediction. Read the DST action lines separately.

1. **Is each r5 finding answered?** The permanent wording, returned-payment cases, test gaps and stated contracts are addressed. The timing fix retains the spring-transition case in S1; the example wording has N3's small follow-through.
2. **Did r6 break or loosen anything, or refuse an honest act?** No new regression or permissive bypass found. It still refuses the honest DST pair in S1, also refused by r5.
3. **Anything fixed at the mirror still wrong?** None identified. S1 can be repaired in the function body and tests; no schema redesign or full new review round is requested.
