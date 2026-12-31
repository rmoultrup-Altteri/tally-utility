# Codex review — v5.4.2-37, round 8

**Verdict: ready**, under this brief's restriction that only the permanent rows/terms and the new table's key and columns can block. **Two should-fix findings**, both predicted, remain in executable comparisons/guards. This is not a claim that the database tests passed or that these findings should be ignored before application use.

## N1 — executed: provenance, scope and verification

Checked the brief against `review-brief-37-r8.md5`, then every entry in both tables **before reviewing source: 38 matches, zero differences**. Brief md5: `3171821147d0ba2af0d888f9e2415ed8`. Rechecked all 38 at completion: still match.

Worked alone. Read the r8 brief and plan, four r7-to-r8 diffs and corresponding frozen source, the r7 Codex review, the collections design and inventory, relevant DECISION-LOG entries, and GBM's `application/kyle-decisions-2026-12-30-cut-offs-and-pledges.md`. Did not read `opus-r8.md` or `fable-r8.md`.

No Docker, psql, CI, races, database tools, terms runner or mutation runner was executed. No database or role was created or changed. The brief's 402 checks, generic-plan run, race results, 226 mutations and 89 CI steps are **author-reported**, not reproduced here. All database outcomes in this review are **predicted**, with probes below.

Executed offline checks:

- All five frozen Python files parse with `ast.parse`; none was imported or run.
- Both JSON schemas parse and are embedded verbatim in the frozen patch; the seed SQL is embedded verbatim too. YAML SHA-256: `323d73ceaac0d8f5a63732aacf11d63e8562aa6d3a3637571ca690e6c056a0af`.
- Comparing embedded r7/r8 law documents identifies changes only to `source_note` and `terms_source` in the investor-owned/cooperative residential and small-commercial rows.
- The terms runner, manifest filler, embed script, disconnect race script and eight older battery/race ports are byte-identical to r7. The patch, battery, mutation runner and schema builder changed.
- Both probes pass lexical checks for string/dollar delimiters and parentheses, including executable dollar bodies. Their only psql directive is `\set ON_ERROR_STOP on`; neither uses COPY or psql variable interpolation; each ends with `ROLLBACK`. This is **not PostgreSQL compilation**.
- Removing probe 01's marked observation block and added exception diagnostics recovers the complete frozen r8 battery, apart from whitespace.

Only this review and the two files in `codex-r8-probes/` were written. The existing `codex-r8.log` was not edited.

## B — executed source assessment: none

The frozen rows and new vocabulary express the supplied rulings. No missing permanent column or different key was identified.

- Both 7.45 rows now use `earliest = after_delinquent / 5 / working_days`. Residential medical filing uses `delinquent_day / 5 / working_days`. The notes say the count starts on the first working day after delinquency and that the two waits may run together. This preserves Kyle's Jan 25 → Jan 26 delinquency → Jan 27–Feb 2 count → Feb 3 cut-off example, rather than replacing it with a universally equivalent six-working-day term.
- Residential `stops.notice` now includes the plan and medical hold. Small commercial includes the plan in all three lists, without importing residential-only medical/weather protections.
- The residential law row says forecast **high**, 32°F, 24 hours, alongside the day-before high. The standard example expressly labels forecast **low** and medical requests until cut-off as the platform's additional protections. That matches Ryan's DECISION-LOG ruling; choosing the high remains allowed.
- The twenty-day hold and `hold_stands` survive plan breach. Pledge terms retain the separate end for the covered amount and the billing-period end for the uncovered amount, with acceptance/payment-of-rest qualification. The updated table comment no longer calls that answer pending.
- Answer 7's wrongful-cut-off correction is explicitly deferred by the r8 plan. P2's pledge-related expiry of a notice is explicitly assigned to the core in the patch header. Neither is silently represented as implemented here.
- `agency_pledge_acceptances` still identifies the pledge as its primary key and records tenant, acceptance day, reason, creation time and actor (patch lines 4098–4115). The new rulings do not require a different acceptance key or field.

Database checks of the seeded documents, schema registration, table contracts, acceptance behavior and tariff boundaries are retained in **probe 01**, K/V/F/L/H sections; their outcomes remain predicted. This paragraph's approval of wording is a source assessment, not independent legal research.

## S1 — predicted: equivalent calendar-day terms are rejected in the reverse direction

**Source:** `patch-37-frozen-r8.sql:2618–2624` and `2667–2680`. **Probe:** [02-term-ranking.sql](codex-r8-probes/02-term-ranking.sql).

The added comparisons charge one extra day when a law counts from delinquency and the tariff counts from the due date. In the reverse direction they demand the same count, even for **calendar days**.

With delinquency the next calendar day, six calendar days from the due date and five calendar days from delinquency have the same endpoint for every due date. Nevertheless, law `after_due / 6 / calendar_days` versus tariff `after_delinquent / 5 / calendar_days` produces an `earliest:` objection. Likewise, law medical filing `due_date / 6 / calendar_days` versus tariff `delinquent_day / 5 / calendar_days` produces a `medical:` objection. This is an honest-equivalent tariff refusal, not admission of a less protective tariff.

Predicted probe results:

| Label | Comparator result |
|---|---|
| `EARLIEST_CALENDAR_EQUIVALENT` | One `earliest:` objection — finding |
| `MEDICAL_CALENDAR_EQUIVALENT` | One `medical:` objection — finding |
| `EARLIEST_CALENDAR_SAME_COUNT` | Empty objections |
| `EARLIEST_WORKING_SHORT`, `MEDICAL_WORKING_SHORT` | Objection in the named part |
| `EARLIEST_WORKING_SUFFICIENT`, `MEDICAL_WORKING_SUFFICIENT` | Empty objections |
| `EARLIEST_WORKING_REVERSE_SHORT` | `earliest:` objection — appropriate control |
| `MEDICAL_UNTIL_CUTOFF` | Empty objections |

**Fix:** give the reverse calendar-day comparison its one-day credit, in both places. Do not apply that credit indiscriminately to working days: due Friday, delinquent Saturday, a five-working-day count from either anchor can finish together, so reducing six to five can lose protection. Add the equivalent-calendar cases to F2l and mutation coverage. Probe 02 calls the comparator directly; it does not claim successful insertion of a synthetic law or tariff.

## S2 — predicted: R2p forgets a medical hold during the last local evening

**Source:** patch `3674–3680`, `3769–3776`. **Probe:** [01-regressions-and-hold-boundary.sql](codex-r8-probes/01-regressions-and-hold-boundary.sql), four added observations immediately before D2r1.

Here `v_day` is the notice's **UTC sending date**, not the decision date. R2p excludes the hold when `effective_end_date < v_day`. A notice at 03:00 UTC can still be on the hold's last day in Chicago. For example, December 18 at 03:00 UTC is December 17 at 21:00 CST; a hold ending December 17 has not passed its last local day. R2p nevertheless discards it and permits the old notice to support a later decision. The customer should receive a new notice after the hold.

The surrounding code already computes `v_early` to acknowledge that early UTC sendings may belong to the previous local date, but R2p does not use it. L1's assignment of exact local eligibility to the core explains why database acceptance is not authorization to cut off; it does not make this new historical-notice check complete.

The probe uses a notice twelve days before its run, a synthetic twenty-day hold activated before that sending, no recorded exit from active, and a tariff explicitly listing `medical_hold` under `stops.notice`. It restores the original enable mode of every affected user trigger before the decision is attempted as `tally_app`.

| Observation | Sending / hold last day | Predicted ACTION |
|---|---|---|
| `LOCAL_LAST_DAY` | 03:00 UTC; hold ends on preceding UTC date, still Chicago sending date | ACCEPTED — gap |
| `UTC_LAST_DAY_CONTROL` | 03:00 UTC; hold ends on UTC sending date | 23514, `[R2p]` |
| `EXPIRED_CONTROL` | 18:00 UTC; hold ended the previous date | ACCEPTED — valid fresh notice |
| `EXPIRED_AFTER_NOTICE_CONTROL` | 18:00 UTC; hold ends the following date, before today's decision | 23514, `[R2p]` — spent notice stays spent |

**Fix:** account explicitly for the local sending-day ambiguity in the expiry test, consistent with the project's permissive database-floor contract. Add this boundary and its controls to the battery. No permanent law-row change is needed.

## N2 — predicted: R2p/R2q ordinary cases and regression coverage

**Source:** patch `3762–3788`; frozen battery D2r1–D2r9 and D2s1–D2s4. **Probe:** 01 retains those cases and the entire earlier battery.

R2p's historical test is not merely a current-status check. Subject to S2, the predicted results are:

- D2r2/D2r4: a later medical activation or plan spends the notice where the tariff lists it; 23514 `[R2p]`.
- D2r6: an activation before the notice, ended after sending, also spends it; 23514 `[R2p]`.
- D2r7/D2r8: a recorded exit before sending, or a medical last day well before sending, leaves a fresh notice usable.
- D2r9: a plan's nominal last date alone does not restore the notice; 23514 `[R2p]`. This is the r8 plan's explicit recorded-end rule, not an accidental extra refusal.
- D2r1/D2r3/D2r5: neither enrollment, or the applicable tariff not listing that type as a notice stop, leaves the notice usable. That honors the municipal tariff distinction.

R2q's predicted D2s1/D2s2 outcomes are 23514 `[R2q]` for a return or bounce attached to the cited communication. D2s3/D2s4 admit delivery and a return belonging to another notice. The predicate deliberately makes no return-reason exception, consistent with the plan's inclusion of refused letters.

The code reads visible enrollment/return records when the eligible decision is checked; it adds no waiting protocol for concurrent records. L13 explicitly discloses that limit. Neither this source review nor the single-transaction probe proves concurrency behavior. The supplied race scripts were not run.

No additional unintended r8 regression was identified in source. The old R2o predicate, calendar-spacing helper, table keys and older battery/race ports did not change. This is a bounded review finding, not a claim that all executions succeed. Probe 01 retains their regression checks and invariant assertions for the author.

## N3 — executed: documentation and direct answers

The r8 plan and DECISION-LOG now settle the previously pending questions. The older design and source inventory retain historical wording such as “until Kyle answers”; read them with the dated r8 plan, not as the current values. Updating those summaries would prevent confusion, but the frozen seed notes themselves have been corrected.

1. **Rows, notes, two terms:** match the supplied Kyle/Ryan rulings; no blocking permanent-shape defect found.
2. **Ranking:** no new less-protective admission identified in the reviewed cases. Equivalent reverse calendar comparisons are wrongly refused (S1); working-day asymmetry remains necessary.
3. **R2p/R2q:** ordinary cases follow the plan; R2p misses a last-local-day hold (S2). Recorded-end plan conservatism is intentional. No additional honest R2q refusal identified within the stated return rule.
4. **Other regressions/loosening:** none identified beyond the two findings; database verification remains for the author.

## Probe handling

Run each probe **as owner on its own fresh disposable clone with frozen r8 applied**, with TEMP revoked from PUBLIC, `tally_app` and `tally_core` during preparation. Neither probe creates, drops or alters a role. Both finish with `ROLLBACK`.

Probe 01 uses owner-only surgery for historical fixtures, then restores trigger modes for its added ACTIONs. It is not evidence that the application can alter historical records. Every caught error, including deliberate rollback sentinels and the inherited battery catches, prints SQLSTATE and message with `RAISE NOTICE`. Read each ACTION only after its `SETUP COMPLETE`; `SETUP FAILED` proves nothing about that guard. The inherited final battery banner covers its assertions, not the added observations.

Probe 02 reports the comparator's objections, not a forced exception; successful calls print SQLSTATE `00000`. Unexpected errors print SQLSTATE and full message. Neither probe relies on psql's `LAST_ERROR_SQLSTATE` or uses COPY. No database execution result is asserted here.
