Folder: `~/code/tally-utility-scenarios`. If your working directory is not this folder, stop: this is not your stream's file (see the board, `HANDOFF.md`).

# Handoff: scenarios and test strategy (roadmap P2, gate step 2)

**Generated**: 2026-12-30, evening, at the wrap-up of the thirteenth scenarios session.
**Branch**: `main`, everything pushed. `git pull --ff-only` first, and check GBM `HEAD..origin/main`.
**Status**: 239 scenarios (SCN-0001 – 0239), next free **SCN-0240**. All of Kyle's answers so far are filed in GBM and folded in. Nothing waits on Ryan. Four batches wait on Kyle; none blocks the next work.

## Goal

Write the scenarios the C# core must pass, have Kyle check the dollar figures, and choose how they become tests. Runs beside schema parity (Ryan, 2026-10-29). This stream writes no schema: no `sql/` file, no patch tests.

## Completed this session (2026-12-30)

- [x] Collections part 2, a payment plan's life: SCN-0235 – 0239 (`scenarios/collections.md`; rounds 44 – 46, all three ready).
- [x] Kyle's rulings of 2026-12-02 (batches 3 – 9) folded in (rounds 47 – 49, all three ready).
- [x] Kyle's twelve answers of 2026-12-30 on bills, fees and moving in and out (round 50; Opus's closing check ready, Codex's last three wording points applied but not re-read).
- [x] Kyle's nine answers of 2026-12-30 on cut-offs and pledges (round 51; Opus and Codex ready at the closing check, Fable's four points applied). SCN-0233 was rewritten whole; new cases in SCN-0217 (c), 0234 (e2), 0124 (e), 0125 (d).
- [x] Ryan: a paid-off payment plan protects until a supervisor closes it (R-36, SCN-0235 (c)).
- [x] Three Slack messages to Kyle, each sent by Ryan: 1:44 PM (K-29, answered 2:06 PM), 4:41 PM, 6:25 PM. Text in `application/kyle-brief-2026-12-30-scenario-batch-11.md`.

## Where things are

- `scenarios/README.md`: shape, conventions, file index, next free ID.
- `scenarios/cast.md`: customers up to BB-63, PF-27, GP-39, PL-04; §6 reading settings; §7 cut-off rules and reconnection (**invented**; Gulf Plains restates the Texas row as Kyle read it).
- `scenarios/collections.md`: SCN-0231 – 0239, twenty findings, and the "Not yet written" list at its end (the next work).
- Kyle's words: GBM `application/kyle-decisions-2026-12-02-*.md`, `kyle-decisions-2026-12-30-bills-fees-and-moving-out.md`, `kyle-decisions-2026-12-30-cut-offs-and-pledges.md` (wiki log Sections CI – CK).
- Decisions and whys: DECISION-LOG, the five "2026-12-30 (scenarios)" entries. Reviews: `scenarios/review/2026-12-30-*`.
- Board notes scenarios → money of 2026-12-30: what the answers ask of the schema.

## Waiting on Kyle

Each has a working answer in the scenarios unless said otherwise. When an answer comes: file it in GBM with a wiki-log section in the same edit, fold it in, update `decisions.json`, the DECISION-LOG and the board.

- **K-33** (sent 6:25 PM): (1) does a notice still serve after a freeze, by the Texas rule or only by our margin, passed over its named day? Provisional: no, a new one (SCN-0233 (b), (c)). (2) Confirm: a plan signed after the five working days also cancels a notice (SCN-0236 (e)).
- **K-30, K-31, K-32** (sent 4:41 PM, sixteen questions and a figures check). One has **no** provisional answer: interest on an unserved applicant's deposit at a city that pays none (no scenario reaches it). If Kyle says a signed plan's terms govern (SCN-0238 (c)), **ask Ryan** whether the 2026-12-23 rule (a plan typed late takes the terms of the day it is typed; AC-70) gets an exception for paper.
- **K-24** (Dec 17 batch, the summer turn-off included) and **K-17** (money's credit line, Nov 27).
- Money has one of its own: whether a letter the customer refused counts as returned (built: it does).
- **Counsel, C-04:** two applicants with leases for one house.

## Not yet done (in order)

1. [ ] **Collections, next parts** (`collections.md`, "Not yet written"): a medical hold renewed, lapsed, or with an unsigned agreement; bankruptcy; referral and write-off; an attempted visit; late-fee rule changes; a senior's later due date reaching a notice; Bluebonnet's reconnection fee.
2. [ ] When -37 is mirrored (r10 is reviewed, all three ready, and its mirror waits for Ryan, at this wrap-up), re-check every "(-37)" claim in `collections.md`, `cast.md` §7 and `unmatched-cash-and-pledges.md`, and drop "not mirrored". Its r9 note on the board: a small commercial customer's plan stops a cut-off only by the utility's own rule.
3. [ ] Read the money → scenarios notes of 2026-12-30, and the r9 and r10 plans, against `collections.md` (written against r8). r10: a bankruptcy spends a notice only if recorded since it went out; the Texas notes say the fifth working day after mailing.
4. [ ] The account's-life, bills and meters families' own "Not yet written" lists.
5. [ ] Gas family, round 10's small gaps; tax advisor questions (SCN-0163, 0182); tax not yet written (a rise past 2% with an overlapping district; disannexation; a premise with no city status; a use change mid-period; franchise fees after -31).
6. [ ] Weather normalization; exception paths; the persona matrix; one meter across premises with different rules.
7. [ ] `cash.md` SCN-0088 (a) has BB-01's service passing to a new customer in Nov 2026, while `deposits.md` SCN-0009 has BB-01 moving out Apr 2, 2027: use another customer in SCN-0088 (a) (it chains from SCN-0082, 0083).
8. [ ] The coverage audit against all 135 invariants; then the test strategy (R-15). Tests need a controlled clock.

## Key decisions (this session)

| Decision | Who | Why |
|---|---|---|
| At a city with no dispute rule, a disputed amount stays protected until a decision; day 60 only alerts a supervisor | Ryan (Kyle's rule) | the city controls how long it takes |
| A paid-off plan protects until a supervisor closes it | Ryan | a last payment can still bounce; the delay is the utility's to end |
| The freeze margin (the forecast low) is each utility's own rule; the law row says the high | Ryan (money session) | a law row states only what the law requires |
| A late sending never moves a due date earlier | this stream | "counted from the day sent" alone could have |
| A freeze over the named day spends the notice, provisionally | this stream, K-33 | Kyle's "or other hold"; fails toward the customer |

## Failed approaches (don't repeat)

- **Writing our inference as "Kyle ruled"** (round 51, five places): check what Kyle was actually asked, not only the answer; label the rest "this stream's reading".
- **Telling Ryan from a skim** that Jul 12 needed fixing: SCN-0234 is dated 2027, where it is a Monday. Check the scenario before reporting a correction.
- **Folding against a patch that moved the same day:** -37 went from r7 to r10 in a day. Pull, and read the board, just before the brief is written.
- **Pasting HTML into Slack:** the box stayed empty. Plain text works, numbered "1)" (a line starting "1. " becomes an automatic list).
- From earlier sessions: inventing a money rule inside a state-machine proposal; claiming a gap without following the refusal path to its end; settling a utility's own policy by rule; rewriting `decisions.json` with `json.dump`.

## Warnings

- **Kyle's Slack messages:** draft, load unsent, and Ryan sends, unless Ryan says to send that message. DM `https://app.slack.com/client/T64RFAWHK/D0B0GRDQYLR` in Chrome. Method: find the one `[role="textbox"]` labelled "Message to Kyle Shaffer", stop if it is not empty, focus it, dispatch a `paste` ClipboardEvent with `text/plain`, read it back. Slack renders only nearby messages and the tab can be stale: scroll to the bottom with the mouse wheel before saying what was or wasn't sent or answered.
- Another session may file Kyle's answers first (money did, Section CK): check GBM before filing.
- Before claiming "built" or "refused", find the guard in `sql/tu.sql` (last definition wins).
- Reviewers: Opus and Fable as background agents told to write to a file; Codex: `PATH="$HOME/.nvm/versions/node/v24.15.0/bin:$PATH" codex exec -s read-only -o <report> "<prompt>" < /dev/null`. macOS has no `timeout`.
- GBM has unrelated untracked files (`Clippings/`, `tally-utility-research.zip`): leave them.
- One decision per message to Ryan, in prose, one worked example, a recommendation, no shorthand codes.

## Resume

1. `git pull --ff-only`; `git -C ../gas-billing-memory fetch` and check `HEAD..origin/main`; read the board's notes to scenarios.
   - If Kyle has answered (GBM, the board, or Ryan says so): file, fold and review those first.
2. Otherwise do item 3 above (short), then start collections part 3 at **SCN-0240** with the medical hold's life.
   - Expected: draft, then a brief in `scenarios/review/<date>-collections-10/` for round **52**, all three reviewers.
