# v5.4.2-26 r8 review: Opus

**Verdict: ready.** No blocking item, no should-fix. Two wording notes.

Probes and logs: `/private/tmp/claude-501/s/430791554954/scratchpad/opus-r8/` (`p7.sh`/`p7.out` is my round-7 R10 probe rerun on r8; `p8.sh`/`p8.out` is new).

## Reproduced (executed)

- All eight frozen md5s and the brief's md5 match.
- Strict apply on `rv26opus` (from `ci_pre26`, TEMP revoked): rc 0; the second run is skipped ("already applied").
- battery-26: **424 PASS**, Y1a–Y1d among them. battery-21 **143**, battery-22 **170**, with -26 applied.
- races: `--selftest` passes. The first full run reported CR16 BROKEN, only on "B was never seen waiting on a lock", with the right outcome (load average 9). A rerun on a fresh clone gave **35 PASS**. This is the known load flakiness, not r8.
- migration-26 (`PATCH26` = frozen r8, base `ci_pre26`): P0–P7b, **0 failures**.

## Item 1: Y1 and M227 (executed)

I applied M227's one-line change to a copy of the frozen patch and dropped the invariant call, as the runner does (with the call left in, the apply is refused by the pin, as it should be). The frozen battery then passed **403** checks, and the **first failure was Y1b**, refused with the in-tree message ("filed in late-fee posting YO1's tree … names that charge or none"). So M227 is named correctly.

Each Y check matches its label. YO1 and YP1 are roots that are not late-fee postings. Y1b and Y1c reach the negative branch with a tree that is found but is not a late fee, and are admitted. Y1d matches on `is a late fee`, the outside-a-tree message, so it would also fail under M227, which raises the in-tree message instead (predicted). Y1c would fail under M227 too (root YP1 names no charge, so the row's CO1 is distinct from it; predicted). Dropping only `r.reference_type = 'adhoc_charge'` from the condition is an equivalent mutant, because a late_fee posting always names `adhoc_charge` (A13). No test is needed for it.

## Item 2: R10's wording (executed)

Every claim holds on the frozen code:

- **Both cases of "root not yet written".** `ledger_tree_root` returns NULL when the walk reaches an entry that is not yet visible, so the guard finds no tree. **C1** (one INSERT: e −5 naming c, which comes later; x +5 naming e and ordinary charge CO; then c +5 restoring the take-back) is admitted. x, the "ancestor later" case, is positive, names an ordinary charge, and skips the bound.
- **An ordinary charge, either sign, is admitted.** B1 (positive) and B2 (negative) are admitted.
- **A late-fee charge is refused, even the tree's own, with the outside-a-tree message.** B3 (negative) and **C2** (positive, x naming K1 itself) are both refused with "is a late fee … [A15]".
- **$5 standing with $5 written off.** **D1** (g1 +5 naming n, which comes later; w −5 write-off under g1; g2 +5 naming n; n −5 under the posting) leaves net 5.00 and written off 5.00. Its recovery (D2) and its bill line (D3) are then refused.
- **No ceiling on the written-off figure.** B4 gives $15 from $5. Its recovery, a repost and the bill line are all refused, so the fee is stuck. It is stuck for good: any later positive row in that tree either names a visible entry (and is judged) or sits beneath one that was judged.
- **A write-off on a fee billed on a line.** **E1** (the D1 shape after the posting was taken back and billed on a line) leaves net 0 and written off 5.
- **No money stands above the amount, and nothing reaches the account by two routes.** The B5, B6 and B7 results are the same as in round 7.
- **The contract** ("an entry before any row naming it or anything beneath it; history oldest first") closes every case above.
- **r7-to-r8.diff.** Every changed line outside comments is the function's COMMENT or the manifest's pinned md5. With comments stripped, r7 and r8 differ only in those two lines. Apply passed the pin.

Nothing reachable through R10 is left unsaid.

## B: blocking

None.

## S: should fix

None.

## N: notes

- **N1. "A write-off on a waived charge" can also happen with rows in order** (executed, F1). Post the fee, waive the charge, then write off −5 under the posting: it is admitted, leaving net 0 and written off 5. R10's list is still true, since it says what such a statement *can* leave. But this case is not special to R10: it follows from R7 (a waived charge keeps its posting; the core takes it back). If R10 is ever touched again, "(also reachable in order, R7)" would stop a reader from treating it as R10-only. No change needed.
- **N2. In the COMMENT, "For either, …" now comes right after the new R10 sentence**, so "either" can be read as covering R10's rows, which are exactly the ones *not* held to the bound. It means the posting and the restoration. Moving the R10 sentence after the A14 clause, or writing "For a posting or a restoration", would make it unambiguous. Wording only.
- **N3. "Or anything beneath it" in the contract is already implied** by "an entry before any row naming it" applied link by link (in C1, the row e, which names c, already breaks the original wording). It is harmless and clearer for a reader.
