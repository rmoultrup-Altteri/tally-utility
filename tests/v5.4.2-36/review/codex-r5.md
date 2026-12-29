# v5.4.2-36 — Codex review, round 5

Verdict: **not yet**.

Source only. One **predicted** blocking gap remains in the credit-memo exclusion: it filters recursive children, but not the structural root. The loaded-bill prose also promises more than the nearest-known-ancestor algorithm guarantees. I did not execute any SQL; the database reproductions below are probes for the author.

## Blocking

### B1 — predicted: a standalone credit memo, or its copy, still becomes the first bill

Location: `patch-36-frozen-r5.sql:192–198`. The recursive arm requires `x.invoice_type <> 'credit_memo'`; the anchor requires only `o.id = v_root`. A root memo enters the walk, and its duplicate descendants enter normally. Filtering only the final winner would also be insufficient: descendants of a root memo must be excluded under the settled rule.

This is a representable ordinary application write, not necessarily a malformed history load. The live snapshot-coordinate guard at `sql/tu.sql:20816` restricts the type when `replaces_invoice_id` is populated; it does not require a credit memo to populate that link. The probe creates a standalone memo as `tally_app`, snapshots and issues it with guards enabled, then creates its duplicate the same way. The owner only supplies historical sending times, following the frozen battery's fixture method.

Reproduction: [02-root-memo.sql](codex-r5-probes/02-root-memo.sql).

1. Create standalone memo M, dated/sent T−40, and duplicate D naming M, dated/sent T−30.
2. Read `invoice_lineage_first_issued()` for M and D as owner, app and core.
3. Cite setup-recorded tariffs: 5% until T−35, 10% thereafter, for a decision on D.
4. Within a savepoint, add the same memo exclusion to the anchor and repeat the fee checks; roll the control back.
5. Separately create an unsent standalone memo and issue its duplicate.

Predictions:

| Case | Frozen r5 | Settled memo-exclusion rule / diagnostic control |
| --- | --- | --- |
| First member, issued root memo and its duplicate | M, for both inputs and all three roles | NULL: neither is a bill candidate |
| Fee on D, both tariffs recorded during setup | Memo-date 5% admitted; D-date 10% refused | Own-date fallback: 10% admitted; 5% refused |
| First member, unsent root memo and issued duplicate | The duplicate | NULL |

The fee example demonstrates propagation into the consumers; it is a decision on a **memo-copy invoice**, not proof of a newly wrong fee on an unrelated regular bill. The anchor behavior existed in r4, but r5's promised fix and the 2026-12-29 settled rule explicitly exclude a memo and its copies. That fix remains incomplete.

**Fix:** exclude a memo root and its entire subtree as well as memo branches below a non-memo root. Pin both issued and unsent root-memo cases, including callers' NULL fallbacks. Refresh the fingerprint after the function changes.

The random generator cannot catch this: `chains-36.sql:49` permits memos only at `pos > 1`, and its depth anchor at line 53 initializes `of_memo` to false. Add deterministic direct-helper cases even if memo-only named families remain outside the ordinary-twin comparison.

## Should fix

### S1 — predicted: qualify the loaded-bill guarantees in the header, COMMENT and AC-70

Locations: frozen patch lines 88–92, 112–113 and 213; `application/APPLICATION-CONTRACTS.md:511`. The decision-log r5 entry also says a loaded bill went out “before any reprint of it.”

Two distinct qualifications are needed. Reproduction: [05-loaded-branches.sql](codex-r5-probes/05-loaded-branches.sql), first and last cases.

**A loaded row does not necessarily restrict its family to setup-recorded tariffs.** Create a known original dated/sent T−40, then a loaded reprint dated T−30 with NULL `first_issued_at`. A tariff recorded T−60, well after the fixture utility's 2025-01-01 go-live, can govern the reprint. The helper selects the known original and the fee guard reads its recorded sending. This is also the scenario maintained D14 already tests.

Predicted: the 5% fee is admitted as `tally_app`. This is appropriate preservation of a known original's fee, not a request to reject it. The unconditional header statement that a loaded bill and every reprint take “only a fee recorded during the utility's setup,” and AC-70's corresponding statement, are too broad. Say that the setup-only restriction applies **when the selected first family member has no sending timestamp**.

**Nearest-known-ancestor ordering does not always put a loaded bill before its reprint.** Consider this chain, with all three issued:

| Row | Replaces | Invoice date | Sending on record |
| --- | --- | --- | --- |
| R | nothing | T−20 | T−20 |
| L, loaded | R | T−40 | NULL |
| D, reprint | L | T−30 | T−30 |

The algorithm assigns L an effective sending of T−20, inherited from R. D's T−30 wins. The last probe case predicts D as first for L and admission of a 10% tariff recorded T−32, after setup. Thus “as soon as the nearest bill above it that did” is an accurate description of these bytes, but “so before any reprint of it” is not a consequence. Known timestamps need not increase down a chain; the settled held-original case already recognizes that.

Keep the explicit nearest-known-ancestor rule from the brief, but remove the unconditional before-every-reprint inference and document this mixed-order case. If the before-every-reprint statement is intended as an additional invariant, the current algorithm needs a further change to establish it. This review does not reopen the settled first-in-time or fee policy.

## Notes

### N1 — executed: frozen identities and source consistency

Read the brief, then checked both frozen MD5s **before reading either frozen file**:

- Patch: `ec2b52f958f10a3097b2273a715f8be2`.
- Battery: `c30ad4ffc16a53cae6ac3bf753270798`.

Both match; repeated hashes also match. Executed `python3 tests/v5.4.2-36/build-invariant.py --check`: exit 0. A byte comparison of the working patch and frozen r5 returned equal, so the builder check applies to the frozen text.

Source comparisons also established:

- Both dry-run guards and `enforce_late_fee_rules_cited()` are byte-identical to r4.
- Against the last -35 definitions in `tu.sql`, each fee guard changes only its intended lineage SELECT and explanatory comment, apart from trailing-newline formatting in the extraction.
- The generator's `$old$` comparator body is byte-identical to -35's last `due_date_delay_bill_day()` body.

These are text comparisons, not database apply, catalog or invariant executions. The invariant builder checks the carried text and fingerprints; it does not establish correct behavior.

### N2 — predicted: the ordinary-family r4 equivalence survives the reader rewrite

Reproduction: [06-r4-ordinary-roles.sql](codex-r5-probes/06-r4-ordinary-roles.sql). It uses the maintained random fixture construction with memos and loaded rows disabled, embeds r4's exact helper/reader bodies under temporary names, and compares r4/r5 for owner, app and core. The default is N=200 because the r4 comparator retains its potentially expensive RLS joins; increase N independently if desired.

Prediction: no day differences within this domain. Where the first member exists, its non-NULL timestamp makes the two `first_at` expressions equivalent. Where a target family is wholly unsent, r4's missing `fi` and r5's own-row fallback both use the subject's date and `now()`. A valid ordinarily issued named bill supplies a non-NULL candidate on the named side. The materialized CTE changes how the four IDs are obtained, not these comparisons.

The probe has short families, not an exhaustive proof for all 64-level trees. Probe 04 supplies the boundary separately. No new ordinary-family mismatch was established by source review.

### N3 — predicted: depth 64 is inclusive; depth 65 now refuses shallow and deep inputs

Reproduction: [04-depth.sql](codex-r5-probes/04-depth.sql). Normal app writes create the chain, real snapshots and issuance; no invoice guard is disabled. Reads run as owner, app and core.

Predictions:

- With an issued member at edge 64, reads from the root, intermediate members, leaf and shallow sibling all find it.
- With a continuation to edges 65/66, those visible-family inputs all raise 23514. Shallow inputs reach the new downward-depth exception; sufficiently deep inputs reach the existing upward-hop exception.
- The shallow member's bill-day, effective due date and fee citation refuse rather than consume a partial-family answer.
- A different tenant's app sees no candidate, rather than the hidden family's depth exception.

The source now inspects one extra level and tests `max(n) > 64`; it no longer silently truncates the included bill tree at 64. The boundary is deliberately a refusal, not a new write-side prohibition. This addresses r4 B1 within the included non-memo family. The root-memo defect is separate.

### N4 — predicted: the ordinary twin remains suitable within its stated generated domain

Reproduction: [03-ordinary-twins.sql](codex-r5-probes/03-ordinary-twins.sql), a copy of maintained `chains-36.sql` with run instructions added. Predictions: X1–X6 pass; I did not run them.

The generator independently carries ancestor timestamps along a path, ignores memo branches, and chooses a representative using sending, depth, date and UUID. Re-rooting the twin on that representative preserves the root and subject values -35's reader uses. A wholly unsent target family becomes independent previews. A named memo in a family with no eligible bill is intentionally omitted: retaining shared structural-family identity while replacing each bill with its own preview is not generally an ordinary twin. That exclusion is stated, not hidden coverage.

This supports the revised header's **re-rooted twin** comparison, not equality with -35 on every unchanged original family. The generator still has only 1–7 target members and 1–4 members in the second family; it does not cover the depth boundary, root memos or every role. The independent probes fill some of those gaps.

X6 is a proposed scan check, not my verification of the reported timings. I did not measure or independently confirm the header's 1.5-second/27-ms results.

### N5 — predicted: remaining fee, loaded-branch and delay regressions have runnable coverage

Reproductions: [01-frozen-battery.sql](codex-r5-probes/01-frozen-battery.sql) and [05-loaded-branches.sql](codex-r5-probes/05-loaded-branches.sql).

Probe 01 is the frozen battery with full SQLSTATE/message notices added to caught-error handlers. Prediction: its existing checks pass. Its C/D cases cover the settled gains and losses, held-original loss i, non-root memo exclusion, loaded-original setup restriction, second copies, fee-recording cutoff and app citation. These expectations do not imply B1 is covered.

Probe 05 additionally predicts that a loaded sibling with no known sent ancestor outranks recorded siblings; a loaded descendant of a later-sent branch does not outrank an earlier-sent sibling; and a memo subtree, including a loaded duplicate, cannot supply the first member when rooted below a regular bill. These cases follow the specified nearest-known-ancestor ordering. Its two documentation counterexamples are S1.

No further fee-guard change is indicated by the source comparisons. This is not a database-tested claim that every fee case passes. The known cancelled-load ambiguity, held-original re-pointing and overlapping-transaction ordering remain outside this round's requested fixes.

## Execution boundary and reproduction instructions

Executed only source reads/searches, hashes/comparisons, the permitted invariant builder check, writing these artifacts and static probe checks. No Docker, psql, ci.sh, races, SQL execution, database connection, battery execution or timing run. The author's results are not my results. I read the three r4 reviews; I did not read `opus-r5.md` or `fable-r5.md`, or the pre-existing round-5 final/log files.

Run **each probe independently**, as owner, on a fresh clone of `tally` with frozen r5 applied and TEMP revoked from PUBLIC, tally_app and tally_core. Every file ends in `ROLLBACK`. Caught errors print SQLSTATE and message with RAISE NOTICE, including intentional rollback exceptions. Temporary functions used after role switches receive explicit EXECUTE grants beforehand. Probe 02's public-function diagnostic is confined to a rolled-back savepoint. Probes 03/06 use the maintained generator's owner-only synthetic fixtures and trigger bypasses; probes 02/04 exercise the relevant application creation paths with normal invoice guards.

Static checks verified final ROLLBACK statements, caught-error notices and balanced dollar-quote counts. They are not PostgreSQL parsing or execution. Unexpected fixture errors invalidate the relevant prediction and must be investigated, not counted as a passing test.

The review deliverables are this file and the six SQL files in `codex-r5-probes/`; no schema, patch, frozen input or maintained test was changed.
