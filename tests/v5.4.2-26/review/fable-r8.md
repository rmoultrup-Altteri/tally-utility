# Fable review: v5.4.2-26 r8 (collections decisions and field verification)

**Date:** 2026-12-16. **Verdict: ready.** No blocking item, no should-fix; two notes.

Round 8 changed no behaviour. It added the one test I asked for in round 7 (a correction of an ordinary charge, filed under an ordinary ledger row, must still be admitted) and rewrote the written rule about rows listed before the entry they name in one statement. The test does what it says: with the "only inside a late fee's tree" condition removed, it is the first check to fail. Every sentence of the rewritten rule is true of the frozen code; I ran each one.

## What I checked and how

- **Hashes:** the eight frozen files and the brief match. The three diff files are exactly `diff -u` of the r7 and r8 frozen copies (regenerated and compared). The five files said to be unchanged are byte-identical to r7. The frozen patch equals the live `sql/` copy.
- **Clone:** `rv26fable` from `ci_pre26`; TEMP revoked (false for `tally_app` and `tally_core`); frozen r8 applied strictly, twice (second run: "already applied; nothing to do"). The installed guard's body md5 is the one the patch now pins (`44ec58cd…`). Rebuilt for each mutated patch and once more at the end; **dropped**. Nothing committed (ledger row count 0 before the drop).
- **Reproduced:** `battery-26` 424 PASS, 0 FAIL (twice); frozen `battery-21` 143 and `battery-22` 170 with -26 applied; `collections-26.sh --selftest` all cases pass.
- **Not run:** the race script itself (unchanged file, no executable change in the patch), `migration-26.py`, `mutations-26.py`, `fill-manifest.py`, `ci.sh`.
- **Did not read:** `opus-r8.md`, `codex-r8.md`, `codex-r8-probes/`.
- **Probes and logs:** `/private/tmp/claude-501/s/430791554954/scratchpad/fable-r8/` (`mut.py`, `patch-m227*.sql`, `bat-m227*.log`; `run1.sql`/`run2.sql` and their logs; `p4.sql` holds this round's new runs J to M). Ledger probes ran as `tally_app` inside the battery's transaction, on $5 charges, rolled back. "net" is what stands on the ledger, "off" what is written off and not recovered.

## Answers

### 1. The new test (item 1): yes, and no check is weaker than its label (executed)

A copy of the frozen patch with the one line changed (and, as the mutation runner does, without the apply-time invariant call), applied strictly to a fresh clone, then the frozen battery:

| Change to `IF FOUND AND r.transaction_type = 'late_fee' AND r.reference_type = 'adhoc_charge' THEN` | Passes before the first failure | First failure |
|---|---|---|
| `IF FOUND THEN` (M227) | 403 | **Y1b**, refused with "it is filed in late-fee posting …'s tree" |
| only the `late_fee` test dropped | 403 | **Y1b**, same message |
| only the `adhoc_charge` test dropped | 406 (all of Y passes) | S10a, the invariant noticing the body changed |

The third row is as I reported in round 7: a late-fee posting always names a charge, so that half cannot be told apart by behaviour today; the body pin holds it. Not an item.

Labels: Y1a's fixtures are what they say (YO1 names ordinary charge CO1; YP1 names nothing). Y1b and Y1c are admitted on the frozen patch. Y1c would also fail under M227 (its root is found and names no charge; predicted, since the battery stops at Y1b). Y1d is refused with the outside-a-tree message ("is a late fee"), which is the rule its label names.

### 2. The written rule's new wording (item 2): every statement is true (executed)

The four places (header R10, the comment before the function, the comment at the root's NOT FOUND, the function's COMMENT) say the same thing and agree with the code.

| Statement | Run | Result |
|---|---|---|
| A row whose root is not yet written may name an ordinary charge, either sign | C4 (positive), C1 (negative), in a late fee's tree | admitted; the same rows entry-first are refused (C5) |
| "…or an entry whose own ancestor is later" | L1 (positive), L3 (negative): the named entry is already written, its parent comes later | admitted; in order, refused (L5). `ledger_tree_root` returns nothing when any ancestor is missing, so "finds no tree" is exact |
| One naming a late-fee charge, even the tree's own, is refused with the outside-a-tree message | C2, C3, L2, L4 | refused, "is a late fee … [A15]" |
| $5 standing with $5 written off | E2 | net 5, off 5; tree sums to 5 |
| A written-off figure with no ceiling, $15 from $5 | J1 (three pairs before the take-back) | net 0, off 15 |
| A write-off on a waived charge | H4 | off 5 on a waived charge |
| A write-off on a fee billed on a line | K2 | off 5 with the line standing |
| The fee is then stuck: every later positive row and its bill line refused | D2 to D10, E3, E4, J2 to J5 | recovery (even one cent), fresh posting, any positive row, the bill line: all refused; negative rows refused by -22/-23 |
| No fee stands above its amount or by two routes | E1, F1 to F6, G1 to G3 | every attempt refused, by -26 where the entry is visible and -23's caps where not (as round 7) |
| The contract: "an entry before any row naming it or anything beneath it" | read | a writer that keeps it always has the whole chain above a row written, so the root is found and the row is judged |

Reachable and not said: only N1 below, which is the same end state under another status.

### 3. Nothing else changed (read, and by the catalog)

`r7-to-r8.diff` touches comment lines, the function's COMMENT string, the header's counts, and the one pinned md5 for `enforce_late_fee_ledger` in the manifest. No executable line. The pinned md5 changes because comments inside the function body changed; the installed body matches it. Batteries 21 and 22 pass unchanged.

### 4. Verdict: ready to mirror.

## N — notes

**N1. "A write-off recorded on a waived charge" is equally true of a void charge (executed).** Run M2: the same out-of-order group on a charge marked void leaves $5 written off against it. Same cause, fails closed the same way, no money. The rule's sentence could read "a charge that no longer stands (waived, void)"; a word for whenever the header is next touched, not a reason for another round.

**N2. Host state.** Load average was 7 to 10 during my runs; nothing I ran failed on timing. Two `crystaldba/postgres-mcp` containers were running (not mine; I left them).
