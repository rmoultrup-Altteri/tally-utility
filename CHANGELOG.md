# Changelog

A permanent, cumulative ledger of work sessions on the TallyUtility (tally-utility) repo. Newest entries on top. Never overwrite existing entries.

This file keeps the newest 10 sessions. Older entries are in `changelog-archive/YYYY-MM.md` by the month of their date, unchanged; grep there for history. At wrap-up, add the new entry below this header. Several streams now write here (HANDOFF.md, the board): only the session that mirrors a patch moves the oldest entries into their month's archive file (newest on top there too), so 10 stay live after it.

---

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

---

## 2026-11-28 to 11-29 (money) — v5.4.2-26 (collections decisions): rounds 3 to 5 reviewed, r4 and r5 built, r6 planned

**What was done:**
- **Round 3** (r3 frozen 80a444f): all three "not yet" (one late fee billed or posted twice by two sessions outside READ COMMITTED; a partial reversal let the full fee post again). Codex's 7 probes run by the author, all as predicted.
- **r4 built** (49f57f6): the fee's guards pin READ COMMITTED under the charge's lock, the charge read FOR SHARE; what of a charge stands on the ledger (postings plus reversal trees) never exceeds its amount; one route per charge (settled by rule); a closed bill reopens only on a step whose decision names it; a decision begun before an unseen execution retries 40001; `later_blocks` on visits; the invariant pins nine shared helpers and refuses added triggers. **Round 4:** all three "not yet" (a restoration skipped the one-route and standing checks; a gated charge under another line or ledger type escaped). Codex's 9 probes run, all as predicted.
- **K-22 to Kyle** (Ryan 2026-11-28: "We have to ask Kyle"): may a written-off late fee be charged again? Drafted (`application/kyle-brief-2026-11-28-written-off-late-fee.md`); Ryan sent it by Slack. Default by rule meanwhile: no, only by recovery.
- **r5 built** (85175cc, frozen ba5bd61): a restoration held to a fresh posting's conditions; the written-off fee keeps its route; the charge, not the label, says what a row is; a late fee above zero; an index on lines by charge; the retry's microsecond tie; race verdicts prove every outcome by readback and self-test on literal psql outputs. Battery 354, races 34, mutations 207/207, ci 56/56. **Round 5:** all three "not yet": the written-off count read labels and signs (a recovery taken back, or a write-off of a credit, gave $10 or $7 from $5); a row under one charge naming another; NaN; the K-22 alternative is three terms, not two. Codex's 12 probes run, all as predicted (probe 02 stopped at a setup the ledger's CHECK refused; its last cases did not run).
- **r6 planned** (`application/wave3-build-2026-10-18/v5.4.2-26-r6-plan.md`): count a write-off by position.
- PATCH-LESSONS: `once-on-each-route-is-twice` (new in r4, extended in r5). Roadmap: K-22 added, -26's status refreshed.

**Tried and dropped:** counting a write-off by its rows' labels (r5); checking the other route only on fresh writes (r4); a mutation of the restoration's isolation pin (-23 duplicates it). Reported to Ryan as 30 race self-test cases; there are 28 (corrected in the r5 plan).

**Next:** on Ryan's go-ahead, build r6; freeze and review with all three. Watch for Kyle's K-22 answer.

---

## 2026-11-27, later (money) — v5.4.2-26 (collections decisions): rounds 1 and 2 reviewed, r3 built

**What was done:**
- **Kyle:** the credit-line question (K-17) was never sent; recovered word for word from the 11-22 transcript into `application/kyle-brief-2026-11-22-credit-line.md`; Ryan sent it. The two leftover postgres-mcp containers stopped.
- **-26 round 1** (first review ever; drafted 2026-10-19): re-tested on the base with -25 (ci 56/56, mutations 127/127), frozen, reviewed by Opus, Fable and Codex: all "not yet" (five blocking: another customer's execute decision; a location-wide block ignored at a meter; a cancel after execution at REPEATABLE READ; multi-row stage chaining; actor links not tied to the utility). Codex's 6 probes run by the author, all as predicted.
- **r2 built** (plan `application/wave3-build-2026-10-18/v5.4.2-26-r2-plan.md`): the 15 findings; `assert_collections_guard_invariants` with `fill-manifest.py`; battery-21's late-fee line bills a gated charge. Battery 249, races 13, mutations 152/152. **Round 2:** all three "not yet" (a late-synced execution could never be recorded; premises passed to another customer; one charge billed any number of times). Codex's 5 probes run, all as predicted.
- **r3 built** (plan `-r3-plan.md`, pushed 54f7bd8, not frozen): an execution judged as of its arrival; premises and the order's decisions checked at execution; a removed meter's block binds nothing; late fees billed and posted once at the charge's amount; closed bills reopen only on a gated step; no step on a void bill; an order's recorded time the database's; race verdicts name their damage, the mutation classifier self-tested; the invariant pins policies, NOT NULL, column grants, volatility and dunning_events. battery-22's ledger late fee posts a gated charge. Battery 288, races 19, migration P0–P7b, mutations 177/177, ci 56/56.
- Settled by rule (Ryan may overrule): escalation steps move a bill's stage only forward; from a payment plan any step moves it, a resolved or written-off bill only on a gated step.
- Two PATCH-LESSONS: `optional-key-splits-a-subject`, `every-guard-reading-other-rows-pins-isolation`.

**Tried and dropped:** refusing collection steps on draft bills (battery-19 logs one; void bills only); the "decision recorded before the act" bound without as-of liveness (r2: a late sync could cite nothing); a lock key with the meter in it (r1).

**Next:** on Ryan's go-ahead, freeze r3 (battery-21 and battery-22 among the frozen files) and review with all three.

---

## 2026-11-27 (money) — v5.4.2-25 (disputes) rounds 8 and 9 reviewed; mirrored

**What was done:**
- **Round 8** frozen and reviewed (Opus, Fable, Codex): Opus and Fable ready; Codex not yet, on one sentence of residual R10 (the seeded 16 TAC §7.45 employee stage is not final). Codex's three probes run by the author on fresh clones of frozen r8, all as predicted.
- **Round 9** built (wording only: R10's direction (a) keeps every appeal the law gives before its last stage; the seed sentence names the last stage), frozen and reviewed: all three ready, nothing to fix. Battery 351, mutations 199/199, ci.sh 59/59. Plans `application/wave3-build-2026-10-18/v5.4.2-25-r8-plan.md`, `-r9-plan.md`.
- **Mirrored on Ryan's approval** (commit 894eecf): patch body appended to `tu.sql` (56,306 lines, md5 ac1901a7…); -25 out of PENDING. Verified: schema dumps with and without privileges and catalog identity equal to `tally` + frozen r9 (13,524 lines, md5 fe30daf0…); init md5 matches; ci.sh --build 56/56; TEMP off for every app role; counts 163 tables / 125 policies / 612 triggers / 680 functions.
- Records: DEPLOY-VERIFICATION (new Current line, v5.4.2-25 section); AC-54 to AC-60 and AC-46 updated; parity update (CI-074 GAP to REP; 88 of 135); DECISION-LOG; board (queue now -26, note to rates and scenarios); GBM Section CC; roadmap (parity data refreshed, stale since -28; wave 2 done; dashboard datasets `phases` v20, `parity` v5, `parts` v9). Changelog: 8 oldest entries to `changelog-archive/2026-11.md`.

**Tried and dropped:** a global r7→r8 sed over the Codex prompt (it also rewrote the round-7 file references; fixed by a targeted edit); running the probe script under zsh (`$P` as a command fails; bash script instead).

**Next:** -26 (collections decisions), first review; at its mirror, update AC-10. The container was replaced, so -25's mutation base and other scratch databases are gone.

---

## 2026-11-26 (scenarios, later) — round 9's six gas gaps (SCN-0163 – 0168), reviewed in round 10; two of Ryan's rulings

**What was done:**
- **Six gas cases** (`scenarios/gas-cost-zones-and-reads.md`): a café under Pecan Flat's $20 minimum, with tax; a ten-day final bill against the minimum, shared by days (Pecan Flat's own setting); a Gulf Plains self-read card that fails the checks; a late same-day actual showing an over-estimate; an estimated final reading with no one following; a Gulf Plains estimated final bill, the deposit and interest refunded at once (16 TAC §7.45(5)(F)(i), (5)(C)(iv)(II), read on Cornell LII). Cast PF-09, PF-10, BB-27, BB-28, GP-12, GP-13.
- **Review round 10** (`scenarios/review/2026-11-26-gas-4/`, Opus, Fable, Codex): figures, dates and law quotes held; claims fixed (the minimum comparison is not built, SCN-0135 too; the over-estimate proven only by a same-day reading; the empty-house payer provisional, for Kyle; a failed card rejected, never overridden, since an override ends the run of estimates; Gulf Plains' July bills after the observed holiday; corrected final bills stay marked "Estimated", SCN-0155 too).
- **Ryan's rulings** (DECISION-LOG; roadmap R-29, R-30, dataset `decisions` v28): a late actual showing an over-estimate is the operator's choice, default a rebill while unpaid and catch-up once paid (SCN-0166, variant (c) added); a minimum bill floors the charges before tax, no setting for now (SCN-0163; the board note to rates says CI-103's wording is to correct).

**Tried and dropped:** inferring an overbill from a reading two days before the estimate (the house could have used gas in between).

**Next:** two Kyle questions held for a batch 9 (SCN-0165, SCN-0167; Ryan: "hold them"); then weather normalization and state machines, or the tax items.

---

## 2026-11-26 (scenarios) — batches 3 – 7 sent; the remaining gas read cases (SCN-0155 – 0162); Kyle batch 8

**What was done:**
- Ryan sent Kyle batches 3 to 7 (Slack, two messages); the five briefs and the roadmap marked sent.
- **Eight gas read cases**, round 8's gaps: an estimated final reading, shared by days at the next actual and the final bill corrected (both directions); a missed month at Bluebonnet still billing its customer charge (CI-102); a rebill keeping a carried-forward figure; the self-read card in time and after the bill; estimated months not feeding the three-month average; an actual dated before a billed estimate; a new Gulf Plains customer estimated from the address's history; a final bill corrected after the deposit was applied, both ways.
- **Review round 9** (`scenarios/review/2026-11-26-gas-3/`, Opus, Fable, Codex): all figures and weekdays recomputed clean; claims fixed (CI-122; built vs the core's; deposit entries never reopened, SCN-0029; estimate defaults as utility settings, not rulings; SCN-0162's due date by SCN-0033's settled rule, whose wording now covers a fixed due day; SCN-0142's Open narrowed; SCN-0146's boundary reading is built). Cast: BB-22 – 26, GP-10, GP-11, PF-08; estimate wording; Gulf Plains' part-month default.
- Batch 8 drafted (1 question and a figures check); roadmap K-21, dataset `decisions` v26.

**Next:** batch 8 was sent by Ryan the same day (all six batches now with Kyle); fold in Kyle's answers when they come; round 9's small gaps are optional; then weather normalization and state machines, or the tax items.

---

## 2026-11-25 (scenarios, later) — gas cost, zones and reads (SCN-0130 – 0145), ahead of their patches; reviewed; Kyle batch 7

**What was done:**
- **`scenarios/gas-cost-zones-and-reads.md`, 16 scenarios**, written ahead of the rates stream's patches on Ryan's go-ahead (DECISION-LOG, departing from the 10-29 ordering): the gas cost figure picked by billing month (the issue month), none locked, keyed wrong and corrected, a later rebill at the original figure, the billing-side record for the utility's reconciliation, Pecan Flat's minimum bill; pressure zones confirmed before activation, a factor change mid-period, a wrong multiplier backbilled; a high read re-read, re-read fees, an estimate and its catch-up, Gulf Plains' estimates under 16 TAC §7.45 (card, cap, cut-off), rollover, a meter change, a meter moved. Cast §6 and customers BB-17, BB-18, BB-19, GP-08.
- **Review round 7** (Opus, Fable, Codex; `scenarios/review/2026-11-25-gas/`) applied.
- Board note to rates (seven points); Kyle batch 7 (`application/kyle-brief-2026-11-25-scenario-batch-7.md`, K-20, 17 questions); roadmap K-20 uploaded (dataset `decisions` v22).

**Decisions:** Ryan: write the family now, ahead of its patches. This stream's readings, Open with Kyle: billing month = issue month; a factor change states its method; a locked figure is corrected by a supervisor's record.

**Failed approaches / corrections:** reviewers caught the March pipeline safety fee left off, "by cycle" used with the old factor (SCN-0001 means the new), a re-read request dated before its read, the built estimate cap firing a step earlier than written, an estimate's base month before Gulf Plains' go-live, built confirmation records called "not built", and R-30's skip-reason buckets cited as Kyle's ruling (they are a proposal). The source inventory's §7.5519 summary (from GBM's knowledge page) was wrong: the rule sets no effective date.

- **Nine more cases (SCN-0146 – 0154)**, the reviewers' gaps, and **review round 8** (`scenarios/review/2026-11-25-gas-2/`) applied: the move-out bill follows the built part-month default (a share by days); Gulf Plains' six-month breach is surfaced and the bill still goes out (R-21; bills monthly); a stopped meter's unbilled month is an estimated bill, not a backbill, and Texas's three-month rule doesn't reach a city; the empty taxed rental replaced by a residential customer; due dates (Feb 1, not the Jan 16 issue day); BB-02 and PF-03 reuse conflicts removed. Batch 7 is 25 questions. Board note to rates (six more points).

- **Ryan: netting a credit against a bounce is a utility setting, default at the bounce** (DECISION-LOG); SCN-0087 and SCN-0103 reworked with both settings; board note to money.
- **Kyle's questions triaged** (Ryan): 83 to 28 and five figure checks; 43 points settled by standing rules and recorded in the scenarios as "Settled by rule"; two to Ryan (netting against a bounce), one to counsel (unclaimed-money dating). DECISION-LOG.

**Next:** Ryan sends batches 3 – 7; round 8's small remaining gaps (handoff item 1) or another family, Ryan's choice.

## 2026-11-25 (scenarios) — unmatched cash and pledges (SCN-0117 – 0129), reviewed; two of Ryan's rulings; the transit rate fixed; Kyle batch 6

**What was done:**
- **`scenarios/unmatched-cash-and-pledges.md`, 13 scenarios** after -24 mirrored: money held with no customer (never guessed; split; returned to sender; to unclaimed property after Texas's three years, a city's small amounts to its own treasurer), aged receipts barring their candidates' cut-off, misposted money returned, a held check bouncing, one provider transaction; agency pledges at Gulf Plains under 16 TAC §7.460(b)(2) and at cities, two agencies, lapse, refunds to the agency, no agreement on file, remittance batches. Cast §5 (settings, agencies); Gulf Plains billing days; Pecan Flat's payment date.
- **Review round 6** (Opus, Fable, Codex) applied, including the tax second-pass edits.
- **Tax:** transit authority 0.25% (Transportation Code allows no lower rate), hospital district removed; SCN-0115 BB-13 $202.86; reviewed by Opus.
- **Kyle batch 6** (K-19, 16 questions) drafted as a file. None sent. Roadmap and dashboard updated.
- **Board notes** to money: four gaps (a found-late receipt's date, a miskeyed pledge's ending, the eligibility hold, a check keyed as another agency's) and the two rulings.

**Decisions (Ryan, DECISION-LOG 2026-11-25):** a utility cannot go live until it states its held-money service level, retention and pledge rule; a pledge carries the day the utility received it.

**Failed approaches:** a silent city tariff stated as blocking (an unmade decision); a contract term stated as settled beside its own Open; skipping penalties that posted before money was identified; a Codex wait loop matching "error" in its own output.

**Open:** Kyle's batches 3–6; three citation checks (transit boundary on annexation; §321.3025 and a crime-control district; Property Code §76.601–.602).

**Next:** the rates stream's gas cost, zones and reads, if Ryan agrees.

---

## 2026-11-24 (scenarios) — tax by location (SCN-0104 – 0116), reviewed twice; Kyle batches 3 and 5 as files

**What was done:**
- **`scenarios/tax.md`, 13 scenarios** after -30 mirrored: the tax stack per place, residential gas, exempt customers' $0.00 lines, annexation's two dates, published rate changes and the gaps report, a wrong jurisdiction, Pecan Flat's business-only tax, a tax on a tax, refused tax rows, the liability, overlapping places, a line outside the base. Cast: six Bluebonnet tax rows, new customers.
- **Review round 5** (Opus, Fable, Codex) applied; SCN-0115, 0116 came from it. **Second pass** (Opus 2 / 3 / 6; Fable 3 / 7 / 7) applied: every local tax counts toward the 2% limit, transit included (§321.101(f)), so the east-of-Main district and transit authority are 0.125% each and end Sep 30, 2027 (BB-13 $202.85); the fee's exclusion cited to 34 TAC §3.295(j); §321.3025 reaches only the city's part. Its own edits are not re-reviewed.
- **Corrected elsewhere:** SCN-0055 (c) $447.32; SCN-0054 (a) $66.99.
- **Kyle:** batch 3 (K-14) rebuilt as a file from the Slack draft, item 6 edited; batch 5 (K-18, 11 questions) drafted. None sent. Roadmap and dashboard updated.
- **Board notes** to rates (six tax gaps) and money (tax lines, the liability).

**Decisions:** none by Ryan; statutory readings recorded in `tax.md` (see the handoff's table).

**Failed approaches:** §321.102(h) misread as transit outside the 2% limit; an undated cast place reaching old bills; a statute cited without its scope (§121.211(g)).

**Open:** Kyle's batches 3–5; the rates and money board notes; two leaked postgres-mcp containers.

**Next:** the rates stream's gas cost, zones and reads, if Ryan agrees.

---

## 2026-11-22 (money) — the dispute conflict settled; -24 rounds 9 and 10 reviewed, r11 built; a bill's credit line goes to Kyle

**What was done:**
- **Ryan's dispute rulings** (DECISION-LOG, four entries with scenarios): the scenarios version of the late-penalty rule stands; the silent-city default reaches every customer, and also stops both disconnection steps. AC-46 rewritten, -25 r2 plan item 9 settled, board notes.
- **-25:** the default row designed. First design (inside the delegation document) drafted in a worktree and refused by -17's template; corrected to its own table. Nothing built.
- **-24:**
  - r9 frozen after ci.sh 63/63 and mutations 119/119. Reviews: all three not yet (the returns-due reader was wrong at past dates: found by each alone; a partly misposted payment could strand its share: Opus). Author ran Codex's ten probes and Opus's sequence: all confirmed.
  - r10 (reader at its coordinates; bounced payments return their misposted part; conservation both ways): battery 309, mutations 142, ci.sh 63/63. Reviews: Fable ready, Opus and Codex not yet (what the bank took was ambiguous at the ending: three shapes; author ran Codex's 14 probes, as predicted).
  - r11 built (ending rules; a code only with the move; pending postings not undone; payments not born ended; conservation over every receipt; races SU13 to SU15b): battery 335, races 29. The first ci.sh run failed 8 steps: the new ledger trigger refused every bill void (`tally_void` may not read `payments`); fixed. Then ci.sh 61/61 (while rates was mirroring -30, so to be run again) and mutations 161/161 (M98's check named, run alone).
- **A bill's credit line** (scenarios' finding): confirmed by reading -23; options laid out twice; Ryan asks Kyle (K-17, Slack draft, roadmap).

**Decisions:** three of Ryan's here on disputes (DECISION-LOG 2026-11-22, money -25), day 60 in the scenarios session; the -24 findings by rule (plans r10, r11).

**Lessons:** PATCH-LESSONS `as-of-readers-take-no-final-figure`, `triggers-run-as-every-writer`.

**Failed approaches:** see `handoffs/schema-money.md`.

**Next:** -24 r11 on the base with -30 mirrored, freeze, review; -25 r2's default table; K-17.

---

## 2026-11-22 (scenarios) — the cash family (SCN-0081 – 0103), five of Ryan's rulings, two batches for Kyle

**What was done:**
- **Rulings written in** (SCN-0033, 0024, 0053, 0089, cast): the dispute conflict, day 60, Pecan Flat's penalty, the corrected bill, the hidden $13.23 as one charge with part due later.
- **`scenarios/cash.md`, 23 scenarios:** allocation, overpayment, refunds, bounces, the pot, unclaimed money, paid-bill corrections, undo, designation, regulated first, duplicates, bank returns, closed months, the customer's date.
- **Review round 4** (Codex 2 must / 8 should; Opus 9 / 9 / 2 notes; Fable 2 must / 4 fix / 8 add / 6 notes) applied; SCN-0099 – 0103 came from it. **Second pass** on the changed and new scenarios (Opus 5 / 7 / 2; Fable 3 / 5 / 6) applied; its own edits are not re-reviewed.
- **Second pass's main fixes:** the later-due record per line ($4.44, $8.03, $0.63, $0.13), since one figure per bill left $12.45 of priced lines open ($1.25 penalty, not $1.31); the next bill prints the $13.23 and holds no line; SCN-0087 and 0103 agree on when netting is recorded.
- **Kyle:** K-14 drafted in Slack (item 6 to be edited by Ryan); K-16 drafted, `application/kyle-brief-2026-11-22-scenario-batch-4.md` (22 questions). Neither sent. Roadmap decisions uploaded.

**Decisions:** DECISION-LOG 2026-11-22 (scenarios): four entries, with corrections and what was settled by rule after the re-review.

**Failed approaches:** see `handoffs/scenarios.md` (the matched pair; a shown amount as a line; cast facts reused unchecked; an on-time test that could not fail).

**Open:** the money stream's board notes (the per-line due-later record is the main one); Kyle's answers.

**Next:** tax by location (-30 is mirrored), if Ryan agrees.

---

## 2026-11-22 (rates) — v5.4.2-30 (tax levies and taxability): rounds 3 to 6, mirrored

**What was done:**
- **r3:** Codex's review (its 11-06 job never ran): not yet. A past read of a premise's places answered one place twice, or both within and outside (its probe confirmed).
- **r4:** one live set; alike repeats answer once, disagreeing ones refuse. Known limit L7 restated. All three ready.
- **r5:** Opus r4 found a regression from -16: the plain read, at `now()`, answered a voided district beside its replacement in a transaction begun between two corrections. It now reads what is committed. The counted memberships are picked once; race verdicts name their proof. All three ready: Fable 13,920 and Opus 132,912 reads against -16's reader, no difference.
- **r6:** words only (schema dumps of r5 and r6 differ in one comment; Opus confirmed).
- **Numbers (r5/r6):** battery 127, preconditions 9/9, races 8/8, mutations 78/78, ci.sh 63/63.
- **Mirrored** on Ryan's approval, ahead of -25, -26 and -24, once money's reviewers and suite run had ended: tu.sql 49,958 lines, md5 `373668c9…`, schema parity 0 lines, `ci.sh --build` 61/61.
- **Records:** DEPLOY-VERIFICATION, parity update (no class change; 85 of 135), AC-47, board, GBM Section CA, roadmap.

**Decisions:** DECISION-LOG 2026-11-22 (rates): the two read rules, AC-47, the mirror order (Ryan).

**Lessons:** PATCH-LESSONS `as-of-now-is-not-committed`, `race-catch-names-its-damage`.

**Failed approaches:** see `handoffs/schema-rates.md` (a read at `now()` for a plain read; waiting for an instant's writers; filters written twice; a shared premise; a bare FAIL label).

**Open:** battery -22's R11d failed once in `ci.sh` (1.34 s against 1 s), cause not established; 0.3 s with and without -30, passed since.

**Next:** -31 (franchise fees).

---
