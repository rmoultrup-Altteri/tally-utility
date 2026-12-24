# Codex — v5.4.2-35, round 5

**Verdict: not yet.** One blocking item: the new draft-preview promise is only partly implemented. No separate S item. All database outcomes are **predicted**, not executed.

## B1 — predicted: an ahead-dated draft does not read as if sent now

**Evidence:** `patch-35-frozen-r5.sql:2012–2016`, with the end test at 2193–2195. [Probe 01](codex-r5-probes/01-ahead-dated-draft.sql) supplies the complete owner/fresh-clone reproduction.

The new `s.root_at` and `s.own_at` substitute `now()` for NULL sending timestamps. But `d.root` and `d.own` still take `least(invoice_date, first_issued_at::UTC-date)` using the original nullable columns. For an unsent bill, that leaves its printed date. The first CASE branch can therefore return a future printed date before the new sending-time branch gets a chance.

Concrete boundary, with T the current UTC day:

1. A standing request and proof were recorded T−3 on a bill dated and sent T−3.
2. Its end is recorded today. Bills sent today retain the delay.
3. Prepare a draft dated T+3, with an ordinary due date T+18.
4. Read its due date for printing, then issue it today and read again.

**Predicted frozen-r5 output:** draft coverage day T+3 and due T+18; issued coverage day T and due T+28. On December 24, that is a draft demanding January 11 while the issued reader says January 21. No day changes between the two reads. The probe prints both dates and identifies whether the mismatch reproduced; fixture or issuance errors print their SQLSTATE/message and are inconclusive.

This is not a newly introduced issued-bill regression: the ahead-dated draft discrepancy also follows from r4. It is an unfulfilled part of the draft behavior explicitly added in this round. It contradicts R3's printing requirement and r5's explicit “one not yet sent, as if sent now” addition. S4o5 tests only a back-dated draft, which reaches the new sending-time fallback; it does not test this earlier branch. Issued readers remain protective in this example, but the promised pre-issue computation can print the wrong payment date. That is why I would hold this round.

**Requested correction:** use the same effective sending timestamp consistently in the root and own issue-day calculations for drafts. Add a draft-to-issued equality check at the inclusive end-day boundary, including an ahead-dated bill and the correction fallback. Keep the printed `invoice_date` as the law/delay-length coordinate; this finding is about coverage, not replacing that coordinate.

## N1 — executed: checksum gate, independence and scope

Before implementation review, verified the brief against `review-brief-35-r5.md5` (`95772f21280cae9b5a715f944b3e087b`) and **all 45 entries in its two tables**. All 46 matched. Read the three diffs first, then the r5 plan, r4 reviews, relevant frozen source, design, inventory, DECISION-LOG, AC-70, PATCH-LESSONS index and relevant temporal/testing/locking sections, and the relevant Kyle rulings in gas-billing-memory. Worked alone; did not read either other r5 review.

No docker, psql, CI, races (including selftest), mutation runner, database validator or manifest generator was run. Local checks were text/hash comparisons, Python AST parsing and `bash -n`. Only this review and its probe directory were written. “Executed” here means source inspection or those local checks, never a database result.

## N2 — executed source disposition; database expectations predicted

| R5 plan item | Disposition |
|---|---|
| 1: later sending despite an earlier printed date | The new original/correction sending tests implement the stated two alternatives. S4o–S4r exercise them. The additional draft promise remains incomplete: B1. |
| 2: missing service-profile explanation | The catch now includes `no_data_found`; `ERRCODE = SQLSTATE` preserves P0002. P6e2 covers the added path. |
| 3: “today” versus later first day | R5a/R5e now describe `greatest(v_on, rules_cited_on)`. |
| 4: one-sided history citation explanation | R5b now says both or neither. P6b2 checks that text. |
| 5: two behavior gaps | S4g2 checks the original-day branch; P6e3 checks that a changed citation retains its own refusal rather than the first-edit explanation. Corresponding mutations are present. |
| 6: race startup | The fixed initial second is replaced by polling for A's `PgSleep`. See N5. |
| 7: L3/L6 wording | Other-service plans and the back-dated-bill boundary are now stated. |

[Probe 90](codex-r5-probes/90-frozen-battery-diagnostics.sql) contains the complete frozen r5 battery with full SQLSTATE/message notices added to its catches. Its P6 checks supply the predicted plan outcomes above. The handler still raises on both caught paths; it does not convert a refusal into an acceptance. The successful citation path and lock-taking calls are unchanged.

## N3 — predicted: same-transaction ordering remains coarser than “after they asked”

[Probe 02](codex-r5-probes/02-same-transaction-stamps.sql) records a request today and then issues a back-dated bill in the same transaction. Both timestamps are `now()`. Predicted: equal stamps, NULL coverage day and the ordinary due date T+11 rather than T+21. S4o2 avoids this tie by explicitly placing the request two minutes earlier.

I treat this as a note under the existing transaction-start timestamp convention, not a second blocker: r5 defines “after” using stored coordinates. Nevertheless, “later on the same day” is not full statement-order coverage. Document that qualification when describing S4o2; changing timestamps independently would conflict with the existing single-transaction temporal convention.

## N4 — predicted: original precedence, proof/floor scope and limits

The original's two tests precede the correction's two. S4r exercises preservation of a covered original's sending day after the end. The function still inspects the root and current bill, not every intermediate correction; L6's disclosed second-correction boundary remains.

There can be a loss of r4 coverage: [Probe 03](codex-r5-probes/03-original-before-correction.sql) has an older-dated original first sent after the end, followed by a correction printed inside the delay but also sent after the end. R5 selects the original's sending day and excludes it; r4's own-date fallback would have included it. This is consistent with the new original-first sending rule, rather than loss of a genuinely covered original. The probe's r4 columns are explicitly source-derived expectations, not an r4 execution.

Proof and close-floor code still call the shared helper, but both explicitly filter to issued, nonvoid bills (`first_issued_at IS NOT NULL`, patch 2068 and 2289). **They do not hold every row a draft reader can read.** The r5 plan's statement about holding these bills must be understood within that issued-bill scope. Merely sharing a helper is not proof of draft protection. Probe 90's S checks cover the issued-bill/end/floor expectations; Probe 01 demonstrates the distinct draft lifecycle.

I found no new lock-order inversion in these changes. Proof still takes its request lock before citing laws in date order; plan citation remains after the enrollment guard. No concurrent wait or retry was measured. L5's issue-versus-close gap and void exclusion remain accepted limits, not newly solved by r5. L8's stored-result obligation remains especially relevant to drafts whose projected sending day uses `now()`. L1–L11 otherwise add no separate blocker within the previously accepted contract; B1 is a failure of the new preview promise, not an exemption supplied by those limits.

## N5 — executed: tests, ports, earlier properties and remaining confidence

The seven changed older checks preserve their intended branch: S3b/S3b2 make the earlier bill genuinely earlier-sent; S3f/S4d/S4k/S4m do the same for the original so the correction is decisive; S4g makes the same-day comparison decisive rather than the new sending fallback. Their assertions remain. The missing draft/end combination is B1.

The new race poll can exhaust its attempts or see A exit and still start B; it does not itself prove the barrier succeeded. However, `verdict()` still requires `WAITED=1`, successful A, the expected B outcome and its row readback before PASS. Thus I found no newly introduced false-PASS route in this change. An unobserved wait remains BROKEN, and monitor failure is not success. This is shell-source analysis, not an executed race result.

All five frozen ports are **byte-identical to r4**, so r5 has not weakened their adaptations. All 34 law-file hashes are unchanged from r4. The comparator, calendar, citation, role/RLS, isolation and earlier-patch fence implementations are outside the changed logic; the only changed function definitions are the delay helper, the two plan functions, and the lateness invariant's fingerprints. I found no additional rule-bypass path introduced by this delta. I do not claim a newly executed role × isolation × statement-shape matrix or a fresh legal-source audit. Probe 90 retains the battery's role, replica, constraint, load, citation and invariant controls for the author to run; r4's settled conclusions are carried only where r5 leaves their source untouched. The separately tracked `billing_runs` permission defect is not charged to this patch.

All three frozen Python scripts parse, and the race shell passes syntax checking. The battery contains 310 labeled checks. Removing the diagnostic additions and preamble from Probe 90 reproduces the frozen battery exactly, including correct doubled percent signs inside its formatted P6e3 SQL. All four probe files end in ROLLBACK and print SQLSTATE/message for every caught error. None uses COPY. Each runs independently as owner on a fresh clone with frozen r5 applied and TEMP revoked as instructed. Apply-twice, validator agreement, 207 mutation catches, race passes and CI remain the author's reported results, not this reviewer's observations.
