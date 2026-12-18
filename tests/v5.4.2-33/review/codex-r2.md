| My round-1 finding | Round-2 disposition | Evidence / author-run probe |
|---|---|---|
| B1 — conflict-skipped event still moves status | **Closed — predicted.** Trigger replaces the supplied id; activation, authorized completion and renewal retain their events. | Patch 452–455; probe 01 (uses an actual retained id, not the old caller-supplied id). |
| B2 — load label bypasses gates after go-live | **Closed — predicted.** Recording day bounds the load window; live history independently closes it for that enrollment, including a renewal's predecessor. | Patch 525–540, 638–641; probes 02, 09. |
| B3 — future endings remove protection now | **Closed — predicted.** Every exit from active has the upper date bound, including loads; non-load exits also have the lower bound. | Patch 490–498; probes 03, 08, 09. |
| B4 — pending retype invalidates plans/links | **Closed — predicted.** All four dependencies are checked; link and plan writers share-lock the enrollment; retype/link paths pin isolation. | Patch 280–340, 363–390; probes 04, 08, 10; source review of ER7/ER7b/ER8. |
| B5 — replica-mode renewal/customer bypass | **Closed — predicted.** ALWAYS lifecycle freezes customer; ALWAYS event checks predecessor identity before moving either status. | Patch 298–304, 572–581; probe 05. |
| S1 — renewal locks customer before predecessor | **Closed for the reported event path — predicted.** Predecessor lock now precedes successor UPDATE. This is not a guarantee about locks acquired earlier in a caller's transaction. | Patch 573 versus 636; probe 06 catalogue diagnostic; ER2d source. |
| S2 — self-renewal | **Closed — predicted.** Explicit self-identity refusal precedes projection changes. | Patch 574–581; probe 04. |
| S3 — invariant misses column ACLs/nullability | **Closed — predicted.** New column manifest and comparisons cover the reported drift; older expiry check, renewal FK and program_types ACLs also pinned. | Patch 710–736, 768–860; probe 06. |
| S4 — weak assertions / missing adversarial coverage | **Closed as the specific source findings — executed source inspection.** V5 split; F2a really retypes; -19 E1/E3 matches CI-062; regression and race coverage expanded. This is not certification of the reported run totals. | Frozen battery/diffs and runner source; probes 01–10 retain independent adversarial diagnostics. |
| N1 — freeze verification | **Satisfied — executed.** Brief plus eight files match before substantive review. | Hash table below. |
| N2 — ordinary paths and carried properties | **Reaffirmed — predicted.** No incompatible mirrored writer found; ports preserve their intended checks. | Probes 05–07; source discussion below. |
| N3 — residuals R1–R7 | **Reaffirmed — executed source assessment.** None requires expanding this patch's agreed scope. | Residual table below; probes supporting the represented boundaries are listed there. |

**Verdict: ready.** Source-only review of frozen r2. **B: none open. S: none open.** Runtime dispositions above and below are predictions for the author's confirmation, not my executions. The author's appended r1 results were read as author-reported evidence, not relabelled as my executions.

No Docker, psql, battery, race, CI, mutation runner or manifest generator was run. No Opus or Fable report was read. Only this report and `codex-r2-probes/*.sql` were written. “Executed” means a filesystem/source check. Database predictions have runnable probe files in that directory; they have not been run or database-compiled here.

### N1 — executed: frozen inputs and review authority

The brief's checksum file was read first, then the brief to obtain its frozen-file list. All nine checks matched before reviewing implementation or prior findings:

| File | MD5 |
|---|---|
| review-brief-33-r2.md | `2c0bd5b6d8db0bdca2363afa97b31548` |
| patch-33-frozen-r2.sql | `13afa7bc7b01dc738968bdcf71aa8ddf` |
| battery-33-frozen-r2.sql | `7574d3513c49ec9921f06064e5e91e5f` |
| enrollments-33-frozen-r2.sh | `4bc56c4801b531ea018d7d146a5f74cf` |
| mutations-33-frozen-r2.py | `c027543f5f94d39b8afea9766c4c7ec0` |
| fill-manifest-33-frozen-r2.py | `2a2c780eada68f2f9bc7bcaaaa4eae4d` |
| battery-19-for-33-frozen-r2.sql | `554aeeb569ab6daff4f78252d68966cc` |
| battery-25-for-33-frozen-r1.sql | `629297005e69f48f1e4844afe2101057` |
| battery-26-for-33-frozen-r1.sql | `d74235db2ed1bd3c84b1f02bf034e1fc` |

Read my r1 report and appended author results, the r1 brief, r2 plan, design and inventory, DECISION-LOG's enrollment decision, the relevant PATCH-LESSONS index/sections, and the GBM R-07/K-07, R-38 attachment 2 and CCK-15 ruling texts. The r2 plan governs its explicit changes to the older design. I treat protective completion and the closed post-go-live load window as the specified defaults, not unresolved permission requests. No independent legal interpretation is needed for this review.

Filesystem-only checks also found all five new guarded/helper function bodies' MD5s matching their frozen manifest entries. Python AST inspection counted 94 mutation tuples without importing or executing the runner. Probe files passed basic delimiter, final-ROLLBACK and no-role-DDL checks; these are not SQL syntax/runtime validation.

### N2 — predicted: protection gates and statement shapes

**Conflict events.** The id assignment is unconditional and the event table's only unique key in the frozen schema is its primary key. The original caller-chosen collision therefore no longer skips a successfully processed event. The fix preserves the BEFORE projection mechanism needed for successive moves in one statement. Probe 01 supplies actual existing event ids for activation, supervisor/evidence completion, own-activation-id completion and renewal. Expected results are retained events and matching projections, including the nested supersession event. The completion case must satisfy S4, or it would test the new authorization gate instead of the original event-loss defect.

**Dates and completion.** S5 now precedes the protective-type branch. Thus budget billing is deliberately subject to the same active-exit dating rule. The future expiry/notice and future missed-installment cases meet S5 before the later comparisons; with an admitted non-load expiry, `notice_sent_on < effective_date = today` also excludes a future notice. Completion explicitly takes S4a/S4b for protective types. Probes 03 and 08 distinguish future refusals, operator refusal, missing evidence, authorized completion, and the nonprotective yesterday/tomorrow/today boundary.

The broader dating rule refuses previously accepted backdated nonprotective ends. That is the explicit r2 plan, not an accidental compatibility regression. Future or backdated activation still uses the start-date equality rule and can protect early; this is also explicit in the brief. I found no requirement in the agreed scope for scheduled adverse moves on this immediate path.

**Loads.** M2 checks recording day against cutover, with equality admitted. M3 examines retained non-load events after taking the enrollment lock. A load renewal does not avoid that test on its predecessor: its nested superseded event carries `is_load`, so the predecessor also reaches M2/M3. A failure there should roll back the successor's provisional activation. Probe 09 covers null cutover, go-live day, closed window under owner/replica mode, live predecessor renewal, ordinary live-then-load in one VALUES statement, future load end, historical load end, future load activation and loaded-to-loaded renewal. The nested event is dated today as specified, independently of the activation's date.

The app still chooses `is_load` during an open window, for an enrollment without live history. That is the bounded import authority the plan chose. Neither replica mode nor owner status is a new exemption from the event guard. Probe 02 retains the original post-go-live attacks.

**Renewals.** The shortening predicate correctly distinguishes a calendar end from an event-type expected end. An event predecessor with a date is still open-ended for this comparison. A calendar successor with a finite earlier end, or replacing an event/no-end predecessor, takes S6d/S6e. An equal/later calendar end, an event successor, or a calendar successor without an end does not shorten the represented protection. Probe 08 enumerates nine combinations and the missing/supplied supervisor evidence cases. Inactive predecessors do not get newly superseded, and the ordinary final-state rules remain in place (probe 07). Replica mismatches and self-renewal reach the explicit checks (05, 04).

**Roles/shapes.** The guards contain no owner exemption and remain ALWAYS where the new properties depend on them. Probe 07 repeats direct status writes under every existing tally role, missing-recorder forgery, role-specific cancellation, normal renewal, final-state refusal, COPY and isolation cases. Its nonprotective multi-row/CTE cases isolate serialization from completion authorization; probe 08 separately tries protective multi-row/CTE completion and checks that refusal leaves no partial activation. COPY diagnostics print the error itself with verbose output and `\errverbose`; they do not use LAST_ERROR_SQLSTATE.

These are bounded source conclusions, not an exhaustive proof over arbitrary owner-created code or altered triggers. The existing no-TEMP/no-code app boundary remains necessary for the depth fence.

### N3 — predicted: concurrency and pending facts

The reported S1 ordering defect is corrected inside `enforce_enrollment_event`: enrollment FOR UPDATE, predecessor FOR UPDATE and identity/shortening checks, then successor UPDATE and its customer recomputation. The nested event relocks the predecessor already held. None of the earlier checks in that function writes the customer.

F2's reverse dependency checks cover terms, installments and holds naming the plan; OLD.installment_agreement_id covers a hold retaining its own link while retyping. The link's FOR SHARE conflicts with a retype's row update, as does the existing plan-row FOR SHARE. The READ COMMITTED pins prevent the stale higher-isolation snapshot route on both retype and link writes. Probes 04/08 isolate the dependency cases; 10 tries both paths under REPEATABLE READ and SERIALIZABLE. Expected isolation refusal is 25000.

ER2d's source now pauses a writer holding the predecessor before its cancel, while the renewal tries to proceed. This targets the missing intermediate ordering, unlike r1's post-statement pause. ER7/ER7b cover both link/retype directions. Their monitor and readback requirements support the intended evidence, but I did not execute these races. Probe 06 prints installed definitions and trigger modes for author inspection; it is explicitly a catalogue diagnostic, not a concurrency reproduction.

The lock rule is an order within the event operation, not a universal transaction-wide deadlock guarantee. In particular, the unchanged enrollment AFTER trigger also recomputes on an earlier enrollment INSERT/UPDATE; a caller can already hold a customer lock before later submitting an event. Probe 06 exposes that function and trigger definition. Multi-object transactions and share-to-update upgrades still need the stated whole-transaction 40P01/40001 retry discipline. I do not claim that every arbitrary transaction follows one global order, or that all deadlocks are removed.

### N4 — predicted: earlier patches, invariants and ports

The frozen patch does not replace -19's attestation function, -24/-25's retired-type fences or -26's recompute function. Inspection of the mirrored enrollment references found no older function that writes enrollment status and now encounters the new exit-date/completion/load refusals. The retirement triggers reject types rather than generate lifecycle transitions. The only mirrored occurrence of the replaced active-index name is its definition; no mirrored ON CONFLICT consumer was found.

The ports retain the relevant properties: -19 activates by event and still checks the certificate and its removal; its E1/E3 refusal now names CI-062. -25's pending insert reaches the retired-type fence. -26 records cancellation with supervisor/evidence dated today and retains both the flag assertions and replica-mode activation. “Replica load” in that test means its replication mode; its event does not set `is_load`, so M2's closed window does not accidentally reject it.

Probe 07 supplies behavioral checks for the certificate, retired types, composition/renewal, flag-history counts, authorization and final states. Probe 05 checks replica projections. Probe 06 calls all thirteen invariant functions listed in the patch, individually, printing each caught SQLSTATE/message. It also attempts column grants, missing NOT NULL, the expiry constraint and renewal FK removal, and both table and column grants on program_types, with rollback-to-savepoint separation. Expected invariant failures are 0LP01; baseline calls should pass. This supports, but does not replace, running the full earlier batteries.

The manifest filler and invariant agree on their added column set: all non-dropped user columns of the new tables, plus any column ACL on enrollments or program_types. The two older constraints and program_types table ACL are included. This closes the specified S3 gaps; it is not a promise to detect every imaginable schema alteration.

### N5 — executed source inspection: tests and mutation evidence

V5 now checks each requested privilege separately. F2a updates program_type and F2a2 reads it back. P4b2's label names its real comparison; P4b5 separately attempts a future breach. S4i2/S4s3 address future lapse/completion. Conflict checks read back the retained event, and S1e2 tests database-generated identity. The shorter-renewal fixture deliberately gives an event predecessor an expected date, making the expiry-type distinction observable.

The mutation runner still excludes the initial -33 invariant call for behavioral mutations, so a changed body hash is not a substitute for the named behavioral failure. The first-failure classifier rejects earlier infrastructure errors and BROKEN results. M34 and M34b target ER2d; that leg explicitly identifies 40P01 as the unwanted deadlock. M70 targets the retained-event check. M77a–f distinguish authorization, evidence, both open-ended cases and equality. I found no established mutation that is counted for an unrelated failure in this source review. **94/94 caught, 196 checks, 17 race legs, strict apply twice, port totals and CI passing remain author-reported, not reproduced.**

Coverage is improved, not exhaustive. The author-run probes supplement the battery with nested load/live-history combinations, a broader renewal expiry matrix, explicit link isolation at both higher levels, protective statement rollback and the original COPY shapes. The frozen filler and mutation scripts are maintenance entry points for their live paths; neither was run from the review directory.

### N6 — executed wording observation; predicted behavior in probe 09

Patch header lines 87–89 say a load is “never dated after today” without limiting that phrase to an exit from active. Lines 40–41 and the r2 brief explicitly allow future activations, and the implementation follows the latter. A small wording clarification to “a load **out of active** is never dated after today” would remove the ambiguity. This is a nonblocking note, not a request to change the agreed activation behavior.

### N7 — executed source assessment: residuals R1–R7

| Residual | Assessment / relevant probe |
|---|---|
| R1 UTC days | Accepted coordinate. The new bounds use the same transaction-time UTC day; no utility-timezone expansion requested. 03, 08, 09. |
| R2 untyped payloads | Still outside this patch. Typed plan/link meaning is now protected against the reported pending retypes. 04, 08, 10. |
| R3 notice reference/date | Accepted interim representation. The ordinary expiry's date comparisons now preclude the reported future notice. 03. |
| R4 dunning linkage | Explicit later integration; no new requirement to alter -26's pinned table. 06 checks carried invariants. |
| R5 medical consequences | Still jurisdiction/core rule work. A hold may name a plan in any status, but its represented type/link must remain valid. 04, 08. |
| R6 activation by a utility user | Chosen toward-protection policy; no objection to the intentional early activation behavior. 07, 09. |
| R7 platform type metadata | Existing trusted classification boundary. Added table/column ACL drift coverage is appropriate. 06. |

### Author-run probe index

Run each file independently as owner `tally` on a **fresh disposable clone with frozen r2 strictly applied**, with clone TEMP already revoked from PUBLIC, tally_app and tally_core. Helpers are owner-created SECURITY INVOKER functions; role sections use existing roles only. Each file ends in ROLLBACK, and caught SQL exceptions print SQLSTATE and message through RAISE NOTICE. COPY errors print their own verbose diagnostics. Setup errors stop the file; these diagnostic probes do not present their own output as a passing battery.

| Probe | Purpose |
|---|---|
| [01](codex-r2-probes/01-conflict-without-event.sql) | Reused actual event ids: activation, authorized completion, renewal. |
| [02](codex-r2-probes/02-load-bypass.sql) | Original post-go-live load bypasses and ordinary refusal control. |
| [03](codex-r2-probes/03-future-effective.sql) | Original future notice/lapse and installment breach. |
| [04](codex-r2-probes/04-pending-facts.sql) | Original pending dependency attacks and self-renewal. |
| [05](codex-r2-probes/05-replica-renewal.sql) | Replica cross-type renewal and customer rewrite. |
| [06](codex-r2-probes/06-invariants-and-lock-source.sql) | Carried invariants, catalogue drift, roles and lock-source diagnostic. |
| [07](codex-r2-probes/07-roles-shapes-and-carried.sql) | Existing roles, multi-row/CTE/COPY, older fences, renewal and isolation. |
| [08](codex-r2-probes/08-new-gates-and-renewal-pairs.sql) | Completion, nine expiry pairs, isolated plan dependencies and protective statement rollback. |
| [09](codex-r2-probes/09-load-boundaries-and-nesting.sql) | Load window boundaries, nested predecessor history and same-statement live/load. |
| [10](codex-r2-probes/10-retype-link-isolation.sql) | Retype and link at REPEATABLE READ and SERIALIZABLE. |

---

## Author's run of the probes (2026-12-17, UTC day 2026-12-18)

Each of the ten probes was run as `tally` on a fresh clone of `tally` (TEMP revoked from PUBLIC, tally_app, tally_core) with `patch-33-frozen-r2.sql` applied strictly; outputs are beside each probe (`codex-r2-probes/NN-*.out`). Every probe exited 0 and ended in ROLLBACK. **Every prediction held.**

- **01** ON CONFLICT with a retained event id: activation, supervisor completion, completion reusing its own activation id, and a renewal all admitted, and each kept its event (the renewal both: successor active, predecessor superseded).
- **02** post-go-live loads: both refused [M2]; the ordinary operator control refused [S4a].
- **03** a future lapse with a future notice, and a breach dated after an installment's future due date: both refused [S5a].
- **04** pending retypes: plan named by an active hold refused [F2]; hold keeping its link refused [F2]; the plan then activates as a payment_arrangement (unchanged); self-renewal refused [S6c].
- **05** replica mode: cross-type renewal refused [S6c]; customer rewrite refused [F1].
- **06** all thirteen invariant functions pass; column grant, dropped NOT NULL, extra trigger, table grant, renewal FK, expiry check, program_types table and column grants each refused 0LP01 with the expected list named.
- **07** direct status write refused [S2a] for tally and tally_app, 42501 for the other roles; the two COPY shapes refused [S2b], [S6b] (the four ERROR lines in the output are those two COPYs, printed with `\errverbose`); certificate, retired types, one-active exclusion (23P01), frozen facts, the supervisor gate for operator, platform admin, another utility's admin and an inactive user, final states, and RR/SERIALIZABLE (25000) as predicted; nonprotective multi-row and CTE shapes admitted.
- **08** completion: operator [S4a], no evidence [S4b], tomorrow [S5a], with evidence admitted; the expiry-pair matrix: pairs 2, 5, 6, 7 refused [S6d], pairs 3, 4, 8, 9, 10 admitted; shorter renewal [S6e] without evidence, admitted with it; terms-only and installment-only retypes [F2]; protective multi-row and CTE completions refused [S4a] with no partial activation; budget-billing end at −1 and +1 days refused [S5a], today admitted.
- **09** live history then a load [M3], also through a load renewal and in one VALUES statement (no partial activation); null cutover and go-live day admitted; a future load end [S5a]; a historical load end admitted without a supervisor; a loaded predecessor renewed by a load admitted, its nested event dated today; owner in replica mode after go-live [M2].
- **10** retype and link at REPEATABLE READ and SERIALIZABLE: 25000.

N6 (header wording: "never dated after today" should say a load *out of active*) is accepted for the next round's header.
