# Fable review: v5.4.2-26 r7 (collections decisions and field verification)

**Date:** 2026-12-01. **Verdict: ready.**

Round 6's three should-fix items are dealt with, and I could not get round any of the fixes. A row filed in a late fee's tree can no longer name some other charge, whatever its sign. The four conditions in the tree walks that had no test last round now each fail a named check when removed (I replayed all four by hand). The two figures the guard adds up are read from one snapshot (I showed it with two sessions). And the shape Ryan chose to leave as a written rule (a row listed before the entry it names, in one statement) does no worse than the rule says where money is concerned: across every sequence I tried, no late fee ever stood for more than its amount, and none reached the account by two routes.

Two things are worth acting on, neither of them a reason to hold the mirror:

- **One condition in the new code has no test (S1).** The new rule for negative rows applies only inside a late fee's tree. If that "only inside a late fee's tree" test were ever dropped, the guard would start refusing ordinary corrections of ordinary charges, on every ledger, and no check in battery-26, battery-21 or battery-22 would notice. The frozen patch gets it right. One battery check and one mutation close it.
- **The written rule describes the stuck state too narrowly (N1).** It says a fee's written-off figure can end above its amount. Three other end states are reachable the same way, all without extra money: $5 standing and $5 written off at once; a write-off recorded against a waived or already-billed fee; and a row in a late fee's tree naming an ordinary charge. The money sentence in the rule is true. The contract written at the mirror should carry the wider wording.

## What I checked and how

- **Hashes:** the eight frozen files and the brief match their md5s. The frozen patch is byte-identical to the live copy.
- **Clone:** `rv26fable` from `tally`; TEMP revoked from PUBLIC, `tally_app`, `tally_core` (confirmed false for both roles); frozen r7 applied strictly (`search_path = ''`, `check_function_bodies = on`, `ON_ERROR_STOP=1`), twice (second run: "already applied; nothing to do"). The installed guard's body md5 is the one the patch pins (`e9fdca68…`). I rebuilt the clone once before the races, because my snapshot probe committed rows. Dropped at the end. I wrote no repository file except this one.
- **Reproduced:** `battery-26` 420 PASS, 0 FAIL. Frozen `battery-21` 143 PASS and `battery-22` 170 PASS with -26 applied. `collections-26.sh` on my clone: 35 PASS (CR1 to CR19), no FAIL, no BROKEN. `--selftest`: 28 cases, all pass.
- **Not run:** `migration-26.py`, `mutations-26.py`, `fill-manifest.py`, `ci.sh`. For the test questions I replaced one function at a time inside the battery's own transaction (so it rolled back with the battery) and recorded the first failing check. That is my own probe, not the mutation runner.
- **Did not read:** `opus-r7.md`, `codex-r7.md`, `codex-r7-probes/`.
- **Probes:** in my own folder, `/private/tmp/claude-501/-Users-ryanscomputer-code-tally-utility/f287cc8d-f0ae-401d-91ad-eaf27e325746/scratchpad/fable-r7/` (`p1.sql`, `p2.sql`, `p3.sql` with `head.sql`; logs `run1.log`, `run2.log`, `snapA.log`; replaced functions `mut-*.sql` and their runs `bat-*.log`). The scratchpad is not durable; say so if you want them copied into the review folder. All ledger probes ran as `tally_app` under `app.user_id`, on new bills, decisions and $5 charges added to the battery's fixtures, rolled back. "net" below is what stands on the ledger (`collections_late_fee_net`), "off" what is written off and not recovered (`collections_late_fee_written_off`).

---

## Round 6's findings, one by one

| Plan item | What it was | State | How I tried to get round it |
|---|---|---|---|
| 1 | A positive row listed before the entry it names, in one statement, is not judged by -26 | **Recorded as a residual (R10), by Ryan's call.** The money claim is true; the description of the end state is narrow (N1) | Executed, runs D to H below: every attempt to stand more than $5, to stand twice, or to stand beside a bill line was refused, by -26 where the entry was visible and by -23's caps where it was not. |
| 2 | A negative row in a late fee's tree could name an ordinary charge | **Fixed** | Executed, runs A1 to A9: refused directly under the posting, four levels down, as a write-off and as a zero row; another late fee's charge refused; the tree's own charge admitted; a bill reference admitted. The one way left is the out-of-order shape of item 1 (runs C1, C4), which R10 covers in general words. |
| 3 | Three conditions in the walks had no check | **Fixed** | Executed: each of the four conditions removed in turn fails first at the check the mutation list names (table under N3). |
| note | The two figures read in two statements (my N5) | **Fixed** | Executed with two sessions (N2). |
| note | W3g's label; a one-cent check with room under the take-back | **Fixed** | Read and run: W3g now matches the message that refuses it; W4g is refused by the amount bound with the take-back holding $5 of room. |
| note | R9, R7 additions; R7 before R8 | **Fixed (words)** | Read. The depth-1000 line matches what I ran in round 6 (a row at level 1001 is refused by the lineage bound). |

My own round-6 items: S1 is plan item 3, fixed. N4 is R10. N5 is fixed. The rest needed nothing.

---

## S — should fix

### S1. "Only inside a late fee's tree" has no check: removed, the guard refuses ordinary corrections and every battery still passes (executed)

**What it is.** The new code for a negative row that names a charge reads the root of the row's tree and asks: is that root a late-fee posting that names a charge? Only then must the row name the same charge. That question is the line

`IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN`

and nothing in the tests depends on it.

**Runs.** I replaced the guard inside the battery's transaction with three variants and ran the whole frozen battery under each.

| Change to that line | battery-26 | What it then refuses that the frozen patch admits |
|---|---|---|
| `IF FOUND THEN` (both tests dropped) | all 402 checks before the invariant section pass; the first failure is S10a, which is only the invariant noticing the body changed. battery-21: 143 pass. battery-22: 170 pass | A $1 take-back under an ordinary charge's ledger row, naming a different ordinary charge (my run B2); a take-back naming an ordinary charge under a plain ledger charge with no reference (B7). Both refused with "it is filed in late-fee posting …'s tree", which is false. |
| `r.transaction_type = 'late_fee'` dropped | the same: 402 pass, then S10a | B2 (the root names a charge, a different one) |
| `r.reference_type = 'adhoc_charge'` dropped | the same: 402 pass, then S10a | nothing new can be built today (a late-fee posting always names a charge), so this half is equivalent in practice |

Under the frozen patch B1, B2, B4, B5 and B7 are all admitted, and a row outside any late fee's tree naming a late fee is refused (B3, B6), as it should be.

**Why it matters.** This is the direction the brief asked about by name ("a row naming an ordinary charge outside any late-fee tree"), and it is the one way r7's change could hurt a writer that has nothing to do with late fees. It fails closed and moves no money, so it is not blocking; but the patch's claim is that every condition has a named check, and this one, new this round, has none. I could not check `ci.sh`'s other batteries (I may not run it), so it is possible one of them covers it; the three ledger batteries I could run do not.

**What to add.** One battery check: a negative row naming an ordinary charge, filed under an ordinary entry that names a different ordinary charge (or none), is admitted. One mutation: the line reduced to `IF FOUND THEN`, caught at that check. No guard change. It changes the battery, the mutation list and the two counts in the header.

---

## N — notes

### N1. The written rule for out-of-order rows (R10): the worst case is what it says about money; the stuck state is wider than its words (executed)

**Runs, each on one $5 charge.**

- *The stated case (D).* Post; then one INSERT listing two +$5 restorations and their two −$5 write-offs before the −$5 take-back they hang under. Admitted: net 0, off 10. After that every positive row for the charge is refused: a recovery of either write-off, even one cent (the amount bound); a fresh posting; a positive row of any type under a write-off; and a bill line for the charge (the one-route rule, because something reads as written off). Nothing lowers the figure either: a negative row under a restoration, under the posting or under a write-off is refused by -23 or -22. So the fee is stuck for good, short of the owner. It fails closed: the customer is never charged the fee again.
- *Recoveries inside the same statement (E).* With both recoveries listed first as well, the statement is refused by -23 (the take-back would hold +$5). With one recovery listed: admitted, **net 5 and off 5**. The tree sums to $5, so the customer owes the fee once; but the books show $5 written off against a fee that stands in full, and that write-off can never be recovered.
- *Two postings (F).* First posting taken back, second standing. Every out-of-order group that would raise the first again was refused: by -26 when its last row hangs under a visible entry (that row is judged at its amount), by -23 when the positive rows exceed the negative entry they hang under. Groups that net to nothing are admitted and change nothing.
- *The other route (G).* Fee billed on a line, nothing on the ledger. A restoration filed parent-first is refused (one route). An out-of-order pair that nets to zero is admitted, net stays 0; one that would net above zero is refused by -23.
- *A waived charge (H).* The same pair is admitted on a waived charge (net stays 0), and a group with a write-off in it leaves **off 5 on a waived charge**.

**Why money cannot go further (read, and consistent with every run).** A row that -26 does not judge is a positive row hanging under an entry written later in its statement. That entry is either negative, and -23 holds its whole subtree at or below zero, so the group adds nothing to what stands; or it is positive and hangs under a visible entry, and then it is itself judged at its full amount, which is the most its subtree can come to. A fresh posting is always judged. So what stands can rise only through a judged row, and a judged row passes only while what stands plus what is written off is within the amount. Out-of-order rows can push that total up (which is the stuck state), never down.

**What R10's words leave out.** None of these is money, and all come from the same contract breach, so this is wording, not a finding to reopen:

1. "A written-off figure above its amount" is one of the end states. Others: $5 standing and $5 written off (E); a write-off recorded against a waived charge (H) or, by the same shape, against a fee billed on a line. The accurate general statement is "what stands plus what is written off can exceed the amount, and a write-off can be recorded where the guard would have refused its restoration".
2. "Its recovery then refused" understates it: every positive row and the bill line are refused, permanently (D).
3. The naming rule is skipped too. A row listed before its entry, in a late fee's tree, naming an **ordinary** charge is admitted, positive (C4) or negative (C1); two such rows sat in the tree at the end of my run. The header's r7 line and the function comment state the naming rule without that exception. A row listed before its entry naming a **late fee**, even the tree's own, is refused (C2, C3), with the message for a row outside any tree, which will puzzle whoever sees it.

I suggest the contract written at the mirror says: one statement never lists a row before the entry it names, **or before any entry above that one**, and names the three effects above. The second half matters: a row whose own entry is visible but whose grandparent is later in the statement is skipped the same way (the root is not found).

### N2. The two figures now read one snapshot (executed)

- Every helper on the path is STABLE in the catalog: `collections_late_fee_net`, `collections_late_fee_written_off`, `ledger_entry_remaining`, `ledger_tree_ids`. A STABLE SQL function reads with its caller's snapshot.
- Two sessions, on a fee posted, written off and recovered (net 5, off 0). Session A ran one statement that returned the two figures twice, the second time after a 6-second pause inside the statement; session B committed a take-back of the recovery during the pause. A read 5 and 0 both times (the second 6 seconds after the first, after B's commit), and 0 and 5 in its next statement. So a statement's two calls cannot straddle a commit.
- The guard's third read, whether the row sits beneath a write-off, is still its own statement. It reads only the entries above the new row, which exist and never change, so it does not matter.
- My round-6 wording stands: under the charge's lock only a negative row can land between two statements, so the old form could over-count and never under-count.

### N3. The tests (executed, by replacing one function inside the battery's transaction)

| Change | First failing check | Named in the mutation list |
|---|---|---|
| Up-walk counts any write-off, not only a negative one (M223) | X3d | X3d |
| Down-walk stops at any write-off (M224) | X4b | X4b |
| Down-walk three levels deep (M225) | X1d | X1d |
| Up-walk three levels deep (M226) | X6b | X6b |
| The negative-row rule only for late-fee charges, round 6's rule (M221) | X2a | X2a |

- **M225 at X1d: agreed.** X1d's write-off is four levels down, and with the walk cut to three the second restoration is admitted, so X1d fails before X5b is reached.
- **How deep the walks are pinned.** The down-walk cut to four levels fails at X4b (its write-off is six levels down). The up-walk cut to four fails at X6b; cut to five it passes, as it must, since five is what X6b needs. Good enough: both prove the walk goes well past the parent.
- **Labels.** W3g now names the check that refuses it. W4g is what it says: the take-back has $5 of room, the charge none, and the amount bound refuses one cent. X1d to X6d each test what their label says; I counted the levels in X5 and X6 (four and five) and they are right.
- Removing the early return for a row naming the tree's own charge is caught early (U2e).
- Putting the two figures back into two statements passes every check. Agreed that it cannot be tested in one session; the invariant's pin on the function body is what holds it.
- The one new condition with no check is S1.

### N4. No writer is refused that should pass (executed and read)

- `void_invoice` is the only function in the schema that writes ledger rows. Its rows are `void_reversal` naming an `invoice_void`, and a table CHECK ties those two together, so they leave the guard at the first test and reach no helper. `tally_void` cannot execute `collections_is_late_fee_charge`, which was already so in round 6; the helper r7 now calls first (`ledger_tree_root`) it can execute.
- Outside any late fee's tree (runs B0 to B7): a row naming an ordinary charge is admitted with or without an entry, positive or negative, under a root naming the same charge, another charge or nothing.
- Batteries 21 and 22 pass unchanged.

### N5. A negative row naming "a charge" with no id is admitted in a late fee's tree; a positive one is refused (executed)

A −$0.01 row under a restoration with `reference_type = 'adhoc_charge'` and no `reference_id` is admitted (A4). The same row with a positive amount is refused as naming "no charge" (A4p). The rule's words are "names that charge or none", so the negative side is arguably right and the positive side strict; either way the two branches disagree. No money. One line whenever the function is next touched.

### N6. A timing check in battery-22 failed once (executed, not reproduced)

In one run of battery-22 with the guard replaced, R10g ("a 200-deep tree … within 30 s") failed on time. The same file passed 170 of 170 on the next run, the whole battery in 5 seconds, and the frozen battery passed twice. Other reviewers were using the same server, so I read it as load, not as r7. Worth knowing if `ci.sh` ever shows it.

### N7. Residuals

R1, R6, R7 (the depth-1000 line is true: I ran that bound in round 6), R8, R9 (the billed-on-a-line case reads right: under the alternative the one-route test would refuse the recovery; not built, so not run) and R10 (N1): none blocking.

---

## Answers to the brief's four questions

1. **Round 6's findings:** item 1 recorded as R10, truly as to money, narrowly as to the end state (N1). Items 2 and 3 fixed. The notes fixed.
2. **What r7 broke:** nothing I could find.
   - *The negative branch:* a row in a late fee's tree cannot name another charge when filed after its entry (A1 to A9); the only way left is R10's shape, for an ordinary charge (C1, C4). No writer that should pass is refused (N4).
   - *One statement, one snapshot:* yes (N2).
   - *R10:* the worst state is a fee stuck with a wrong written-off figure, for good; no fee stands above its amount or by two routes (N1).
3. **The tests:** no new check is weaker than its label. M225 at X1d: agreed. The walks' sign and depth each have a check that fails when the condition is removed (N3). One new condition has none (S1).
4. **Residuals:** none blocking.
