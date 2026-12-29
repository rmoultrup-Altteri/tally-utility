# Review brief — v5.4.2-36 r4 (2026-12-29)

Frozen: `patch-36-frozen-r4.sql` (md5 a793c24173a4abab262715376daa3c35), `battery-36-frozen-r4.sql` (md5 13c4bef54d86f22e3e3ef43d1d169f43). Do not edit them. Diffs from r2, the last round reviewed, beside them (r3 was frozen and never reviewed). Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch. All r1 and r2 reviews may be read; not this round's.

**What changed since r2.** The two dry-run guards (part 1) are as in r1.
- *The delay (part 2, r3):* the date on a bill that never went out counts nowhere, and the first bill sent is looked for among the original and every bill that replaces it, directly or not, not only on the path up from the bill asked about.
- *A new function, `invoice_lineage_first_issued()`:* that search, shared.
- *Late fees (part 3, r4):* -35's `enforce_collections_decision_rule()` and `enforce_late_fee_rules_cited()` read the original for the fee's day and for when the bill went out; they now read the first bill that went out. One statement changed in each; the rest should be byte for byte -35's.
- The carried invariant: three fingerprints changed, one line added.

**Settled, not for review:** Ryan 2026-12-24 ("go with no"), 2026-12-29 ("go with never counts"; "fix the late-fee fault now"), DECISION-LOG. What a customer loses against -35 by them is in the header, d to h.

**r2 findings.** Second copy naming the original (Fable S1): C12, C13. The three leniencies (Fable S2, Opus S1, Codex T4): removed by the decision, C11, C14, C15. A loss the header left out (Fable S3): header e, C16. Original sent after its copy (Opus N1): C19. The random test's gaps (Fable N1, Codex S1, Opus N2): `chains-36.sql` rewritten. Breaks only the fingerprint caught (Fable N2): C18, C20 to C24 and their breaks. Header wording (Fable N3): that sentence is gone.

**Please try to break:**
1. Is a bill's day and due date always what -35 gives for the same bills without those that never went out? `chains-36.sql` says so; is its twin the right one, and does its generator leave out a family the guards admit?
2. `invoice_lineage_first_issued()`: bills of other types that name a bill (credit memo, final, consolidated), branches, 64 deep, two bills sent at one instant. Is the first bill always one, and always the right one? Row security: can a caller see a different one than the owner? What does it cost?
3. Late fees: does a bill whose original went out first get exactly -35's answer? On a copy, a second copy, a consolidated bill and its children, or a family with no sending on record, is the fee's day right, and can a fee now be taken that should not be?
4. Do any other readers of `invoice_lineage_root()` have the same fault? (The author found none: the snapshot functions recalculate a corrected bill and do not ask when it went out.)
5. Is the header's list of gains and losses against -35 complete and right, and do the comments and COMMENTs say what the functions do?

**Author's runs on these bytes:** strict apply twice; battery-36 48; battery-35 317; breaks 37 of 37; chains-36 with N=20000 (78,038 bills), X1 to X4 pass. Written first: D2 to D6 and D9 fail on r3. ci.sh (which also runs both batteries under generic plans) was started on these bytes before the reviews; its result is in the handoff.

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
