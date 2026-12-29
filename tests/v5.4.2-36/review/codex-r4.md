# v5.4.2-36 — Codex review round 4

Verdict: **not yet**.

Source-only review. One blocking defect is **predicted**, not database-executed: the downward search can silently omit the first issued bill beyond depth 64, even when the bill being queried is shallow and all writes passed their guards. That can remove a delay and admit a fee recorded after the family's actual first issuance.

## Blocking

### B1 — predicted: truncating the downward walk gives a false first bill, rather than refusing an overlong family

Location: `patch-36-frozen-r4.sql:155–166`, especially `WHERE f.n < 64`.

The inline justification says the depth is `invoice_lineage_root()`'s, “which refuses a longer chain.” That function checks only the ancestors of **its input**. It does not validate every descendant of the root it returns. Calling it on the root or on a one-hop sibling therefore does not detect a deeper branch.

The write guard does not establish the assumed global bound. The last `check_reversal_chain_depth()` is at `sql/tu.sql:12070`: it walks at most 50 links, inserts a monitoring event above three, and returns NEW. It never rejects excessive depth. The ordinary/duplicate branch of `calculation_snapshot_coordinate_violation()` at `20816` checks the replaced bill's visibility and tenant, but does not call `invoice_lineage_root()`. Its root calls are in the correction branch. Thus this is not limited to rows created with foreign keys or invoice guards disabled.

Reproduction: [02-depth-boundary.sql](codex-r4-probes/02-depth-boundary.sql), independently as owner on a fresh clone with frozen r4 applied.

1. With `tally_app`, create an unsent root and 64 unsent duplicate descendants, with the normal triggers enabled and deferred constraints flushed. Issue the depth-64 leaf in a rolled-back control: it should be found from both ends.
2. Create and genuinely snapshot/issue a duplicate at depth 65, again with app rights and all guards enabled. As owner, give it the historical issuance stamp T−6, matching the frozen battery's historical-fixture method. Its invoice date is T−6. No invoice trigger or FK is disabled.
3. Read the first issued bill from the root. Predicted: NULL, despite the issued descendant. Read from the depth-65 leaf: predicted 23514, “chain exceeds 64 hops or cycles.” The same family therefore gets a silent incomplete answer from a shallow input and an error from the deep input.
4. Issue another duplicate directly off the root, dated and first issued T−1. A standing delay names an unrelated bill dated/sent T−10; it was requested/proved T−9 and ended T−3. Read the shallow sibling, whose printed due date is T+14.
5. Record a tariff at T−4, then cite it for an eligible late-fee decision on the shallow sibling.

Predicted results:

| Read | Frozen r4 | Complete-family result |
| --- | --- | --- |
| First issued bill for shallow sibling | shallow sibling | depth-65 bill |
| Delay membership day | T−1 | T−6 |
| Effective due date | T+14 | T+24 |
| Governing fee date | T−1 | T−6 |
| Tariff recorded T−4 | admitted | refused by R4j: recorded after first issuance T−6 |

The probe compares owner, app and core reads, captures SQLSTATE/message for errors, replays the exact -35 fee guards on the same rows, and includes a diagnostic control extending the walk to 128 **only on this known acyclic fixture**. Predicted: -35 refuses the fee because the original has no issuance; the diagnostic complete-family control refuses it because T−4 is after T−6. The latter control should also restore the delayed due date. This temporary control is not a suggested production fix.

**Fix:** do not return a partial family's minimum as a complete answer. Either traverse the complete family with explicit cycle handling, or detect an excluded continuation and refuse the lookup consistently. A write-side global depth invariant would need to cover existing rows and changes to ancestors too. Merely relying on the input's upward walk is insufficient. Pin the shallow-input/deep-sibling case, including the fee rejection, in the maintained tests.

## Should fix

### S1 — executed (source inspection): the retained fee COMMENT still names the structural original

`sql/tu.sql:64109` describes `enforce_collections_decision_rule()` with “governing_date is the day the bill was first issued (the lineage's original).” Frozen r4 replaces the function but supplies no replacement COMMENT for it. The new implementation intentionally substitutes the first issued family member, which may be a sibling or descendant rather than the structural original.

Reproduce by comparing that COMMENT with frozen r4's replacement SELECT at lines 246–247 and searching the patch for a replacement COMMENT. Probe 03 also prints the installed COMMENTs; that catalog read is **predicted**, not executed. Update this COMMENT to name the shared helper and its no-issuance fallback. The new helper's COMMENT should also specify UUID as the final tie-breaker, as its ORDER BY already does.

### S2 — executed (source inspection): the random generator cannot establish the family-depth premise

`chains-36.sql` now covers independent named families, branches, wholly unsent target families, timestamps, and actual due dates. Those are substantial repairs to the r2 gaps. However, its target families have at most seven bills and its other families at most four. It cannot exercise the 64-edge boundary or the admitted deeper branch in B1. All generated non-root types are duplicates; all members of each scenario share a customer, and the reads run as owner.

Reproduce by inspecting the `scn`, `bills`, and `firsts` constructions. Add deterministic maintained boundary cases rather than treating a larger N as deeper coverage. Probes 02 and 03 supply depth, type, role, and tie cases. Their results remain unexecuted predictions.

The generator's `firsts` ORDER BY omits the helper's final UUID tie-breaker. That is not itself a demonstrated day/due mismatch: at that tie the candidate dates and sending instants are identical, and the twin attaches all members to whichever equal-valued representative it selected. Still, a separate identity assertion is appropriate when testing the new UUID-returning helper; probe 03 supplies one.

## Notes

### N1 — executed: frozen identities and source consistency

Immediately after reading the brief, checked both frozen MD5s, before inspecting either frozen file:

- Patch: `a793c24173a4abab262715376daa3c35`.
- Battery: `13c4bef54d86f22e3e3ef43d1d169f43`.

Both match. Executed `python3 tests/v5.4.2-36/build-invariant.py --check`: exit 0. The working patch was byte-for-byte equal to frozen r4, so that check applies to the reviewed text.

Independent source extraction/comparison found:

- Both dry-run function definitions are byte-identical to frozen r1.
- Each late-fee function differs from the last -35 definition only in the intended SELECT statement and its new explanatory comment; the remainder is byte-identical.
- The carried invariant differs from -35 only in the three changed fingerprint lines and the new helper line.
- The ordinary-twin comparator body is byte-identical to the last -35 `due_date_delay_bill_day()` body.

These are source checks, not database apply or invariant executions.

### N2 — predicted: within complete, bounded families, the ordinary twin is the appropriate comparator

Reproduction: [04-ordinary-twins.sql](codex-r4-probes/04-ordinary-twins.sql), a copy of the maintained generator, and probe 01's C cases.

The twin elects the earliest issued member using timestamp, depth and date, makes that member the structural root, and attaches the remaining bills directly to it. That matches what -35 reads: the root's values and the subject bill's own values. Both target and named families are transformed. A wholly unsent target family is made into independent previews, matching the new helper's own-date fallback. Requests name issued rows, so a wholly unsent named family is correctly absent from the generated scenarios.

The script does not literally delete unsent rows; it retains them to test previews. For issued subjects, the relevant transformation is removal of unsent ancestry from the root's role. No additional twin defect was identified within the tested bounded domain. Predicted: X1–X4 pass. This is not evidence against B1: the generator never constructs that family.

The a–h examples describe the settled ordinary-family gains and losses; I found no further ordinary-date example that contradicts them. The unconditional whole-family/equality language is nevertheless too strong while B1 remains. The policy decision itself is not reopened.

### N3 — predicted: types, ties, tenant visibility, and cost

Reproduction: [03-types-roles-fees.sql](codex-r4-probes/03-types-roles-fees.sql), type/tie/RLS cases and catalog queries; probe 02's depth controls and EXPLAIN.

The helper does not filter invoice type or status: recorded first issuance is its criterion. The type probes attempt real snapshots and issuance. Predicted: a credit memo naming a bill can become the first member; final and consolidated invoices that name another bill fail the existing snapshot coordinate check. The latter is not a claim that an owner cannot load such rows; the helper itself would include any visible row with a sending stamp.

Predicted tie order is timestamp, distance from the structural root, invoice date, UUID. Probe 03 checks depth winning over an earlier date and UUID breaking an otherwise complete tie, independent of insertion order. Frozen C23/C24 already exercise invoice-date ties.

The replacement FK includes tenant_id, and invoice RLS is tenant-wide, not customer- or status-specific. Consequently an authorized app/core caller should see the same complete same-tenant family as the owner; another tenant should get NULL. Probe 03 compares those reads on a branch. Probe 02 separately checks that role changes do not cure B1.

Cost, from source: each invocation walks upward to the root, then enumerates all descendants through depth 64 before selecting the minimum. It has no early stop when the root is already issued, no width bound, and no cross-call family cache. The existing partial index on `replaces_invoice_id` provides an indexed join opportunity. Reading every member separately repeats family traversal; neither the index nor LIMIT 1 makes that traversal constant work. Probe 02 supplies EXPLAIN without ANALYZE. No latency, planner choice, or measured performance claim is made here.

### N4 — predicted: fee compatibility and consolidated scope apart from B1

Reproduction: [01-frozen-battery.sql](codex-r4-probes/01-frozen-battery.sql), D1–D9, plus probe 03's fee cases.

Where the structural original was issued first, the selected date and timestamp are the same as -35's; the remainder of both guards is unchanged by source comparison. Probe 03 tests a second copy using that original's fee day. The frozen D cases cover never-issued originals, sibling copies, tariff changes, post-issuance recording rejection, the no-sending setup fallback, and app-role citation.

Probe 03 adds the no-sending/post-setup rejection and a consolidated parent with a general line and a gas child. Predicted: the parent's citation reads the parent's date and sending, while a decision on the child reads the child's. Children supply service coverage; `parent_invoice_id` does not turn them into replacement-lineage members. A tariff recorded after the child but before the parent remains admissible on the parent, as in -35. This is preserved scope, not a new promise that a parent's fee uses its earliest child's clock.

No additional fee defect was established by source inspection. All of these database outcomes remain predictions. Each observed case in probe 03 rolls back independently; an unexpected setup failure is an error to investigate, not a passing result.

### N5 — executed (source inspection): the other structural-root readers do not ask the same question

Searched all `invoice_lineage_root` occurrences in `tu.sql`, respecting last definitions. Apart from the delay/fee readers being changed, the operational uses are in snapshot coordinate validation and snapshot locking. They identify the structural family for the one-live-correction check and lock its structural original. Their question is family identity, not the date or timestamp of first issuance. Replacing that root with the first-issued representative would change their locking/identity semantics. No analogous first-issuance substitution is indicated there by this review.

This is a source-use classification, not an executed concurrency or snapshot correctness claim.

## Execution boundary and probe instructions

Executed only file reads, hashes, source comparisons, the allowed invariant builder check, and static probe checks. No Docker, psql, ci.sh, races, SQL, batteries, or database tools were run. The author's reported runs are not counted as my execution. I did not read `opus-r4.md` or `fable-r4.md`.

Run each probe independently as owner on a **fresh clone of `tally` with frozen r4 applied**, with TEMP revoked from PUBLIC, tally_app and tally_core. Every file ends in `ROLLBACK`. Caught errors log both SQLSTATE and message with RAISE NOTICE. Functions used across role switches receive explicit EXECUTE grants first. Probe 01 is the frozen battery with caught-error logging added; probe 04 is the maintained source-only-inspected generator copied into the requested probe directory. Probes 02/03 embed the frozen battery's fixtures and add the cases described above.

Static checks confirmed transaction endings and caught-error logging. The probes have not been parsed or executed by PostgreSQL; unexpected setup failures must be reported rather than treated as confirmation of a finding.

Only this review and files in `codex-r4-probes/` were written by this review.
