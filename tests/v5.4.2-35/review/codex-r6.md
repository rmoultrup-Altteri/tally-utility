# Codex — v5.4.2-35, round 6

**Verdict: ready.** No B (blocking) or S (should-fix) items. The r5 blocker is closed in source. All database outcomes below are **predicted**, not executed; the probes are for the author to run.

## N1 — executed: checksum gate and review scope

Before reviewing implementation, checked the brief against `review-brief-35-r6.md5` (`9baf4d8880fdd3a241c7e3afde0c7cce`) and every entry in both tables: **all 46 hashes match**. Read the three supplied diffs first and later verified that each exactly matches the corresponding frozen r5/r6 file difference. Read the r6 plan, all three r5 reviews, relevant source, design R1–R6 and build settlements, inventory, DECISION-LOG, AC-70, PATCH-LESSONS index and relevant temporal, lock and test sections, and Kyle's answers 18–19 in gas-billing-memory.

Worked alone. Did not read `opus-r6.md` or `fable-r6.md`. No docker, psql, CI, races (including selftest), mutation runner or database validator was run. Only this review and the two SQL probes were written. “Executed” means source inspection or local text/syntax checks, never a database observation.

## N2 — predicted: both date-reader fixes close their reported defects

Evidence: `patch-35-frozen-r6.sql:1994`–2026; [Probe 01](codex-r6-probes/01-preview-to-issued.sql), and [Probe 90](codex-r6-probes/90-frozen-battery-diagnostics.sql), especially S4h2, S4h3, S4o5, S4o6 and S4s.

The two `least(...)` calculations now use `s.root_at` and `s.own_at`, the same effective timestamps used by the sending tests. An unsent original uses `now()` on both routes; an unsent correction uses it for its own routes while retaining its original's coordinates. This removes r5's ahead-dated draft discrepancy without changing the law/delay-length coordinate, which remains the current bill's printed `invoice_date`.

Probe 01 checks **18 actual draft-to-pending pairs**: original/correction × printed date T−4/T/T+3 × end yesterday/end today/no end. It checks concrete expected dates as well as equality. Predicted coverage day: T on both reads. Predicted due date: printed date +15 after yesterday's end, otherwise printed date +25. In particular, r5 B1 now reads T+28 both before and after issuance, rather than T+18 then T+28. Facts and the UTC day are held fixed; this does not promise equality across new proof, end events, history edits or a different sending day.

For an already-sent bill whose root was sent, r6 substitutes the same non-NULL timestamps r5 used, so every CASE input is unchanged. Probe 01 also compares those sent fixtures against a temporary copy of the exact frozen-r5 helper. The intentional exception is a descendant of a never-sent original: r6 no longer assigns that original today's sending time. Its printed date remains available, and the descendant's own tests can decide. Probe 90 S4s predicts the sent duplicate keeps the delayed T+20 date after the end, closing Opus r5 N1. This is not a rule that every such descendant always uses its own date: the original's printed-date branch still has precedence where it qualifies.

## N3 — executed source review: the other r5 findings are addressed

| R6 plan item | Disposition |
|---|---|
| Draft preview and never-sent original | Closed in source; predicted behavior and probes in N2. |
| Correction sending branches and same-day boundary | S4o6–S4o8 and S4p2 added. M208–M215 target the new date expressions, never-sent root, correction fallbacks and strict day comparisons with named behavior checks. |
| L6 omissions | Both requested qualifications are now explicit: clerk day versus UTC sending day, and original-first precedence after an end. They describe the retained r5 rule. |
| Unobserved race startup | `HELD` resets to zero for each `two()` call, becomes one only after observing A in `PgSleep`, and is checked before verdict damage/readback classification. A missing observation yields BROKEN. The literal selftest case covers that branch. |

The startup change still launches B after an exhausted poll; it changes how that inconclusive leg is classified. It does not turn an unobserved barrier into proof of ordering. No race or selftest was executed.

The new frozen preview checks assert concrete draft dates but do not themselves issue each same draft and compare both reads. Probe 01 supplies that additional lifecycle check. This is a coverage note, not a remaining implementation defect.

## N4 — executed source review: remaining brief questions and limits

No additional design/ruling omission or bypass was found in the r6 delta. This is a focused round-six conclusion, not a newly executed role × isolation × statement-shape matrix.

The patch diff adds no trigger, grant, policy, isolation exemption, lock acquisition or writer branch. The changed helper also feeds proof and close-floor selection; their existing issued/nonvoid filters remain. The comparator, calendar, citation and plan implementations and the earlier-patch fences are unchanged. Probe 90 preserves the frozen battery's role, constraint, replica/history, citation, plan, floor and invariant checks for the author's execution; their expected results remain predicted. No concurrent wait, deadlock or retry was measured.

All five older frozen test ports are byte-identical to r5, as are `terms-35` and `fill-manifest-35`. All 34 law-file hashes are unchanged from r5. I carry the settled review of those unchanged areas rather than claim a fresh legal-source audit or re-prove the ports. The modified invariant entry is the helper's fingerprint; the supplied patch diff exposes no other executable change outside that helper.

L1–L11 introduce no separate blocker in this delta. L6 now discloses the two missing qualifications; L8 and AC-70 still require storing the computed result and computing the print date on the sending day. The known L5 close/issue gap and L10 owner history capability are not solved by this reader fix. The separately tracked `billing_runs` permission defect remains outside this patch.

## N5 — executed: local checks and probe delivery

All three frozen Python files parse with `ast.parse`; the frozen race shell passes `bash -n`. Counted 317 labeled battery checks. These are source checks only; the brief's apply-twice, database battery, validator, 215 mutation catches, races and CI results remain author-reported.

Both probes run independently as owner on a fresh clone with frozen r6 applied and clone TEMP revoked as instructed. Both end in `ROLLBACK`; every catch prints SQLSTATE and message with `RAISE NOTICE`; neither uses COPY. Fixture failures are inconclusive, not successful checks. Probe 90 is the complete frozen battery with diagnostic notices and a run preamble only: removing those additions restores the frozen bytes exactly, including the correctly doubled percent signs inside formatted SQL. The probes have been inspected, not run.
