# Codex review — v5.4.2-34, round 5

**Verdict: ready.** Source-only review, 2026-12-22. No blocking finding. Three nonblocking should-fix items remain: the covering-decision wording, the backfill function comment, and incomplete label scanning. The implementation changes from r4 are confined to the permitted comments and manifest pins. Database outcomes below are **predicted**, with unexecuted probes supplied for the author.

## N1 — executed: frozen inputs and review scope

Checked the brief against its sidecar first, then all nine frozen files before reviewing source. All match:

| File | md5 |
|---|---|
| review-brief-34-r5.md | 25cf113f720925ffa6e237b25dc898c8 |
| patch-34-frozen-r5.sql | ef0c2e7399db24a978551ddf38bc4d21 |
| battery-34-frozen-r5.sql | 186cc0f4fbd3003f0f4d550d639d3598 |
| communications-34-frozen-r4.sh | 7b165762bcdb5b0a52bc60c20fdd55fb |
| fill-manifest-34-frozen-r5.py | 912401f40190b686886ea6ad0fc23e22 |
| mutations-34-frozen-r5.py | 2536c955cf3514b843cbab2ec0e30046 |
| battery-26-for-34-frozen-r2.sql | f250b5656cc8a92b0526320c9e50d12f |
| collections-26-for-34-frozen-r2.sh | 8689f6e9610fda9f12eeabdf5d75fc87 |
| battery-33-for-34-frozen-r2.sql | 12bef3d28d13df126023dc6795aa4996 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |

Worked alone. Read the r4 reports, r5 diffs and plan, design, inventory, relevant DECISION-LOG/AC-66 text, local Kyle rulings and supporting mirrored source. Did not read either other reviewer's r5 report. No docker, psql, CI, battery, race, mutation runner or manifest filler was run, including self-test/anchors modes. Static Python checks read source as text/AST; they did not import or execute the runner. No roles or databases were changed.

The brief's applies, 273 battery passes, 36 race passes, port results, 113-mutation run/rerun and 60 CI steps remain **author-reported**, not reproduced execution evidence. The Codex restriction takes precedence over the brief's general “reproduce them” request. No performance or concurrency pass is claimed here.

## B — predicted source assessment

None found. The three items below do not change the admitted writes and do not require reopening the settled scope or operational policy.

## S1 — predicted database outcomes: R16 and AC-66 still conflate a successor with a separate covering decision

**Evidence:** frozen patch 161–180; AC-66's second reason at `application/APPLICATION-CONTRACTS.md:483`; `collections_act_check` and `collections_cover_blocks` in `sql/tu.sql:56551`–56660. **Probe:** [01-decision-outcomes.sql](codex-r5-probes/01-decision-outcomes.sql), C7–C9 and C14–C19; catalogue definitions in probe 03.

The new text correctly distinguishes eligible from noneligible **successors**, prohibits citing a decision not committed at mailing, and narrows the notice-first composition rule. However, its opening still includes a decision that “supersedes **or covers**,” followed categorically by “Under its own decision it is refused [A4].” AC-66 repeats the unconditional refusal. The plan/design's claim to state every outcome is therefore still too broad.

For a separate covering subject, there is no successor of the notice's own decision for A4 to find:

| Later decision, stamped before mailing | Predicted result under the original decision |
|---|---|
| Direct successor, eligible | Refused A4; citation of the successor can pass |
| Direct successor, blocked/unevaluable | Refused A4; citation of successor refused A3 |
| Separate covering decision, eligible | Original citation can still pass |
| Separate covering decision, blocked/unevaluable | Original citation refused A10, not A4; citing the noneligible cover fails A3 |

Probe C15 isolates the missing harmless case: an eligible meter decision, a separate eligible location-wide decision, and a mailing under the meter decision whose instant follows both stamps. C18/C19 isolate the covering block/unevaluable cases. These are stored-timestamp models, **not** reproductions of commit visibility in two sessions.

Suggested correction: distinguish “supersedes” from “covers but does not supersede.” Say explicitly that an eligible separate cover can leave the original citation admissible; a noneligible cover refuses it under A10. Keep the operator's no-false-citation/no-restamping instructions. This is S, not B: those instructions already prohibit the wrong replacement write; the omitted case is a valid original citation, not permission to falsify one.

## S2 — predicted database outcome: the backfill function comment still promises attempts = 1 for a void bill

**Evidence:** frozen patch 1860–1861, `COMMENT ON FUNCTION backfill_bill_sendings()`; projection's early return for `void` at 886–888; plan item 4. **Probe:** [02-backfill-and-pair.sql](codex-r5-probes/02-backfill-and-pair.sql), B01–B07 and B11.

R20 now names both edges correctly, but the backfill function comment remains unchanged: “projected onto the bill (its attempts become 1).” A legacy void bill with zero attempts and a sending stamp gets one loaded communication while its sealed attempt count stays zero. B04 measures precisely that exception. The plan asked to put the edges in both the header and function comment; only the header was updated.

Qualify the projection sentence for void bills and mention that an inconsistent legacy pending/stamped bill with an open delivery block stops at the named -05 gate. B11 supplies that latter fixture with the setup-only guards restored before invoking the backfill. It does not suggest this inconsistent state is admitted by ordinary -05 writes. This is a documentation correction, not a request to unseal void invoices.

## S3 — executed source check: the duplicate-label self-test misses seven checks

**Evidence:** `mutations-34-frozen-r5.py:411`–421; plan As built item 7.

The new SQL regex recognizes `ok|admits|refuses_at|refuses`, but the actual helper is **`refuses_state`**, not `refuses`. It therefore scans **266**, not 273 checks, and omits:

`L1c`, `L1d`, `E1h`, `N2j`, `P1h`, `P2h`, `H2`.

An independent source count including `refuses_state` found **273 literal check labels, all unique**. Thus there is no present collision, but a future collision involving an omitted call would escape the promised check. Replace the unused alternative or add `refuses_state`; update the plan's “267 labelled calls” count. This finding is entirely static and needs no database probe.

The race branch only reports distinct literal echo labels and never increments `bad` for duplicates. Nor does that regex enumerate dynamically labelled race helper invocations. It is informational, not a race-label uniqueness assertion; narrow “and the race labels” in the comment or implement a check at the invocation level. Repeated PASS/FAIL branches of one race are not themselves duplicate test definitions.

## N2 — executed: no behavior-changing patch edit

Compared the actual frozen r4/r5 diff with the supplied diff: the hunks match. Reviewed every hunk. Normalizing SQL comments, `COMMENT ON FUNCTION` strings and the two explicitly changed pin literals leaves the SQL identical. No predicate, trigger order, grant, lock operation, key, backfill operation or guard body statement changed.

Independently hashed the exact dollar-quoted source bodies, including their comment edits:

| Function | r4 body md5 | r5 body md5 |
|---|---|---|
| enforce_decision_after_notices | 000a5a9dcdeabce4b1c50a5e8acf0963 | 4b123c4ac2bd6f7072c39aaf649bf598 |
| enforce_notice_template_version | 6feb90114bcba96a2a10dfe826de32e1 | 784e0ebce6e7b8265ba9e20fe65bc637 |

Those are exactly the two replacements in the invariant. The filler is byte-identical to r4. Runtime manifest/catalogue agreement is left to [03-catalogue-and-invariants.sql](codex-r5-probes/03-catalogue-and-invariants.sql); the source hashes are not a claim that it has run.

## N3 — predicted: wording and equivalence confirmations

**Probes:** 00 for retirement, projection, setting and other functional controls; 01 for decision ordering/outcomes and L9; 02 for backfill/pair controls; 03 for installed definitions, constraints and invariants.

- **Retirement:** the revised header and T2f comment correctly preserve the start of an in-effect version and the sending-day floor, while permitting shortening over unused days. The version COMMENT now describes the old-end ceiling and the future-version empty bracket. Read its “today or earlier” phrase with the explicit future-start exception: start−1 can itself be future. The historical r2 paragraph immediately above T2f (“no later version claims them”) and design's “Retirement never rewrites the past” remain broader in isolation; the new qualification should govern those readings too.
- **Composition/operator rule:** correctly qualified for notice-first insertion with mailing at transaction start. Decision-first is admitted when the decision and notice otherwise satisfy their checks; it is not a promise that a blocked decision authorizes a notice. C1–C5 and C9 distinguish insertion order and earlier mailing. The operator must retain the real instant and historical attribution; S1 concerns the remaining coverage distinction.
- **Corrected function comments:** the projection comment removes the obsolete keep-legacy-values claim and expressly excepts void bills. The retry comment now describes coverage and points to R16. The setting comment restricts loads to past dates. The version comment describes the retirement boundaries. No new caller action is authorized by these edits.
- **R18:** consistent with the retry's `now()` comparison and the existing `stamp_log_created_at` superuser exemption. Probe C17 checks the owner-supplied stamp; the owner fixture is deliberately outside the app stamping contract. “Owner” here means the project's `tally` superuser, not an arbitrary nonsuperuser object owner.
- **R19:** consistent with `tenant_load_window_open` using the transaction-start UTC date and the guard separately rejecting dates after the current clock. This is a source-derived prediction backed by probe 03's definition output, not a claim to have held a transaction across midnight. An explicit load-window closure is still an independent condition.
- **R20:** accurately states the void exception and the legacy pending-bill gate, subject to S2's missing function-comment qualification. B04/B11 supply the runtime observations.
- **Door-hanger tenant account:** sound under enforced subject links. L9 explicitly requires the location's tenant **and** customer to match the communication, not merely customer equality. The order/visit subject checks and keys bind the other side. C20 tests the foreign-utility hanger at the premises as owner; probe 03 exposes the relevant keys. This does not extend to deliberately corrupted rows with guards disabled.
- **First backfill refusal exemption:** sound for enforced states. The validated image-pair CHECK excludes the first leg; an original recorded sending supplies the bill stamp, and the sending fence preserves it, excluding `status='sent' AND sent_at IS NULL` for represented bills. B08 checks validation, B09 exercises a half-pair refusal, and B10 checks both legs against represented fixtures. The void exception does not erase an existing stamp. Keep the validation qualification in the account.
- **Retry direct-predecessor equivalence:** sound: C4a selects the predecessor from the same full subject, and C3a makes a notice's location nonnull. Thus a direct predecessor also satisfies the coverage clause, including its ordinary location equality and the null-safe bill/meter cases. C16 checks the fixture implication; probe 03 supplies the underlying definitions. Keeping the explicit branch as documentation is reasonable.

## N4 — predicted: new checks and mutation targets are correctly paired

**Evidence:** frozen battery 572–594 and 815–825; frozen mutations M123–M127. **Probe:** [00-frozen-functional.sql](codex-r5-probes/00-frozen-functional.sql). Source inspection and AST extraction found 113 mutation definitions; each of the five new replacement anchors occurs exactly once in frozen r5. No mutation was applied or run.

| Check / mutation | What the source isolates |
|---|---|
| R5-6a / M123 | A notice under DN3's location-wide decision, followed by a first e2 meter decision. Removing `x.meter_id IS NULL OR` removes that direction. R4-2a's failed subtransaction has rolled back DM, so DM2 is not accidentally a missing-successor case. |
| R5-8a / M125 | Yesterday's hanger at the correct premises, valid old-approved wording and today's otherwise valid final read. Removing the UTC-day comparison targets this refusal. |
| R5-8b / M126 | Owner inserts a reading with another tenant but the correct meter, purpose and day; the visit should reach N2b's tenant comparison. RESET ROLE is inside the refusal's subtransaction. With the expected error it rolls back with that subtransaction. |
| N2c2 / M124 | General hand-delivered communication at the correct premises/day, not a copy. The wrong kind is the intended N2a distinction. |
| N2f / M127 | Same-tenant, active final read for e2 while SO1 names e1. Replacing meter equality with “order names a meter” admits the wrong meter, absent the mutated guard. |

The neighboring positive N2g remains useful: the same visit with its valid hanger/read succeeds. R5-6a complements R4-2a; M114's corrected description now names the opposite direction accurately.

T2a2/T2a3 now uniquely name approval and its stamped readback. The surviving T2e names the sending-floor refusal, so M31 still targets the right check without needing a textual target change. R3-5b now accurately says the future end is moved later, past today; the independent past-end regression cases remain R4-1b/c. V5/H4/H5 remain last. The current label set is unique despite S3's incomplete scanner.

## N5 — executed source preparation; all database execution pending

Four probe files are supplied. Run each separately as the owner on its own fresh clone with frozen r5 applied strictly and clone TEMP revoked from PUBLIC/tally_app/tally_core beforehand. No probe creates or alters a role. Each ends in `ROLLBACK`. Every caught error prints its SQLSTATE and full message using `RAISE NOTICE`; none uses COPY or `LAST_ERROR_SQLSTATE`.

| Probe | Purpose and limits |
|---|---|
| 00-frozen-functional.sql | Exact frozen battery with only header/catch diagnostics added. Reproduces named controls if the author runs it; not independent mutation evidence. |
| 01-decision-outcomes.sql | Composition, successor and separate-cover outcomes, owner timestamp, subject implication and L9 controls. Temporal models, not concurrent transactions. |
| 02-backfill-and-pair.sql | Pending/sent/void backfill, repeat calls, delivery outcome, validated pair constraint and synthetic legacy blocking gate. Owner fixture changes are explicit and restored before observations. |
| 03-catalogue-and-invariants.sql | Installed definitions/comments, trigger ordering, keys, validation and invariant results. An invariant exception is printed for inspection; reaching the final rollback alone does not imply all invariants passed. |

Statically verified the four rollback endings, catch diagnostics and absence of role DDL/COMMIT/COPY; verified probe 00 against the frozen battery after removing only the added diagnostics/header. Any setup failure or unexpected outcome needs investigation by the author. These files do not reproduce strict apply twice, races, ports, mutation catches or CI, and the verdict does not relabel the author's reported runs as Codex execution.

---

## Author's run of the probes (2026-12-22)

Each probe ran on its own fresh clone of `tally` with `patch-34-frozen-r5.sql` applied strictly (TEMP revoked). Outputs: `codex-r5-probes/*.out`.

| Probe | Result |
|---|---|
| 00 frozen functional | ran to the end, no ERROR |
| 01 decision outcomes | all as predicted: notice-first composition retries (C2, C3, C5), decide-then-notify admitted (C1, C4); **S1 held**: an eligible separate covering decision leaves the original citation admissible (C15); a blocked or unevaluable cover refuses it by [A10] (C18) and cannot itself authorize, [A3] (C19); C8 the eligible successor admits the same mailing; C20 another utility's door hanger at the premises refused [L9] |
| 02 backfill and pair | B01–B08 as predicted (B04: a void bill keeps its columns, **S2's case**). **B09 stopped the probe on its own expectation**: half an image pair on a draft bill is refused, but by `enforce_invoice_image_hash` ("pdf_url and pdf_sha256 change together") before the table's CHECK, so the expected constraint name did not match. Rerun without B09 (`02-backfill-and-pair-without-B09.out`): B10 passes (a bill on record meets neither first-refusal leg); B11 the legacy pending bill stops at -05's gate, which names the bill. |
| 03 catalogue and invariants | ran to the end, no ERROR |
