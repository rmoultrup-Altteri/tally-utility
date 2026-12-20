| Round-4 finding (all reviewers, as listed in the r5 brief) | Closed? | Round-5 evidence and execution status |
|---|---|---|
| Opus S1 / Fable N3: retyping an earlier go-live and correcting it today still closes loading | **Yes — predicted.** The latest recorder row, rather than any older matching row, decides whether the current value was set today. | Frozen patch 781–810; M2y; M86i. Probe 02 checks repeated retyping, closure absence, recorder order and actual load admission. |
| Codex S1 / Fable S1 / Opus N1: no check holds the closing trigger's main branch | **Yes — executed source inspection; outcome predicted.** M2x starts with a real recorder row aged to an earlier day, then moves the passed date and requires 23514/[M2]. | Battery 230–239, 820–831; M86b. Probe 02 independently reads the closure and exercises the load refusal. |
| Fable N9: the plan rule's lower edge is tested only 29 days out | **Yes — executed source inspection; outcome predicted.** P4k puts the due date exactly one day before the recorded activation day. | Battery 743–752; M88e. Probe 03 supplies before/equal/due-today controls. |
| Fable N4: -12's go-live trigger on tenants is not pinned | **Yes — predicted.** The required trigger definition/mode and function properties/body are pinned; the filler selects both. | Patch 852, 922, 986–1000, 1044–1053; H5q; M100. Probe 01 checks the baseline and isolated trigger/function drift. |
| Opus N2 / Fable N1: UTC days in Texas evenings | **Yes as a disclosure — executed source inspection.** Header and dated decision note now explain the evening boundary. One nonblocking wording correction remains in N5. | Patch 160–166; DECISION-LOG's 2026-12-19 enrollment decision. Probe 01 demonstrates the stated coordinates. |

**Verdict: ready.** Source-only review of the four r4-to-r5 diffs against the frozen r5 inputs. **B: none identified. S: none identified.** N5 is a wording correction, not a request to change the accepted UTC rule. No new runtime defect or legitimate normal-recorder path refused by r5 was established from source.

“Executed” means checksum verification or source/static inspection only. Every database outcome below is **predicted**, with an unexecuted author-run probe in `codex-r5-probes/`. No database connection, Docker, psql, battery, race, CI, mutation runner or manifest generator was run. The reported strict applies, 244 checks, 20 race legs, port totals 172/351/424, 128 mutation catches and 58 CI steps remain author-reported; the source-only instruction takes precedence over the general request to reproduce them.

### N1 — executed: inputs, authority and static verification

The checksum file and brief were read first. The brief and all eight frozen files matched before substantive review:

| File | Verified MD5 |
|---|---|
| review-brief-33-r5.md | `55e8f6ed5ba31d0d9222f93baa46dedd` |
| patch-33-frozen-r5.sql | `d0a97e2635bd3b3922b4cba88567ad28` |
| battery-33-frozen-r5.sql | `b7fc4f8248038e433c4e01f526119758` |
| enrollments-33-frozen-r5.sh | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| mutations-33-frozen-r5.py | `c960d04c239d4bb73138f0f99b752004` |
| fill-manifest-33-frozen-r5.py | `1c89d853a2a01cc826ad07c75cdac80e` |
| battery-19-for-33-frozen-r2.sql | `554aeeb569ab6daff4f78252d68966cc` |
| battery-25-for-33-frozen-r1.sql | `629297005e69f48f1e4844afe2101057` |
| battery-26-for-33-frozen-r1.sql | `d74235db2ed1bd3c84b1f02bf034e1fc` |

Authority consulted: the enrollment design, inventory, r2/r5 plans and enrollment entries in DECISION-LOG; GBM's R-07/K-07, R-38 attachment 2 and CCK-15 ruling texts. Later enrollment decisions govern the older design where they differ. I consulted my r1–r4 reports and their appended author-run summaries. Those summaries are prior author evidence, not my executions. No `opus-*.md` or `fable-*.md` was read.

Static checks found all seven non-invariant `$fn$` bodies matching their frozen manifest hashes. AST parsing, without importing or executing either Python script, counted 128 mutation tuples and parsed the filler. The six changed `rep` anchors (M86b/i/j/e/h and M88e) each occur exactly once. Probe checks cover balanced dollar delimiters, final ROLLBACK, absence of role DDL and the caught-error reporting helper. This is not SQL compilation or database validation.

### N2 — predicted: `seq` identifies the latest normal recorder write

**Probes:** [01-catalog-and-pins.sql](codex-r5-probes/01-catalog-and-pins.sql), [02-recorder-order-and-closures.sql](codex-r5-probes/02-recorder-order-and-closures.sql).

The source supports `seq DESC` for this per-tenant recorder stream:

- `sql/tu.sql:13008` declares `seq bigint GENERATED ALWAYS AS IDENTITY`, with a unique constraint. No identity options overriding the increasing, cache-one, noncycling defaults were found in the mirrored source. Probe 01 checks the actual installed identity and sequence settings instead of assuming the clone matches them.
- The current recorder (`sql/tu.sql:46605–46674`) omits `seq` and `effective_from` from both INSERT column lists. Each qualifying cutover change therefore obtains its identity at its history INSERT and its recording time from the default. The recorder does not preallocate sequence values in application code or carry a caller's explicit sequence number.
- Separate changes within a transaction complete their AFTER recorder work before the next statement. Their timestamps can tie because `now()` is transaction time; their increasing sequence values distinguish them. Probe 02 checks four successive retype/correction updates, their old/new chain in sequence order, and the final load result.
- Concurrent changes to **one tenant** serialize on its tenant row. The BEFORE cutover validator explicitly takes `FOR UPDATE`, and -12 rejects changed dates outside READ COMMITTED (`sql/tu.sql:22091–22149`). The preceding writer's normal AFTER recorder runs before it releases that row at transaction end. With cache one, the next successful writer allocates its later recorder sequence after that. Other tenants may interleave allocations; gaps do not reverse this tenant's recorder order.

This is not a claim that sequence order universally equals commit order across tenants, or that transaction-start timestamps increase with write order. In fact, `seq` avoids incorrectly preferring a later transaction-start timestamp over a later serialized write. The `>= v_today` comparison also retains r4's transaction-time coordinate; it is not a new wall-clock guarantee.

For the normal recorder paths inspected, I found no way for the latest written cutover recorder row to carry a lower sequence than an earlier committed row for that tenant. This conclusion assumes the installed identity settings and trusted owner boundary. Owner sequence resets, explicit identity overrides, disabled/replaced recorder code and replica-mode direct recorder-row fabrication are not guaranteed chronological history. R5 does not pin the history identity/sequence settings. Probe 01 makes that dependency visible; neither probe reproduces a concurrent schedule, and no concurrency execution is claimed.

### N3 — predicted: conservative mismatch fallback does not reject ordinary corrections

**Probe:** [02-recorder-order-and-closures.sql](codex-r5-probes/02-recorder-order-and-closures.sql).

The closing predicate now asks whether the latest `onboarding`/`trigger` row both names `OLD.cutover_date` and was recorded on or after this transaction's UTC day. Manual and backfill rows cannot displace that row in this query. No row, or a different latest recorded value, makes `v_set_today` false after coalescing and retains the conservative closure rule when a passed date changes.

Normal onboarding records the chosen cutover value. A same-day correction can therefore move a mistakenly past date without creating a permanent closure. Retyping an older date creates a **new** recorder row for that value; correcting it again today reads that new row rather than the old historical occurrence. NULL-to-past-to-NULL, a future date moved later, and a move on go-live day are controls in probe 02. The probe also supplies a later manual row and expects it to be ignored.

The mismatch fixture deliberately turns the recorder off to create missing knowledge. It is not evidence that routine onboarding creates a mismatching latest row. The ordinary recorder writes the actual JSON value from `NEW` and leaves it as the latest value after the statement completes. The matching earlier-day case, mismatch case and no-recorder case all have a future current cutover at the attempted load, so their predicted M2 refusals isolate the retained closure rather than the current-date branch. Probe 02 reads those closure facts before attempting loads, and checks an existing closure survives another permitted move unchanged.

The sole runtime function change remains in the BEFORE closing trigger. It does not move the closure back to the AFTER history recorder or change the event guard's closure read. The r4 dependent-statement regression M2t is unchanged. This round does not newly reproduce that regression or the unchanged apply-time backfill approximation.

### N4 — executed source assessment; database results predicted: fixtures, pins and mutation targets

**Probes:** 01 for installed pins; 02 for recorder aging; [03-recorded-day-boundary.sql](codex-r5-probes/03-recorded-day-boundary.sql) for activation aging and boundary behavior.

`age_history` disables only the history UPDATE/DELETE prohibition, changes only `effective_from` on the selected tenant's cutover rows, and restores the trigger to ALWAYS before the battery's subsequent checks. It does not change the sequence, source, JSON values or closure table. For aa, the aged set date precedes the go-live date; the later move is therefore a coherent main-branch fixture. For ab, the two original records are aged together without reversing their order; the new retype/correction records remain today's. The earlier dates were still future dates at that modeled historical setting time. Ac's recorder-off preparation is separately documented and tests the conservative mismatch policy.

`age_active` changes only the activation's `recorded_at` and restores its append-only trigger before the breach checks. P4k has start/due = today−6, recorded = today−5, breach = today: the lower edge is exactly one day out, the due date is already before the breach, and the referenced installment belongs to the same plan. P4j remains the equality admission control. The aged event's other creation metadata still comes from the fixture transaction; the P4b predicate reads `recorded_at`, not that metadata. This is a historical-fixture technique, not a supported production editing API.

I found no new check that succeeds because the append-only trigger is still disabled at the assertion, or because aging changes a business field other than the intended recording coordinate. Probes 02/03 compare the complete rows excluding that one timestamp, call the invariant after restoration, and attempt an ordinary update to confirm the append-only prohibition is back. Probe 03 additionally checks the refused lower-edge plan retains its protection and has no breach event. Those outcomes are predictions, not executed confirmations.

The new/retargeted checks and mutations distinguish their stated branches:

| Mutation | Named check | Why the intended difference is exposed (predicted) |
|---|---|---|
| M86b: replace recorded-day predicate with true | M2x | Aa's genuine older matching row incorrectly becomes “set today”; no closure would remain to refuse the load. |
| M86i: oldest sequence instead of latest | M2y | Ab's oldest aged matching value incorrectly closes the corrected window; the load admission should fail. |
| M86j: omit comparison with OLD value | M2z | Ac's same-day recorder row names a different date; ignoring the mismatch incorrectly preserves the load window. |
| M86e: omit recorder-source filter | M2s | The later manual row claims an earlier set time for the same value and incorrectly closes the window. |
| M86h: coalesce absent recorder to true | M2l | The no-recorder case loses its conservative closure. |
| M88e: permit due date one day before recorded day | P4k | The newly adjacent lower-edge case is admitted; the earlier far-out refusal remains insufficient by itself. |
| M100: -12 trigger ORIGIN-only | APPLY: trigger | The new required trigger entry differs in enabled mode at the apply-time invariant. H5q tests the same drift inside the battery. |

M86b is intentionally repurposed from r4's recorded-day equality mutation to the missing positive older-recorder branch. The battery still includes same-day correction admissions. No wrong-reason catch was established by tracing the changed fixtures and targets. That is not independent certification of 128/128 results.

Negative battery helpers check the specified SQLSTATE and tag. Behavioral mutations remove the initial enrollment-invariant invocation, so a changed body hash cannot substitute for the named behavioral catch; the classifier requires the named **first** failure and rejects earlier infrastructure/BROKEN output. M100 is explicitly an apply-invariant mutation, not presented as a behavioral one. The filler changes agree with the frozen manifest: -12's trigger is required one way, while unrelated tenant triggers remain permitted. Its function properties/body are pinned as well. Probe 01 separates trigger-mode drift from function-configuration drift and verifies rollback restores the baseline.

### N5 — executed wording finding; coordinate consequence predicted: avoid the blanket protection claim

Patch 160–166 accurately warns that the UTC day changes at 6 pm Central in winter and 7 pm in summer. However, **“Each fails toward protection”** is too broad. A due-today installment becoming eligible for breach during the same Texas evening is earlier than a local-calendar interpretation, not later. The decision note's “Both fail toward protection” has the same ambiguity. Probe 01 prints the UTC/Central coordinates and the due-before-UTC-day comparison; probe 03 covers the implemented due-day predicate.

Suggested wording: “These are the accepted UTC boundaries. Recording after the cutoff can exclude a local-day installment from counted misses; a correction across the cutoff can close loading.” Retain the explicit warning that a due-today installment can be missed that evening. This does not request a utility-timezone policy, challenge Ryan's accepted UTC coordinate, or change the ready verdict. The short round's disclosure objective is met; its characterization should be precise.

### Author-run handoff — all probes unexecuted

Run each file independently as owner `tally` on a **fresh disposable clone with `patch-33-frozen-r5.sql` strictly applied**, with clone TEMP already revoked from PUBLIC, tally_app and tally_core. No role is created, altered or dropped. Helpers are owner-created SECURITY INVOKER functions. Each file ends in ROLLBACK; each caught error prints SQLSTATE and message with RAISE NOTICE. Setup errors stop the file. No COPY probe or external include is present.

| Probe | Expected evidence |
|---|---|
| [01-catalog-and-pins.sql](codex-r5-probes/01-catalog-and-pins.sql) | Installed identity/sequence and recorder/validator definitions; baseline invariant; 0LP01 on isolated trigger/function drift; restored baseline; UTC/Central coordinate examples. Catalog diagnostic, not a race. |
| [02-recorder-order-and-closures.sql](codex-r5-probes/02-recorder-order-and-closures.sql) | Sequence-ordered repeated corrections; real older/mismatching/absent recorder cases close; ordinary correction controls remain open; loads agree; timestamp-only aging and restored immutability. |
| [03-recorded-day-boundary.sql](codex-r5-probes/03-recorded-day-boundary.sql) | Due one day before recorded day and due today refused at P4b; recorded-day equality and historical-load equality admitted; timestamp-only aging and restored immutability; refusal retains protection. |

Only this report and these three probe files were written. No other repository file was modified.

---

## Author's run of the probes (2026-12-19)

Each probe file run as owner `tally` on its own fresh clone of `tally` (TEMP revoked), with the live patch applied strictly twice; the live patch was `cmp`-identical to `patch-33-frozen-r5.sql`. Outputs are beside each probe as `codex-r5-probes/NN-*.out`. No `ERROR` line in any output; every result as predicted.

| Probe | Result |
|---|---|
| 01 | The recorder's identity is ALWAYS; the sequence allocates increasing, uncached, non-cycling values; -12's trigger switched to ORIGIN and its function's settings changed are each caught by the invariant (0LP01); the invariant accepts again after rollback. |
| 02 | Aging changes only the time; the latest recorder row names a retyped past date today (no closure); an older real, a mismatching and an absent recorder history each close; same-day, retyped, today, future, NULL and typed-history controls stay open; a closure is kept unchanged; the history stays append-only; repeated changes form a recorder chain in seq order; loads refused or accepted accordingly. |
| 03 | Aging changes only `recorded_at`; the events stay append-only; an installment due the day before the recorded day is refused; one due on the recorded day and before the breach is admitted; one due today is refused; a load keeps due-on-breach; the refused lower edge keeps protection and records no breach. |
