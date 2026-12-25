# Review brief — v5.4.2-36 r2 (2026-12-24)

Frozen: `patch-36-frozen-r2.sql` (md5 9dc9bd16ac49a40485f09d87fe2b0c43), `battery-36-frozen-r2.sql` (md5 15069231a659f350657eac34058be806). Do not edit them. Diffs from r1 beside them. Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch. All r1 reviews may be read; not this round's.

**What changed.** The two guards (part 1) are as in r1; only their header text changed. `due_date_delay_bill_day` (part 2) was rewritten: the first bill of a chain that went out has the part of an original that never did, for the bill asked about and for the bill the request names. The carried invariant follows (one fingerprint).

**Settled, not for review:** Ryan, 2026-12-24 ("go with no"): a standing request does not reach a copy the customer had before the bill named went out, though the never-sent bill it replaced was dated later (C10).

**r1 findings.** Second copy loses the delay (Opus S1, Fable S2): C5, C6. Named side (Opus S2, Fable S3): C8, C9. A copy loses what it had (Codex B1, Opus N1, Fable S1): settled as above, in the header, C10. NULL label (Fable N1), "not with none" (Opus N2): header, lesson and DECISION-LOG. Battery 23 (Opus N3): in ci.sh's generic-plan steps.

**Please try to break:**
1. Does any bill whose original went out, or that has no original, read otherwise than under -35?
2. Is any bill worse off than the same chain without the bills that never went out? `tests/v5.4.2-36/chains-36.sql` says not (random chains, up to three bills); is its comparison sound, and does it hold for longer chains, a bill read before it is sent, and the due date itself (`invoice_due_date_as_of`), not only the day?
3. Kept from -35: the never-sent bill's date still counts where it is earlier than the day the first copy went out (C11). Is that the only way such a chain reads better than an ordinary one, and does the header say it rightly?
4. Row security and the two recursive reads: can a caller see a different first bill than the owner does?
5. Do the function's comments, its COMMENT and the header say what it does?

**Author's runs on these bytes:** strict apply twice; battery-36 23; battery-35 317; breaks 17 of 17; chains-36 with N=20000, every "must be 0" is 0; ci.sh 76 of 76 in one run.

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
