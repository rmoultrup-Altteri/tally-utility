# Review brief — v5.4.2-36 r3 (2026-12-29)

Frozen: `patch-36-frozen-r3.sql` (md5 cfed55769163daadc3d414cff9109314), `battery-36-frozen-r3.sql` (md5 0c324e54304a61636976e3f10f729d15). Do not edit them. Diffs from r2 beside them. Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch. All r1 and r2 reviews may be read; not this round's.

**What changed.** The two guards (part 1) are as in r1. `due_date_delay_bill_day` (part 2): the date on a bill that never went out counts nowhere, and the first bill sent is looked for among the original and every bill that replaces it, directly or not, not only on the path up from the bill asked about. The carried invariant follows (one fingerprint).

**Settled, not for review:** Ryan 2026-12-24 ("go with no") and 2026-12-29 ("go with never counts"), DECISION-LOG. What a customer loses against -35 by them is listed in the header, d to h.

**r2 findings.** Second copy naming the original (Fable S1): C12, C13. The three leniencies (Fable S2, Opus S1, Codex T4): removed by the decision, C11, C14, C15. A loss the header left out (Fable S3): header e, C16. Original sent after its copy (Opus N1): C19. The random test's gaps (Fable N1, Codex S1, Opus N2): `chains-36.sql` rewritten. Breaks only the fingerprint caught (Fable N2): C18, C20 to C22, M23 to M31. Header wording (Fable N3): that sentence is gone.

**Known, outside this patch:** late fees on a copy of a never-sent bill (-35's guards), `tests/v5.4.2-36/r3-trial/late-fee-on-a-copy.sql`.

**Please try to break:**
1. Is a bill's day and due date always what -35 gives for the same bills without those that never went out? `chains-36.sql` says so; is its twin the right one, and does its generator leave out a family the guards admit?
2. The walk down: bills of other types that name a bill (credit memo, final, consolidated), branches, 64 deep, two bills sent at one instant. Is the first bill always one, and always the right one?
3. Is the header's list of gains and losses against -35 (a to h) complete and right?
4. Row security: can a caller see a different first bill than the owner? What does the walk cost on a customer with years of bills?
5. Do the function's comments and its COMMENT say what it does?

**Author's runs on these bytes:** strict apply twice; battery-36 39; battery-35 317; both under generic plans; breaks 31 of 31; chains-36 with N=20000 (78,038 bills), X1 to X4 pass; ci.sh 77 of 77 in one run.

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
