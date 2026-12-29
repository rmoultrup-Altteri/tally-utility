# Review brief — v5.4.2-36 r5 (2026-12-29)

Frozen: `patch-36-frozen-r5.sql` (md5 c30ad4ffc16a53cae6ac3bf753270798), `battery-36-frozen-r5.sql` (md5 ec2b52f958f10a3097b2273a715f8be2). Do not edit them. Diffs from r4 beside them. Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch. All reviews of r1 to r4 may be read; not this round's.

**What changed since r4.** Part 1 (the dry-run guards) and `enforce_late_fee_rules_cited()` are unchanged.
- *`invoice_lineage_first_issued()`*, now plpgsql: (a) refuses past 64 levels below the original (Codex B1, Opus S3, Fable S2); (b) never picks a credit memo or what replaces one (Opus B1); (c) a bill in an issued status, not void, with no `first_issued_at` went out as soon as the nearest bill above it that did, or before everything (Opus S1, Fable S4).
- *`due_date_delay_bill_day()`*: the four reads of a family are made first and joined on as values, so the application's role no longer reads the whole table (Fable S1). `fi` and `fq` fall back to the bill itself; `first_at` again has -35's form (NULL for a first bill with no sending on record behind a later one).
- *`enforce_collections_decision_rule()`*: where no bill of the family went out, the bill's own date, not the original's.
- The header: loss i, the loaded bill, the held original's fee, the speed; COMMENTs; the carried invariant's fingerprints.

**Settled, not for review:** DECISION-LOG 2026-12-24 and 2026-12-29 (money). A held original that goes out after its copy follows "first means first in time" (loss i; C26, D15).

**Known and left:** a loaded bill since cancelled, with no sending on record, reads as never sent (AC-70 tells the load to write it). The application can re-point a held original after its copy went out (Opus r4 N1; also in -35; a later patch). Two overlapping issues can commit in the other order (Fable r4 N3).

**Please try to break:**
1. The search: credit memos anywhere in a family, loaded bills beside sent ones and siblings, the 64-level edge from every side. Does refusing block anything ordinary?
2. `due_date_delay_bill_day()`: the same answer as r4 for every family with no credit memo, no loaded bill and at most 64 levels, for the owner, the application and the core.
3. Late fees: any fee now taken that should not be, or refused that should be taken, against r4 and -35.
4. `chains-36.sql`: it now has credit memos and loaded bills, and leaves out a request naming a credit memo in a family of which no bill went out. Is its twin still right?
5. Are the header, COMMENTs, AC-70 and the decision log true of these bytes?

**Author's runs on these bytes:** strict apply twice; battery-36 60; `build-invariant.py --check`. On the same code before one header paragraph was added: battery-36 60 under both plans, battery-35 317, breaks 48 of 48, chains-36 with N=20000 (74,841 bills) X1 to X6. Written first: C25, C27, C29, D8, D10 to D13 fail on r4 (D16 was added after a break escaped). 20 bill days read by the application at 18,000 bills: 1,525 ms on -35, 5,894 on r4, 27 on r5. ci.sh: result in the handoff.

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
