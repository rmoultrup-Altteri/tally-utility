# Fable review: v5.4.2-26 r6 (collections decisions and field verification)

**Date:** 2026-11-29. **Verdict: ready.**

Round 5's blocking hole is closed, and I could not open it again. What a late fee holds is now counted by where each row sits in the tree, not by what the row is called, and on every sequence I ran the count is right: a recovery taken back, a write-off four levels down, a write-off inside another, a credit written off under a take-back and everything filed beneath that, two postings of one charge, and a chain at the 1000-row bound. No sequence left more than $5 standing from a $5 charge. The four smaller round-5 items are fixed too.

Nothing I found is wrong in the patch's behaviour. The one thing worth fixing before the mirror is in the tests, not the code:

- **Three conditions in the two new tree walks can be removed without any battery check noticing, and each removal lets $7 or $10 stand from a $5 charge.** The battery never files anything beneath a *positive* write-off, and never puts a write-off deeper than the second level, so the conditions that handle those cases are untested. The patch as written gets all of them right (I ran them); the gap is that a later edit could break them silently. That is S1. It needs three or four battery checks and three mutations, and no change to the guard.

## What I checked and how

- **Hashes:** the eight frozen files and the brief match their md5s.
- **Clone:** `rv26fable` from `tally`; TEMP revoked from PUBLIC, `tally_app`, `tally_core`; frozen r6 applied strictly (`search_path = ''`, `check_function_bodies = on`, `ON_ERROR_STOP=1`), twice (second run: "already applied; nothing to do"). The race script commits rows that collide with the battery's fixtures, so I dropped and rebuilt the clone once between them. Dropped at the end. I wrote no file in the repository except this one.
- **Reproduced:** `battery-26` 398 PASS, 0 FAIL. Frozen `battery-21` 143 PASS and `battery-22` 170 PASS with -26 applied. `collections-26.sh` on my clone: 35 PASS (CR1 to CR19), no FAIL, no BROKEN. `--selftest`: 28 cases, all pass.
- **Not run:** `migration-26.py`, `mutations-26.py`, `fill-manifest.py`, `ci.sh`. I read the mutation, battery and race diffs. For S1 I replaced one helper function at a time inside a rolled-back transaction on my own clone and ran the frozen battery's W section under it; that is my own probe, not the mutation runner.
- **Did not read:** `opus-r6.md`, `codex-r6.md`, `codex-r6-probes/`. One process point: the session's scratch folder is shared between reviewers, and another reviewer's output files landed beside mine (one overwrote my first race log). I listed the folder, saw the names, read none of them, moved my work to a private subfolder and re-ran the races there.
- **Probes:** as `tally_app` under `app.user_id`, on new bills, decisions and $5 charges added to the battery's own fixtures, every run rolled back. Each item says **executed**, **read** or **predicted**. In the runs below, "net" is `collections_late_fee_net` and "off" is `collections_late_fee_written_off`.

---

## Round 5's findings, one by one

| Plan item | What it was | State | How I tried to get round it |
|---|---|---|---|
| 1 | The written-off count read labels and signs, so a recovery taken back still counted as recovered ($10 from $5), and a credit written off counted as a negative write-off | **Fixed** | Executed, all right: runs G1, G2, G3, G7, H1 to H3 below. |
| 2 | A row in one charge's tree could name another late-fee charge | **Fixed** | Executed: a restoring row naming another standing late fee, refused [A15]; naming `adhoc_charge` with no id, refused [A15]; a recovery beneath a write-off naming another charge, refused [A15]; a negative row naming another charge, refused [A15] (round 5's rule); naming the tree's own charge, admitted (restoring row, write-off, recovery); naming a bill instead, admitted. |
| 3 | A NaN late fee passed "above zero" | **Fixed** | Executed: NaN refused at insert [A1] for `late_fee` and `penalty`; `Infinity` cannot be stored (the column is `numeric(12,2)`); the amount cannot be changed to NaN afterwards (-23's "fixed from insert"). NaN rows inside a tree: a NaN posting refused [A13]; a NaN restoring row refused [A13]; a NaN recovery beneath a write-off passes -26 (it adds nothing) and is refused by -23's cap. |
| 4 | The K-22 alternative is three terms, not two | **Fixed (words)** | Read residual R9: it names the three terms and says it needs its own tests. Nothing builds it. |
| 5 | Tests and words | **Fixed, with S1 left** | W3 and W4 are the two missing checks; W5 files a row beneath a recovery; CR19 passes on my clone; the self-test count is 28 everywhere; the remedy sentence no longer tells a writer to take the fee lock first. |

My own round-5 items: B1 fixed; S1 (NaN) fixed; S2 (another charge's reference) fixed; N1 is R9; N2 is in R8; N3 is reworded as I asked; N4 is in R7; N5's missing leg is CR19 and M218; N6 corrected.

---

## S — should fix

### S1. Three conditions in the new walks have no check: with any one removed the battery still passes, and $7 or $10 stands from $5 (executed)

**What it is.** The count by position rests on two small walks. The down-walk (`collections_late_fee_written_off`) goes down each posting's tree and stops at a *negative* write-off. The up-walk (`collections_ledger_beneath_write_off`) asks whether a row sits beneath a *negative* write-off. Both therefore depend on a sign test and on walking the whole depth. The battery's W section never files a row beneath a positive write-off, and its deepest write-off sits directly under a posting, so neither the sign tests nor the depth are exercised.

**Runs.** For each change I replaced the one function on my clone inside a transaction, ran the frozen battery's W section (W0 to W9d, 43 checks) under it, and then ran three short sequences. Section U uses only write-offs directly under a posting, so by reading it does not catch these either.

| Change | W section | What it then admits |
|---|---|---|
| A. Up-walk: any `write_off` above counts as "beneath a write-off" (the `amount < 0` test dropped) | 43 of 43 pass | post, take back, write off $2 of the credit, take that back, post again ($5 standing), then a +$2 adjustment beneath the positive write-off: admitted, **$7 standing** |
| B. Down-walk: stops at any `write_off` (the sign dropped from the stop) | 43 of 43 pass | the same tree with a −$2 write-off beneath the positive one: reads **nothing written off**, so a second posting is admitted, and the recovery then makes **$7 standing** |
| C. Down-walk bounded at 3 levels instead of 1000 | 43 of 43 pass | post, take back, restore, write off the restoring row (level 4): reads **nothing written off**; a second posting and the recovery make **$10 standing** |
| D. Up-walk bounded at 3 levels instead of 1000 | 43 of 43 pass | (not run further; W5a's row is exactly three levels beneath its write-off) |

The frozen patch refuses all three sequences, each at [A13] (runs H1c, H2b, H3b).

**Why it matters.** The patch's own claim is that every condition is caught by a named check (216 of 216). These three are not in the mutation list, and they are the conditions the brief asked about by name ("a positive write-off", "a write-off several levels down", "a tree at the 1000 bound"). This is the fourth round whose finding was "the rule held on the row and failed one level down", so the depth and sign of the walks are the part most worth pinning.

**What to add.** Battery checks for: a positive row beneath a positive write-off adds its amount (H1); a negative write-off beneath a positive write-off is counted (H2); a write-off at level 4 is counted and its recovery adds nothing (H3); a row more than three levels beneath a write-off adds nothing. And the mutations A to D against them. A check at the 1000 bound itself is optional: building the chain took 2 minutes 9 seconds on my clone (almost all of it -23's own cap check), so a bound of a few levels is enough to prove the walk goes past the parent.

This changes no guard. It changes the battery, the mutation list, and the two counts in the patch header.

---

## N — notes

- **N1. The count by position, sequence by sequence (executed).** All on one $5 charge each.
  - *A write-off several levels down (G1):* post, take back, restore, write off the restoring row: net 0, off 5. Posting again refused [A13]; a line refused [A14]. Recovery: net 5, off 0. Recovery taken back by an adjustment: net 0, off 5; posting again refused. That take-back restored by a positive `nsf` (three levels beneath the write-off): admitted, net 5, off 0; posting again refused. One cent more recovery: refused by -23's cap.
  - *A credit written off (G2):* post, take back, positive write-off of $2: net 2, off 0. A negative write-off naming it: refused by -23 (only a recovery names a write-off). Its negative recovery: net 0; a line is then admitted, rightly (nothing is held). A +$2 adjustment beneath that recovery counts its amount (net 2). A −$2 write-off of that adjustment: net 0, off 2; posting again refused. Restoring the other $3 of the take-back: admitted (5 held); one cent more refused [A13]. Recovering the $2: net 5; one cent more refused by -23.
  - *Two postings (G3):* first taken back, second posted; $3 of the second written off and $2 taken back: net 0, off 3. Restoring the first by $2.01 refused, by $2.00 admitted (5 held). Recovery of the $3, taken back, a third posting refused, the second take-back's restoration refused, a second recovery admitted, a third cent refused by -23.
  - *At the bound (G7):* a chain of 997 alternating take-backs and restorations, a write-off at level 998, its recovery at 999, the recovery taken back at level 1000: off reads 5 and a posting and a line are refused. A second recovery at 999 with a write-off beneath it at level 1000 (a write-off inside a write-off): counted once (off 5). A row at level 1001 is refused by -23's lineage bound, so nothing sits beyond what the walks reach. Each guard call took about 45 ms at that depth, each helper under 25 ms.
- **N2. Why no sequence can stand more than the charge (read).** What the guard bounds (net plus written off) is exactly the sum of the rows that are not at or beneath a negative write-off. A row added beneath one changes net and written-off by opposite amounts, so it changes nothing; a negative row elsewhere only lowers it; a new negative write-off moves money from one term to the other. Every positive row elsewhere passes the bound under the charge's lock. So the sum never passes the amount, and what stands is that sum minus what is written off. This is also why the second recovery after a take-back is right to admit: it is beneath the write-off, and -23's cap on the write-off's own tree stops it at the write-off's size. I agree with the departure from the plan.
- **N3. Agreement with -23's cap (executed).** In G1, G2 and G3 the count reads "nothing written off" at exactly the point where -23 refuses one more cent of recovery, and never before. The count is `ledger_entry_remaining` of the write-off, the same figure the cap bounds.
- **N4. One shape still reaches the ledger without the tail, adding nothing (executed).** A single INSERT that lists a positive row *before* the negative row it names: when the positive row's trigger runs, the row it names is not there yet, so its tree is not found and the tail is skipped. -23 then caps the positive row at the negative one, so the pair adds nothing. Run J4: with a line on a draft bill and nothing held, the pair (+5, −5) under an old restoring row was admitted (net stayed 0); J5, with the positive row larger than the negative one, was refused by -23. Such a row still may not name another late-fee charge (that test runs when the tree is not found). No money moves; one line in residual R7 would record it. In the ordinary order (negative row first, or separate statements) every positive row passes the tail: executed for rows in one INSERT (two postings of one charge: second refused; a take-back and two restorations: second refused).
- **N5. The two figures are read in two statements (predicted).** The ledger guard reads what stands and then, in a second statement, what is written off. A negative row beneath a write-off (a recovery taken back) or a new write-off takes no charge lock, so one committed between the two reads is seen by the second only: the guard then counts that money twice and refuses a row it should admit, with 23514 rather than a retry code. It can only over-count, never under-count (every positive row holds the charge's lock). Reading both in one statement, as the line guard already does, removes it. Not worth a round on its own.
- **N6. Lock order (read).** Step 3 is true for a posting, a restoration and a recovery (charge's advisory lock, charge's row, then -23's tree lock in its AFTER trigger). The new A15 test before the lock reads only the tree's root, which never changes. The new up-walk reads rows above the new row, which exist and never change, so it needs no lock. The writers paragraph now says what I asked for in round 5: the remedy is to retry the whole transaction, and taking the fee lock ahead is named as wrong.
- **N7. No earlier writer is refused (read; batteries executed).** The new helper is reached only in the restoring branch, after the same lock call `tally_void` already never reaches (its rows name an `invoice_void` and reverse bill charges, not late-fee postings). Batteries 21 and 22 pass unchanged.
- **N8. The tests.**
  - W0 to W9 and S10m each test what their label says. W1e to W1g test the departure (second recovery admitted, repost still refused).
  - U1l now expecting -23's refusal: agreed. By position -26 has no reason to refuse a row beneath a write-off, and -23's rule is the one that fires.
  - M214 named at U1l: agreed. With "by type" put back, -26 itself refuses U1l's adjustment at [A13] before -23's rule is reached, so U1l is the first failure; W5a would follow.
  - M211, M212, M213, M215 to M219 (read): each removes one condition and names a check that depends on it. M215 cuts the up-walk to the parent only; W5a's row is two above that, so it is caught. See S1 for the conditions that have no mutation.
  - CR19 (executed): passes; B is seen waiting on A and is refused [A13], its row absent. M218 removes the row lock, so B would not wait: caught by the "seen blocked" test.
- **N9. Residuals.** R1, R6, R7, R8 (with the one-microsecond tie) and R9: none blocking. R9's three terms are the right three. K-22 stays Kyle's; whichever way he answers, the count by position carries over.

## Answers to the brief's four questions

1. **Round 5's findings:** items 1 to 5 fixed; S1 here is what is left of item 5.
2. **What r6 broke:** nothing I could find.
   - *Count by position:* right through every case the brief lists (N1), and it agrees with -23's cap (N3).
   - *The up-walk:* a positive row beneath a recovery, beneath a positive write-off and beneath a take-back of a recovery all reach the tail; none is wrongly refused. The one shape that skips the tail adds nothing (N4).
   - *The departure:* right (N2).
   - *The tree's own charge:* no row in one charge's tree names another, on any branch; no earlier writer is refused.
   - *NaN, the index check, the plan pins:* fixed; S10m passes; both new walks carry the three plan settings and the invariant's manifest pins them.
   - *Lock order:* true (N6).
3. **The tests:** no new check is weaker than its label; three conditions have no check at all (S1). U1l and M214: agreed.
4. **Residuals:** none blocking.
