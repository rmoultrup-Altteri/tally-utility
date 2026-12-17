Folder: `~/code/tally-utility-scenarios`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: scenarios and test strategy (roadmap P2, gate step 2)

**Generated**: 2026-12-17, end of the eleventh scenarios session (short: looking for Kyle's answers; batch 3's original draft recovered).
**Branch**: `main`. `git pull --ff-only` first, and check GBM `HEAD..origin/main` for Kyle's answers (Kyle also posts in the Slack DM, D0B0GRDQYLR; no Slack tool so far, so Ryan pastes).
**Status**: 192 scenarios (SCN-0001 – 0192), unchanged. **Kyle says (Slack, 2026-12-17) he has ruled on batches 3 – 8 (K-14, K-16, K-18 – K-21) in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, but the file is not pushed**: on 2026-12-17 it was in no clone, branch or PR of GBM or tally-utility, nor anywhere in the home folder. Ryan is asking Kyle to push it. Kyle says every figure checked out; each ruling lists its scenario edits, among them **SCN-0155 rewritten to refund-only sharing** and **new figures for SCN-0084, 0130, 0141**. Still open on Kyle's side: K-17 (the money stream's credit line), batch 9 (K-23) not mentioned. Kyle batch 10 (K-24) still **drafted, not sent**. **One question to Ryan is pending** (R-34, below).

## Goal

Write the scenarios the C# core must pass, have Kyle check the dollar figures, and choose how they become tests. Runs beside schema parity (Ryan, 2026-10-29). This stream writes no schema: no `sql/` file, no patch tests.

## Where things are

- `scenarios/README.md`: shape, conventions, file index, **next free ID SCN-0193**.
- `scenarios/cast.md`: the three utilities and Fremont; customers up to BB-38, PF-18, GP-23, PL-04. New this session: Bluebonnet's Feb 2027 ($0.62) and Jun 2027 ($0.40) gas cost figures, office hours and untaxed service fees; Gulf Plains' 5% late penalty (moved here from `disputes.md`) and "due dates do not move"; Pecan Flat's collections referral (30 days, invented) and no write-off age.
- **`scenarios/account-lifecycle.md`** (SCN-0181 – 0192): move-out and sale; a final bill carrying the gas-off charge and a post-closure charge; a final balance to collections; a Gulf Plains transfer; a landlord between tenants; a departure without notice; a death (R-08); a returning customer; a demolished premise; a summer shut-off; a new customer after a holder who left owing; one premise of two given up. Its common section holds **the proposed account status table**, the day rule for moves, and the "For Ryan" list.
- Status inventories of every record with a status (written this session from `sql/tu.sql`): `scenarios/review/2026-12-01-account-lifecycle/sm-inventory-accounts.md`, `sm-inventory-money.md`. **Use them for the next state-machine families** (bills next).
- Reviews: `scenarios/review/<date>/`; **round 13 `2026-12-01-account-lifecycle/`, round 14 `2026-12-01-account-lifecycle-2/`** (with `codex-check.md`).
- Kyle briefs: batches 3 – 9 (K-14, K-16, K-18 – K-21, K-23), all sent; **batch 10 `application/kyle-brief-2026-12-01-scenario-batch-10.md` (K-24), 12 questions and a figures check, DRAFT**.

## Completed this session (2026-12-17)

- [x] Searched every repo for Kyle's decision file (not pushed; above). Drafted a reply for Ryan asking Kyle to push or paste it.
- [x] Kyle asked where "four Nov 22 questions that dropped out of the re-send" went. The original nine-question batch 3 draft was recovered from the 2026-11-22 session's transcript (`46e9338f-…jsonl`, line 374) and appended to `application/kyle-brief-2026-11-22-scenario-batch-3.md` with a table of what happened to each. The four are draft questions 3 (notices during a dispute: Ryan 11-22), 4 (Pecan Flat's monthly penalty: Ryan 11-22), 8 (bank-error returned check in the deposit count: settled by rule 11-25) and 9 (senior's late proof: settled by rule 11-25), all already decided. Ryan has a reply to send Kyle saying so.

## Completed 2026-12-01

- [x] Ryan: "start the state machines", then "start with the account's life" (DECISION-LOG 2026-12-01; roadmap R-33). Two status inventories by background readers.
- [x] `scenarios/account-lifecycle.md`, 12 scenarios with worked bills; three review rounds applied (every figure and weekday verified by all three reviewers).
- [x] SCN-0073 (e) corrected (a draft bill cannot be voided: hold, then void; the read leaves its lock only through the void); SCN-0009's pointer; SCN-0155's account-close sentence aligned with the table.
- [x] DECISION-LOG: two entries (Ryan's choice; the calls settled by rule). Board: an Unassigned item (who holds a premise, a death) and a note "scenarios → money and rates (2026-12-01)", six points. Roadmap R-33 (answered), R-34 (Ryan, open), K-24 (Kyle, open).

## Waiting on Ryan

- **R-34, the first of four settings, asked at the end of the session, unanswered:** when an unpaid final balance is sent to collections. Options put: (A) each utility must state the days before go-live, no default (recommended: matches the 2026-11-25 go-live rule and K-07); (B) never automatic, the operator sends it (the file's provisional placeholder); (C) a fixed default (30 days). If he picks A, change the common section's collections row and SCN-0183's status line from "proposed: none, the operator sends it" to the go-live rule. Then ask the other three, **one per message**: a returning customer's old balance before service (proposed no); at a city, refusing an applicant for a previous holder's debt (proposed no, as §7.45); repeating the death review after it is resolved (proposed yes). Record each in DECISION-LOG and flip R-34 when all four are done.
- **Send batch 10 (K-24)** when Ryan chooses; mark the brief sent and K-24's text.

## Waiting on Kyle

- K-14, K-16, K-18, K-19, K-20, K-21, K-23 (sent); K-24 (draft). Fold answers into the scenarios and mark each brief answered. Not to build until ruled: bank-error returned checks (SCN-0045), the senior's proof details (SCN-0011).

## Not yet done (in order)

1. [ ] Ryan's four settings (above), then send batch 10.
2. [ ] **State machines, next: bills** (from `sm-inventory-money.md` §1: "paid", "part paid", "overdue" are labels nothing sets or backs, like the dropped payment statuses; a draft can jump to "paid" and skip the open-exception gate; issued statuses move freely), then meters and readings, then service orders (no guard at all). The account's-life family's own "Not yet written" list: a cancelled move-out (final billed → active), a final payment bouncing after the close, the evening-keying date edge, a disconnection for non-payment then a move-out (after -26 mirrors), a landlord's own deposit, roommates, a go-live load already closed, a move-out with a dispute or protection open.
3. [ ] Gas family, round 10's small gaps (a card below the estimate; a late corrected card; an empty house undercharging; a taxed part-month minimum; a landlord-revert variant of SCN-0167). Tax advisor before go-live: is a minimum adjustment taxable (SCN-0163), is a gas-off fee (SCN-0182).
4. [ ] Tax, not yet written: a rise past 2% where a district overlaps; disannexation; a premise with no city status; a use change mid-period; franchise fees (after -31). Citation checks open (transit boundary on annexation; §321.3025 and crime-control districts; Property Code §76.601–.602).
5. [ ] Weather normalization; exception paths; the persona matrix.
6. [ ] Collections family after -26 mirrors.
7. [ ] One meter across premises with different rules.
8. [ ] The coverage audit against all 135 invariants; then the test strategy (R-15). Tests need a controlled clock (-24's dates refuse the future; the account history stamps the keying time).
9. [ ] Fold in Kyle's answers (K-14 … K-24).
10. [ ] **Outside the family, found in round 14:** `cash.md` SCN-0088 (a) has BB-01's service pass to a new customer in Nov 2026 with its deposit paid back, while `deposits.md` SCN-0009 has BB-01 moving out with its deposit on Apr 2, 2027: conflicting cast facts. Use another customer in SCN-0088 (a), and give that account a final bill and status.

## Key decisions

| Decision | Who | Why |
|---|---|---|
| State machines start with the account's life, written ahead of the schema for who holds a premise (R-10) and a death (R-08) | Ryan 2026-12-01 | five invariants partial or worse, no scenario of an account's moves; per-record sweep is mechanical, guarded-only adds little |
| The account status table (common section): active covers applied, between premises, awaiting the final bill, a landlord with an agreement; inactive unused; collections = the balance sent to collections (the act); closed = nothing to act on now; closed → final billed when owed or owing again; an estimated final reading does not keep an account open | this stream, settled by rule; Kyle asked only "is inactive needed" and "death: status or fact" | bookkeeping; D-2026-08-28-34 left the table to Kyle, so his two points go to him |
| A death is a dated fact with a releasable hold, not a sixth status; the hold stays on the deceased's account while it owes (provisional) | this stream; Kyle batch 10 | the account keeps billing; fail toward protection until Kyle rules on the estate |
| Day rule: a reading ending a holding closes its day; one starting a holding at an empty premise opens it; Gulf Plains' route reading of the 1st opens its month; an event ending responsibility (fire) ends the holding, a shut-off never does | this stream, settled by rule | keeps SCN-0146/0164/0168's figures and the transfer's shares adding up |
| Seasonal shut-off and one premise of two given up follow the deposit rule's words (refund), provisionally | this stream; Kyle batch 10 | §7.45(4)(F) calls a requested shut-off a disconnection; the transfer exception covers only a move |
| A final bill waits at most to the next workday for a known charge; an unworked order holds nothing | settled by rule | CI-124 and "a refund is never held back" |
| (Earlier sessions' decisions: DECISION-LOG, 2026-11-25 to 11-28 scenarios entries.) | | |

## Failed approaches (don't repeat)

- **Hitting a given figure from an earlier scenario by inventing figures** (SCN-0009's $41.37 final bill: no usage and Bluebonnet figure reaches it with the part-month rule): write the worked bill on a new customer and leave the checked given alone.
- **Deposits posted more than twelve bills before a scenario**: Texas's (5)(F)(ii) and Bluebonnet's twelve-month route would already have refunded them. Post each deposit within twelve bills.
- **Citing a built check from an inventory without grepping the live file**: the refund-due view was dropped by -15 (tu.sql 36602); only the return-reason vocabulary remains (31557). Grep the last definition.
- **"No forwarding address can be recorded"**: the account's billing address is separate from the premise (tu.sql 2486). Say what is missing (no date, no history).
- **Settling a utility's own policy and its default by rule**: Ryan rules settings' defaults. Mark them "for Ryan" with a proposal.
- **Stretching a law's exception over a neighbouring clause**: §7.45(3)(C)(vi)'s evasion exception lifts a bar on refusal only; (4)(E)(i) bars a cut-off with no exception.
- **Rewriting a hand-edited JSON file with `json.dump(indent=…)`**: it reformatted all of `decisions.json`. Write one entry per line as the file does, and keep existing lines verbatim (K-23 uses `\u` escapes).
- **A zsh `for p in "a b"; do set -- $p`** loop: zsh does not word-split; use Python for multi-value substitutions.
- From earlier sessions: Kyle's tier test misread; "a dispute records an amount, not lines" without grepping; taking the next K-number from this handoff (check `decisions.json`); deciding where money ends up "by rule"; calling a design proposal Kyle's ruling; a wait loop grepping "error" in Codex's log.

## Warnings

- **Kyle can name a file in Slack before it is pushed.** Check `git -C ../gas-billing-memory ls-remote origin` and `gh api repos/rmoultrup-Altteri/gas-billing-memory/branches` before telling Ryan it is missing; a dropped or merged question's wording lives in the session transcripts (`~/.ccs/instances/ryan/projects/-Users-ryanscomputer-code-tally-utility-scenarios/*.jsonl`).
- **Don't turn every open point into a question for Kyle.** Settle bookkeeping by rule ("Settled by rule"); money, law and rule conflicts to Kyle; a utility's own policy to Ryan as a setting with a default. **One decision per message to Ryan**, in prose, with one worked example and a recommendation.
- Other streams rule on the same topics. Before recording a ruling, pull and grep the DECISION-LOG and the board.
- Before writing "built" or "refused", find the guard in `sql/tu.sql` (last definition wins).
- Reviewers: Opus and Fable as background agents told to write the report to a file (explicitly requested). Codex: `PATH=~/.nvm/versions/node/v24.15.0/bin:$PATH codex exec -s read-only -C <repo> -o <report> "<prompt>" < /dev/null > log 2>&1 &`; wait on the report file with a background `until [ -s file ]` loop, not by grepping the log.
- Reviewers' arithmetic can be wrong too: round 14 Fable put GP-21's interest at $4.88 (it is $3.37). Recompute disagreements.
- texas.public.law works (copies verified May 2025); `application/wave3-build-2026-10-18/sources/law-text/tac7-45.txt` is the §7.45 text used here.
- Slack: Kyle's DM is Slack Connect: draft only, Ryan sends. Don't edit other streams' handoffs.

## Resume

1. `git pull --ff-only`; GBM fetch; read the board's notes for this stream.
2. **If GBM has `application/kyle-decisions-2026-12-02-batches-3-to-8.md`** (or Ryan pastes it: then save it to GBM and log it in `wiki-ingestion-pending.md` in the same edit), fold it in first: apply each ruling's listed scenario edits (SCN-0155 refund-only sharing; SCN-0084, 0130, 0141 figures), mark batches 3 – 8 answered in their briefs and K-14, K-16, K-18 – K-21 in `decisions.json` (one entry per line, keep the rest verbatim), DECISION-LOG entry, board note to money/rates for rulings they own. Check whether Kyle reacted to the four dropped questions.
3. Ask Ryan for his answer on R-34's first setting (when an unpaid final balance goes to collections), if he hasn't given it; apply it; then the next three, one per message.
4. Then the bills state machine (Not yet done, item 2).
