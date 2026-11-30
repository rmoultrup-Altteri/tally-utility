# Opus review — v5.4.2-26 r6 (collections decisions and field verification)

**Date:** 2026-11-29. **Reviewer:** Opus. **Verdict: ready** (one should-fix item, S1, which the author may take before the mirror or record as a residual. No money is doubled by it).

All five round-5 items are fixed. I tried to get round the count of what is written off in every way the brief lists, and in several others, and found no sequence of ordinary writes that lets one $5 fee stand more than $5, or reach the account by both routes. One gap is left, and it is narrow. Inside a **single multi-row INSERT**, a positive row whose parent comes later in the same statement skips -26's check. -23's cap still holds the money, so nothing is over-collected. But the patch's own count can then read **$10 written off from a $5 fee**, and that fee can never be recovered afterwards (S1, executed). Nothing is blocking.

## Integrity and reproduction (executed)

- The eight frozen md5s match the brief. The brief matches `review-brief-26-r6.md5` (`cd71743c20d175e18623715116bfbd23`).
- Clone `rv26opus` from `tally` (TEMPLATE). TEMP revoked from PUBLIC, tally_app and tally_core. The frozen r6 patch strict-applied (`search_path=''`, `check_function_bodies=on`, `ON_ERROR_STOP=1`) with exit 0. The second run printed "already applied (collections_decisions exists); nothing to do", exit 0.
- `battery-26-frozen-r6.sql`: **398 PASS**, "battery-26: all checks passed", exit 0. `battery-21-for-26-frozen-r6.sql`: **143 PASS**, "battery-21: complete". `battery-22-for-26-frozen-r6.sql`: **170 PASS**. All exit 0.
- `collections-26-frozen-r6.sh rv26opus`: **35 PASS** (CR1 to CR19), no FAIL, no BROKEN, exit 0. `--selftest`: **28** `ok` cases, "selftest: all cases pass", exit 0. That matches the header's count now (my r5 N1 is closed).
- Not run, as the brief requires: `mutations-26.py`, `fill-manifest.py`, `tests/ci.sh`. I did not run `migration-26.py` either, because it creates fixed-name databases. I read the mutation diff (M198, M205 and M211 to M219).
- Probes ran as tally_app (`app.user_id` = the race fixtures' operator), on new bills, decisions and $5 charges built on the race script's committed tenant in my clone. Each probe was one transaction ending in ROLLBACK, with each statement inside a `DO … EXCEPTION` block that prints its SQLSTATE and message. The K-22 alternative probe replaced the two guard bodies inside its own transaction and rolled back. The scripts are in my scratchpad (`probes/pa.sh`, `pd.sh`, `deep.sh`, `r9.sh`, `nan.sh`). The clone is dropped. I did not read `fable-r6.md`, `codex-r6.md` or `codex-r6-probes/`.

## Round 5, item by item

| # | Round-5 finding | Status in r6 |
|---|---|---|
| 1 | The written-off count read labels and signs (my B1, Codex B1, Fable B1) | **Fixed** (executed, below). |
| 2 | A positive row in one charge's tree named another charge (my S1) | **Fixed.** W7b refuses it [A15]. A row naming the tree's own charge passes (W7c). |
| 3 | A NaN late fee (Fable S1) | **Fixed.** Executed: a NaN charge is refused [A1] (PN2). An amount cannot be changed to NaN later (-23's identity freeze, 23001: PN3). `Infinity` cannot be stored at all (`numeric(12,2)`, 22003: PN1). A NaN restoration is refused [A13] (PN5), and a NaN recovery beneath a write-off is refused by -23's cap (PN6). |
| 4 | The K-22 alternative is three terms (my S2) | **Fixed in words**, and right: I made the three changes R9 names and they hold (N3). |
| 5 | Tests and words (my S3, N1, N2) | **Fixed.** W3 is a partly taken-back posting, written off. W4 is two postings. W6 is nested write-offs. The comment now credits the recovery cap to -23's whole-tree cap. The self-test count is 28. The lock paragraph now covers a write-off or take-back followed by a bill line. |

### Item 1: the count by position (executed)

**Why it is sound.** Call what the charge holds H, which is what stands on the ledger plus what is written off and not recovered. Under r6, H is the sum of every row in the charge's posting trees *except* rows at or beneath a negative write-off. A write-off's own subtree comes out of "what stands" and is added back as "written off", so it nets to zero in H. The up-walk gives a positive row 0 exactly when it sits at or beneath a negative write-off. So for every row checked one at a time, H after the row equals H before the row plus `v_add`, and the bound `H + v_add <= amount` is exact.

-23's cap makes what is left of each negative write-off lie between minus the write-off and 0, and makes what is left of each posting lie between 0 and the posting. From that, **H ≥ what stands ≥ 0** always, whatever order rows arrive in. So a line, which needs H = 0, and a repost, which needs H ≤ 0, are only admitted when nothing stands and nothing is written off. That is the property round 5 lacked, and it holds even in S1's case.

Each path the brief names, executed:

| Path | Result |
|---|---|
| A recovery taken back by an adjustment (W1, my PC) | Written off again: repost refused [A13]. A second recovery is admitted: $5 stands. A third recovery, or restoring the first recovery's take-back, is refused by -23's write-off cap ("would come to 10.00, outside 0 to 5.00"). Taking back the second recovery, restoring the first take-back, then reposting: the repost is refused [A13]. **The departure from the plan is right.** I found no sequence that stands more than $5. |
| A positive write-off (W2, my PA) | Post 5, take back 5, write off the credit (+2), recover that write-off (−2): net 0, written off 0. Restoring the negative recovery (+2, beneath a *positive* write-off only) counts its 2. Repost refused [A13], line refused [A14]. |
| A write-off of a partly taken-back posting (W3) | In the battery; right. |
| Two postings of one charge (W4) | In the battery; right. |
| Nested write-offs (W6) | $3 written off beneath the recovery of a $5 write-off counts once: 2 stand, 3 written off. |
| A write-off several levels down (my PB) | Post, take back, restore, then write off the restoration (depth 4): 0 stand, 5 written off. Line refused [A14], repost refused [A13], and recovery admitted (5 stand). |
| **A tree at the 1000 bound** (my PH, 2 min 24 s) | A chain of 999 alternating rows under a posting, then a write-off at depth 1000. The down-walk reaches it: 0 stand, 5 written off. Line refused [A14], repost refused [A13]. A recovery at depth 1001 is refused by -22's lineage bound. `collections_ledger_beneath_write_off` at depth 1000 is true, and `ledger_tree_root` finds the posting. The bound cannot be passed: -22 allows at most 999 entries above a row, and signs alternate, so a negative write-off can only sit at an even depth. |
| Agreement with -22's write-off cap (now -23's) | Every over-recovery I tried is refused by that cap, and -26's count agrees with it at every step. |

**The up-walk.** A positive row reaches the account without passing the check only through S1's statement order. Beneath a recovery, beneath a positive write-off (PA2) and beneath a take-back of a recovery (W5a), the row passes the check and is counted correctly. Nothing I tried is refused that should pass.

**The tree's own charge (item 2).** The check reads only the tree's root, which is written once, so running it before the lock is right. No earlier writer is refused. The only ledger writer in database code is `void_invoice` (five bodies in `tu.sql`). It writes negative `void_reversal` rows naming an `invoice_void`, which never reach this branch. -24, -25 and -27 write no ledger rows (grep). One asymmetry is left (N2).

**Lock order and the writers paragraph (item 5).** True against every writer I found: the core, `void_invoice`, and -22 and -23's triggers. The new walks take no locks. Every row that raises H takes the fee lock: a posting, any positive row in a late-fee tree, and a positive write-off. Rows that lower H take no fee lock, so a guard that read before such a row committed sees a higher H than is true, and refuses (it fails closed). A write-off leaves H unchanged.

## Tests (read)

- W0 to W9 and S10m match their labels. W1g, W2d and W4f each check the refusal *after* the state changes, which is what round 5 lacked.
- **U1l now expecting -23's refusal: agree.** By position, a row beneath a write-off adds nothing, so -26 has no reason of its own to refuse it, and -23's message is what refuses it. What -26 now does there is shown positively by W5a, which admits the restoration beneath the recovery.
- **M214 named at U1l: agree.** Under M214 an adjustment naming the write-off counts its $5, and -26's BEFORE trigger refuses it [A13] before -23 runs. U1l then sees the wrong message and fails first.
- M211 (r5's body) fails at W1b, M212 at W2b, M213 at W6b, M215 at W5a, M216 at W7b, M217 at W8a, M218 at CR19 and M219 at S10m. I traced each through the patch. Each named check is the first to see the damage (predicted; I did not run the mutations).
- CR19 is a fair test of the restoring branch's `FOR SHARE`. A's status update takes a row lock that conflicts with `FOR SHARE`, and without it (M218) B would read `pending` and be admitted.
- Not covered: S1's statement order, PA (a row beneath a positive write-off's recovery), and the depth-1000 write-off (PH, too slow for the battery; a migration-style check or a note is enough).

## Residuals

R1, R6, R7 and R8 are unchanged in substance and not blocking. R8's added tie (two transactions in the same microsecond) is right: no caller can aim for it. R9 is accurate (N3). None is blocking. In the header, R8 is printed before R7 (cosmetic).

---

## B — blocking

None.

## S — should fix

### S1. A positive row whose parent comes later in the same INSERT skips -26's check. The count then reads $10 written off from a $5 fee, and the fee is wedged. Executed.

**What happens.** `enforce_late_fee_ledger` is a BEFORE ROW trigger. In a multi-row INSERT it sees the rows earlier in the statement, not the later ones. The self-referencing foreign key is checked at the end of the statement, so a row may name a row listed after it. For such a row, `ledger_tree_root(NEW.reverses_ledger_entry_id)` finds nothing, the branch reads "not a late-fee tree", and the row returns before any charge is read. -23's cap runs after the statement and sees every row. It holds the money (the new subtree's top row is negative and is capped against its own amount), but it counts a write-off's subtree as negative, and -26 does not. So -26's own per-row bound, which refuses the same rows written one at a time, is never applied.

```
PD (charge K4, $5; tally_app):
  late_fee posting P, 5.00                                       admitted
  ONE INSERT, in this order:
    g1  +5.00 adjustment naming top   (top not yet visible: skips -26)
    g2  +5.00 adjustment naming top   (skips -26)
    w1  -5.00 write_off naming g1
    w2  -5.00 write_off naming g2
    top -5.00 adjustment naming P                                ADMITTED (-23's caps all hold)
  net 0.00, written_off 10.00                                   ($10 "written off" from $5)
  recover w1 by 5.00                                             REFUSED [A13] (0 + 10 + 0 > 5)
  line of K4, repost of K4                                       REFUSED [A14], [A13]

PE (the same rows one at a time, charge K5):
  post, top -5, g1 +5, w1 -5                                     admitted   (0 stand, 5 written off)
  g2 +5 restoring top again                                      REFUSED [A13]
```

On a waived charge, the same ordering admits a positive restoration [A13 skipped] (PD5: net unchanged, so no money moves).

**What it costs.** No money is doubled or over-collected: H ≥ what stands ≥ 0 still holds, so the line and the repost stay closed. But (a) `collections_late_fee_written_off` reports $10 written off from a $5 fee to anything that reads it (it is granted to tally_core); (b) the fee is wedged for good. Money later paid against either write-off can never be recorded as its recovery, because H already exceeds the amount. That is a state the one-row-at-a-time rule forbids, reached by one ordinary statement. It is the sibling of `projection-checks-lag-in-one-statement` in `PATCH-LESSONS.md`, and Fable's r5 note (positive row before its parent) predicted the skip but not this effect.

**Fix (small, fails closed).** In the restoring branch, a positive row whose named entry is not visible yet is refused, not passed: when `NEW.reverses_ledger_entry_id IS NOT NULL AND NEW.amount > 0` and `ledger_tree_root(...)` returns NULL, raise "write the entry a row names before the row" with its tag. No writer in the schema inserts a child before its parent (`void_invoice`'s rows are negative). Add PD as a battery check, and a mutation that removes the refusal. The other way is an AFTER ROW re-check, but it costs a second trigger for no gain over refusing. Or, if the author prefers, record it as a residual ("rows of one statement are judged in statement order; a row naming a later row is judged only by -23's cap"). I would rather fix it, because the count is the patch's own and it is wrong.

## N — notes

- **N1. The departure (a second recovery after a take-back) is right** (executed: PC1 to PC5). Every way past it ends at -23's write-off cap or at -26's bound.
- **N2. The tree's-own-charge rule binds only positive rows.** A negative row in a late-fee tree may still name a *non-gated* ad-hoc charge: the ELSE branch refuses only a gated one. No money moves, and A15 is about gated charges. A GL reader going by `reference_id` would still mis-attribute it, so the core contract could say that a row in a late-fee tree names that charge or none.
- **N3. R9 (the K-22 alternative) holds as written** (executed with the three terms in a rolled-back transaction). Write off, then repost: admitted. Recovering the old write-off is then refused by the bound (5 + 5 > 5). Taking back the repost and then recovering is admitted (5 stand). A restoration that would bring it to 10 is refused. One consequence R9 does not say: under the alternative, a written-off fee billed on a line (admitted) can no longer have its write-off recovered while the line is live (refused [A14], R9g). R9's tests should include that case.
- **N4. A write-off at depth 1000 can never be recovered** (PH5: -22's lineage bound). This is -22's residual, not -26's, and it fails closed.
- **N5. The header prints R8 before R7.** Cosmetic.
