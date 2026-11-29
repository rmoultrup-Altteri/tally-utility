Folder: `~/code/tally-utility-scenarios`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: scenarios and test strategy (roadmap P2, gate step 2)

**Generated**: 2026-11-28, end of the ninth scenarios session (the disputes family, SCN-0169 – 0180; three rulings by Ryan; Kyle batch 9 sent).
**Branch**: `main`. `git pull --ff-only` first, and check GBM `HEAD..origin/main` for Kyle's answers (Kyle also posts in the Slack DM, D0B0GRDQYLR; this session had no Slack tool, so the DM was not read).
**Status**: 180 scenarios (SCN-0001 – 0180). **The disputes family (`scenarios/disputes.md`, SCN-0169 – 0180) is written against -25 as mirrored**, reviewed (round 11 on 0169 – 0179, round 12 on 0180; Opus, Fable, Codex) and applied. Its collections gates are -26, in review. Seven batches of questions for Kyle (3 to 9) are **all sent** (batch 9, K-23, by Ryan on 2026-11-28); none answered yet. Nothing waits on Ryan.

## Goal

Write the scenarios the C# core must pass, have Kyle check the dollar figures, and choose how they become tests. Runs beside schema parity (Ryan, 2026-10-29). This stream writes no schema: no `sql/` file, no patch tests.

## Where things are

- `scenarios/README.md`: shape, conventions, file index, **next free ID SCN-0181**.
- `scenarios/cast.md`: Pecan Flat, Bluebonnet (five tax rows now: the hospital district is gone, transit 0.25%), Gulf Plains (billing days now stated: read the 1st, billed the 5th, due 20 days later), Fremont / Prairie Line, §5 held money and agencies, **§6 gas cost, zones and reads** (billing days, gas cost figures by billing month, Gulf Plains' rates, Bluebonnet's pressure zones, estimate methods and the cap, meter dials); customers BB-17 – BB-28, GP-08 – GP-13, PF-08 – PF-10; Pecan Flat's part-month minimum shared by days (its own setting, invented); Gulf Plains bills on the next workday after a holiday; Bluebonnet's part-month customer charge is the platform default, a share by days.
- Families: billing pipeline, cancel-rebill, deposits, backbilling, periods and aging, tenant isolation, date-tracking, cash (0081–0103), tax (0104–0116), unmatched cash and pledges (0117–0129), gas cost, zones and reads (0130–0168), **disputes (0169–0180)**.
- Reviews: `scenarios/review/<date>/`; round 6 is `2026-11-25/`; **round 7 is `2026-11-25-gas/`, round 8 `2026-11-25-gas-2/`, round 9 `2026-11-26-gas-3/`, round 10 `2026-11-26-gas-4/`, round 11 `2026-11-28-disputes/`, round 12 `2026-11-28-disputes-2/`** (brief.md, codex.md, opus.md, fable.md each).
- Kyle briefs: batch 3 `application/kyle-brief-2026-11-22-scenario-batch-3.md` (K-14), batch 4 (K-16), batch 5 `…-2026-11-24-…-batch-5.md` (K-18), batch 6 `…-2026-11-25-…-batch-6.md` (K-19), **batch 7 `…-2026-11-25-…-batch-7.md` (K-20, 7 questions after triage)**; batch 8 `…-2026-11-26-…-batch-8.md` (K-21, sent 2026-11-26); **batch 9 `…-2026-11-28-…-batch-9.md` (K-23, 9 questions, a disclosure and a figures check, sent 2026-11-28)**.

## Completed this session

- [x] **2026-11-28 (ninth session): the disputes family**, SCN-0169 – 0180 (Ryan: "start the disputes family"). Gulf Plains under §7.45 (average-usage cap, Commission complaint, new customer, reading and bill disputed, a utility policy refused as looser than the law, with the comparator's five findings); Pecan Flat under the platform default (undisputed part paid, due date, day 60, a city adopting its own rule); Bluebonnet under Brenham's rule; Fremont with no rows; a payment on a disputed bill. Cast: Gulf Plains' two years of migrated usage history; GP-14 – 17, PF-11 – 14, BB-29, PL-04. Round 11 and round 12 applied (see the CHANGELOG). Board notes to money, eleven points (`HANDOFF.md`, "scenarios → money (2026-11-28)").
- [x] **Three rulings by Ryan** (DECISION-LOG 2026-11-28; roadmap R-31, R-32): when a disputed amount falls due after a dispute ends against the customer is a utility setting, default the next regular bill (SCN-0174); the rule in force on the received day governs, with a warning when a city enters a stricter rule (SCN-0177 (d)); the due-date-in-time question went to Kyle (batch 9 item 7), the due date counting as in time meanwhile (SCN-0175).
- [x] **Kyle batch 9 drafted and sent** (K-23; the held SCN-0165 and 0167 included). Roadmap K-23; dashboard datasets decisions and phases.

- [x] **2026-11-26 (eighth session):** round 9's six gaps written, SCN-0163 – 0168: a café under Pecan Flat's $20 minimum, with tax; a ten-day final bill against the minimum, shared by days; a Gulf Plains self-read card that fails the checks (rejected, never overridden: an override would end the run of estimates); a late same-day actual showing an over-estimate; an estimated final reading with no one following (gas used with no customer recorded and reported); a Gulf Plains estimated final bill with the deposit and interest refunded at once. Round 10 (Opus, Fable, Codex) applied: the minimum comparison is not built (SCN-0135 corrected too); SCN-0166's reading made same-day so the overbill is proven; the empty-house payer made provisional; Gulf Plains' July bills on Tue Jul 6 (Jul 5 observed holiday); corrected final bills stay marked "Estimated" (SCN-0155 too); batch 7 Status lines marked sent.
- [x] **Two rulings by Ryan** (DECISION-LOG; roadmap R-29, R-30; dataset `decisions` v28): (1) a late actual showing an over-estimate: the operator chooses rebill or catch-up, default a rebill while the bill is unpaid, catch-up once paid in full (SCN-0166, new variant (c)); settled by rule with it: partly paid counts as unpaid, paid is judged when the review is resolved; (2) a minimum bill floors the charges before tax, no utility setting for now (SCN-0163); the board note to rates (2026-11-25, item 3) now says CI-103's wording is what to correct.

- [x] **2026-11-26:** batches 3 to 7 sent by Ryan (briefs marked sent; roadmap). Eight more gas cases, SCN-0155 – 0162 (an estimated final reading shared by days at the next actual; a missed month at Bluebonnet still billing its customer charge; a rebill keeping a carried-forward figure; the self-read card in time and late; estimated months not feeding the average; a back-dated actual; a new Gulf Plains customer estimated from the address; a final bill corrected after the deposit was applied). Round 9 (Opus, Fable, Codex) applied: CI-122 not CI-123; what is built (an estimated final reading and the customer boundary are; the customer charge with no reading and the back-dated review are the core's); deposit entries never reopened (SCN-0029); estimate defaults stated as utility settings; SCN-0162's due date settled by SCN-0033's rule (its wording extended to a fixed due day). Batch 8 drafted (1 question); roadmap K-21, dataset `decisions` v26.

- [x] `scenarios/unmatched-cash-and-pledges.md`, 13 scenarios after -24 mirrored: held receipts never guessed, split, returned, reported as unclaimed property; aged receipts bar their candidates' cut-off; misposted money back to the receipt; a held check bouncing; one provider transaction; pledges at Gulf Plains (16 TAC §7.460(b)(2)) and at cities; two agencies; lapse; refunds to the agency; no agreement on file; remittance batches.
- [x] Review round 6 (Opus, Fable, Codex) applied, plus the tax second-pass edits reviewed (Codex, Fable, Opus) and fixed.
- [x] Law read 2026-11-25: Property Code §72.101, §72.1017, §76.001, §76.301 (texas.public.law, verified May 26, 2025); Transportation Code §451.404(a), §452.401(a), §460.551(a), §460.552; 16 TAC §7.460(a), (b)(2).
- [x] Tax: transit authority 0.25% (no Texas transit rate is lower), hospital district removed; SCN-0115 BB-13 $202.86; batch 5 item 11 updated; reviewed by Opus.
- [x] Two rulings by Ryan (below), DECISION-LOG; board notes to money (four gaps; the two rulings).
- [x] Batch 6 drafted; roadmap K-19; dashboard's decisions dataset uploaded.
- [x] **`scenarios/gas-cost-zones-and-reads.md`, 16 scenarios, ahead of the rates stream's patches** (Ryan: "start the gas cost, zones and reads scenarios"; DECISION-LOG): the gas cost figure by billing month (issue month), none locked, keyed wrong, a later rebill, the billing-side record, Pecan Flat's minimum; pressure zones confirmed before activation, a factor changing mid-period, a wrong multiplier; a high read re-read, re-read fees, an estimate and its catch-up, Gulf Plains' estimates (card, cap, cut-off), rollover, a meter change, a meter moved.
- [x] Review round 7 (Opus, Fable, Codex) applied: the March pipeline fee; "by cycle" as SCN-0001; the built cap fires at the third estimate; the estimate's base month; dates; what is built (zone and pressure confirmations, the billing guard); R-30's list is a proposal; §7.45's approved-plan and customer-readable conditions.
- [x] Law read: 16 TAC §7.45 (6)(B), (6)(C), (4)(E)(vii), (7)(B)(iv); §7.5519 sets no effective date (GBM's knowledge page says otherwise).
- [x] Board note to rates (seven points); batch 7 drafted; roadmap K-20; dashboard dataset `decisions` v22 (v25 after the 2026-11-26 send).
- [x] **Nine more cases (SCN-0146 – 0154)** from round 7's gaps (Ryan: "write the remaining gas cases"): a move-out mid-month; a missed month billed on one read; Gulf Plains six months without an actual; Gulf Plains' factor carried forward; a destroyed meter with no history; Bluebonnet at its cap; a stopped meter and a true zero; pressure factors wrong, missing or misplaced; a multiplier and a factor together. Round 8 applied: the part-month customer charge follows the built default (a share by days, $25.71); the six-month breach is surfaced, not a held bill (R-21, monthly billing); a stopped meter's unbilled month is the month's own estimated bill, not a backbill; taxes, due dates, reused customers; batch 7 now 25 questions.

## Waiting on Ryan

- Nothing.

## Waiting on Kyle

- K-14, K-16, K-18, K-19, K-20, K-21 (batches 3 to 8, sent 2026-11-26) and **K-23 (batch 9, disputes, sent 2026-11-28)** ( when answers come, fold them into the scenarios and mark each brief answered). Not to build until ruled: bank-error returned checks (SCN-0045), the senior's proof details (SCN-0011).

## Not yet done (in order)

1. [ ] Gas family, round 10's gaps (small, optional): a card reading below the estimate; a late corrected card; an empty house undercharging; a taxed part-month minimum; a landlord-revert variant of SCN-0167; an actual below the estimate (SCN-0160 covers catch-up). Open with the tax advisor before go-live: whether a minimum adjustment is taxable (SCN-0163, $0.45). Energy-unit (therm) billing waits for Gulf Plains' tariff. Ryan's question in SCN-0145 (a meter recorded at the wrong address) to ask when the rates stream reaches it. Notes for others: GBM `final-bill-generation.md` uses an older invariant numbering (CI-123 for move-out, now CI-122); the parity record's CI-113 row still lists the back-dated actual as a question for Kyle, now settled by rule (SCN-0142, 0160).
2. [ ] Tax, not yet written: a rise that would pass 2% where a district overlaps (needs a district of its own: east of Main is full at 2%); disannexation; a premise with no city status on the tax axis; a use change partway through a period; franchise fees (after -31). Citation checks open: how annexation moves a transit authority's boundary; whether §321.3025 reaches a crime-control district; Property Code §76.601–.602 (what a city treasurer does with unclaimed property).
3. [ ] Weather normalization; state machines, exception paths, the persona matrix.
4. [ ] Families after their patches mirror: disputes (-25), collections (-26).
5. [ ] One meter across premises with different rules.
6. [ ] The coverage audit against all 135 invariants; then the test strategy (roadmap R-15). Note for it: -24's dates refuse anything after the real today, so these tests need a controlled clock.
7. [ ] Fold in K-14, K-16, K-18, K-19, K-20, K-21, K-23 when answered (SCN-0169's protected-amount formula decides AC-59's wording; SCN-0170's answer may change Gulf Plains' falls-due timing).

## Key decisions

| Decision | Who | Why |
|---|---|---|
| A utility cannot go live until it states its held-money service level, retention and a pledge rule ("no protection" allowed); the database's block-when-unknown stays as a safety net | Ryan 2026-11-25 (option 3) | blocking surprises a live utility; silence-as-no-protection cuts off a customer whose money sits unidentified |
| A pledge carries the day the utility received it, entered by the operator, beside the keying stamp | Ryan 2026-11-25 | §7.460(b)(2) turns on the billing period the pledge is received in; a late keying moved it |
| Unidentified money a city holds, $100 or less: presumed abandoned after 3 years, then to the city's own treasurer by Nov 1 | statute (Prop. Code §72.101, §76.001, §76.301) | settled by source, recorded in SCN-0119 |
| Transit authority 0.25%, no hospital district | statute (Transp. Code) | 0.125% is no Texas transit rate |
| A credit is netted against a bounce at the bounce by default; "at a refund" is a utility setting | Ryan 2026-11-25 | Kyle's words; the balance never jumps at escheat; a utility may keep credits intact |
| Kyle's questions triaged by standing rules before sending (83 to 28) | Ryan 2026-11-25 | the batches buried the questions that matter |
| Gas cost, zones and reads written ahead of their patches | Ryan 2026-11-25 | the patches are unclaimed; the scenarios become their specification |
| A late actual showing an over-estimate: operator's choice, default rebill while unpaid, catch-up once paid | Ryan 2026-11-26 | Kyle's keying-error ruling (11-03 answer 7); no customer owes or is cut off over a balance the utility knows is too high; a paid bill isn't reopened for cents |
| A minimum bill floors the charges before tax; no setting for now | Ryan 2026-11-26 | the minimum is a price; a floor after tax shrinks with every tax rise |
| A disputed amount falls due after a dispute ends against the customer per a utility setting, default the next regular bill | Ryan 2026-11-28 | a bill and a date before any penalty; a city may want the original date; the day-60 ruling stays fixed |
| The rule in force on the received day governs a dispute; the app warns a city entering a stricter rule | Ryan 2026-11-28 | the start date is the city's legal choice; issue day would change a mirrored check |
| A protected amount is paid last; within a bill each line's unprotected part first | settled by rule (Kyle 11-05 answer 16; -25's per-line reading) | no penalty on a customer who paid every cent not in dispute; the built reading stays true |
| A bill's billing month is its issue month (all three cast utilities); a factor change states its method like a rate change | this stream's reading, Open with Kyle (K-20) | Kyle's "per billing month" doesn't define the month; "never split" covers the gas cost only |

## Failed approaches (don't repeat)

- **Writing "a city's silent tariff blocks the cut-off" as settled**: limit L2 covers only the missing statutory row; the city case was a decision nobody had made (now settled by Ryan's go-live rule).
- **Stating a contract term and its own Open as both settled** (SCN-0124's 45 days): put the reading in the Open, mark the expected behaviour provisional.
- **Skipping penalties that posted before money was identified**: a receipt resolved after the penalty run means post-then-reverse.
- **Calling a design proposal Kyle's ruling** (R-30's skip-reason buckets) and **calling built records "not built"** (zone and pressure confirmations): read the ruling's own caveats and grep tu.sql before every Status line.
- **A wait loop grepping "error"** in Codex's log: it matched Codex's own work output. Wait on the report file and the process.
- **Claiming a comparison is built from a column comment** (the minimum's "subtotal (excluding tax)"): the comment was dropped when the column moved; grep the live object.
- **Inferring an overbill from a reading days before the estimate's date**: the house can use gas in between; only a same-day reading proves it.
- **Deciding where money ends up as "settled by rule"** (the empty house's gas): that is Kyle's or Ryan's question.
- **Calling this stream's extension Kyle's rule** ("a refund is never held back" extends answer 8 to timing): say whose it is.
- **"A dispute records an amount, not lines"** without grepping -25: it has optional disputed-amount lines and a per-line reading. Grep the patch for every "records" claim.
- **Taking the next K-number from this handoff**: the money stream also numbers Kyle's questions. Check `application/roadmap/decisions.json` first (batch 9 was relabelled K-22 → K-23).
- From earlier sessions: §321.102(h) misread; an undated cast place; a statute cited without its scope; the matched pair of lines; reusing a cast customer unchecked.

## Warnings

- **Don't turn every open point into a question for Kyle.** Settle what a standing rule decides (follow the tariff, the platform default where silent; the go-live rule; a refund never held back; bookkeeping is ours) and write it into the scenario as "Settled by rule". Where a choice is a utility's policy, offer Ryan a utility setting with a default (he asked "shouldn't this be configurable?").

- Other streams rule on the same topics in parallel. Before recording a ruling, pull and grep the DECISION-LOG and the board.
- Check own sources before telling Ryan a source is silent (`law/`, `application/places-sources/`, `application/texas-only-audit-2026-09-28/`, the inventories).
- Core or database: before writing "refused", find the guard. This round every refusal was checked against `sql/v5.4.2-24-*.sql` by three reviewers.
- Reviewers: Opus and Fable as background agents told to write the report to a scratchpad file. Codex: `PATH=~/.nvm/versions/node/v24.15.0/bin:$PATH codex exec -s read-only -C <repo> -o <report path> "<prompt>" < /dev/null > log 2>&1`, with the prompt pointing at a brief file and returning the report as its final message.
- texas.public.law works (its copies are verified May 2025; flag that). capitol.texas.gov returns only navigation. eCode360 needs the Chrome extension.
- Slack: Kyle's DM is Slack Connect: draft only, Ryan sends; briefs live as files. Don't edit other streams' handoffs.

## Resume

1. `git pull --ff-only`; GBM fetch; read the board's notes for this stream.
2. Read the DM (D0B0GRDQYLR) if a Slack tool is available: if Kyle answered a batch, fold it in first.
3. Ask Ryan which next: the disputes gaps (item 4), weather normalization and state machines (item 3), the tax items (item 2), or round 10's small gas gaps (item 1).
