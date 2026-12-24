# Codex — v5.4.2-35, review round 4

**Verdict: ready.** No blocking (B) or should-fix (S) item found in the r4 changes. My r3 B1 is closed in source. Database outcomes below are **predicted**, not executed.

## N1 — executed: checksum gate and scope

Checked the brief first against `review-brief-35-r4.md5`: `bbc695a67324910619ef22108f365e87`. Then checked **all 45 entries in both tables**: all matched. No implementation review preceded those checks.

Read the r3-to-r4 diffs first, then the r4 plan, prior r3 reviews, relevant frozen source, design, inventory, DECISION-LOG, AC-70, PATCH-LESSONS index and relevant sections, and the cited Kyle decisions in gas-billing-memory. Did not read `opus-r4.md` or `fable-r4.md`. Worked alone.

No docker, psql, CI, races, mutation runner, manifest generator, or database-backed validator was executed. Only this report and `codex-r4-probes/` were written. “Executed” means source inspection or a local text/hash/AST check; it never means an observed database pass.

## N2 — executed: disposition of the r3 findings

| R4 plan item | Source disposition |
|---|---|
| 1: inconsistent issue-day comparisons | `due_date_delay_bill_day()` (patch lines 1982–2004) computes root, own and named days using the same `least(printed date, UTC first-issue day)` expression. Both selection comparisons now use those coordinates. S4l/m cover the missed regular bill and correction; S4n explicitly covers the intentional loss of coverage for an earlier-sent bill. |
| 2: one-sided history-load citation | `require_payment_plan_rules()` (2656–2664) returns early only for a load citing neither row; the subsequent pair requirement applies to loads too. P6b2/b3 cover both one-sided cases. |
| 3: correction's recording-order coordinate | AC-70 now explicitly supplies the lineage original's `first_issued_at` to `lateness_tariff_on_record`. |
| 4: six behavior-test gaps | S4i/j/k, P6b2/b3, P6b4 and P6f2 exercise the previously missing branches. The mutation source contains corresponding deliberate changes. |
| 5: unexplained first edit after setup | The new handler names the plan and setup transition and incorporates `SQLERRM`; AC-70 describes the first-edit rule. P6e now edits the amount and checks the explanation. |
| 6: unpinned rule-table columns | Both generator and invariant include all six rule tables. There are 119 rule-table column manifest entries. The comparison includes type, nullability and column ACLs, in both directions. H9e4/e5 cover dropped NOT NULL and changed type. |
| 7: comments | The request's grace, end-event wording, L4's unpaid-service boundary and L6's earlier-sent bill boundary are stated. |

No new requirement mismatch identified. The r3 law files, comparator implementations and other settled behavior are unchanged; I have not reopened their settled review or made a fresh claim about intervening legal amendments.

## N3 — predicted: delay coverage, reader and close floor

[Probe 01](codex-r4-probes/01-issue-order-and-floor.sql) checks a named bill printed ahead but sent yesterday, a later regular bill printed earlier than it, a later correction of an older original, the named bill's printed-day floor, and the intentionally excluded earlier-sent bill. Expected: the later regular bill and correction receive their own printed date plus 25 days; the earlier-sent bill retains its printed due date. The floor check includes all covered bills and is dominated by the named bill; it is not an isolated measurement of the later bill's contribution.

The reader, proof guard and close-floor function still call the same helper (patch 2054, 2175, 2275). The helper answers **coverage**; the reader chooses law and computes the delay using the candidate's printed date. Proof enumerates those printed dates, and the floor retains them. R4 does not accidentally replace the law lookup coordinate with the earlier sending day. The named lineage, same-premise/service filter, correction fallback and inclusive same-day comparison remain.

[Probe 90](codex-r4-probes/90-frozen-battery-diagnostics.sql), S groups, supplies the remaining date, proof/end, lineage, service and floor checks. This does not certify every future invoice lifecycle: L5 still excludes voided bills from floors and discloses the absence of an invoice-issue lock.

## N4 — predicted: plans and the new exception block

The plan's successful citation retains its locks. These are **shared transaction advisory locks keyed by rule row**, acquired by -17's `rule_row_cite`, not heap row locks. A successful exception block does not roll back its subtransaction; a caught failure does, and the new handler then raises again. This follows PostgreSQL's [documented lock/exception semantics](https://www.postgresql.org/docs/current/explicit-locking.html).

[Probe 02](codex-r4-probes/02-successful-subtransaction-locks.sql) checks a law lock absent before a law-only pending citation and present after the trigger returns; separately, a tariff lock absent before a citation update and present afterwards. It also checks release on an outer savepoint rollback. Creating a tariff already locks its law, so the tariff case deliberately does **not** attribute that pre-existing law lock to the changed trigger. This is a single-session lock-retention probe, not a measured competing close or deadlock test.

Only `check_violation` is caught. For an unchanged citation's first post-setup edit, its SQLSTATE stays 23514 and its original message is included. Changed citations rethrow unchanged; other SQLSTATEs are not caught. No refusal is converted into success. Probe 90's P6 group checks both/neither loads, one-sided refusals, setup edits, dated edits and revalidation. [Probe 06](codex-r4-probes/06-historical-law-and-plan-lifecycle.sql) additionally checks recovery after refused activation, active-plan immutability and the future-start boundary.

## N5 — executed source review; database checks predicted: paths and earlier patches

No additional path around the new rules identified. Probe 90 supplies the role, tenancy, citation, immediate-constraint, replica and plan controls already in the frozen battery. [Probe 03](codex-r4-probes/03-savepoint-copy-load-roles.sql) adds released savepoints, an owner COPY under replica mode with immediate constraints, a post-go-live uncited history load and a tally_core write control. COPY prints its own verbose server error and `\errverbose`; it does not rely on `LAST_ERROR_SQLSTATE`. Its expected citation refusal must appear in that error; an unrelated setup error is inconclusive. The COPY runs as owner because application COPY FROM would stop at RLS before testing the intended guard. [Probe 04](codex-r4-probes/04-isolation.sql) supplies REPEATABLE READ and SERIALIZABLE calendar/citation refusals.

This is selected coverage, not an executed role × isolation × statement-shape matrix. The same-transaction test still uses top-level `txid_current()`. The ALWAYS trigger declarations and eligible-late-fee-only deferred trigger predicate are unchanged.

Compared the carried -26 and -33 invariant bodies to their latest `tu.sql` definitions with manifest arrays removed: both match. All five ported test files and the -35 race script are byte-identical to r3. Their previously reviewed adaptations have not been weakened in r4. The -34 change remains its promised comment; -17's lock/reread machinery is unchanged. Probe 90's H group supplies catalog checks for the author, not a reviewer certification of the live catalog. The separately tracked `billing_runs` permission defect remains outside this patch and can invalidate a correction fixture run.

## N6 — predicted: concurrency and limits

No new lock-order inversion identified: the plan still takes the enrollment lock before law then tariff; proof takes the request advisory lock before its law locks. The expanded coverage predicate adds the bills whose law the proof must hold. Existing multi-row transaction deadlocks and proof-after-close retries remain AC-70 obligations; no wait, retry or race was executed here.

L1–L11 do not add a blocker in this round. L4 and L6 now describe the changed boundaries. L5's gap versus successor distinction and L8's owner-history/as-known limitation have sequential probes in [Probe 05](codex-r4-probes/05-calendar-and-law-gap-limits.sql); these are not concurrency reproductions. The remaining limits retain the previously accepted division between schema enforcement and core/setup duties, particularly L9's withheld classes and L10/L11's trusted operational restrictions. “Ready” is within that stated contract, not a claim that those duties became database fences.

## N7 — executed: test-source checks and execution limits

All three frozen Python files parse. All three seed scripts occur verbatim in the patch. All 34 law-file hashes are unchanged from the r3 brief. The battery has 298 labeled calls; the mutation source has 195 distinct literal mutation IDs. These are counts and syntax checks, not validator agreement or mutation catches.

Probe 90 is the complete frozen r4 battery with a run preamble and full SQLSTATE/message notices added to its catches. Removing those additions reproduces the frozen bytes exactly. Every probe is independent, starts with owner/fresh-clone instructions, and ends in ROLLBACK; caught errors print SQLSTATE and message. The author must run them on clones with frozen r4 applied and TEMP revoked from PUBLIC, tally_app and tally_core. A fixture failure proves nothing about the intended assertion.

The supplied checks close the specific r3 coverage gaps in source. P6e checks the new explanation rather than independently matching the entire nested reason; its full diagnostic is printed by Probe 90. The successful-subtransaction lock check is supplemental coverage in Probe 02. Strict application, second-application skip, validators, races, mutation catches and the reported CI result remain the author's unverified results.
