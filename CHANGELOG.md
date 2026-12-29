# Changelog

A permanent, cumulative ledger of work sessions on the TallyUtility (tally-utility) repo. Newest entries on top. Never overwrite existing entries.

This file keeps the newest 10 sessions. Older entries are in `changelog-archive/YYYY-MM.md` by the month of their date, unchanged; grep there for history. At wrap-up, add the new entry below this header. Several streams now write here (HANDOFF.md, the board): only the session that mirrors a patch moves the oldest entries into their month's archive file (newest on top there too), so 10 stay live after it.

---

## 2026-12-29 (money) — v5.4.2-36 rounds 3 to 7 built, reviewed and ready to mirror: the date on a bill that was never sent never counts, for extra time or for a late fee

**What was done:**
- Ryan answered the question left by round 2's reviews ("go with never counts"). `due_date_delay_bill_day()` now takes the first bill that went out among an original and every bill that replaces it, on both sides of a request. That removes three leniencies resting on a date nobody received, and gives the second of two copies that both name the never-sent original the extra time the first has.
- `chains-36.sql` rewritten: random families (trees of 1 to 7 bills, a second family for the bill named, families not sent at all, bills of one instant) must read exactly as -35 reads the same bills without the never-sent ones, day and due date. Added to `ci.sh`.
- The header now lists what a customer gains and loses against -35.

- Found while building r3: a late fee on a copy of a never-sent bill was refused, or took the fee of the wrong date (-35's guards read the original nobody received). Ryan: "fix the late-fee fault now, then start the reviews". r4 moves the search for the first bill sent into one function, `invoice_lineage_first_issued()`, read by the delay, both late-fee guards and the application (AC-70). r3 was never reviewed.

**Failed approaches:** the trial fix had no order for two copies sent at the same instant, so its answer could have depended on the query plan; now the nearest to the original, then the one dated first.

**Tests:** written first: on r2, C11 to C15, C18 and C19 fail. r3: `ci.sh` 77 of 77 in one run. r4: on r3, D2 to D6 and D9 fail; battery-36 48, battery-35 317, breaks 37 of 37, random families 78,038 bills equal, `ci.sh` 75 of 77: "races v5.4.2-22" (CR14) and "races v5.4.2-26" (CR5) each missed a lock wait ("never seen waiting on a lock"); rerun alone, both pass with and without the patch (30 of 30, 35 of 35).

- r4 reviewed by all three, all "not yet"; r5 answers them. The search for the first bill sent refuses past 64 levels (Codex; Ryan: "fix the 64-level problem once all three reviews are in"), never picks a credit memo (Opus), and counts a bill loaded as issued with no sending date as sent before its reprints (Opus, Fable). The due-date reader no longer reads every bill for the application's role (Fable): 20 reads at 18,000 bills take 27 ms, 5.9 s on r4, 1.5 s on -35.
- r5 tests: C25, C27, C29, D8, D10 to D13 fail on r4; battery-36 60, breaks 48 of 48 (one escaped first: D16 added), random families 74,841 bills equal, now with credit memos and loaded bills; `ci.sh` all pass in one run (82 of 82).

- r5 reviewed: Opus ready, Codex and Fable not yet. The brief's two checksums were swapped, so Opus and Codex first stopped; corrected, the files were right. r6: the family is read to its end instead of being refused past 64 levels (the refusal let one utility's 65 unsent copies block a state's law row); a credit memo that names no bill is no bill; a request naming a memo keeps its day when a bill of its family goes out later; a late-fee decision no longer reads every bill for the application's role (3.1 s to 7 ms).
- r6 tests: C29, C30, C31, D17 and D18 fail on r5; battery-36 64, breaks 55 of 55, random families 45,183 bills equal, now with cancelled and held bills; `ci.sh` all pass in one run (82 of 82).

- r6 reviewed: all three ready. r7: words and three more checks (C32 to C34), no function changed; battery-36 67, breaks 58 of 58, `ci.sh` all pass in one run (82 of 82).

**Next:** the mirror, on Ryan's approval.

## 2026-12-24 (money) — v5.4.2-36 (cancelling a bill under any query plan) built and reviewed once; round 2 built and frozen

**What was done:**
- Claimed -36 (Ryan: "fix the bill-cancelling bug first, and start the patch"). `void_invoice()` runs as `tally_void`, which may not read `billing_runs`; two dry-run guards named that table in one condition with the label, so PostgreSQL refused the void whenever it chose a generic plan. Forcing that plan found the second guard (`enforce_dry_run_no_read_locks`), which the original report did not name. Both now read it in a nested statement; no grant changed.
- The gap carried from -35: a copy of a never-sent bill counts no later than the day the copy went out, so it keeps a senior's extra time.
- `ci.sh` gains 10 steps that run batteries with generic plans forced (75 steps); lesson `permission-depends-on-the-plan`.
- Frozen as r1 and reviewed (Ryan approved all three). Fable "ready"; Opus and Codex "not yet". All three found no other path where a void can be refused. Codex's probes run by the author (two needed EXECUTE grants, kept as separate `a` files).
- Findings on the second part, all reproduced by the author: a second copy still loses the extra time; so does a later bill when the request names such a copy; and one kind of copy loses extra time it had under -35. One trial change fixes the first two (`tests/v5.4.2-36/r2-trial/`).

- Round 2: the first bill of a chain that went out stands for an original that never did, for the bill asked about and the bill named. The trial fix from the reviews still missed a second copy whose first was dated before the bill named; this does not. `chains-36.sql` compares random chains with the same chain without its never-sent bills: never worse, and unchanged where the original went out.

**Decision (Ryan, DECISION-LOG 2026-12-24):** a standing request does not reach a copy the customer already had before the bill named went out ("go with no").

**Failed approaches:** measuring the never-sent original against the asked-about bill's own sending day (one link short); applying the rule to one side of the comparison only.

**Tests:** r2: battery-36 23, breaks 17 of 17, battery-35 317, `ci.sh` 76 of 76 in one run. r1: `ci.sh` 74 of 75; "races v5.4.2-34" failed under load, then passed 36 of 36 twice alone. Nine plain batteries fail under generic plans without the patch, none with it.

**Next:** r2's reviews, then the mirror on Ryan's approval; after it, the second collections patch (when service may be cut off).

## 2026-12-23 to 12-24 (money) — v5.4.2-35 (what lateness costs) rounds 4 to 6 reviewed, r5 and r6 built; -35 mirrored

**What was done:**
- r4: 195 of 195 breaks caught, a clean `ci.sh` (64 of 64), frozen; Opus, Fable and Codex all ready. Opus and Fable both found that a bill sent after a senior's standing request, but dated before the bill it names, had no delay.
- r5 (Ryan: "fix it first"): a bill first sent after the customer asked is a later bill, whatever date it bears, from the day it went out; the refusals of a payment plan say more; the race script waits until the first session holds its locks. The author added that a bill not yet sent reads as if sent now, so the paper matches. Opus and Fable ready; Codex not yet: that addition missed a bill dated ahead.
- r6: an unsent bill is read as sent now in every comparison; a copy of a never-sent bill counts from its own day. All three ready. Codex's probes of every round run by the author.
- Mirrored -35 on Ryan's approval: a pure append of 3,650 lines (tu.sql 65,384, md5 `d54644b1…`), `ci.sh --build` 62 of 62, dumps and catalog identity equal to the patched clone's, TEMP off for every app role. DEPLOY-VERIFICATION, parity (100 of 135: CI-054 and CI-060 to REP+PROT), DECISION-LOG, board, GBM Section CG, roadmap.

**Decisions (Ryan, DECISION-LOG 2026-12-24):** a senior's standing request covers every bill first sent after they asked; -35 mirrored as frozen, with one rare gap (a copy of a cancelled bill dated ahead) carried to the next money patch.

**Failed approaches:** breaks that disabled one half of a paired test (the original's and the correction's) were hidden by the other half: break both, or use a correction. Two older checks (S3b, S4g) passed for another reason once "sent after they asked" existed, because the battery sends every bill today: give an old bill its own sending day with `issued()`. Fixing an unsent bill in the new comparisons only, not in the old ones (r5).

**Tests:** battery-35 317, 15 race legs, 215 of 215 breaks, `terms-35.py` 0 failures; ci.sh 64 of 64 before and 62 of 62 on the build.

**Next:** the second collections patch (when service may be cut off), carrying the items DECISION-LOG 2026-12-24 lists; the small `billing_runs` patch, if Ryan agrees.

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
