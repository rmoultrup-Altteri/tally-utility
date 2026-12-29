# Fable review — v5.4.2-36 r6 (2026-12-29)

Frozen files, checked first and again at the end: `patch-36-frozen-r6.sql` md5 62dd20613ad753ab5342efe23dc7be0a, `battery-36-frozen-r6.sql` md5 9fea0840c0cf5244cac3f84c3a5ced8e. Both match the brief, and each is byte-identical to its working copy.

## Verdict: ready

Nothing blocks and nothing should be fixed in the functions. Round 5's findings are closed, and closing them opened no wrong day, due date or fee that I could find.

- **The rule as written is what the functions do.** My own model (extended from the brief, the header and the decision log, not from the code) agrees with the functions on all 101,700 request-and-bill pairs and 38,975 bills of six random runs, for the owner, the application's role and the core's. Three of the runs alone (the fourth with memos was not counted) include 574 requests naming a credit memo, 428 naming a copy of one, 134 where the memo or copy named went out before its family's first bill (the new CASE), 50 families whose original is a credit memo, loaded bills at every level, and chains up to 140 levels.
- **r6 gives r5's answers** on every family with no credit memo and at most 64 levels, loaded bills included: 72,534 pairs, 27,584 due dates, fee inputs and first bills as the owner; 6,852 pairs each as the application and the core. No difference.
- **No path the patch touches reads the table of bills from end to end as the application**, at 6,000 or 18,000 bills, with custom or generic plans. One late-fee decision takes 7 ms at 18,000 bills.

Five notes follow. Two are about words that say more than the code does, one about cost that now grows with the size of a family, one about breaks that only the fingerprint catches, and one outside the patch.

## Blocking

None.

## Should fix

None.

## Notes

Clones: `a` = `tally` as cloned (-35), `c` = frozen r5, `b` = frozen r6. Scripts are in `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/`. "T+7" is seven days after today, "-10d" ten days before it. `prefix6.sql` is the frozen r6 battery's fixtures and helpers (lines 1 to 425 and the helper functions after them) with two helpers of my own; every script below is run as `cat prefix6.sql <script> | psql …` and ends in ROLLBACK.

### N1. The credit memo a request names still changes its own due date when a bill of its family goes out later

**Words, not a fault in what the customer pays.** The header says of a request that names a credit memo: "a bill of the family that goes out later moves nothing". That is true of every other bill of the customer (the round 5 finding, closed). It is not true of the memo itself, nor of a copy of the memo: those are in the named bill's own family, where the day is always the first bill's.

Steps (`memo6.sql`, case M1): a bill is held, dated -1d. A credit memo naming it is dated and sent -10d. The customer asks on -6d, naming the memo; the extra time is ended on -3d. Then the held bill goes out on -1d.

| | before the held bill goes out | after |
|---|---|---|
| the memo's own due date, r6 | T+15 | **T+5** |
| the memo's own due date, r5 | T+15 | T+5 |
| the memo's own due date, -35 | T+5 | T+5 |
| another bill of the customer, sent -8d, r6 | T+17 | T+17 |
| the same, r5 | T+17 | T+7 |

The memo's day moves from -10d to -1d, which is after the end, so it loses the delay it had. It matters little: a credit memo is money owed to the customer, and r5 did the same. Either narrow the sentence ("moves no other bill of the customer") or keep the memo named on its own day in the same-family branch too. I tried the second as a break (B7 in `mut6.py`): the battery and chains-36 pass with it, so no check pins either reading.

### N2. Three sentences wider or narrower than the bytes

- **Header, part 3:** "A credit memo, or a copy of one, has no first bill: its own date, and only a fee recorded during the setup." True only where the memo is the original of its family, or where no bill of the family it names went out. A memo that names a bill that went out is read by that bill, date and sending: the search starts at the original, and only leaves the memo out of the candidates. My model, which says the same, agrees with the function on every memo of the runs. The function's COMMENT has it right ("is none of them").
- **COMMENT on `invoice_lineage_first_issued()`:** "under row security a condition that calls it reads every bill". The other late-fee guard in this patch, `enforce_late_fee_rules_cited()`, calls it inside a condition and reads no bill end to end (measured: 0 rows; battery D17). It is the `coalesce(…)` around the call that forces the scan. The advice (work the id out first) is still the safe one.
- **COMMENT on `due_date_delay_bill_day()`** is unchanged from r5 and does not mention that a credit memo named counts from itself where it went out before its family's first bill. The header and the body's own comment do.

A smaller point of meaning, for the record: where the request names a **copy** of a memo, it counts from that copy, not from the memo it copies. Steps (`memo6.sql`, M2): a bill is cancelled unsent; a memo naming it goes out -12d; a copy of the memo goes out -10d; another bill of the customer is dated and sent -11d; the request names the copy. That bill stays due T+4 as printed. Had the request named the memo, or had these been an ordinary bill and its copy, it would be reached. It is the header's loss g ("the request names a copy: a bill the customer had before that copy went out is not reached"), applied without the usual step back to the first of the family. Not a fault; a choice nobody wrote down.

### N3. With no limit, cost grows with the size of the family

The walk is linear and cannot loop (a family under a bill that replaces nothing is a tree; a loop is refused by the walk up first). Measured on r6 as the application, with a chain of unsent copies under one sent bill of a customer who has 200 other sent bills and a standing request naming that bill (`deep6.sql`; the chain is written with guards off, after confirming the application's role can write 70 levels through every guard):

| unsent copies in the chain | first bill, one call | due date of one bill | accepting proof (202 bills) | closing the Texas law row |
|---|---|---|---|---|
| 100 | 1 ms | 3 ms | 185 ms | under 1 s |
| 2,000 | 8 ms | 19 ms | 1.8 s | under 1 s |
| 10,000 | 42 ms | 89 ms | 8.9 s | 1.9 s |

Every read of any bill of that customer walks the named family again, so the cost is the family's size times the customer's bills. Nothing ordinary makes such a family; an application loop that copies its last copy would, and it would now slow that one customer rather than stop a state's law row, which is the better failure. Worth one sentence in AC-70. A later patch that refuses the 65th level when it is written (already suggested in round 5) would bound it.

### N4. Breaks only the fingerprint catches

Of 17 breaks of my own on the bytes r6 changed (`mut6.py`), 7 are caught by a named battery check (C20, C24 twice, C29, D18 three times), 1 by chains-36 (X1), 1 by battery-35 (D9e), and 8 by the fingerprint alone. One of the 8 is the alternative reading in N1. The other 7:

- *The walk stops at 65 levels, or at 100, without saying so.* C29 tests exactly 65. A first bill 200 levels down is found by r6 (`hand6.sql`, H1, from the original, from level 64 and from a side copy); a check at a depth well past 65 would pin "however deep".
- *A credit memo that is the original and never went out: its copies are read as bills.* D18 has only a memo that did go out. r6 is right (`hand6.sql`, H5).
- *A memo named counts from its date alone, or from the day it went out alone.* C30's memo is dated and sent on one day. r6 is right both ways (H2: dated -10d, sent -7d; H3: dated -5d, sent -9d).
- *Only a memo itself keeps its day, not a copy of one.* No check names a copy of a memo. r6 is right (H4).
- *A memo named keeps its day only where it is also dated before the first bill.*

chains-36 cannot see the last four: it leaves out every request naming a memo that went out before its family's first bill, since that has no ordinary twin. I ran my model against six of the seven on one seed (`mutfam.py`): it sees four; the 65-level and "day it went out alone" breaks it missed on that seed, which is why H1 to H3 are by hand. A second request in C30 naming a copy of the memo, with the memo dated ahead, would cover three.

### N5. Outside the patch, as on -35

Once a bill 65 levels down has itself been sent, the Texas due-date law row cannot be closed (`deep65.sql`: refused with 23514 on r6 and on -35 alike). The brief lists the refusal as known; this is its reach. The application's role can write the 70 levels that lead there.

## The four questions

**1. Round 5's findings, and the new CASE.**

| Round 5 finding | Closed? |
|---|---|
| A late-fee decision by the application read every bill (Fable S1) | Yes. 0 rows read end to end; 7 ms at 18,234 bills (r5: 902 ms at 6,234). D17. |
| A request naming a credit memo moved another bill's due date when a family bill went out later (Opus S1) | Yes: T+17 before and after, as owner, application and core, held and cancelled variants (`memo6.sql` M3, C30). The memo's own date: N1. |
| The refusal past 64 levels stopped a state's law row (Opus S2, Fable N1) | Yes: no refusal; 65 and 70 unsent levels close the row; a first bill 200 levels down is found. Cost: N3. |
| A credit memo that is the original was the first bill (Codex B1) | Yes, sent or not, for the memo and its copies, in all three roles (50 such families in the runs; H5; D18). |
| Loaded-bill wording (Codex S1) | Yes: header, COMMENT and AC-70 now say "the nearest bill above it that did". |
| The other guard's COMMENT (Fable N4) | Yes. |
| chains-36 lacked cancelled and held bills (Fable N2) | Yes: statuses are now random; the three breaks I named in round 5 are in `mutations-36.py` as M53 to M55. |

The new CASE, by kind of bill named: an ordinary bill, a copy, a loaded bill (it can only be the first of its family where nothing above it has a sending, and then the CASE's comparison is with NULL and falls to the first bill, as r5): unchanged from r5, shown by the r5 comparison. A memo, or a copy of one: counts from itself only where it went out strictly before the family's first bill; equal to my model in all 134 such requests counted and the 868 others naming a memo or a copy of one. A request cannot name a bill with no sending on record (the request guard refuses it), so a loaded memo cannot be named except by a load with guards off.

**2. The same answers as r5** for every family with no credit memo and at most 64 levels: yes, for the owner (seeds 21 and 22: 72,534 pairs, 27,584 due dates, fee inputs and first bills; 2,099 families with a loaded bill), the application and the core (seed 31: 6,852 pairs and 2,699 first bills each, 60 due dates as the application). Against -35 (seed 41, memos and loaded bills included): identical on all 3,987 pairs where both originals went out first and on the fee inputs of all 1,218 bills a fee can be decided on in such families.

**3. Cost for the application's role** (`perf6.sql`; families of three bills for 50 customers with a standing request each; one customer with 202 sent bills):

| at 18,234 bills | -35 | r6 | bills read end to end, r6 |
|---|---|---|---|
| 20 bill days | 430 ms | 15 ms | 0 |
| 20 due dates | 905 ms | 41 ms | 0 |
| one late-fee decision, both guards | 6 ms | 7 ms | 0 |
| a request and its proof accepted (202 bills) | 25.5 s | 97 ms | 0 |
| `payment_due_rule_close_floor()`, owner, 12,000 sent bills of customers with a request | 335 ms | 762 ms | one pass, as -35 |

At 6,234 bills r6 reads 16, 37, under 10, 97 and 265 ms, and r5 the same except the late fee (902 ms). The same with generic plans forced. The close is the one path slower than -35 (about 2.3 times, linear in the bills covered: about 63 microseconds a bill); it is a rare act by the platform.

**4. Header, COMMENTs, AC-70, decision log.** True of these bytes, apart from N1 and N2. The timings in the header are of the right order (mine: 430 ms and 15 ms for 20 calls; 7 ms a decision). "Five function bodies, the invariant that pins three of them, and one new function" holds: `build-invariant.py --check` exits 0 and battery H1 passes on the applied patch.

## What I ran, and what I only read

**Executed,** on three clones of my own (TEMP revoked; all dropped at the end): the frozen patch applied with ON_ERROR_STOP twice on `b`, r5's on `c`; the frozen battery, 64 of 64; `build-invariant.py --check`, exit 0; `chains-36.sql` at N=3000 (11,400 bills), X1 to X6 pass; my generator and model (`fam6.py`) on seeds 1, 2, 3, 21, 31 and 41 against r6, on seeds 21, 22 and 31 against r5, and seed 41 against -35; the model against r5 to see that it finds r5's faults (it does: 1,752 days); the hand cases `memo6.sql` on all three clones and `hand6.sql` on r6; the timings above on -35, r5 and r6, and on r6 with generic plans; the deep families; 17 breaks against the frozen battery, with chains-36 or battery-35 where only the fingerprint failed, and my model against six of them (the frozen patch applied again after each, battery passing).

**Only read:** part 1 (the two dry-run guards, unchanged since r1); `enforce_late_fee_rules_cited()`'s body (unchanged; the diff shows only its COMMENT); `mutations-36.py`; AC-70 and the decision log's -36 entries; the three round 5 reviews.

**Not done:** the author's 55 breaks; ci.sh; any race or two-session test; consolidated bills.

**Not as asked:** two runs of the model with the roles went past a minute (64 and 79 seconds), on my own clone; later ones were kept smaller. Two comparison runs with a pinned clock showed 3 and 7 days differing from my model: the pinned clock was five minutes ahead of the server's, the same runs unpinned show none, and r5 and r6 agreed with each other throughout. Directory listings and `git status` showed the names `opus-r6.md`, `codex-r6.md`, `codex-r6.final.md`, `codex-r6.log` and `codex-r6-probes/`; I opened none of them. Nothing was written to `tally`, tu.sql, the patch or the frozen files; no commits.

Scratch scripts: `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/fam6.py` (generator, model, comparisons; arguments: clone, N, seed, longest family; `--nomemo`, `--plain`, `--roles`, `--v35`; FNOW, FDUMP, FCMP), `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/prefix6.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/memo6.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/hand6.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/perf6.sql` (`-v M=… -v K=…`), `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/deep6.sql` (`-v D=… -v K=…`), `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/deep65.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/mut6.py`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/mutfam.py`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r6fable/q.sh`.
