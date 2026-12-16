# Codex — v5.4.2-26, review round 8

**Verdict: ready** to mirror. No B item. One nonblocking S item: tighten the R10 wording below. This is a source-only, diff-only verdict; database outcomes are **predicted**, not executed by Codex.

**N0 — executed: frozen inputs and scope.** The brief matched `review-brief-26-r8.md5` (`e8479f3b33a5b851139bf7c17b7027cf`), and all eight frozen files matched the brief before substantive review. Read the r8 plan first, my r7 review and relevant author-run results, the three diffs, frozen guard/battery/mutation sources, relevant ledger helpers, design/inventory and DECISION-LOG. Did not read either other reviewer's r8 review. Ran only source inspections and the permitted frozen collections `--selftest`: **28 cases passed**. No Docker, psql, CI, races, migration or mutation runner was run.

**N1 — executed source tracing; database outcomes predicted: item 1 is covered.** Battery lines 1414–1433 implement the intended distinctions:

- Y1a creates distinct ordinary charges CO1/CO2, an ordinary root YO1 referencing CO1, and root YP1 with no charge reference.
- Y1b inserts a one-cent negative correction under YO1 referencing CO2. The frozen branch excludes this ordinary root from the tree's-own-charge comparison, then checks that CO2 is not a gated late fee.
- Y1c exercises the same admission under a root with no charge reference.
- Y1d requires `23514` and the outside-tree diagnostic `is a late fee`. That identifies the A15 branch; it does not merely accept an arbitrary refusal.

No Y check is weaker than its stated label. M227 has exactly one replacement anchor. With `IF FOUND THEN`, YO1 is found and its CO1 differs from CO2, so Y1b fails with A15. No earlier check requires this ordinary-root/different-ordinary-charge admission; the invariant body pin follows Y. **Predicted first failure: Y1b.** Probes 01 and 02 preserve the full preceding check sequence; 02 catches only that precise Y1b failure. This is not an executed confirmation of the author's mutation result.

**S1 — executed wording comparison; counterexample outcomes predicted: item 2 needs three small qualifications.**

1. Header lines 335–337, the pre-function addition, the NOT FOUND comment and the function COMMENT describe the root as not yet written. The root can already exist: an **intermediate ancestor** is missing, making the root undiscoverable. Probe 03 retains my author-run r7 example with existing root R7P2 and later connector R7MU. Prefer “whose root cannot yet be found because an entry on its ancestor path is written later.” The header's parenthetical gestures at this but the lead statement remains too narrow.
2. The pre-function r7 sentence at 1478–1481 still says “judged only by -23's caps.” The immediately following r8 sentence correctly retains A15. Replace the older sentence rather than leaving both claims together.
3. “Refusing every later positive row … for good” needs the parent-first contract qualification. Probe 03 appends +1 under an unseen -1 correction, then that -1 under existing positive R7R1 in the already stuck tree. Both rows are predicted admitted; net/off remain 0/10. This does **not** recover the fee or defeat its money boundary. Prefer “refusing subsequent parent-first restorations and fresh postings, and its bill line.”

Otherwise the new account is accurate: unresolved ancestry skips the bound and same-charge comparison; an explicit reference to a visible gated late-fee charge, including its own, still reaches outside-tree A15, for either sign. The listed end states are represented in probe 03: 5 standing/5 off, 0/15 off with repeatable zero-net sibling pairs, write-offs on waived and line-billed fees, and stuck recovery/reposting/billing. The existing base-cap, second-root and line-route attempted bypasses are retained. I found no additional economic end state in this diff review. “No ceiling” describes an extensible construction, not an executed infinite test. The entry-before-any-descendant and history-oldest-first contract expresses the intended restriction; it is not newly enforced. Ryan's accepted R10 decision is not reopened here.

**N2 — executed: item 3 and probe delivery.** Direct r7/r8 comparison agrees with `r7-to-r8.diff`: no executable guard logic changed. Changes are comments, the function COMMENT and its pinned body hash. Independently recomputed hash: `44ec58cd479e290b2182b82f6e7ff67e`. The other five frozen files are byte-identical to r7. The battery adds four check calls (424 total); the mutation source adds M227 and updates its section list.

Author-run probes are in `codex-r8-probes/`:

| File | Purpose |
|---|---|
| `01-frozen-battery.sql` | Full frozen r8 battery, adding caught-error notices only. |
| `02-m227-first-failure.sql` | Transactionally replaces only the guard with its M227 version on an r8 clone; runs every check through Y1b and verifies its exact failure before the invariant pins. |
| `03-r10-end-states.sql` | Full r8 battery, retained r7 boundary probes, additional header end states, both-sign late-fee references, and the wording counterexample. |

Run each as owner on its own fresh clone with frozen r8 strictly applied and TEMP revoked as specified in its header. Each ends in ROLLBACK; every caught error prints SQLSTATE and message. No COPY or two-session probes. Setup errors or different refusals do not confirm predictions. Author-reported database, CI and race results remain unreproduced here. Only this review and these probes were modified.
