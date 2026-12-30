Folder: `~/code/tally-utility-scenarios`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: scenarios and test strategy (roadmap P2, gate step 2)

**Generated**: 2026-12-29, at the wrap-up of the twelfth scenarios session.
**Branch**: `main`. `git pull --ff-only` first, and check GBM `HEAD..origin/main` for Kyle's answers.
**Status**: 234 scenarios (SCN-0001 – 0234), next free **SCN-0235**. Three state-machine families done since the last handoff: **bills** (SCN-0193 – 0198, 2026-12-17 evening, rounds 15 – 17), **meters and readings** (SCN-0199 – 0205, 2026-12-29, rounds 18 – 21), **service orders** (SCN-0206 – 0213, 2026-12-29, rounds 22 – 26), the **account's life, parts 2 – 4** (SCN-0214 – 0230, 2026-12-29, rounds 27 – 37) and **collections part 1** (SCN-0231 – 0234, 2026-12-29, rounds 38 – 43: an unpaid bill to a cut-off and back, written against the -37 design), all three reviewers ready on each. Kyle's answers to batches 3 – 9 are **still not on GitHub** (checked 2026-12-21 and since: no commit, branch, PR or fork; Ryan thinks Kyle hit a git conflict he can't resolve). Nothing waits on Ryan.

## Goal

Write the scenarios the C# core must pass, have Kyle check the dollar figures, and choose how they become tests. Runs beside schema parity (Ryan, 2026-10-29). This stream writes no schema: no `sql/` file, no patch tests.

## Where things are

- `scenarios/README.md`: shape, conventions, file index, next free ID.
- `scenarios/cast.md`: utilities and customers (up to BB-63, PF-26, GP-35, PL-04); §6 now records each utility's reading settings (automatic approval, the run's handling of unreviewed readings, redeployment policy) and meters M-5101 – M-5104; §7 each utility's cut-off rules and reconnection (**invented** settings; Gulf Plains provisional on K-29).
- `scenarios/bills.md` (SCN-0193 – 0198): brought up to date 2026-12-29 with -34 (a bill is sent only by its record of sending; first sending time written once) and -35 (lateness read by `invoice_due_date_as_of`); Codex fact-check in `scenarios/review/2026-12-29-bills-after-34-35/`.
- `scenarios/meters-and-readings.md` (SCN-0199 – 0205): a reading's review path, lock and void; exceptions; excluded, voided, born-approved; the second status; a meter tested, failed, removed, brought back, moved by edit, removed with a stale read; Gulf Plains' read cycle. Reviews: `scenarios/review/2026-12-29-meters-readings*/` (rounds 18 – 21).
- Status inventories (2026-12-01, pointers only, verify in tu.sql): `scenarios/review/2026-12-01-account-lifecycle/sm-inventory-accounts.md` (§6 service orders is next), `sm-inventory-money.md`.
- DECISION-LOG: 2026-12-17 (scenarios, bills) and 2026-12-29 (scenarios, meters and readings), both settled by rule.
- `scenarios/service-orders.md` (SCN-0206 – 0213): an order's moves, its finding and follow-up, consequences naming the order, holds, cancels, supersession, an exception's order, Pecan Flat's re-read fee (on SCN-0140). Reviews: `scenarios/review/2026-12-29-service-orders*/`.
- `scenarios/account-lifecycle.md` parts 2 – 4 (SCN-0214 – 0230) and `scenarios/collections.md` (SCN-0231 – 0234, part 1; findings 1 – 12 and a "Not yet written" list at its end). Reviews: `scenarios/review/2026-12-29-account-lifecycle*/`, `2026-12-29-collections-1` … `-6`.
- Board notes: scenarios → money (bills, 2026-12-17; item 5 closed by -34, item 3 narrowed; service orders, 2026-12-29, ten points; the account's life, parts 2 – 4; collections part 1, twelve points), scenarios → rates (meters and readings, 2026-12-29, nine points).

## Waiting on Kyle

- **His file of rulings on batches 3 – 9** (`kyle-decisions-2026-12-02-batches-3-to-8.md` and `kyle-decisions-2026-12-02-batch-9-disputes-and-write-offs.md`, named in his Slack reply) is not pushed. When it lands (or Ryan pastes it: save to GBM and log in `wiki-ingestion-pending.md` in the same edit), fold it in: each ruling's listed scenario edits (SCN-0155 refund-only sharing; new figures for SCN-0084, 0130, 0141), mark the briefs answered and K-14, K-16, K-18 – K-21, K-23 in `decisions.json` (one entry per line, the rest verbatim), DECISION-LOG entry, board notes for rulings money or rates own.
- Kyle's open list (his Slack): K-17 (money's credit line); the "four Nov 22 questions" (**already decided**: Ryan 11-22 and by rule 11-25; Ryan has a reply saying so; repeat it if Kyle asks again); batch 9's two flags (a city "original due date" setting; whether a dispute stops dunning notices).
- K-26 (service orders: may a utility forgive a fee its tariff fixes?) and K-27 (a deposit at a cut-off for non-payment; Pecan Flat's returned final check; the deposit at a move-out and amounts owed but not yet due; a plan's dates after a move-out), sent by Ryan 2026-12-29 with K-25 (one Slack message).
- K-28 (account's life part 4: stopping a started refund; a cancelled move-out's refund and deposit; an unserved applicant's deposit; a landlord's deposit through spells; two applicants with leases, law), sent by Ryan 2026-12-29 as its own five-question Slack message.
- **K-29 (collections part 1: a payment counted as made before a cut-off but recorded after; when Texas's five working days start; whether the notice may overlap them; whether a plan or medical hold stops the notice; plus money's four open Kyle questions to ride along), drafted 2026-12-29 in `decisions.json` only, not sent.**
- K-24 (batch 10, sent by Ryan 2026-12-17). **K-25 (batch 11, two questions from the bills family) is drafted only in `decisions.json` and `bills.md` (SCN-0196 (d), 0198 (c)); no brief.** K-25, K-26 and K-27 were sent by Ryan on 2026-12-29 as one Slack message (seven numbered questions: 1 – 2 bills, 3 fees, 4 – 7 the account's life; question 5 may already be answered by his unpushed batch 3 – 8 file; it also asks him to paste his batch 3 – 9 files if git is fighting him). When he answers, fold each into its scenario, `decisions.json`, the DECISION-LOG and GBM (logged in `wiki-ingestion-pending.md`).

## Not yet done (in order)

1. [ ] **State machines: service orders and the account's life parts 2 – 4 done (2026-12-29).** The account's-life list left: the go-live load of accounts owing (needs opening balances, not built); reconnection after a cut-off (the collections family's); a landlord answering for its tenants' bills (money, Kyle); an owner going to court over a holding. Next: the bills and meters families' lists.
2. [ ] The bills and meters families' own "Not yet written" lists.
3. [ ] Gas family, round 10's small gaps; tax advisor questions (SCN-0163, 0182).
4. [ ] Tax, not yet written (a rise past 2% with an overlapping district; disannexation; a premise with no city status; a use change mid-period; franchise fees after -31).
5. [ ] Weather normalization; exception paths; the persona matrix.
6. [ ] Collections family: **part 1 done** (SCN-0231 – 0234; cut-off rules in `cast.md` §7). Next parts in `collections.md`'s "Not yet written" (a plan's life, late-fee rule changes, medical holds renewed and lapsed, a senior's later due date, an attempted visit, referral and write-off, bankruptcy, Bluebonnet's reconnection fee). When -37 is mirrored, re-check the "(-37)" claims.
7. [ ] One meter across premises with different rules.
8. [ ] The coverage audit against all 135 invariants; then the test strategy (R-15). Tests need a controlled clock.
9. [ ] Fold in Kyle's answers (K-14 … K-29).
10. [ ] `cash.md` SCN-0088 (a) has BB-01's service passing to a new customer in Nov 2026, while `deposits.md` SCN-0009 has BB-01 moving out Apr 2, 2027: use another customer in SCN-0088 (a) (it chains from SCN-0082, 0083, so the new customer takes their figures), with a final bill and status.

## Key decisions (this session)

| Decision | Who | Why |
|---|---|---|
| *replaced* and *under review* on a reading are read, not stored; *disputed* and *voided* stored; the three built readers change their status test | settled by rule (Ryan 10-21, as bills) | round 18's "stored but database-kept" version was the guarded copy the bills decision rejected and put two writers on one field |
| The unreviewed-readings run setting keeps three values: block; skip = the bill waits (never an estimate for a reading in hand); proceed with a warning = the run approves a never-flagged reading | settled by rule (fail toward protection; go-live rule) | changes the schema's own description of *skip*; no utility loses a choice |
| How an installation bounds a correction window is unchanged (a2 §4.3) | — | round 18 invented a rule; the core's rule already handles a re-set meter |
| An order's finish record (shut off? more work?) is stored and names one follow-up; *requires follow-up* read; completion one checked step, consequences entered as they arise | settled by rule | reading the need from an open child alone let a leak check close with the gas off and nothing showing it; all-or-nothing application held a final reading (and a refund) back on one missing charge |
| Which time makes a visit "after hours" is each utility's setting, no default (Bluebonnet: the customer's requested time) | go-live rule | the tariff does not say; the first draft charged a customer for the utility's own lateness |

## Failed approaches (don't repeat)

- **Settling a fee's meaning by "this stream's reading"** (round 22's SCN-0213 duplicated SCN-0140, already with Kyle): grep earlier families for the same fee before writing one.
- **Inventing a money rule inside a state-machine proposal** (round 18's "the correction window runs from the first installation in an uninterrupted run"): point to the existing rule (`a2-rules-for-the-core.md`) instead, or mark it for Kyle.
- **Claiming a gap from one reader without checking the guard after it** (round 19's "a voided label lets a third estimate past the cap": the approval checks the stored streak anyway). Follow a refusal path to its end before writing "today accepted".
- **Inventing a reading-level check that pre-empts an existing bill-level one** (it made `bills.md` SCN-0196 impossible): check earlier families before adding a utility setting.
- From earlier sessions: hitting a given figure by inventing figures; deposits posted more than twelve bills earlier; citing a built check from an inventory without grepping the live file; settling a utility's own policy or its default by rule; stretching a law's exception; rewriting `decisions.json` with `json.dump`; zsh word-splitting loops.

## Warnings

- Before claiming something "built" or "refused", find the guard in `sql/tu.sql` (last definition wins). Inventories go stale: -34 and -35 changed bills after `bills.md` was written.
- Kyle can name a file in Slack before it is pushed: check `gh api repos/rmoultrup-Altteri/gas-billing-memory/commits` and its contents API before saying it exists.
- `git pull --rebase` before committing to DECISION-LOG: other streams add entries at the top at the same time (a conflict happened 2026-12-29; keep both, newest first).
- Reviewers: Opus and Fable as background agents told to write the report to a file (explicitly requested); Codex via `PATH=~/.nvm/versions/node/v24.15.0/bin:$PATH codex exec -s read-only -C <repo> -o <report> "<prompt>" < /dev/null > log 2>&1 &`, waited on with a background `until [ -s report ]` loop.
- One decision per message to Ryan, in prose, with one worked example and a recommendation; settle bookkeeping by rule; money, law and rule conflicts to Kyle.

## Resume

1. `git pull --ff-only`; GBM fetch; check GitHub for Kyle's two decision files.
2. If they are there, fold them in first (Waiting on Kyle).
3. Ask Ryan whether to draft the Slack message for K-29 (four collections questions plus money's four ride-alongs; draft only, Ryan sends).
4. Otherwise collections part 2 (Not yet done, 6).
