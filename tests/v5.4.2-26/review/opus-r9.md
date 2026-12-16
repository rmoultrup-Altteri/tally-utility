# v5.4.2-26 r9 confirmation: Opus

**Verdict: confirmed** (ready to mirror). No B, no S, no N.

Probes and logs: `/private/tmp/claude-501/s/430791554954/scratchpad/opus-r9/` (`p9.sh` = my r8 probe `p8.sh` rerun on r9, plus cases Z and V; `p9.out`).

## Executed

- All eight frozen md5s and the brief's md5 match.
- Strict apply on `rv26opus` (from `ci_pre26`, TEMP revoked): rc 0; the second apply is skipped ("already applied"). The live body md5 of `enforce_late_fee_ledger` is `e53776f7d63feb6b9256592933abb117`, the new pin; the live COMMENT is the r9 text.
- battery-26 (frozen r9): **424 PASS**, rc 0.

## 1. Each wording change against the plan and the code

- **"Cannot yet be found".** `ledger_tree_root` (-23) walks up and returns NULL as soon as a link reaches an entry that is not yet visible, wherever it is on the path. So the new wording, "an entry on its path to the root, the one it names or one above that, is written later", is exact, and it covers a root that already exists. C1 shows this: root P1 was written in an earlier statement, the row's own parent is earlier in the INSERT, and its grandparent is later. The row is admitted, naming an ordinary charge. The plan's (a) is done.
- **The pre-function comment** no longer says "judged only by -23's caps". It now agrees with R10 and the code: such a row skips the bound and the tree's-own-charge rule, and is still refused if it names a late-fee charge (C2: refused with the outside-a-tree message). The plan's (b) is done.
- **The stuck fee's refusals and the zero-net pair** (the plan's (c)). K2 after D1 stands at 5.00 with 5.00 written off. Z1 is a later statement that adds +1 restoring b and then b −1 under g1, listed out of order. It is admitted, and both figures stay 5.00 and 5.00. In-order rows are then refused: a restoration of b (Z2), the take-back's restoration (Z3), the write-off's recovery (D2), a fresh posting (Z4) and the bill line (D3). That is exactly what R10 now says.
- **A write-off on a void charge.** In V1, K5 is posted, taken back and voided, and then the D1 shape is written under its posting. It is admitted, leaving net 0.00 with 5.00 written off. **A waived charge in order (R7):** F1 is admitted and leaves 0.00 with 5.00 written off. Both statements are true.
- **The COMMENT's order.** "For a posting or a restoration" now follows the [A13]/[A15] posting and restoration sentence directly. The R10 sentence comes after the [A14] clause, so nothing reads it as covering R10's rows. It is consistent with the header and both inline comments.
- **The NOT FOUND comment** in the body matches R10's new wording. The r9 changelog lines in the header list the right findings.

## 2. No executable line changed

With `--` comments and blank lines removed, r8 and r9 differ in exactly two lines: the function's COMMENT string and the manifest's pinned body md5 (44ec58cd… → e53776f7…). The body md5 changed only because the NOT FOUND comment inside the body changed. The apply passed the pin, and the md5 I recomputed from the live body equals the new pin.

## 3. Verdict

**Confirmed.** Clone `rv26opus` dropped.
