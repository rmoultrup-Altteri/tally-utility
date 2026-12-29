# Fable review — v5.4.2-36 r4 (2026-12-29)

Frozen files checked first and again at the end: `patch-36-frozen-r4.sql` md5 a793c24173a4abab262715376daa3c35, `battery-36-frozen-r4.sql` md5 13c4bef54d86f22e3e3ef43d1d169f43. Both match the brief.

## Verdict: not yet

The rule itself is implemented as written. My own model of it (written from the brief, the header and the decision log) agrees with the functions on every one of 146,500 request-and-bill pairs and 58,600 bills over random families, and the late-fee guards differ from -35's by exactly one statement each. I found no wrong day and no wrong fee inside the stated rule.

It is "not yet" for four things that each change the frozen bytes or the header, none of them a wrong answer for an ordinary family:

- S1. Under row security, the delay reader now reads the whole `invoices` table twice more on every call. For the app's role the cost grows with the number of bills in the database; -35's did too, but less.
- S2. The search for the first bill sent stops 64 levels below the original without saying so, and then names a wrong bill.
- S3. The header's lists of gains and losses, and its "never better, never worse" sentence, leave out the family whose original was only held and went out after its copy. There the original itself loses a delay, and can carry a higher late fee, than under -35.
- S4. A bill loaded as issued with no sending on record took no late fee recorded after go-live under -35. Under -36 one reprint of it makes it, and the reprint, take a fee recorded after the customer had the bill.

## Blocking

None.

## Should fix

All runs: clone `a` is `tally` as cloned (-35), clone `b` has the frozen patch. T is today (UTC), December 29 in my runs. Scripts are in `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/`.

### S1. For the app's role, every read of a delayed due date now scans all bills, four times

**What happens.** `due_date_delay_bill_day()` joins `invoices` on `fi.id = invoice_lineage_first_issued(i.id)` and on `fq.id = invoice_lineage_first_issued(q.invoice_id)`. For a role under row security (`tally_app`, `tally_core`), PostgreSQL will not use an index for a join condition that passes a column to a function that is not leakproof. So each of the two new joins builds a hash of every row of `invoices`, calling the two row-security helpers on each row. -35's two joins on `invoice_lineage_root()` have the same shape; they stop at the first match, so they cost from nothing to a full scan depending on where the bill lies in the table. The owner is not affected (index scans).

**Measured** (20 calls, one tenant, families of three bills; the bills asked about are the last stored):

| bills in `invoices` | -35, app | -36, app | -36, owner |
|---|---|---|---|
| 6,000 | 26 ms a call | 104 ms a call | 0.4 ms a call |
| 18,000 | 74 ms a call | 313 ms a call | 0.5 ms a call |

With the bills asked about stored first, -35 costs 1.5 ms a call at any size and -36 costs 24, 91 and 234 ms at 1,500, 6,000 and 18,000 bills. One call logged 24,240 nested statements on -36 against 172 on -35 (auto_explain). At 200,000 bills a single read by the app would take about 3.5 seconds; `invoice_due_date_as_of()` makes one such call for each accepted request of the customer.

**Reproduce.** `perf-late.sql` (and `perf.sql` for bills stored first) with `-v M=2000` or `-v M=6000`, on each clone; `plan.sql` for the plan.

**A fix I measured, not reviewed.** Work out the four ids first, in a materialised subquery, and join on the stored value (`fix.sql`): 20 calls by the app at 18,000 bills take 30 ms in all instead of 6,101 ms, with the same 20 answers. It also removes -35's two scans. It needs the full battery and chains-36 before it is trusted.

**Ask.** Fix it in this patch, since the patch adds the two unconditional scans; or record the cost as a known limit with the size at which it matters. Outside the patch's scope, same cause and same fix: -35's two joins on `invoice_lineage_root()`.

### S2. The search stops 64 levels down without saying so, and then names a wrong bill

**What happens.** `invoice_lineage_first_issued()` walks down from the original while `f.n < 64`. A bill 65 or more levels down is never looked at. `invoice_lineage_root()` refuses such a chain only when asked about a bill that deep; asked about any shallower bill of the same family it answers, and the walk down then silently leaves the deep bills out. The comment in the body ("the depth is invoice_lineage_root()'s, which refuses a longer chain") is true only for the deep bill itself. Nothing refuses a chain of that length when it is written (`check_reversal_chain_depth()` logs an event from depth 4 and admits it).

**In plain terms.** A chain of 66 bills, of which only the last (65 levels down) went out, five days ago; a second copy of the original went out yesterday. Asked from the original or from the second copy, the first bill sent is "the second copy, yesterday". Asked from the deep bill, the function raises. With the bill sent five days ago at 64 levels, every bill answers correctly.

**Reproduce.** `deep.sql` with `-v D=65` (wrong, silently) and `-v D=64` (right), on clone `b`.

**Ask.** Raise when the walk reaches the limit, as the walk up does, so the answer is either right or refused. A chain that long is not expected; a silent wrong bill for the delay and the late fee is still the worse of the two failures.

### S3. The family whose original went out after its copy: gains and losses the header does not list

**What happens.** The guards admit a copy of a bill that is only held, and the held bill may go out later (the battery's C19 does this). The first bill sent is then the copy, and the original is read as a correction of it. That follows from "first means first in time" in the decision log. But the header says three things that are not true of this family:

- "chains-36.sql: over random families the answer is the one -35 gives for the same bills without those that never went out: never better, never worse." Here no bill was left unsent, and the answer differs from -35's. chains-36 passes because its twin re-roots every family on the first bill sent; it asserts the rule against itself, not against -35 on the same bills. Its line X3 covers only families whose original went out first (1,588 of 19,559 bills at N=5000).
- The lists a to h all begin "a $100 bill is cancelled unsent". None describes the held original.
- Part 3: "A bill whose original went out first is judged as before" is true, but nothing says what happens to an original that went out second.

**The delay, in plain dates.** The customer has a standing request on the bill of December 19. A bill dated December 21 is held. A copy dated and sent December 24 goes out. The end of the extra time was recorded December 23. The held bill goes out December 27, printed due January 5.

| | the original (dated December 21) | the copy (dated December 24) |
|---|---|---|
| -35 | January 15 (delayed) | January 18 (delayed) |
| -36 | **January 5 (as printed)** | January 8 (as printed) |
| an ordinary bill dated December 21, sent December 27 (by -35's rule; not run separately) | January 15 (delayed) | |

The copy's loss is the header's case f. The original's is not listed: a bill that did go out, dated before the end, loses the delay because a copy with a later date went out before it.

**The late fee.** The city's fee is 5% until 36 days ago and 10% since. A bill dated 40 days ago (5%) is held. A copy dated and sent 30 days ago goes out. The held bill goes out 20 days ago.

| | fee accepted on the original and on the copy |
|---|---|
| -35 | 5% (the original's date) |
| -36 | **10%** (the copy's date); 5% is refused |

With the dates the other way round (copy dated in the 5% days, original in the 10% days) -36 gives 5% where -35 gave 10% (my case E4).

**Reproduce.** `cat prefix.sql held.sql | psql …` on each clone (G1 the delay, G2 the fee; `prefix.sql` is the frozen battery's lines 1 to 425, 506 to 522 and 617 to 624). `lf-cases.sql` has E4.

**Ask.** One paragraph in the header for this family with both examples, and the "never better, never worse" sentence limited to what chains-36 shows. A named check for the original's own reading (C19 reads only the copy) and one for its fee. The 10% case charges a customer more than the date on the bill they hold would; it follows from the rule, but it is a question of where money ends up, so say in the decision log that it was settled by rule or put it to Ryan.

### S4. A loaded bill with no sending on record: one reprint opens it to a fee recorded later

**What happens.** The header keeps -35's reading that a bill loaded as issued without `first_issued_at` "is taken for one that never went out", and says that where no bill of the family has a sending on record the answer is -35's. Under -35 that reading was safe for the customer: no fee recorded after go-live could be taken on such a bill or on any copy of it. Under -36, as soon as one copy of it is issued in the ordinary way, the copy is the first bill sent: its date picks the fee, and a fee recorded before the copy went out is accepted, on the copy and on the loaded bill itself.

**In plain dates.** A bill dated 40 days ago is loaded as issued, with no sending on record. The city records a 10% fee 35 days ago. A reprint dated and sent 30 days ago is issued.

| | 10% fee on the loaded bill | on the reprint |
|---|---|---|
| -35 | refused (no tariff in force and on record) | refused |
| -36 | **accepted**, governing date 30 days ago | **accepted** |

A correction (as opposed to a copy) of such a bill is refused by the snapshot guard, so only copies are affected.

**Reproduce.** `cat prefix.sql lf2.sql | psql …` on each clone (E1).

**Ask.** Either say so in the header and in the application contract for loads (a load must set `first_issued_at`, or a later reprint decides the fee), or keep -35's answer where the original is in an issued status with no sending on record. Unlikely in practice; the direction of the failure changed, which is why I list it.

## Notes

- **N1. Breaks the frozen battery catches only by fingerprint.** Of 23 breaks of my own, 17 are caught by a named battery check (the walk starting at the bill asked about; a cancelled copy passed over; first by date; the last bill sent; every break of the named side; both fallbacks; the fee's sent and day read from the bill or the original). Six fail only the fingerprint in battery-36:
  - of bills sent at one instant, the one dated first before the nearest to the original; and the farthest from the original: chains-36 X1 catches both;
  - the walk stopping two levels down: chains-36 X1 catches it; the battery has no family deeper than two levels below the original;
  - only bills of type `duplicate` followed below the original: nothing catches it. chains-36 builds every family from duplicates, and the battery's only correction in such a family sits below the first bill sent. I could not build a family through the guards where it matters (a correction cannot replace a bill never sent), so this may be an equivalent break; a `final` or `credit_memo` naming a bill is not exercised anywhere;
  - the fee's day taken from the day the first bill went out, or the earlier of that and its date: battery-36 does not see it (every first bill in section D is dated the day it went out); battery-35 does (D1c, D9e).
- **N2. chains-36 and the guards.** Its families are trees of duplicates of one customer at one premise, written with triggers off. Mine added bills of another customer and another premise inside a family, bills with both, one or no service line, chains of up to 30, whole families unsent, three requests a customer naming bills of any family, and instants at 00:00:00, 00:00:30, 12:00, 23:59:30 and 23:59:59.999999 UTC. No difference from the model. The author's generator is sound for what the header's rule says; its twin is the issue in S3.
- **N3. The first bill can change after it was read, in one narrow case (read, not run).** `first_issued_at` is the issuing transaction's start. Two copies of one unsent bill issued in overlapping transactions can commit in the other order, so a read between the two commits sees the later-stamped copy as first, and a read after sees the other. The days differ only if the two copies bear different dates. -35 had no such case because the original was fixed.
- **N4. The other readers of `invoice_lineage_root()`** are `calculation_snapshot_coordinate_violation()` and `validate_calculation_snapshot()`: both use it for the one-live-correction rule and its lock, neither asks when a bill went out. I agree with the author. The other readers of `first_issued_at` (the request guard's date test, disputes, communications, applications) read the bill's own sending, which is what they mean.
- **N5. What I saw of this round.** The session's opening context showed the latest commit message, which says that Codex's round-4 verdict is "not yet" and that the search stops at 64 levels. I had that in view before I read the function, so S2 is confirmed by me, not found independently. I also saw the file names `opus-r4.md`, `codex-r4.md`, `codex-r4.final.md`, `codex-r4.log` and `codex-r4-probes/` in listings and `git status`. I opened none of them, nor CHANGELOG.md, HANDOFF.md or `handoffs/`.

## The five questions

**1. Is a bill's day and due date always what -35 gives for the same bills without those that never went out?** For a family whose original went out first, yes: 2,230 such pairs and their due dates identical on the two clones, same data. For a family with bills never sent, the function equals my model, which is that rule. For a family whose original went out after its copy, no (S3): the twin in chains-36 is the rule's own re-rooting, so it cannot show this. The generator leaves out nothing the function gets wrong; what it leaves out is in N2.

**2. `invoice_lineage_first_issued()`.** One bill, and the right one, on 58,600 bills in about 10,000 families (trees, chains and stars; 1,495 families whose two earliest sendings are of one instant; 5,942 whose first is not the original; 3,370 with nothing sent), except past 64 levels (S2). Bills of other types that name a bill are followed like any other, which is what the rule says; no test uses one (N1). Row security: as `tally_app` for the tenant's operator, the same first bill as the owner on all 3,062 bills of one run; another tenant's operator sees none. Cost: the function alone is cheap for the app's role (0.3 ms a call); the way the reader joins on it is not (S1).

**3. Late fees.** A bill whose original went out first gets -35's answer: the two guards differ from -35's by one statement each (compared from the catalogue), and my control (E2) reads the same on both clones. On a copy, and a second copy naming the bill never sent, the day and the sending are the first copy's (E5: a fee recorded between the two copies is refused on both; D6 and D7). A consolidated bill and its children: read only; the lines that gather the children's services are -35's, and the family read is the consolidated bill's own. A fee that -35 refused and -36 takes, beyond the intended one: S3 (10% on an original dated in the 5% days) and S4.

**4. Other readers of `invoice_lineage_root()`.** None has the fault (N4).

**5. Header, comments and COMMENTs.** Examples a to h are each right as stated. The list is incomplete, and one sentence too broad, for the held original (S3) and the loaded bill (S4). The body comment on the depth is wrong (S2). The COMMENTs on the four functions and the table say what they do.

## What I ran, and what I only read

Executed, on two clones (`rv36r4fable_a` as cloned, `rv36r4fable_b` with the frozen patch; TEMP revoked on both; both dropped at the end): strict apply, and the patch applied again 3 times leaving a passing battery; the frozen battery, 48 of 48; `build-invariant.py --check`, exit 0; `chains-36.sql` at N=5000, X1 to X4 pass; my generator and model (`fam.py`), seeds 1, 2, 3, 7 and 11; the same data on both clones for the comparison with -35; the app-role read of the first bill; the depth cases; six late-fee and delay cases through the real guards on both clones (E1, E2, E4, E5, G1, G2); 23 breaks against the frozen battery, six of them also against chains-36 or battery-35; the timings and the plan in S1, and the measured alternative.

Only read: part 1 (the two dry-run guards; unchanged since r1 by the diff); `mutations-36.py` (not run); battery-35 as a whole (run only against two breaks); consolidated bills; the race in N3.

One timing run of mine ran for about four minutes as the app's role before I cancelled it (my own backend, on my own clone); the rest stayed near a minute or under. Nothing was written to `tally`, tu.sql, the patch or the frozen files; no ci.sh, no race script, no commits.

Scratch scripts: `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/fam.py` (generator, model, comparisons; arguments: clone, N, seed, longest family), `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/perf.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/perf-late.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/plan.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/fix.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/deep.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/prefix.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/lf-cases.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/lf2.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/held.sql`, `/private/tmp/claude-501/s/940048420043/scratchpad/rv36r4fable/mut.py`.
