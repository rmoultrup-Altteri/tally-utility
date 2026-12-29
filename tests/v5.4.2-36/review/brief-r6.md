# Review brief — v5.4.2-36 r6 (2026-12-29)

Frozen: `patch-36-frozen-r6.sql` (md5 62dd20613ad753ab5342efe23dc7be0a), `battery-36-frozen-r6.sql` (md5 9fea0840c0cf5244cac3f84c3a5ced8e). Do not edit them. Diffs from r5 beside them. Base: `tally` (tu.sql through -35).
Work on your own clone (CREATE DATABASE … TEMPLATE tally, then REVOKE TEMP from PUBLIC, tally_app and tally_core). Never write `tally`, tu.sql or the patch. All reviews of r1 to r5 may be read; not this round's.

**What changed since r5.** The dry-run guards and the body of `enforce_late_fee_rules_cited()` are unchanged (its COMMENT now names the first bill of the family; Fable N4).
- *`invoice_lineage_first_issued()`*: no limit of depth and no refusal of its own (Opus S2, Fable N1); a credit memo that is itself the original is no bill either (Codex B1).
- *`due_date_delay_bill_day()`*: the bill named counts from itself where it went out before the first bill of its family, which only a credit memo or a copy of one can (Opus S1).
- *`enforce_collections_decision_rule()`*: the first bill's id is worked out into a variable, then read (Fable S1).
- Words: what is claimed of a loaded bill (Codex S1), depth, credit memos; AC-70; the decision log. `chains-36.sql`: cancelled and held bills, sent bills since cancelled (Fable N2).

**Settled, not for review:** DECISION-LOG 2026-12-24 and 2026-12-29 (money).

**Known and left:** a loaded bill since cancelled reads as never sent (AC-70). The application can re-point a held original after its copy went out (also in -35; a later patch). Two overlapping issues can commit in the other order (Fable r4 N3). A bill more than 64 levels down is refused by `invoice_lineage_root()`, as in -35. A sent copy takes no fee recorded after setup where a sibling was loaded with no sending date (Fable r5 N3; favours the customer).

**Please try to break:**
1. Are the r5 findings closed, and did closing them open anything? In particular the new CASE on the bill named, for requests naming an ordinary bill, a copy, a memo, a copy of a memo, a loaded bill.
2. The same answers as r5 for every family with no credit memo and at most 64 levels, for the owner, the application and the core.
3. Cost for the application's role: the due-date reader, both late-fee guards, `payment_due_rule_close_floor()`.
4. Are the header, COMMENTs, AC-70 and the decision log true of these bytes?

**Author's runs on these bytes:** strict apply twice; battery-36 64, also under generic plans; battery-35 317; breaks 55 of 55; chains-36 with N=12000 (45,183 bills), X1 to X6. Written first: C29, C30, C31, D17 and D18 fail on r5. With 18,000 bills, by the application: one late-fee decision 6 ms on -35, 3,110 on r5, 7 on r6. ci.sh: result in the handoff.

**Verdict:** ready, or not yet, with blocking / should fix / notes, each with steps that reproduce it. Say what you executed and what you only read.
