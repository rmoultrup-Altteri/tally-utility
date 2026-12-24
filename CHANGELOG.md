# Changelog

A permanent, cumulative ledger of work sessions on the TallyUtility (tally-utility) repo. Newest entries on top. Never overwrite existing entries.

This file keeps the newest 10 sessions. Older entries are in `changelog-archive/YYYY-MM.md` by the month of their date, unchanged; grep there for history. At wrap-up, add the new entry below this header. Several streams now write here (HANDOFF.md, the board): only the session that mirrors a patch moves the oldest entries into their month's archive file (newest on top there too), so 10 stay live after it.

---

## 2026-12-23 (money) — wave 7 started: v5.4.2-35 (what lateness costs) designed, built, reviewed three times; round 4 built

**What was done:**
- Source inventory and triage for the collections rules (`application/collections-rules-build-2026-12-23/source-inventory.md`); two patches planned, what lateness costs first. Claimed -35.
- Built `sql/v5.4.2-35-lateness.sql`, tests first: law and tariff rows for due dates, late fees and payment plans; the utility's calendar of business and staffed days; the 60-and-over due-date delay (Util. Code ch. 182) and the one reader of a bill's due date; an eligible late fee cites its law and tariff rows at commit; a payment plan cites the rules it was made under; -34's version-guard COMMENT reissued. 17 law documents under `law/`. In `ci.sh`'s `PENDING`; batteries -21, -26 and -33 and two race scripts ported.
- Rounds 1 and 2: Opus, Fable and Codex all "not yet". Round 3: Opus and Fable "ready", Codex "not yet". Codex's r2 and r3 probes run by the author. Plans `v5.4.2-35-r2-plan.md` to `-r4-plan.md`.
- Round 3's main fixes: a bill dated ahead is issued the day it goes out; what a history load cites is judged; a service whose fee was recorded late is set aside instead of refusing the whole bill's; a plan left pending from setup has its terms written again after go-live.
- Round 4 (built, not reviewed): the same issue day decides which bill is later than the one a senior named (all three r3 reviewers found the gap); a history load cites both plan rows or neither; the rule tables' columns pinned; checks for Fable's six gaps.
- The question on 16 TAC 7.45(4)(B) (does the 5% prompt-payment discount cap a late price) sent to Kyle by Slack at Ryan's word.

**Decisions (Ryan, DECISION-LOG 2026-12-23):** a cut-off needs at least one written notice saying how to dispute the bill; a bill's late fee follows the rule in force on its issue day; a fee entered after a bill went out does not reach it, setup excepted; bills sent between a stricter law and the utility's own fee take none. All three reviewers approved for round 4.

**Failed approaches:** dating a setup-pending plan's citation at activation (-33 has fixed its terms by then); breaks labelled with a later check than the first that sees them read as missed (5 on r3, relabelled and caught); the battery's correction helper dated the original's charge ahead, which -23 refuses; database names with capitals in the break runner.

**Found, not -35's:** voiding a bill can fail with "permission denied for table billing_runs" while that table is analyzed and nearly empty (`enforce_dry_run_no_ledger`, v5.4.0-05; reproduced with battery-21). For its own patch.

**Tests:** r3: battery-35 286, 15 race legs, 184 of 184 breaks caught, ci.sh 64 of 64. r4: battery-35 298, races, `terms-35.py`, batteries -26 and -33 pass; 195 of 195 breaks caught; ci.sh on r4: 62 of 64 steps passed; the -24 and -26 race scripts failed in it and pass alone (29 and 35 legs).

**Next:** a clean ci.sh run, freeze r4, start all three reviewers (approved), then ask Ryan about the mirror.

## 2026-12-22 (money) — v5.4.2-34 (notices) rounds 3 to 6 reviewed, r4 to r6 built; -34 mirrored

**What was done:**
- Froze r3 to r6 and ran Opus, Fable and Codex each round; ran Codex's probes every round (appended to `codex-rN.md`). r3: all three not yet. r4: all three ready. r5 (words and tests) and r6 (words only, a confirmation round at Ryan's request): all three ready. Codex r6 left one wording item on the version guard's COMMENT.
- r4's fixes: a notice template version's retirement can no longer move an end date later or before an in-effect start; a decision begun before a disconnection notice it could supersede or cover is retried (40001), including a location-wide decision over a meter notice (race CM20); the setting's load-window history may only record the past; a loaded notice no longer satisfies a live step's log flag; the backfill skips bills that already have a sending.
- A notice mailed inside an open decision's transaction: after checking the core's notes (Ryan's request), settled by AC-66 as residual R16; AC-66 gained a second reason, worded exactly in r6.
- Mirrored -34 on Ryan's approval ("approve the mirror of r6 as frozen"): a pure append of 2,597 lines (tu.sql 61,734, md5 `7e25cd99…`), `ci.sh --build` 58/58, dumps and catalog identity equal to the patched clone's, TEMP off for every app role. DEPLOY-VERIFICATION, parity (98 of 135: CI-094, CI-095, CI-070, CI-097, CI-093 to REP+PROT), DECISION-LOG, board note to rates and scenarios, GBM Section CF, roadmap (wave 5 done).

**Decisions:** Ryan 2026-12-22: mirror as frozen, the COMMENT fix carried to the next money patch; the confirmation round before mirroring. Settled by rule: R16 under AC-66.

**Failed approaches:** the label-uniqueness check first matched every pg_temp call, then missed `refuses_state`; a backfill test blocked first by the image write-once trigger, then by the validated pair CHECK (replaced by an equivalence account); a mutation reported missed because race CM7 hit a timing problem first (caught when rerun alone); the mirror append's junction and ending first had the wrong blank lines (fixed before the build).

**Tests:** battery-34 273, races 36, mutations 113/113, ci.sh 60/60 before and 58/58 on the build.

**Next:** wave 7 (new rule types), source inventory first; reissue the version guard's COMMENT in the next money patch.

## 2026-12-22 (money) — v5.4.2-34 round 1 reviewed; round 2 built and tested; two calls settled

**What was done:**
- Froze -34 r1 (`tests/v5.4.2-34/review/*-frozen-r1.*`, brief, port diffs) and ran Opus, Fable and Codex: all three not yet. Ran Codex's probes on a scratch clone; every prediction held.
- Merged the findings into `application/notices-build-2026-12-21/v5.4.2-34-r2-plan.md`: 6 blocking (consent read as of the transaction's start; an outcome on a void bill; an end date under REPEATABLE READ; the notice-left setting backdatable; a late notice log refused once its decision was superseded; a copy's outcomes on the bill), 8 should fix, tests.
- Two calls: Ryan (keep a customer on email while a bills consent remains; refuse a duplicate live consent); Kyle's coda ruling R-3/R-6 already answered the paperless-customer question (grandfathered in the load window, never given a grant, a reader lists them). Both in DECISION-LOG 2026-12-22.
- Built r2 in the patch: consent read live (`customer_consent_live_now`), election pinned to READ COMMITTED; the projection locks the bill first, leaves a void bill alone, ignores copies, never goes backwards; outcomes ordered by when they happened; retirement closes the version's dates, a retired version still answers for its days and still blocks an overlap; no sending before its wording's approval or its bill's issue; bill messages approved only by the session's supervisor; a disconnection notice share-locks its bill and is refused on a void bill; one communication per step, visit and lapse; the step is dated the communication's day; the final read is a final or turn-off read of the visit's day; -26's `enforce_dunning_event` carried with the late-log as-of time; the notice-left setting not backdated after go-live (a trigger on `tenant_configuration_history`).
- Tests: battery-34 209; races CM10-CM16 added (29 checks; CM10-CM15 each fail against r1); `tests/v5.4.2-34/mutations-34.py` (65 mutations; every one caught at its named check). Ports updated: battery-26 (turn-off reads on the visit's day), race -26, battery-33 (the wording's approval backdated). `ci.sh` all pass (60 steps).

**Decisions:** Ryan 2026-12-22 (consent, above); Kyle's coda R-3/R-6 applied by rule. Built differently from the plan: no changed_by rule on the setting's rows (they are written by the tenants trigger, no session user); grandfathered elections need no session user (the load window marks a load).

**Failed approaches:** the battery's invariant check ran early and masked 47 mutations (moved last); a late-log check inside one transaction cannot see a superseding decision as later (made a sequential race); in zsh an unquoted `$ids` is one word.

**Next:** one clean full mutation run, then freeze r2 and run round 2 with all three reviewers.

---

## 2026-12-21 (money) — notices started: inventory, two of Ryan's calls, design, v5.4.2-34 drafted and tested

**What was done:**
- Claimed -34 (notices, wave 5). Source inventory and triage (`application/notices-build-2026-12-21/source-inventory.md`): 14 notice invariants and Kyle's rulings (GBM), 16 TAC §7.45 (binds no city system), the cast tariffs (Sealy 7 days and a hearing; Stinnett and Brenham silent; Brenham counts a disconnect notice against a deposit refund), the scenarios, ACs and Ryan's rulings, and the live schema.
- Ryan's calls (DECISION-LOG 2026-12-21): one record of everything sent, bills included (option 2 of 3); the notice left at an executed disconnect is a utility setting, required by default (option 2 of 3).
- Design (`v5.4.2-34-design.md`) and patch `sql/v5.4.2-34-communications.sql` (draft, not frozen): versioned notice wording approved by a supervisor and frozen; `communications` (add-only, no entry = not sent) and `communication_events`; a bill is sent, and its sent_at and delivery columns written, only from its record; a disconnection notice is the act checked against its decision, and the dunning step cites it; an executed disconnect cites its final read and (by the setting) the door hanger; a lapse cites its lapse notice; format needs, electronic-delivery consent, the delivery default now `mail` (Kyle R-3/R-6), preferred language dated. -26's and -33's invariants carried forward, lists refilled (`tests/v5.4.2-34/fill-manifest.py`).
- Battery `tests/v5.4.2-34/battery-34.sql`: 155 checks, written first, all pass on a clone. Battery -13's fixture bill ported to `pending`.

**Failed approaches:** non-hex fixture ids; a pg_temp helper created as tally_app; a requirement trigger ordered before -33's guard preempted its refusals (split into a fill before and a requirement after); -34 put in `ci.sh` PENDING broke battery-26 (executed visits), race -26 and battery-33 (lapses): reverted, ports are next.

**Test results:** battery-34 155/155 on a clone (strict apply). `ci.sh` with -34 pending: every battery but -26 and -33 green, race -26 CR11/CR15 broken by N2 (expected ports); not left pending.

**Next:** port battery-26, race -26 and battery-33; put -34 in PENDING; races for -34; freeze and review (Opus, Fable, Codex).

## 2026-12-17 to 12-20 (money) — v5.4.2-33 (program enrollments) rounds 2 to 6 built and reviewed; three of Ryan's rules; -33 mirrored

**What was done:**
- Built, froze and reviewed rounds 2 to 6 of -33 (plans `application/enrollments-build-2026-12-16/v5.4.2-33-r2-plan.md` to `-r6-plan.md`). Round 3: Opus and Fable ready, Codex not yet (a writable CTE could move a passed go-live and still load; a typed history row could close or break loading; both confirmed by its probes). Round 4 added `tenant_load_window_closures` and a trigger on `tenants` that closes loading once a passed go-live is moved or cleared; rounds 4, 5 and 6: all three ready.
- **Ryan's rules:** a breach for new arrears or late payments cites evidence, and any user may record one (2026-12-17); a missed installment counts only if it fell due on or after the day the plan was recorded active (2026-12-19); the core and the app wait for the customer's local due day to end before breaching, while the schema stays on UTC days (2026-12-19, AC-69, corrected after Fable r6 to use the premise's time zone).
- **Mirrored 2026-12-20** (Ryan: "approve the mirror"), with one header comment corrected after the verdicts (proven comment-only by diff; DECISION-LOG). tu.sql 58,223 → 59,137 lines; `ci.sh --build` 56/56; schema dumps and catalog identity equal the pre-mirror clone; TEMP off for every app role; PENDING empty. DEPLOY-VERIFICATION section; parity: CI-065, CI-082, CI-083 PARTIAL → REP+PROT, CI-060 and CI-081 stay PARTIAL (**93 of 135**). GBM Section CE. Board: queue empty, notes updated.
- Final tests: battery 245, races 20, mutations 129/129; ported batteries -19 (172), -25 (351), -26 (424).
- Roadmap: wave 4 done; datasets `phases` v27, `parts` v11, `parity` v7.

**Decisions:** Ryan's three rules and the mirror approval (DECISION-LOG 2026-12-17, 12-19, 12-20). Settled by rule: every other review finding (plans r2–r6).

**Failed approaches:** fixture ids must be hex; a sed rename hit the original fixtures (rename by line range); a fixture user collided with the platform admin; aged history let a mutation slip through (that tenant is no longer aged); race ER1 and mutation M14 failed once on timing and passed rerun alone; a background `ci.sh` redirect failed once with "no such file" and worked on retry.

**Next:** notices (wave 5) for the money stream; inventory sources first.

---

## 2026-12-16 to 12-17 (money) — program enrollments: inventory, design, tests, v5.4.2-33 built and reviewed round 1 (all three not yet)

**What was done:**
- Source inventory for enrollments (`application/enrollments-build-2026-12-16/source-inventory.md`): in scope CI-060, -065, -081, -082, -083 and R-38's supervisor rule; out of scope CI-043, -054, -105 (wave 7), CI-084 (no source), CI-085 (death is a customer status, R-08). **Ryan:** an end date alone does not end a protection (DECISION-LOG 2026-12-16); patch -33 claimed.
- Design, then tests first (battery-33, races ER1–ER5), then the patch: status moved only by an add-only events table; allowed moves; a supervisor and evidence to end a protection early or on a document; a lapse after the end date with a notice; never retroactive; renewal as one act over a deferrable one-active constraint; facts frozen once active; typed payment plans and breach causes; a medical hold naming its plan; loads bounded by go-live; `enrollments_past_end`; `assert_enrollment_guard_invariants`.
- Ported battery-19 (section E), -25 (T1) and -26 (E4c–E4e, R10) to the event path; -33 in `ci.sh` PENDING with its battery, races and invariant; board note to rates and scenarios.
- Verified: strict apply twice; battery 155/155; races ER1–ER6; `ci.sh` 58/58; `mutations-33.py` 68/68 (four checks added for mutations that had none).
- Review round 1 (Opus, Fable, Codex): all **not yet**. Five ways to end a protection without its gates: `ON CONFLICT DO NOTHING` drops the event after its trigger moved the status; a lift dated in the future takes effect now; `completed` is ungated; an `is_load` after go-live skips the supervisor; replica-mode loads skip -19's ORIGIN-only checks. Also: retyping a pending plan or hold after links, self-renewal, a renewal shortening a protection, the renewal's lock order, invariant gaps (column grants). Codex's 7 probes run by the author: all as predicted. Plan r2 (`v5.4.2-33-r2-plan.md`), every item settled by rule.
- PATCH-LESSONS: `before-trigger-effects-survive-on-conflict`, `effective-date-of-an-immediate-move`. Roadmap: wave 3 done, wave 4 in progress (datasets `phases` v26, `parts` v10).

**Decisions:** Ryan's (above). Settled by rule: activation on the start date; lapse after the end date; the r2 items (R-38 att. 2, CCK-15, R-07). Reported to Ryan as defaults: completing a protective enrollment needs a supervisor; no history loads after go-live.

**Failed approaches:** the battery's helpers first lacked EXECUTE for `tally_app`, and the activation helper read the start date before the row existed (both harness bugs, fixed before judging the patch).

**Next:** build -33 r2 from the plan; re-run everything; freeze r2; review round 2.

---

## 2026-12-17 (scenarios) — Kyle's batches 3 to 8 announced but not pushed; batch 3's original draft recovered

**What was done:**
- Pulled all four repos. Kyle (Slack, 2026-12-17) says he ruled on batches 3 – 8 (K-14, K-16, K-18 – K-21) in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`: every figure checked, edits listed per ruling (SCN-0155 to refund-only sharing; new figures for SCN-0084, 0130, 0141); K-17 still open. **The file is not on GitHub**: not in any clone, branch or PR of GBM or tally-utility, nor in the home folder. Ryan asks Kyle to push it.
- Kyle asked where four Nov 22 questions went. The original nine-question batch 3 draft was recovered from the 2026-11-22 transcript and appended to `application/kyle-brief-2026-11-22-scenario-batch-3.md` (`29a1011`) with what happened to each: draft 3, 4 (Ryan's rulings of 11-22), 8, 9 (settled by rule in the 11-25 triage) were dropped as already decided. Reply drafted for Ryan.
**Decisions made:** none new.
**Failed approaches:** none; the first search missed nothing, the file is simply unpushed.
**Next steps:** fold in Kyle's file once pushed; R-34's first setting with Ryan; send batch 10; bills state machine.

## 2026-12-15 to 12-16 (money) — v5.4.2-26 rounds 8 and 9 built and reviewed; -26 mirrored (Ryan, with K-22 open)

**What was done:**
- **-26 r8 built** (`a9d445f`, on Ryan's "build r8"): battery section Y (a correction naming an ordinary charge outside a late fee's tree is admitted; Fable r7 S1), mutation M227 caught at Y1b; R10's wording (Opus r7 S1). Frozen (`e16d625`) and reviewed on the diff: **all three ready**; Codex S1 (R10's wording, three parts), notes from Opus and Fable. Codex's 3 probes author-run, every outcome as predicted.
- **-26 r9 built** (`c68a34d`, words only: a root that cannot be found; a stuck fee's refusals exactly; a write-off on a void charge; the COMMENT's "For a posting or a restoration"). Frozen (`faeda1c`), **confirmed by Opus and Codex** (precedent: -30 r6). No function body changed after r7.
- **-26 mirrored** (`2ef841c`, Ryan: "mirror it"): tu.sql 56,306 → 58,223 (pure append, body byte-identical); `ci.sh` 56/56 before, `ci.sh --build` 53/53; schema dumps and catalog identity of the build equal to `tally` + frozen r9; TEMP off for every app role; PENDING now empty. AC-61 to AC-68 and AC-10's update; parity update (CI-071, CI-075 PARTIAL → REP+PROT; CI-067, -069, -070 stay PARTIAL; **90 of 135**); DEPLOY-VERIFICATION -26; board (queue empty; note to rates and scenarios, including the nine shared helpers -26's invariant pins, one of them rates' `enforce_meter_deployment_history`); GBM Section CD.
- Results on r9: battery-26 424, races 35, self-test 28, migration P0–P7b, mutations 222/222, battery-21 143, battery-22 170.
**Decisions made:** **Ryan 2026-12-16: mirror -26 now, with K-22 still open** (R9's default by rule; if Kyle says "charged again", a small follow-up patch; DECISION-LOG). Settled by rule: the r9 words-only round with Opus and Codex confirming; the parity grades; AC-61 to AC-68.
**Failed approaches:** none in the patch. Process: `ci.sh` under host load averages of 9–12 failed three times, only on race lock-wait timing checks (a different check each time, right outcomes); rerunning the failed suites alone, then a run at load 4, passed. Two scripting slips cost reruns: zsh does not split a `$X` command string, and a race script run inside a bash heredoc swallows the heredoc's remaining lines (give it `< /dev/null`). `git pull --rebase --autostash` during a mutation run briefly swapped the patch file back (identical code; avoid).
**Next steps:** enrollments (goal item 3). K-22 with Kyle (a follow-up patch if "charged again"). Roadmap: P1's -26 line done.

## 2026-12-01 (money) — v5.4.2-26 rounds 6 and 7 built and reviewed; round 7 all three ready; Ryan's written rule for out-of-order ledger rows

**What was done:**
- **-26 round 6 built** (2026-11-29, `d465b3b`): what of a late fee is written off is counted by where each row sits in its tree, not by its label and sign (minus what is left of each negative write-off not beneath another); a row beneath a negative write-off adds nothing (new up-walk helper); a row in a late-fee tree naming a charge names the tree's own [A15]; NaN refused; K-22's alternative written up as three terms (R9). Frozen and reviewed: **Opus ready, Fable ready, Codex not yet** (no blocking item). Codex's 14 probes author-run on fresh clones, every outcome as predicted.
- **-26 round 7 built** (`77fa5aa`): a negative row in a late-fee tree names the tree's own charge too; both figures read in one statement (one snapshot); battery X section and mutations M221, M223–M226 for the walks' sign and depth; W3g relabelled, W4g; R7/R9 lines. Frozen (`a10dbc5`) and reviewed: **all three ready** (the first time), each with one small should-fix (a test for the negative branch's late-fee-tree condition; R10's wording). Codex's 5 probes author-run, as predicted. r8 planned (`application/wave3-build-2026-10-18/v5.4.2-26-r8-plan.md`).
- Results on r7: battery-26 420, races 35 (CR1–CR19), self-test 28, migration P0–P7b, mutations 221/221, battery-21 143, battery-22 170, `ci.sh` 56/56.
- Reviewers' probes are now copied into the review folder (`*-r6-probes/`, `*-r7-probes/`); round 7 gave each reviewer its own scratch folder after one overwrote another's log in round 6.

**Decisions made:** **Ryan 2026-12-01 ("go with the written rule"):** a ledger row listed before the entry it corrects, in one statement, is left to -23's caps; the core and the history loader save an entry before its corrections, oldest first (residual R10; DECISION-LOG; roadmap R-35). Settled by rule: battery-22's loop and forward-reference checks unchanged; M214/M225 named at the check that catches them first.

**Failed approaches:** refusing every ledger row whose named entry is not yet written (Opus r6 S1's suggested fix): it also refuses shapes -22 admits for every ledger (battery-22 R9c, a recovery listed before its write-off) and fails R8 and R9 on the message. Making battery-22's loop test both-negative to dodge it only moved the failure to R9.

**Next steps:** on Ryan's go-ahead, build r8 (one battery check and mutation; R10's wording), freeze, a short diff-only review by all three; then the mirror on Ryan's approval. K-22 still with Kyle.

---

## 2026-12-01 (scenarios) — the account's-life family, SCN-0181 – 0192: the first state-machine family; Kyle batch 10 drafted

**What was done:**
- **Status inventories** of every record with a status (two background readers over `sql/tu.sql`; `scenarios/review/2026-12-01-account-lifecycle/sm-inventory-*.md`). Three ways to proceed put to Ryan; he chose the account's life first (DECISION-LOG 2026-12-01; roadmap R-33).
- **`scenarios/account-lifecycle.md`, 12 scenarios**, written ahead of the schema for who holds a premise (Kyle R-10) and a death (R-08): a sale and move-out ($98.09 final bill, $51.91 refund); a final bill with the gas-off fee ($115.75) and a $25 charge found after the close; a Pecan Flat final balance to collections ($42.65, $4.27 a month); a Gulf Plains transfer (deposit stays, §7.45(5)(F)(i)); a landlord between tenants ($20 minimum shared $3.33 / $12.00 / $4.67); a departure without notice; a death (hold, review after a month, the spouse's new account, $3.02 interest netted, $36.74 left); a returning customer; a fire and a demolished premise ($30.65); a summer shut-off (refunds by the rules' words, $3.37 interest); a new customer after a holder who left owing (§7.45(3)(C)(i), (vi), (4)(E)(i)); one premise of two given up ($42.76, $257.24 of a $300 top-up returned).
- **A proposed account status table** (common section): meanings and allowed moves; inactive unused; closed → final billed when a closed account owes or is owed again (refused today); a death a dated fact with a releasable hold.
- **Review round 13** (Opus, Fable, Codex: not yet; every figure right), **round 14** (Opus nearly ready; Fable, Codex not yet) and a **Codex check** (ready, no blocking), all applied.
- Other files: SCN-0073 (e) corrected (a draft cannot be voided: hold, then void); SCN-0009 pointer; SCN-0155's close sentence; cast additions. **Kyle batch 10** (`application/kyle-brief-2026-12-01-scenario-batch-10.md`, K-24, 12 questions), drafted, not sent. Board: an Unassigned item and a note to money and rates (six points). Roadmap R-33, R-34, K-24.

**Decisions made:** Ryan chose the account's life first (why not every record one move at a time: mechanical, mostly admin records; why not the guarded records only: earlier families already cover most). Settled by rule (DECISION-LOG 2026-12-01, later): the status table, the final bill's wait, the day rule, search before a second account, a rebuilt house a new premise. Four utility settings marked for Ryan (R-34); the first (when a final balance goes to collections) asked at session end, unanswered.

**Failed approaches:** reaching SCN-0009's given $41.37 at Bluebonnet's prices (no fitting usage and figure: wrote a new customer's bill instead); deposits dated over twelve bills back (the law would have refunded them); citing the dropped refund-due view (-15 removed it); "no forwarding address can be recorded" (the billing address exists); settling utility-setting defaults by rule (Ryan's); the evasion exception applied to disconnection; `json.dump(indent=…)` reformatting `decisions.json`.

**Next steps:** Ryan's four settings, one per message; send batch 10; then the bills state machine, meters and readings, service orders; the SCN-0088 / SCN-0009 BB-01 conflict.

---

## 2026-11-28 (scenarios) — the disputes family, SCN-0169 – 0180; three rulings by Ryan; Kyle batch 9 sent

**What was done:**
- **`scenarios/disputes.md`, 12 scenarios against -25 as mirrored** (Ryan: "start the disputes family"): Gulf Plains under 16 TAC §7.45 (the average-usage cap, a Commission complaint, a new customer, a reading and its bill disputed, a utility policy refused as looser than the law); Pecan Flat under the platform default (the undisputed part paid, the due date and the day after, the 60 days running out, a city adopting its own rule); Bluebonnet under Brenham's rule; Fremont with no rows; and a payment on a disputed bill (SCN-0180). Cast: Gulf Plains' two years of migrated usage history; customers GP-14 – 17, PF-11 – 14, BB-29, PL-04.
- **Review round 11** (Opus, Fable, Codex) on SCN-0169 – 0179, applied; **round 12** on SCN-0180, applied: the protection rests on lines (-25 has the disputed amount's optional lines and a per-line reading spread in proportion), so a payment pays each line's unprotected part first and the per-line reading stays true; Kyle's tier test is the disconnection alone; SCN-0174 (d) and SCN-0176 (a) aligned.
- **Three rulings by Ryan** (DECISION-LOG): (1) when a disputed amount falls due after a dispute ends against the customer is a utility setting, default the next regular bill's due date (SCN-0174); (2) the rule in force on the day a dispute is received governs it, and the app warns a city entering a stricter rule (SCN-0177 (d)); (3) the due-date question (SCN-0175) sent to Kyle, the due date counting as in time meanwhile.
- **Kyle batch 9** (`application/kyle-brief-2026-11-28-scenario-batch-9.md`, K-23; first labelled K-22, which the money stream holds) drafted and sent by Ryan: 9 questions, a disclosure, a figures check.
- Board notes to money (eleven points from the disputes scenarios); roadmap R-31, R-32, K-23; dashboard datasets decisions and phases.

**Decisions made:** see the three rulings above; settled by rule: a protected amount is paid last (Kyle 11-05 answer 16), within a bill each line's unprotected part first.

**Failed approaches:** writing "a dispute records an amount, not lines" without grepping -25 (it has optional disputed-amount lines and a per-line reader); wording Kyle's tier test as "a penalty or a cut-off" (his is the cut-off alone); taking the next K-number from this stream's handoff without checking the roadmap (K-22 was the money stream's).

**Next steps:** fold in Kyle's batches 3 – 9 when answered; the reviewers' remaining dispute gaps (a revised disputed amount, a second dispute after the first is decided, overlapping disputes, a decision on day 60, a back-dated city rule, a regulator referral, Bluebonnet's payment figures); then weather normalization and state machines.
