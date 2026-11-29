# Opus review — v5.4.2-26 r5 (collections decisions and field verification)

**Date:** 2026-11-28. **Reviewer:** Opus. **Verdict: not yet.**

Round 4's two blocking items and six should-fix items are fixed as built. Every reproduction holds. One new blocking item remains, and it comes from r5's own new rule about written-off fees.

- **B1.** The new "what is written off" sum counts a write-off of a *credit* as a negative write-off. A credit on a late fee is a take-back filed under its posting. Writing that credit off is a positive `write_off` row, and -23 admits it. After that, the charge seems to hold less than really stands on the ledger. Executed: one $5 charge ends with **$7 on the ledger** (it can be posted a second time), or with **$2 on the ledger and a live $5 bill line**. All the rows are ordinary tally_app writes, one after another, in one transaction.

Should fix: S1, a positive row under one charge's posting may name another late-fee charge, which A15 says it may not. S2, the K-22 alternative is not "one term in two predicates": made that way, it lets a $5 fee stand at $10 (executed). S3, a few test and word gaps. The notes are not blocking.

## Integrity and reproduction (executed)

- The eight frozen md5s match the brief, and the brief matches `review-brief-26-r5.md5` (`68b023540f5c3de944c7e04ae64d18ce`).
- I cloned `rv26opus` from `tally` and revoked TEMP from PUBLIC, tally_app and tally_core. The frozen r5 patch applied strictly (`search_path=''`, `check_function_bodies=on`) with exit 0 and no output. The second run printed "already applied (collections_decisions exists); nothing to do".
- `battery-26-frozen-r5.sql`: 354 PASS, ending "battery-26: all checks passed". `battery-21-for-26-frozen-r5.sql`: 143 PASS, "battery-21: complete". `battery-22-for-26-frozen-r5.sql`: 170 PASS. All exit 0.
- `collections-26-frozen-r5.sh rv26opus`: 34 PASS (CR1 to CR18b), no FAIL, no BROKEN, exit 0.
- `collections-26-frozen-r5.sh --selftest`: "selftest: all cases pass", exit 0. It prints **28** cases, not the 30 the brief and plan state (N1).
- Not run, as the brief requires: mutations-26.py, fill-manifest.py, ci.sh. I did not run migration-26.py either (it creates fixed-name databases). I read the mutation diff (M194 to M210).
- My probes ran as tally_app with `app.user_id` set to the race fixtures' operator, on the fixtures the race script committed in my clone. Each probe was one transaction ending in ROLLBACK. The K-22 probe replaced two function bodies inside its own transaction and rolled back; `assert_collections_guard_invariants()` passed afterwards. The clone is dropped. I did not read `fable-r5.md`, `codex-r5.md` or Codex's r5 probes.

## Round 4, item by item

| # | Round-4 finding | Status in r5 |
|---|---|---|
| 1 | A restoration was held only to the amount bound (my B2) | **Fixed.** The posting and the restoration now share one tail. Executed: a restoration after the charge is billed is refused [A14] (U1a; my PG: a positive `nsf` and a positive `void_reversal` under a take-back, while a line is live, are both refused [A14]). A restoration for a waived charge is refused [A13] (U1j). A restoration four levels down, after a repost, is refused at the bound (my PH). A restoration whose posting's charge is not found fails closed. **But** the new written-off term opens B1. |
| 2 | The rules read the line's label, not the charge (my B1) | **Fixed.** An `adhoc` line, a `charge` row and an unlinked `adjustment` naming a gated charge are refused [A15] (U2a to U2c). A posting of a charge marked billed is refused [A14] (U2g). Billing a charge on another bill that is not void while it is marked billed is refused [A12] (U2h). The narrow gap left is S1. No earlier writer is broken: no function in `tu.sql`, -24, -25 or -27 writes a ledger row with `reference_type = 'adhoc_charge'` or a line naming a charge (grep). `void_invoice` writes `void_reversal` under `invoice_void`, so the nested lookup never calls the helper for tally_void (battery-21 and battery-22 voids pass). |
| 3 | A negative late fee posted any number of times | **Fixed.** Refused at insert (U3a, U3b). The trigger fires on a later `collections_decision_id` too, and -23 freezes the amount. |
| 4 | Deadlocks the header did not name (my S1) | **Fixed, one phrase short** (N2). |
| 5 | Race evidence incomplete | **Fixed** (read and executed). Every `verdict` leg needs a readback. A pass leg needs the row present, and a refusal leg needs it absent. `one` proves its refusal by absence, and `waiting` returns E when every monitor query fails. The self-test drives `verdict`, `one`, `expect`, `readback` and `waiting` themselves through the faked `psqlq`/`monq`. `two()` itself is not driven, which is fine: it only collects statuses. |
| 6 | Tests weaker than the claims (my S2) | **Fixed.** CR16 and CR16b race the charge's row lock (M206 and M207 remove `FOR SHARE`). U6a and U6b pass a caller's `later_blocks` (M209). CR17 covers a restoration at REPEATABLE READ, CR14b runs the other direction, and CR18 and CR18b race a restoration against a line. |
| 7 | No index on the lines' charge (my S3) | **Fixed.** `invoice_line_items_adhoc_charge_idx` is used by A12's and A14's lookup (EXPLAIN with seqscan off: Index Scan on it). It is pinned in the invariant's index list. |
| 8 | Words; the retry's tie | **Fixed.** The column comment is current. CR15c refuses a decision whose transaction began at the arrival's very instant (40001), and CR15d admits its retry. The `created_at <> now()` exception admits only the decision's own transaction's execution. |

My other round-4 notes: N3 (the pinned helpers bind every stream), N6 (a posting does not hold the charge after it commits) and N7 (history loads) are taken into the plan's notes as board and contract lines. N4 (a repost after a write-off) is now the K-22 default rule.

---

## B — blocking

### B1. A write-off of a credit counts as a negative write-off, so one late fee stands more than once. Executed (one transaction each, tally_app, rolled back).

`collections_late_fee_written_off` is minus the signed sum of every `write_off` and `write_off_recovery` row in the charge's postings' trees. The patch reads "what the charge holds" as `net + written_off`. That is right while every write-off is negative. But -23 lets a `write_off` name any entry of the opposite sign, other than a write-off. So a take-back (a negative `adjustment`, a credit on the fee) can itself be written off by a **positive** `write_off`. This is the ordinary act of writing off a small credit. Such a row adds money to the tree (net rises by its amount), yet it lowers `written_off` by the same amount, so "what the charge holds" does not move. Taking back the rest then brings "holds" to zero while money still stands:

```
PA (charge K1, $5):
  late_fee posting P, 5.00                         admitted
  adjustment -2.00 under P (a credit)              admitted
  write_off +2.00 under that adjustment            admitted   net 5.00, written_off -2.00
  adjustment -3.00 under P                         admitted   net 2.00, written_off -2.00 -> "holds" 0
  a second late_fee posting of K1, 5.00            ADMITTED   net 7.00 (ledger_entry_remaining summed): $7 from $5

PA2 (charge K2): the same four rows                           net 2.00, written_off -2.00
  late_fee line of K2 on a draft bill              ADMITTED   $2 on the ledger and a live $5 line
```

The ledger bound (`v_net + v_off + v_add > amount`) and the line's A14 test (`net + written_off <> 0`) both read the same sum, so both are open. This is round 3 and round 4's harm, a charge reaching the account more than its amount or by two routes. Here it comes in through the K-22 default's own term.

**Fix (in the helper only; reversible):** count as written off only what writes off the fee: the negative `write_off` rows and the recoveries filed under them. A positive write-off (of a credit) and anything under it counts as an ordinary row of the tree. Then in PA "holds" is 2.00 after the last take-back, and both the repost and the line are refused. Add PA and PA2 to the battery, and add a mutation that restores the signed sum.

---

## S — should fix

### S1. A positive row under one charge's posting may name a different late-fee charge. Executed.

The restoration branch reaches the tail for any positive row whose root is a late-fee posting. It never compares the row's own `reference_id` with the root's. The negative branch does (U2d).

```
PB: K3 posted (P3), taken back -5 (U3);
    adjustment +5.00 under U3 with reference_type adhoc_charge, reference_id K4 (another gated charge)   ADMITTED
    net(K3) = 5.00, net(K4) = 0
```

The money is still bounded by K3, so nothing is over-collected. But the row says it is K4's, which A15 and the function's comment say cannot happen ("refused unless it sits in one of that charge's postings' trees"). A reader that goes by `reference_id`, such as a GL mapping or a statement, attributes $5 to K4. **Fix:** in the restoration branch, refuse when `NEW.reference_type = 'adhoc_charge'` and `NEW.reference_id IS DISTINCT FROM r.reference_id`, and add the battery check and a mutation.

### S2. The K-22 alternative is three changes, not "one term in two predicates". Executed.

The plan says that if Kyle allows a written-off fee to be charged again, the change is to drop the written-off term from the line's A14 test and from the ledger bound (M196 and M197). I made exactly those two changes in a rolled-back transaction:

```
post K1 5.00; write_off -5.00; repost K1 5.00 (now admitted);  net 5.00
write_off_recovery +5.00 under the write-off                      ADMITTED   net 10.00
```

The recovery still adds nothing to the bound (`v_add = 0` for `write_off_recovery`), so a repost followed by a recovery stands $10. The line case is safe: a recovery while a line is live is refused [A14]. The alternative is still small and safe if it also reverts M198's term, so that a recovery counts its amount again. The cost is round 4's behaviour: once a written-off fee is charged again, its later recovery is refused, and money paid against the old write-off has to be recorded another way. The plan, the K-22 brief's "what changes" line and the comment should say three terms, and that the recovery is then refused.

### S3. Test and word gaps. Read.

- The brief's cases "a write-off of a partly taken-back posting" and "two postings, one written off, one taken back and reposted" have no battery check. I executed both (PF, PE): each comes out right (PF: the line is refused, the restoration and recovery are admitted, and a further cent is refused at 5.00; PE: restoring the take-back is refused [A13], and recovering the write-off is admitted, net 5.00). Add them, with PA (B1), as fixed cases.
- A partial recovery followed by an over-recovery is refused by -23's cap (my PD: "outside 0 to 2.00"), not by -26. That is right. -26's `v_add = 0` relies on that cap, so the comment should say so.

---

## N — notes

- **N1. The self-test prints 28 cases, not 30.** The verdict refusal leg has 14, the pass leg 3, `one` 5, `expect` 3 and `waiting` 3. Correct the brief, plan and header count, or add the two missing cases.
- **N2. Lock order (item 4) is complete against the writers I found, with one phrase short.** I checked every writer of `adhoc_charges`, `invoice_line_items` and `account_ledger`: the core, `void_invoice` (bill FOR UPDATE, then its charges, then a `void_reversal` under `invoice_void`), and -22 and -23's triggers. None of -24, -25 or -27 writes these tables. The close head is taken FOR SHARE by every money write, so it orders nothing between them. One gap: "takes back one of its postings and then writes another row of it" should also say "or bills it". A write-off or take-back (-23's tree lock, AFTER) followed by a line (the fee lock) is the reverse of a restoration (fee lock, then tree lock). The outcome after a retry is right.
- **N3. The dropped mutation: agree.** -23's own pin raises 25000 for a reversal row outside READ COMMITTED, so CR17 cannot tell whose pin refused it. CR17's label ("a row restoring a late-fee posting under REPEATABLE READ is refused") is true as stated. It just does not prove -26's pin. M210 (the restoration takes the wrong lock) covers what the pin's lock does.
- **N4. U1l's refusal is -26's, but -23 would refuse the row anyway** ("only a recovery names a write-off"). The check passes on -26's BEFORE trigger, so it is not weaker than its label. A mutation that removed -26's term would still see the row refused, by -23, and with a different message, so M-anchoring on the message is what keeps it honest.
- **N5. A recovery for a charge waived after its write-off is refused (R7).** I agree. A waived fee is owed by no one, so money that arrives against it is a payment or a credit, not a recovery of the fee. It fails closed, and the core's contract should say how such money is recorded.
- **N6. The A12 clause for a charge marked billed is right for void-and-rebill.** `void_invoice` moves every billed charge on the bill to `pending` or `void_pending_rebill` and clears `billed_on_invoice_id`, and -23 lets `billed` be left only that way. So `billed` on a void bill does not persist, and the posting guard's plain `status = 'billed'` refusal is equivalent to "billed on a bill that is not void".
- **N7. Residuals R1, R6, R7 and R8 as extended are not blocking.** R7's narrowed wording ("a type the database cannot tie to a gated charge") is right after item 2, apart from S1's row.
