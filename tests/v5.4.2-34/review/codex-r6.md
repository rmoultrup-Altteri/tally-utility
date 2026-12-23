# Codex review — v5.4.2-34, round 6

**Verdict: ready.** Source-only confirmation. No blocking finding; one nonblocking wording ambiguity remains in the version guard's catalogue comment. The other requested corrections are closed by source inspection, with database outcomes **predicted**, not executed.

## B — predicted assessment

None found in the r5→r6 changes or the requested confirmation scope. The remaining S1 does not authorize an incorrect write; it can confuse a caller about which retirement end date to supply. This is not a fresh execution certification of the patch or its concurrency behavior.

## S1 — predicted: the version guard's COMMENT still makes “today or earlier” sound universal

**Evidence:** `patch-34-frozen-r6.sql:459`–460; the conditional at 432–437; Fable r5 N2. **Probe:** [03-retirement-and-loaded-retry.sql](codex-r6-probes/03-retirement-and-loaded-retry.sql), T0–T3.

The added “at exactly the day before its start (an empty bracket, claiming no day)” is correct. However, the sentence still begins “retirement closes the bracket at today or earlier,” before introducing both cases. For a version starting five days from today, the source predicts an admitted retirement end four days from today, not today or earlier. The probe also predicts that using today instead is refused by T2f (23514).

This is the ambiguity identified in Fable r5 N2, narrowed but not fully removed. Separate the cases in the COMMENT:

> Retirement never moves an end date later than one already set. A version already in effect retires with an end date between its start and today; a version not yet in effect retires with its end exactly the day before its start, an empty bracket claiming no day. T2e also keeps every day of a sending that cites the version.

Keep the existing approval, immutability and isolation wording. This is **S**, not B: the implementation's distinct branches are unchanged and the exact empty-bracket instruction is already present. No guard change is requested.

## N1 — executed: frozen inputs and limits

Checked the brief's sidecar and all nine frozen files before the substantive review; checked them again before writing this report. All match:

| File | md5 |
|---|---|
| review-brief-34-r6.md | 5b780735386d579bca44fba0d05d6172 |
| patch-34-frozen-r6.sql | 52ce7aba5d5b86ef868514f91d3c53fe |
| battery-34-frozen-r6.sql | 5e6e3af1286e051a2472959348d1b7f7 |
| communications-34-frozen-r4.sh | 7b165762bcdb5b0a52bc60c20fdd55fb |
| fill-manifest-34-frozen-r5.py | 912401f40190b686886ea6ad0fc23e22 |
| mutations-34-frozen-r6.py | 2874496824c18321cdd3fb62d18386ad |
| battery-26-for-34-frozen-r2.sql | f250b5656cc8a92b0526320c9e50d12f |
| collections-26-for-34-frozen-r2.sh | 8689f6e9610fda9f12eeabdf5d75fc87 |
| battery-33-for-34-frozen-r2.sql | 12bef3d28d13df126023dc6795aa4996 |
| battery-13-for-34-frozen-r1.sql | 7420c249ef913f8cb5ebcf6f7744f4c1 |

Worked alone. Read the r5 reports, r6 plan and diffs, relevant design/inventory/DECISION-LOG and AC-66 text, supporting source in `sql/tu.sql`, and local Kyle rulings (including coda 5.1 and the wave decisions). Did not read `opus-r6.md` or `fable-r6.md`.

No docker, psql, CI, battery, race, mutation runner, manifest filler or their self-test modes was run. Python was used only for source-text/AST checks and writing the permitted outputs. No database or role was changed. Only this report and its probe files were written by me.

The brief's strict applies, 273 battery passes, 36 race passes, race self-test, 113/113 caught mutations and 60 CI steps remain **author-reported**, not reproduced here. The explicit Codex source-only restriction controls the general request to reproduce results.

## N2 — executed: no executable SQL changed

All three supplied r5→r6 diff hunks match independently generated diffs of the frozen files. After removing whole-line SQL comments, the two changed `COMMENT ON FUNCTION` statements, and normalizing the one changed manifest pin, the r5 and r6 patch texts are identical.

The sole changed function-body comment is in `enforce_decision_after_notices()`. Hashing the literal r6 dollar-quoted body yields `48945f307be4732996734dc2adc30a12`, exactly the new source pin. This is a source check, not a claim to have queried PostgreSQL's `prosrc`; [04-catalogue.sql](codex-r6-probes/04-catalogue.sql) supplies that check and the communication invariant call for the author.

The live patch, battery and mutation runner are byte-identical to their corresponding frozen r6 files. The mutation runner's AST outside `selftest()` is unchanged from r5. Thus the patch changes metadata/documentation and its matching pin; the runner deliberately changes label-scan coverage, not the mutation definitions.

## N3 — predicted: R16 and AC-66 now distinguish superseding from covering correctly

**Evidence:** frozen patch R16, lines 166–190; `application/APPLICATION-CONTRACTS.md:483`; `collections_act_check` and `collections_cover_blocks` in `sql/tu.sql`. **Probe:** [01-decision-outcomes.sql](codex-r6-probes/01-decision-outcomes.sql).

The former unconditional A4 wording is gone. The source and revised text agree on the modeled outcomes:

| Later decision | Citation tested | Predicted result | Probe checks |
|---|---|---|---|
| Eligible direct successor | Original / successor | A4 refusal / admission | C7, C8 |
| Blocked or unevaluable direct successor | Original / successor | A4 refusal / A3 refusal | D1, D2, both outcomes |
| Eligible separate whole-location cover | Original meter decision | Admission | C15 |
| Blocked or unevaluable separate cover | Original meter decision / cover | A10 refusal / A3 refusal | C18, C19, both outcomes |

AC-66 now says “the later decision” explicitly. Both texts retain the operator's prohibition on citing a decision not committed at mailing or restating the mailing instant. The composition qualification also remains: notice-at-transaction-start followed by a covering decision is distinct from an earlier mailing recorded in that transaction (C1–C5, C9).

These are stored-timestamp fixtures, **not two-session reproductions of commit visibility**. Owner fixture timestamp changes are restored to guarded operation before the observations. This closes Codex r5 S1 at the source-review level.

## N4 — predicted: retry and backfill comments now name their exceptions

**Retry evidence:** frozen patch 1077–1090. **Probe:** [03-retirement-and-loaded-retry.sql](codex-r6-probes/03-retirement-and-loaded-retry.sql), L0–L3; checked-notice predecessor coverage also appears at C16 in probe 01.

The comment correctly confines the coverage-equivalence argument to a checked notice. A loaded notice can cite a late-fee decision with no location; the probe predicts admission of that load and a 40001 refusal of its successor. The location equality cannot select that NULL-location case, so retaining the explicit `supersedes_id` disjunct is justified. No mutation or trigger replacement is used in the probe. Fable r5 S2 is addressed.

**Backfill evidence:** frozen patch 1872–1873, `project_bill_sending`'s void return, and R20. **Probe:** [02-backfill.sql](codex-r6-probes/02-backfill.sql), B01–B07 and B11.

The COMMENT now explicitly qualifies attempts becoming one: a void bill keeps its sealed columns. It also names the pending/stamped legacy bill with an open delivery-blocking exception and the -05 gate that stops the patch. B04 predicts one loaded sending while the void bill's attempts remain zero; B11 predicts the named 23514 refusal. The latter is a synthetic inconsistent legacy fixture, not a claim that ordinary guarded writes can create it. This closes Codex r5 S2 and Opus r5 S2.

Probe 02 deliberately omits old B09: the r5 plan reports that its expected CHECK name was wrong because the image trigger refused first. That prior probe defect is not counted as a patch finding or carried into this round's execution request.

## N5 — executed: test wording and label scanning are corrected

**Evidence:** `battery-34-frozen-r6.sql:573`; `mutations-34-frozen-r6.py:405`–421.

N2c now says “the notice left is a door hanger at the order's premises.” This removes the misleading alternative kind from the label.

Extracted the runner's actual SQL regex from its AST without importing or running it. Applied to the frozen battery, it finds **273 labels, all unique**: 34 `ok`, 82 `admits`, 150 `refuses_at`, and 7 `refuses_state`. The previously omitted seven labels are now covered. The comment correctly says literal race labels are listed, not checked for uniqueness, because PASS/FAIL/BROKEN branches repeat them. Codex r5 S3, Opus r5 N4 and Fable r5 N3 are closed.

This count is static; it is not 273 executed checks or a runner self-test pass.

## N6 — predicted: author probe handoff and remaining validation

All four files in [codex-r6-probes](codex-r6-probes/) are **unexecuted**. Run each as the database owner on a fresh disposable clone with frozen r6 strictly applied, after revoking TEMP from PUBLIC, tally_app and tally_core. They stay owner throughout, supply fixture `app.user_id` where needed, issue no role DDL, and end in `ROLLBACK`. Every caught error prints its SQLSTATE and message through `RAISE NOTICE`. None uses COPY. Their expected results are assertions, not recorded observations.

No new source-level blocker to the mirror was found. S1 is a comment-only follow-up; approval to perform the mirror remains outside this review.

---

## Author's run of the probes (2026-12-23)

Each probe ran on its own fresh clone of `tally` with `patch-34-frozen-r6.sql` applied strictly (TEMP revoked). Outputs: `codex-r6-probes/*.out`. All four ran to the end with no ERROR (01 decision outcomes, 24 passes; 02 backfill, 10; 03 retirement and loaded retry, 8, including S1's case: a version starting in five days retires with its end four days from today, and today is refused [T2f]; 04 catalogue).
