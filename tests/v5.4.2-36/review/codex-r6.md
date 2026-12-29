# Codex — v5.4.2-36, review round 6

Verdict: **ready**.

Source-only verdict: no blocking behavior regression found. The r5 fixes are supported by the source; the remaining findings concern wording. **Every database result below is predicted, not executed.** The six SQL probes are for the author to run. The author's reported passes and timings are not my results.

## Blocking

**Predicted — none found.** This is not a claim that the patch applied, its battery passed, or its query plans were measured in this review.

## Should fix

### S1 — predicted: the fee header overstates the memo-only fallback

Location: `patch-36-frozen-r6.sql:120–121`: “A credit memo, or a copy of one, has no first bill: its own date, and only a fee recorded during the setup.”

That is true when there is no eligible ordinary bill in the structural family, including a standalone memo root. It is not true of every memo or memo-copy. The helper walks up through memo links to the structural root, then searches the ordinary branches. Excluding a memo from candidacy does not prevent its input ID from finding an ordinary first bill elsewhere in its family.

Reproduction: [02-memo-and-depth.sql](codex-r6-probes/02-memo-and-depth.sql), case `linked memo-copy inherits ordinary first bill and post-setup 5 percent tariff`:

1. Send ordinary R, dated T−40, at T−40.
2. Send memo M replacing R at T−30; send duplicate D replacing M at T−20.
3. Record the fixture tariffs T−60, after setup: 5% before T−35, 10% thereafter.
4. Read the first member for M and D as owner, app and core; decide a fee on D as app.

Predicted: both helper calls return R in every role, and the 5% tariff is accepted on D. The header instead promises D's own date and setup-only tariffs. This is a documentation counterexample, not a request to change the settled family policy. The same probe separately checks the actual NULL fallback for issued and unsent standalone memo roots.

Suggested wording: “Where no bill of the family went out, including a standalone credit memo and its copies, use the bill's own date and only a fee recorded during setup.”

### S2 — predicted: the reader COMMENT omits the named-memo exception; describe the equality boundary

Location: `patch-36-frozen-r6.sql:269–270`, COMMENT on `due_date_delay_bill_day()`. It still says the first bill of the family supplies the original's day “for the bill asked about and for the bill named,” without the exception implemented at lines 262–263.

Reproduction: [04-named-matrix.sql](codex-r6-probes/04-named-matrix.sql), `named memo, family first later` and `named memo_copy, family first later`; frozen-battery probe [01](codex-r6-probes/01-frozen-battery.sql), C30, asserts the due-date result too. A memo goes out T−10, another family's target bill T−8, and a request T−6. Sending the memo's ordinary family bill T−1 must leave the named threshold at the memo, not move it to T−1. Predicted: the target still has bill day T−8, and C30 retains due T+17. The COMMENT describes the old threshold.

Also state the exact tie behavior. The new CASE selects the named row only when its timestamp is **strictly earlier** than the selected family's recorded sending. With equal timestamps it selects the family bill. The last case of probe 04 makes this visible: ordinary R dated T−5 and memo M dated T−12 are both stamped T−10; a target sent T−11 is outside the request. Predicted: NULL bill day, because the family's issue day is T−10; using the memo would reach it. The header and the r6 decision-log entry say “before,” which does not explicitly describe this equality case.

Add the named-row exception to the COMMENT and document that equal recorded sendings keep the family representative. This requests clarification of the implemented boundary, not a new money policy.

## Notes

### N1 — executed: frozen identities and source consistency

I read the brief, then checked both frozen files before reading their contents:

- Patch: `62dd20613ad753ab5342efe23dc7be0a`.
- Battery: `9fea0840c0cf5244cac3f84c3a5ced8e`.

Both matched the brief; both matched again at the end. `python3 tests/v5.4.2-36/build-invariant.py --check` exited 0, and `cmp` established that the working patch checked by that builder equals frozen r6.

Text comparisons established that both dry-run guards and the body of `enforce_late_fee_rules_cited()` are byte-identical to r5. The four relevant function-body MD5s agree with the invariant's recorded strings. These are source checks, not live catalog or database invariant checks.

I searched the append-only schema for the live definitions and relevant ACLs/indexes, including `invoice_lineage_root()`, `invoice_due_date_as_of()`, `payment_due_rule_close_floor()` and the replacement-link index. I did not read the schema wholesale. The invariant builder's own source read is part of the explicitly permitted check.

### N2 — predicted: r5 findings are closed, subject to the documentation qualifications above

| Prior finding | Source assessment and reproduction |
| --- | --- |
| Codex B1 / Opus N1: standalone memo can become first | Anchor now excludes memo roots as well as recursive memo branches. Probe 02 checks issued/unsent memo roots and their copies; probe 01 D18 checks own-date fee fallback. |
| Codex S1: unconditional loaded-bill claims | Header now describes the nearest-known-ancestor ordering and conditions setup-only fees on the selected first bill being loaded. Probe 03 retains the known-ancestor, loaded-sibling, excluded-memo and mixed-chronology cases. AC-70 now includes the known-ancestor qualification. |
| Opus S1: sending an ordinary bill later retracts a memo-named delay | The new CASE preserves the earlier named row. Probes 01 C30 and 04 cover it, including memo copies and all three reader roles. |
| Opus S2 / Fable N1: 65 unsent drafts block a shallow family's readers and state-law close | No downward cap or downward-depth exception remains. Probe 01 C31 tests the state-law close; probe 02 creates 65 draft copies as app, checks shallow reads, and checks the retained upward limit separately. |
| Fable S1: repeated family lookup in fee-date query under RLS | The first ID is assigned before the indexed read. Probe 01 D17 checks scan eligibility; probe 06 measures the actual immediate and deferred fee guards. No timing was executed here. |
| Fable N2/N4: missing status coverage / stale fee COMMENT | Maintained `chains-36.sql` now generates held/void unsent rows and sent-then-void rows. Probe 05 carries that fixture construction. The deferred fee COMMENT now names the family's first bill. |

The depth probe predicts that an input at depth 64 can find a first bill at depth 65, but an input at depth 65 still raises 23514 in the unchanged upward walk. Its historical leaf timestamp is owner-supplied; it does not claim that issuing such a deep bill through every application guard succeeds. The whole-family traversal has no reachable cycle from a structural root in the one-parent graph; it still does work proportional to the family it visits.

The brief's known limitations remain outside the fixes requested here. In particular, this review does not reclassify a cancelled loaded row without a timestamp, repair held-original re-pointing, or test overlapping transactions.

### N3 — predicted: ordinary families retain r5 answers

Reproduction: [05-r5-parity.sql](codex-r6-probes/05-r5-parity.sql). This embeds r5's exact helper and reader under temporary names and a copy of the unchanged due-date wrapper calling the r5 reader. It compares first member, bill day and effective due date for owner, app and core, and checks each role against the owner. Default N=2000; synthetic fixtures include loaded rows, held/void rows, sent-then-void rows and timestamp ties, with memos disabled.

Prediction: zero mismatches. Within a memo-free family of at most 64 levels, the candidate set and ordering are unchanged. Replacing the sorted aggregate with ordered LIMIT 1 selects the same UUID. A normally sent named row cannot precede the earliest recorded candidate. When the selected candidate has no sending timestamp, the new comparison is NULL and keeps the old named threshold. The additional named-row join should not remove a valid visible request's named invoice.

The random probe uses short trees, not every possible 64-level family. Probe 02 supplies the 64/65 boundary separately. Equality for the whole stated domain is a source argument supported by proposed probes, not an exhaustive executed result. Fee-date and fee-cutoff inputs follow from the same selected member; real-guard fee cases remain in probes 01–03 and 06.

Probe 04 separately covers ordinary originals, ordinary duplicates, memos, memo copies, standalone memo families, earlier/later ordinary first bills and a loaded family representative. A loaded row with no recorded sending is itself refused as the named invoice of a new request (predicted 23514/R2b); that case is included rather than silently treating it as a valid request fixture.

### N4 — predicted: query shape is improved; actual cost remains for the author to measure

Reproduction: [06-cost.sql](codex-r6-probes/06-cost.sql). Run independently with N=6000 and N=18000 to compare scaling. It places unrelated same-tenant filler before the measured bill, then reports elapsed milliseconds, invoice sequential scans and sequential tuples for:

- 20 bill-day reads as app;
- 20 effective-due-date reads as app;
- one fee decision through both actual guards, including immediate constraint evaluation;
- `payment_due_rule_close_floor()` as owner;
- an additional index-eligibility diagnostic with sequential scans discouraged.

The due-date reader retains the materialized ID computation; its new named-row join is a direct UUID equality. The immediate fee guard now uses a variable UUID. The deferred guard's existing direct helper equality is unchanged. Prediction: the diagnostic reader and fee operations need no full invoice scan; do not interpret `enable_seqscan=off` as a natural-cost benchmark. Probe 01 D17 supplies the maintained hard no-scan assertion too. I have not independently verified the header's millisecond figures.

The close-floor function is not an application-callable reader: its live ACL revokes EXECUTE from app and core. Probe 06 expects 42501 for app's direct call and measures the owner call without granting new rights to the public function. Its source deliberately visits relevant request/bill pairs and invokes the bill-day reader; some scan work is legitimate there. Removing the downward refusal restores an answer for the 65-unsent-draft case, but does not promise constant cost for large families. Probe 01 C31 covers the closure behavior, separately from timing.

### N5 — executed: review boundary and probe checks

I read the three r5 reviews, the r5-to-r6 diffs, the frozen r6 source, relevant maintained test source, AC-70 and the settled decision-log entries. I did not read `opus-r6.md` or `fable-r6.md`.

Executed only source reads/searches, hashes/text comparisons, the permitted invariant builder check, artifact writes and static checks of the probes. No Docker, psql, ci.sh, races, database connections, SQL execution or performance runs.

Run each probe independently as owner on a **fresh clone of `tally` with frozen r6 applied**, with TEMP revoked from PUBLIC, tally_app and tally_core. Each file ends in `ROLLBACK`. New temporary helpers used under role changes have explicit EXECUTE grants before use. Caught errors print SQLSTATE and message with RAISE NOTICE, including intentional rollback exceptions. Probe 05 uses owner-only synthetic fixtures and trigger bypasses inherited from the maintained generator; probe 06 uses owner-only filler rows. These do not demonstrate ordinary application admission of every generated fixture.

Static checks verified ending ROLLBACK, balanced dollar-quote counts and caught-error diagnostics. I also inspected the added helper grants and role-switch sequences. These checks are not PostgreSQL parsing or execution: an unexpected fixture failure invalidates that probe's result and must be investigated.

Only this review and the six files in `codex-r6-probes/` were written by me. No frozen input, schema, patch or maintained test was modified.
