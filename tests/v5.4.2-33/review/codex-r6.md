| Round-5 finding (all reviewers, as listed in the r6 brief) | Closed? | Evidence and status |
|---|---|---|
| Codex N5 / Fable S1: the UTC note says every effect fails toward protection | **Yes, as a wording and contract correction.** | **Executed source inspection:** patch 163–174 distinguishes both directions; AC-69 and DECISION-LOG 2026-12-19 (money, -33 r6) state the local-day core/app rule and correct the earlier record. Database boundary examples are **predicted**, probe 02. |
| Opus S1: the “set today” edge is not held one day out | **Yes, as a test addition; execution pending here.** | **Executed source inspection:** M2x1 and M86k target yesterday specifically. **Predicted** closure/refusal and same-day admission controls: probe 01. |
| Fable N1: function comment still says r4 | **Yes.** | **Executed:** the COMMENT now says “r4, r5” (patch 821–822), accurately identifying the implementation revisions. R6 changes the comment, not the body. |
| Fable N7: “latest” by sequence is unexplained | **Yes, as documentation.** | **Executed:** patch 175–176 identifies highest seq and per-utility serialization. Probe 01 prints the installed sequence settings and closing function; no concurrent schedule was executed. |
| Fable N8: restore/failover can reorder sequence history | **Yes, as a disclosed limitation, not a recovery repair.** | **Executed:** patch 177–179 explicitly states the possible mismatch and conservative closure. This is conditional wording, not a guarantee that arbitrary reordered history always closes safely. No failover simulation is claimed. |
| Fable N2: no behavioral check distinguishes seq order from time order | **No new behavioral test; explicitly deferred and nonblocking for r6.** | **Executed:** r6 plan item 4 records the decision to rely on the existing body pin. That is a disposition of the review comment, not added behavioral coverage. See N4. |
| Opus N2: caller-selected seq on typed history | **No underlying fix; the requested handoff is complete.** | **Executed:** r6 plan item 5 and HANDOFF.md:89 assign the issue to the history table's owner and say “Not yet claimed.” This review does not reproduce or extend that previously reported issue. |

**Verdict: ready.** Source-only review of the three r5-to-r6 diffs. No blocking or should-fix change is identified in this bounded round. The two explicit deferrals above must not be presented as implemented fixes.

**B — executed source assessment: none identified.**

**S — executed source assessment: none identified.**

“Executed” means checksum verification or static/source inspection only. All database outcomes are **predicted**, with unexecuted author-run files in `codex-r6-probes/`. No Docker, psql, database connection, battery, race, CI, mutation runner or manifest filler was run. The brief's strict applies, 245 checks, 20 race legs, port totals 172/351/424, 129 catches and 58 CI steps remain author-reported; the specific source-only instruction takes precedence over “reproduce them.” No `opus-*.md` or `fable-*.md` was read.

### N1 — executed: frozen inputs and scope

The brief's checksum matched its `.md5` file first; all eight frozen hashes then matched before substantive review:

| File | Verified MD5 |
|---|---|
| review-brief-33-r6.md | `e1251f81a265f3a823fc296f268c09d5` |
| patch-33-frozen-r6.sql | `fe0d4a9edb5427868b13fb815775d6b1` |
| battery-33-frozen-r6.sql | `06159784a3b55c34e331bfc7ba3eff25` |
| enrollments-33-frozen-r6.sh | `ae0ba6f65e3eaeeb8653988d471ce17c` |
| mutations-33-frozen-r6.py | `ef5eac0491b1c74326539eb2751994e2` |
| fill-manifest-33-frozen-r6.py | `1c89d853a2a01cc826ad07c75cdac80e` |
| battery-19-for-33-frozen-r2.sql | `554aeeb569ab6daff4f78252d68966cc` |
| battery-25-for-33-frozen-r1.sql | `629297005e69f48f1e4844afe2101057` |
| battery-26-for-33-frozen-r1.sql | `d74235db2ed1bd3c84b1f02bf034e1fc` |

Authority/context consulted: the enrollment design, inventory, r2/r6 plans, relevant DECISION-LOG entries, AC-69, the board handoff, the supplied GBM R-07/K-07, R-38 attachment 2 and CCK-15 ruling text, and my r1–r5 reports including appended author-run results. Earlier executions remain the author's evidence; they are not fresh r6 results or my executions.

Independent static comparison reproduced all three supplied diff hunks exactly. All eight `$fn$` function bodies are byte-identical between frozen r5 and r6. The only non-comment SQL change in the patch is the text assigned by `COMMENT ON FUNCTION`; this changes catalog documentation, not executable guard logic. No trigger, grant, migration query or manifest list changed. The race script and manifest filler are byte-identical to r5; the ports retain their frozen inputs.

The battery adds tenant `ad`, its one-day-aged recorder fixture, operator `c0`, customer `e5`, the cutover move, and M2x1. The mutation list adds only M86k. AST parsing without importing or running the scripts counted 128 versus 129 mutation tuples. M86k's replacement anchor occurs exactly once in the frozen patch. Thus only the new check/mutation and their fixture setup add test behavior; the production patch's behavior is unchanged.

### N2 — executed wording assessment; predicted database boundaries: UTC and AC-69

**Probe:** [02-utc-and-recorded-day.sql](codex-r6-probes/02-utc-and-recorded-day.sql).

The corrected header now accurately describes both directions, read together with its explicit summer qualification and the following transaction-start-day note:

- A live missed-installment breach uses `recorded activation UTC day <= due date < breach date`, with the live breach dated the transaction's UTC day. The next UTC day can begin during the customer's local due date. That is against the customer if the core/app records immediately at that UTC boundary.
- Recording activation after that boundary can put the recorded-day lower bound after an installment's local due date, excluding that installment. A past go-live recorded before the UTC boundary and corrected on the next transaction's UTC day can close loading. Those effects favor protection.

Probe 02 supplies actual guard-path cases for the lower bound, due-today refusal, earlier-due admission, and the explicit historical-load exception. Its fixed winter/summer coordinate cases model the UTC/local distinction without pretending to change the database clock or execute the core. It also models the evening-activation and cross-boundary correction dates; probe 01 supplies the corresponding yesterday-versus-today closure paths.

**AC-69 is precise enough for the core to follow.** It names both the automatic run and app recording screens, selects the utility's own time zone, requires the due date to have ended there, gives a December midnight example, and explicitly marks the rule as trusted rather than database-enforced. The operative rule is the utility's own local date; the Central-time example must not become a hard-coded zone for every utility. An implementation should compare against that utility's calendar boundary, not add a fixed six-hour delay. No implementation of this contract is included in these diffs, and this review does not certify one.

The statement about the next UTC day describes ordinary live breaches. The existing historical-load exception remains distinct, and the recorded-activation lower bound still applies to the live path. Likewise, the existing transaction-start-day qualification means an open transaction spanning midnight is not a wall-clock boundary test. These are unchanged qualifications, not new r6 defects.

### N3 — predicted: M2x1 holds the intended edge; M86k targets the right failure

**Probe:** [01-yesterday-closure.sql](codex-r6-probes/01-yesterday-closure.sql).

Frozen battery 232–241 creates `ad` with cutover `today - 5` and ages its real recorder history by one day using the existing owner helper. That helper changes `effective_from` and restores the append-only trigger. The test's one transaction supplies a stable `today`. The new operator belongs to `ad`, and customer `e5` belongs to the same tenant.

At battery 830, the owner moves `ad` to `today + 10`. The closing predicate reads the recorder row for the old date: yesterday fails `>= v_today`, the recorded value matches the old cutover, and the old cutover has passed. The predicted result is a stored closure. At 838–841, M2x1 switches to that tenant's operator, creates a fresh enrollment and attempts its historical activation. The current cutover is future and the enrollment has no live event; the intended reason for 23514/[M2] is the stored closure, not the current-date leg or M3. `refuses_at` requires both SQLSTATE and guard/constraint text, so a permission, tenant or unrelated constraint error does not pass as the expected refusal.

M86k changes precisely `recorded_day >= today` to `recorded_day >= today - 1`. Yesterday now qualifies as “set today”; older records such as M2x's 60-day fixture do not, while same-day cases retain their previous classification. For `ad`, the mutant therefore omits this closure; the fresh historical activation is predicted to be admitted and M2x1 to raise `FAIL M2x1 … accepted`. That is the behavioral distinction the check claims.

The runner removes the initial enrollment-invariant call for behavioral mutations (lines 483–488), so the changed body hash cannot substitute for this test at apply. The later invariant is after M2x1. The classifier (lines 417–430) requires the named first failure, uses a delimiter after the check name, and does not confuse `M2x1` with `M2x` or count an earlier infrastructure error as the catch. No wrong-reason catch is established from this source review.

Probe 01 independently checks the precise aged recorder value/day, absence of an initial closure, closure readback after the move, guard restoration, and actual app-role load/refusal outcomes against older and same-day controls. It prints SQLSTATE/message for every caught error and verifies refusal rolls back the provisional enrollment. Its direct comparison of both predicates isolates M86k's changed day. It **does not install the mutant or execute the mutation runner**; the complete named-first-failure result remains a source prediction supported by the author's reported run.

### N4 — executed: sequence comments and explicit deferrals

The new “latest” explanation is appropriately limited to the recorder's per-utility stream. The recovery sentence says reordered sequence history **could** select another date, which is a conservative mismatch case; it does not promise arbitrary recovery operations preserve recorder order. Probe 01 provides installed-definition/sequence diagnostics, not a concurrency or recovery proof. The function comment now reflects the r5 implementation while the r6 header explains this documentation revision.

Plan item 4 records why no sequence-versus-time behavioral test was added. Equal transaction timestamps do not provide a deterministic strict time ordering; a body pin is useful structural coverage. However, the explanation is narrower than “a behavioral test is impossible”: owner-controlled historical timestamps, already used elsewhere in this battery, could construct a deliberately divergent ordering. The current choice is an accepted test deferral for this short round, not newly established semantic coverage. I do not reopen it as a release blocker.

The typed-history seq issue is likewise only handed off. HANDOFF.md records the ownership boundary and explicitly leaves it unclaimed. No fix is present in these diffs. This report makes no new runtime claim or probe reproducing that separately tracked issue.

### N5 — executed static verification; author-run handoff

Run each probe independently as owner `tally` on a **fresh disposable clone with `patch-33-frozen-r6.sql` strictly applied**, with clone TEMP already revoked from PUBLIC, tally_app and tally_core. Both set READ COMMITTED and UTC for deterministic fixture aging. Helpers are owner-created SECURITY INVOKER functions. Neither creates, alters or drops a role. Both end in ROLLBACK; caught errors print SQLSTATE and message through RAISE NOTICE. No COPY probe or external include is present. Setup failures stop the file.

| Probe | Predicted evidence |
|---|---|
| [01-yesterday-closure.sql](codex-r6-probes/01-yesterday-closure.sql) | Exact yesterday boundary; older/yesterday closure and 23514/[M2] load refusals; same-day admission; rollback readback; restored guards; sequence/function diagnostics. |
| [02-utc-and-recorded-day.sql](codex-r6-probes/02-utc-and-recorded-day.sql) | Actual recorded-day guard controls and historical-load exception; fixed winter/summer UTC versus local-midnight coordinate assertions. |

Static checks cover balanced dollar delimiters, final ROLLBACK, absence of role DDL and the caught-error reporter. They are not SQL compilation or database execution. Only this report and these two probe files were written.

---

## Author's run of the probes (2026-12-19)

Each probe file run as owner `tally` on its own fresh clone of `tally` (TEMP revoked), with the live patch applied strictly twice; the live patch was `cmp`-identical to `patch-33-frozen-r6.sql`. Outputs are beside each probe as `codex-r6-probes/NN-*.out`. No `ERROR` line; every result as predicted.

| Probe | Result |
|---|---|
| 01 | Only timestamps aged; the yesterday-versus-today predicate and M86k's distinction hold; no fixture starts closed; yesterday and older close with the original passed date; the same-day control stays open; guards and append-only restored; loads refused (yesterday, older) and accepted (today), each read back. |
| 02 | The recorded-day lower edge refused one day out; due on the recorded day admitted; due today refused; a load keeps due-on-breach; the winter and summer UTC turns and local midnights modelled as stated; an evening activation excludes that local due date; a correction across the winter turn falls on a later UTC day. |

Note: Codex read AC-69 before its wording was corrected (Fable r6 S1: the zone is the customer's premise, through `premise_time_zone_as_of`, not the utility's, which the schema does not hold). The correction narrows where the zone comes from; Codex's reading ("compare against the local calendar boundary, not a fixed six-hour delay") holds for it.
