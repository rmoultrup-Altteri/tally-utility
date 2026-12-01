# Opus review — v5.4.2-26 r7 (collections decisions and field verification)

**Date:** 2026-12-01. **Reviewer:** Opus. **Verdict: ready.** One should-fix item (S1). It is a change to the wording of residual R10, not to the code: R10 leaves out one thing that statement order also bypasses. Nothing is blocking, and no sequence I tried puts more than a $5 fee on the account or lets it in by both routes.

The three round-6 items are fixed or recorded. The negative branch now holds a row in a late-fee tree to that tree's own charge, and no writer that should pass is refused. Both figures are now read from one snapshot. I showed this with two sessions: a commit landing between the two reads is not seen by either, where round 6's two-statement shape counted $10 from $5. The new X checks match their labels. The depth mutations fail where the plan says they do.

## Integrity and reproduction (executed)

- The eight frozen md5s match the brief. The brief matches `review-brief-26-r7.md5` (`cdd2443a3862cd21828b49a6057b49c8`).
- I created clone `rv26opus` from `tally` as a TEMPLATE clone and revoked TEMP from PUBLIC, tally_app and tally_core. I strict-applied the frozen r7 patch (`search_path=''`, `check_function_bodies=on`, `ON_ERROR_STOP=1`): exit 0. The second run printed "already applied (collections_decisions exists); nothing to do", exit 0.
- `battery-26-frozen-r7.sql`: **420 PASS**, "battery-26: all checks passed", exit 0. `battery-21-for-26-frozen-r7.sql`: **143 PASS**, "battery-21: complete". `battery-22-for-26-frozen-r7.sql`: **170 PASS**. All exited 0.
- `collections-26-frozen-r7.sh rv26opus`: **35 PASS** (CR1 to CR19), no FAIL and no BROKEN, exit 0. `--selftest`: **28** `ok` cases, "selftest: all cases pass".
- Not run, as the brief requires: `mutations-26.py`, `fill-manifest.py`, `tests/ci.sh`. I did not run `migration-26.py` either, because it creates fixed-name databases.
- **Hand mutations of the walks' depth, in my own clone only.** I replaced the one function body, ran the frozen battery, and restored the body. Afterwards the md5 of each restored body matched the frozen one, and the unmutated battery passed 420 again. The race script leaves committed fixtures that collide with the battery, so I recreated the clone first and ran the races again on it (35 PASS). Results are under item 3 below.
- Probes ran as tally_app on new bills, decisions and $5 charges, built on the race script's committed tenant. Each probe is one transaction ending in ROLLBACK. Each statement sits inside a `DO … EXCEPTION` block that prints its SQLSTATE and message. The snapshot probe needed committed fixtures, which is harmless in a clone that is then dropped. Scripts and outputs are in `/private/tmp/claude-501/-Users-ryanscomputer-code-tally-utility/f287cc8d-f0ae-401d-91ad-eaf27e325746/scratchpad/opus-r7/probes/` (`p7.sh`, `p7.out`, `p7b.sh`, `p7b.out`, `snap.sh`, `snaprun.sh`, `snap.out`), with `mut.sh` and `mut-*.log` one level up. The clone is dropped. I did not read `fable-r7.md`, `codex-r7.md` or `codex-r7-probes/`.

## 1. Round-6 findings

| # | Round-6 finding | Status in r7 |
|---|---|---|
| Plan 1 / my S1 | A positive row whose parent comes later in the same INSERT skips -26 | **Recorded as R10** (Ryan's call). The record is true about money but incomplete (S1). |
| Plan 2 / my N2 | A negative row in a late-fee tree may name an ordinary charge | **Fixed** (executed, below). |
| Plan 3 (Fable S1) | The walks' sign and depth had no checks | **Fixed**: X3 to X6. Each mutation fails at its named check (executed for depth, read for sign). |
| Fable N5 | The two figures were read in two statements | **Fixed** (executed with two sessions, below). |
| Codex N3 | W3g was refused by a different rule than its label named | **Fixed**: W3g relabelled, W4g added. Both are right (read). |
| My N3 | R9 left out the billed-on-a-line case | **Fixed**: R9 names it. |
| My N4 | A write-off at depth 1000 can never be recovered | **Recorded** in R7. |
| My N5 | The header printed R8 before R7 | **Fixed.** |

### Item 2: the negative branch (executed, `p7.out` A0 to A6)

| Probe | Result |
|---|---|
| A1: −1 under K1's posting, naming K2 (another late fee) | Refused 23514, "names that charge or none" [A15] |
| A2: −1 under K1's posting, naming CO (an ordinary charge) | Refused 23514 [A15] |
| A3, A3b: a write-off of K1's posting naming K1, and its recovery naming K1 | Admitted |
| A3c: that recovery taken back, naming CO, deep in K1's tree | Refused [A15] (the root is found at any depth) |
| A4: an ordinary +10 entry naming CO, and −4 under it naming CO | Admitted (a row outside any late-fee tree naming an ordinary charge passes) |
| A5: −1 under that ordinary entry, naming K2 | Refused, "charge … is a late fee" [A15] |
| A6a, A6b: −1 under K2's posting, with reference type `adhoc_charge` and no id, or with type `invoice` | Admitted (neither names a charge) |

**No writer that should pass is refused.** `void_invoice` (the last body in `tu.sql`) writes `void_reversal` rows under reference type `invoice_void`, which never reach the charge test. -24, -27 and -28 to -30 write no ledger rows (grep). Battery-21 (143) and battery-22 (170) pass. A late-fee tree's own rows naming its charge still pass: X2b, A3 and A3b.

### The two figures in one statement (executed with two sessions, `snap.out`)

The setup was a $5 fee written off and recovered, then committed: 5 stands, 0 written off.

```
A: SELECT written_off(K), pg_sleep(4), written_off(K), net(K)
B (during A's sleep): takes the recovery back, commits

A1 one statement:   off_before=0.00 off_after=0.00 net_after=5.00   (one snapshot: total 5)
A1 next statement:  net=0.00 off=5.00                               (B's row now seen: total 5)
A2 round 6's shape (two statements in a plpgsql block, B commits between):
                    net=5.00 off=5.00 sum=10.00                      (over-count)
```

Every helper on the path is STABLE SQL: `collections_late_fee_net`, `collections_late_fee_written_off`, `ledger_entry_remaining` and `ledger_tree_ids`. A STABLE function runs on the snapshot of the statement that called it, so `SELECT net, off INTO` reads one snapshot. The SET clauses on those functions do not change this. The A2 line reproduces Fable's round-6 note: a guard reading the two figures in separate statements would have refused a row it should admit. Only the bill-line and status checks after it are separate statements, and every writer that could change those takes the charge's lock.

## 2. R10: what out-of-order rows can reach (executed, `p7.out` B0 to B7)

To recap the mechanism: within one multi-row INSERT, a row's BEFORE trigger sees only the rows listed before it. A row naming an entry listed later in the same statement therefore finds no tree, and -26 does not judge it.

| Probe | Result |
|---|---|
| B4: one INSERT with three restorations (+5 each) naming a take-back listed last, each restoration written off | Admitted. **0 stands, 15.00 written off from $5.** A recovery of 5.00, or even 0.01, refused [A13]. Line refused [A14]. Repost refused [A13]. |
| B5: a line is live (the fee was taken back first). Out-of-order pairs try to raise what stands | +5 naming a −5 under the posting: admitted, net unchanged at 0. Two +5 under one −5: refused by -23's cap. A −5 naming a negative row: refused by -23's sign rule. A restoration of the take-back judged in the same statement: refused [A14]. What stands stays 0. |
| B6: two postings (the first taken back, the second standing). Out-of-order rows in the first posting's tree | Net unchanged (5), or refused [A13]. |
| B7: a recovery listed before its write-off (-22's R9c shape) | Admitted. 5 stands, 0 written off, which is correct. Line refused [A14]. |

**Why nothing worse than R10's statement is reachable (reasoned, consistent with every probe).** -23's sign rule means a row naming a later row is a positive row under a new negative entry, or a negative row under a new positive one. -23's cap runs after the statement and sees every row of it. It keeps every new negative entry's subtree at or below zero, so out-of-order rows can never raise what stands. A positive row that does raise it names an entry already visible, and -26 judges it. Since -23 keeps what stands at 0 or more and what is written off at 0 or more, both figures are 0 whenever their sum is 0. So the bill-line guard (sum must be 0) and a repost (sum at most 0) only open when nothing stands and nothing is written off. What out-of-order rows can do is make the written-off figure too high (and with it the sum). That is the state R10 describes, and it fails closed. B4 shows the written-off figure has no ceiling: k restorations give k × $5. "Above its amount" covers that.

## 3. The tests

- **W3g, W4g (read).** W3g's one-cent posting is refused by "a late fee posts its charge at its amount", as its new label says. In W4g, -23's cap admits the one-cent restoration: the take-back has nothing restored under it yet, and the posting's tree would still be above zero. -26 refuses it on the charge's bound, as its label says.
- **X0 to X6 (read, and traced).** Each check matches its label. X1d's second restoration is refused by -26: 0 stands + 5 written off + 5 > 5, while -23 would admit it. X3d is refused only by -26: -23 admits a +2 under the recovery of a positive write-off. X4b: WN4 sits six levels down beneath a positive write-off. X6b's row is five levels beneath WX5 and is admitted because it adds nothing. A row that added 5 would be refused (5 + 5 > 5).
- **M225 named at X1d: agree (executed).** With the down-walk bounded at 3, the battery's first failure is X1d ("accepted", 383 PASS before it). X1d's write-off XW1 is at depth 4, and X1d comes before X5b.
- **Depth, executed by hand.** Down-walk `< 3`: first failure X1d. Down-walk `< 4`: X4b. Up-walk `< 3` (M226) and `< 4`: X6b. **Up-walk `< 5`: every behaviour check passes**, and the mutation is caught only at S10a, the invariant's body fingerprint (N1).
- **Sign, M223 and M224 (read).** Under M223, X3d's +2 counts as beneath a write-off, adds 0 and passes, so X3d fails. Under M224, the down-walk stops at WX4 and misses WN4, so X4b reads 0 written off and fails.

## 4. Residuals

R1, R6, R7 (with the depth-1000 line), R8, R9 (with the billed-on-a-line case) and R10 are none of them blocking. R7's depth-1000 line is true: in my round-6 probe the recovery would be row 1001, which -22's lineage bound refuses. R9's added case is accurate. R10 is true about money (above) but incomplete (S1).

---

## B — blocking

None.

## S — should fix

### S1. R10 should also say that the tree's-own-charge rule is not applied to such rows (executed)

**What happens.** Round 6's item 2 was that a row in a late-fee tree should name that tree's charge or none. r7 fixes it for rows judged in order. A row naming an entry listed later in its statement finds no tree, though, so it falls to the "outside any late-fee tree" test, which refuses only a late-fee charge. So:

```
K3 posted (P3), taken back (T3)
B1 one INSERT: +5 naming CO (ordinary charge), naming n (listed later); n −5 under P3     ADMITTED
B2 one INSERT: −5 naming CO, naming y (listed later); y +5 restoring T3                   ADMITTED
B3 the same as B2, but the −5 names K3 itself                                             REFUSED [A15]
```

So with the statement in that order, a row in K3's tree can name an ordinary charge, positive or negative. No money moves (K3 holds 0), but a ledger reader that goes by `reference_id` would attribute the row to the wrong charge: the very thing r7 item 2 closed. B3 also shows that R10's "-26 does not judge it" is not quite true: a row placed like that is refused when it names the late-fee charge itself (fails closed).

**Fix (wording only).** In R10, after "-26 does not judge it", add: "neither its bound nor the rule that a row in a late-fee tree names that tree's charge [A15] is applied, so such a row may name an ordinary charge; one naming a late-fee charge is refused." The contract already written (an entry before any row naming it, history loaded oldest first) closes this case too. No code change and no new test are needed.

## N — notes

- **N1. The behaviour checks pin the up-walk's depth only up to 4** (executed). With the up-walk bounded at 5, all behaviour checks pass, and only S10a's body fingerprint catches it. The down-walk is pinned only up to about 5 by X4b. The fingerprint does pin the exact body, and my round-6 probe checked a write-off at depth 1000 by hand, so this is enough. I record it so nobody reads X5 and X6 as tests of 1000.
- **N2. A charge reference type with no id is treated differently by sign** (executed, `p7b.out` N1; `p7.out` A6a). A negative row in a late-fee tree with reference type `adhoc_charge` and no id is admitted. A positive one is refused with "names charge no charge — … names that charge or none". This dates from round 6's positive branch. It fails closed and no writer produces it. If the positive test is ever touched, `NEW.reference_id IS NOT NULL AND …` would make the two branches agree and the message read true.
- **N3. The negative branch now walks up the tree** (`ledger_tree_root`) for every reversal naming an ordinary charge, not only for ones naming a late fee. That costs one indexed walk per such row, bounded at 1000. It is negligible, and needed so the branch can find a late-fee tree whatever charge the row names.
- **N4. The written-off figure has no ceiling under R10** (B4: $15 from $5 with three restorations; any multiple is reachable). This is within "above its amount". It is worth one word in R10 ("any amount above it") so a reader of `collections_late_fee_written_off` knows the figure is unbounded, not merely off by one fee.
