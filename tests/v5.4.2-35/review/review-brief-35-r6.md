# Review brief: v5.4.2-35 r6: what lateness costs (collections rules, wave 7, first of two)

**Date:** 2026-12-24. **Kind:** patch review, round 6, a short one. Rounds 1 and 2: all three "not yet"; round 3: Opus and Fable "ready", Codex "not yet"; round 4: all three "ready", with one item Ryan chose to fix; round 5: Opus and Fable "ready", Codex "not yet".
**Reviewers:** Opus, Fable and Codex, each working alone. The r1 to r5 reviews are open to all; do not read each other's r6 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-35/review/patch-35-frozen-r6.sql` | `80ba7692b57c2f000c9c72c495199bba` |
| `tests/v5.4.2-35/review/battery-35-frozen-r6.sql` | `af1f1e3b5f19b671ca3352e541c80f81` |
| `tests/v5.4.2-35/review/terms-35-frozen-r6.py` | `85e0876c69c7a15f4678994a2f8c7cbc` |
| `tests/v5.4.2-35/review/lateness-35-frozen-r6.sh` | `9ce3fe8343c457ff11057e2c603a6eb2` |
| `tests/v5.4.2-35/review/mutations-35-frozen-r6.py` | `6b01ecaf1c841776364e7ea4bbfcf51d` |
| `tests/v5.4.2-35/review/fill-manifest-35-frozen-r6.py` | `e262c79017e78fc48a2f9c82ab375f9b` |
| `tests/v5.4.2-35/review/battery-21-for-35-frozen-r6.sql` | `898f01bb88cc29e7a0f20a9eefd6010e` |
| `tests/v5.4.2-35/review/battery-26-for-35-frozen-r6.sql` | `b8553ce6c197c7eb33c445da30a2f662` |
| `tests/v5.4.2-35/review/collections-26-for-35-frozen-r6.sh` | `c89691dc64e81ea303dcfdbb1ab49880` |
| `tests/v5.4.2-35/review/battery-33-for-35-frozen-r6.sql` | `190874d122c6401363f5b08bd8642d05` |
| `tests/v5.4.2-35/review/enrollments-33-for-35-frozen-r6.sh` | `1a48b52a35a0a176e166d9a6fde40b43` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/late_fee/examples/late_fee.capped.yaml` | `a8e51e6e5f4bd34a9975f825ec5903aa` |
| `law/late_fee/examples/late_fee.delegated.yaml` | `22aed819c862d6b298ce51f92ea036bc` |
| `law/late_fee/examples/late_fee_tariff.brady.yaml` | `a8c11bd5e9423a93a1aa52f854a465ba` |
| `law/late_fee/examples/late_fee_tariff.brenham.yaml` | `eb7eb894b7d643377dafd24b229575d7` |
| `law/late_fee/examples/late_fee_tariff.fort_stockton.yaml` | `42b4d1670b428f36b9ff6d25cc4271be` |
| `law/late_fee/examples/late_fee_tariff.no_fee.yaml` | `bea85b459287ebaba7599b6d76b77679` |
| `law/late_fee/examples/late_fee_tariff.sealy.yaml` | `5fec3b2fa337e524e7854b3190942827` |
| `law/late_fee/examples/late_fee_tariff.stinnett.yaml` | `c1420123d852609118f86078458f8a2e` |
| `law/late_fee/late_fee.v1.schema.json` | `de17315ef8fe1b027c714c1741a91741` |
| `law/late_fee/late_fee_rules.seed.sql` | `ad19df36d748a29c915521b09a5c9137` |
| `law/late_fee/late_fee_rules.yaml` | `88f21ee2428723cb7cebe38085447f45` |
| `law/late_fee/late_fee_tariff.v1.schema.json` | `f0c332df0bf4848daea7ac14c43d934c` |
| `law/payment_due/examples/payment_due.delegated.yaml` | `d8db9d64eead617c0f2176bda5cc721e` |
| `law/payment_due/examples/payment_due.tx_city_residential.yaml` | `4c3125c29a633c4f3f5cc8e928660005` |
| `law/payment_due/examples/payment_due.tx_district_residential.yaml` | `8eb52ec48659d8dfbdc2cfd1e7d2e0a7` |
| `law/payment_due/examples/payment_due.tx_residential.yaml` | `a9b8a3936dcd159d3a729fe622071c03` |
| `law/payment_due/examples/payment_due_tariff.brady.yaml` | `acaff578e2ab9e7bdfe3eebeed17bcdc` |
| `law/payment_due/examples/payment_due_tariff.brenham.yaml` | `c5c8d1955bf8e28d5431d659ae736ab1` |
| `law/payment_due/examples/payment_due_tariff.cps.yaml` | `4320e0da9afcb47d88602991dd78789c` |
| `law/payment_due/examples/payment_due_tariff.fort_stockton.yaml` | `aea83b8bc5d13bc8f9f1d309be33b796` |
| `law/payment_due/examples/payment_due_tariff.sealy.yaml` | `c413a02c7b92c67dcc368548e3e870d7` |
| `law/payment_due/examples/payment_due_tariff.stinnett.yaml` | `05645aeece880c83d7f60d42fce33995` |
| `law/payment_due/payment_due.v1.schema.json` | `951565d966fcda86c13569480326f4ac` |
| `law/payment_due/payment_due_rules.seed.sql` | `4f361f0bae4b7a6dc9848abd1e8647b2` |
| `law/payment_due/payment_due_rules.yaml` | `c72df1b857682bd76adbfb3f5f294ee0` |
| `law/payment_due/payment_due_tariff.v1.schema.json` | `d9154b2f9136fecbb3baf4ad16b6a4a3` |
| `law/payment_plan/examples/payment_plan.delegated.yaml` | `cbfe4b8003d4917c9763ea6dcddba33b` |
| `law/payment_plan/examples/payment_plan.tx_residential.yaml` | `86677e82e309cf232ad3069d41d9da09` |
| `law/payment_plan/examples/payment_plan_tariff.lenient.yaml` | `a947801badd0cb9997621c920edc847f` |
| `law/payment_plan/examples/payment_plan_tariff.strict.yaml` | `63412a5f1038d15e5a8acb73f8e399cb` |
| `law/payment_plan/payment_plan.v1.schema.json` | `c8790e807957a99f526b1b3de3f8ce30` |
| `law/payment_plan/payment_plan_rules.seed.sql` | `4e6de6034eb1d7c353883802effd433d` |
| `law/payment_plan/payment_plan_rules.yaml` | `1426374a8e9fc104df051817047edee7` |
| `law/payment_plan/payment_plan_tariff.v1.schema.json` | `f4fd8ac6574933b893a41f250b4aa279` |

The live copies are identical today. The five older test files were ported in the build; each `*-port-for-35-r6.diff` in the review folder shows the port against its state before -35.

## What round 6 is

`application/collections-rules-build-2026-12-23/v5.4.2-35-r6-plan.md` lists every r5 finding acted on, what r6 does, and its check. `patch-35-r5-to-r6.diff`, `battery-35-r5-to-r6.diff` and `lateness-35-r5-to-r6.diff` show the changes. **Read the diffs first: is each r5 finding closed, and did its fix open anything?** Round 6 changes three lines of one function and some words; what r5 settled need not be reviewed again unless r6 touches it. A short review is a good one.

Changed in r6, and read by nobody yet:

- `due_date_delay_bill_day()`: a bill not yet sent is read as if it went out now in every comparison, the earlier-of-two-days ones included; an original behind a later bill that never went out has only its printed date. For every kind of unsent bill (dated ahead, dated back, an original, a correction), does the reader give the same date just before and just after it is sent on the same UTC day? Can any **sent** bill now read otherwise than in r5, other than a copy of a never-sent original?
- `lateness-35.sh`: a leg whose first session was never seen holding its locks is BROKEN.
- Seven checks (S4h2, S4h3, S4o6, S4o7, S4o8, S4p2, S4s, and the reworked breaks) and L6's two new sentences.

The `billing_runs` permission defect is an earlier patch's and is left for its own patch. It can fail a battery on a clone that autovacuum has visited: use a fresh clone, or turn autovacuum off for that table on your clone.

## Reproducing the frozen Python scripts

They find their files from their own place in the repo. The live copies carry the frozen hashes: run those (`tools/law/.venv/bin/python tests/v5.4.2-35/terms-35.py` with `LAWC_DB=<your clone>`; `python3 tests/v5.4.2-35/mutations-35.py --anchors`). To run the frozen bytes themselves, make a git worktree outside the repo, copy each frozen file over its live name there, and run from it.

## Background

-35 is the money stream's patch for what lateness costs. The base is `tally` (`sql/tu.sql`), which carries everything mirrored up to -34. -35 is the only patch in `tests/ci.sh`'s PENDING list. It adds:

- three rule families on -17's rule-terms convention, each a law table and a tariff table keyed by a customer class: when a bill is due (`payment_due_*`), what a late payment costs (`late_fee_*`), what breaks a payment plan and what it may cost (`payment_plan_*`); seventeen Texas gas law rows;
- the utility's calendar (`utility_calendar_weeks`, `utility_calendar_days`), read as known at an instant;
- the due-date delay of Tex. Util. Code ch. 182 for a customer of 60 or more (`due_date_delay_requests`, `due_date_delay_events`), and `invoice_due_date_as_of()`, the date that counts;
- `collections_decision_rules`: an eligible late-fee decision cites one law and one tariff row for each service on its bill, checked at commit; `payment_plan_terms` cites its plan law and tariff, required at activation;
- -34's version-guard comment, reissued.

Ryan's calls (DECISION-LOG 2026-12-23 and 2026-12-24): a senior's standing request covers every bill first sent after they asked, whatever date is printed on it; **a late fee follows the rule in force on the day the bill was first issued**, through every correction, up or down. (That a cut-off needs a written notice is the second patch's.) Earlier: a full-amount fee says once or monthly (2026-11-22); nothing is assumed for a city that has not said (K-07); a tariff may be stricter than binding law, never looser.

The design is `application/collections-rules-build-2026-12-23/v5.4.2-35-design.md` (sections F1–F3, R1–R6, "Settled at the build"); the inventory is `source-inventory.md` in the same folder. The limits L1–L11 are in the patch header; the obligation on app code is AC-70. Read `sql/PATCH-LESSONS.md`'s index and the sections your questions touch.

## Calls to check in particular

- **The law rows** against their sources (the YAML's citations and notes): is any Texas row wrong, over-claimed, or silent where the source speaks? A city's rows start 1997-09-01, an investor-owned or cooperative system's 2004-07-12. Districts, counties and governmental customers are deliberately unread or absent.
- **The comparators**: can a tariff looser than binding law be written? Each amount kind against each cap kind, the base and its repeat, both sides of each limit, NULL and unknown forms. Is any stricter tariff wrongly refused?
- **The calendar** (R1a–R1d): one entry in force per utility and day; a correction names it; L8 states when a read at an instant can change: is that the whole of it?
- **The delay** (R2, R3): who is covered, which bills, from when. A correction is judged by its original's day and delayed from its own (L6). A late-recorded end or proof. Can the reader return a date earlier than printed, or miss a delay the statute gives? It raises where no law row covers the bill's day: is that reachable in ordinary use?
- **The citations** (R4): can an eligible late fee commit without its rows, by any role, isolation level, replica mode, `SET CONSTRAINTS`, savepoint, or a bill whose lines change after? Is `recorded_txid` a sound test of "the same transaction" under savepoints? Is the governing date right for a chain of corrections? A bill of several services; a `general` line; a consolidated bill, whose services and premises come from its issued, unvoided children (L4, L7).
- **The plans** (R5): is there a path to an active plan without both rows, other than a history load? Is the load a path around the rule after go-live? What of a plan whose first day moves?
- **The close floors**: can a law or tariff row be closed on or before a day that a decision, a plan, a request or a delayed bill still rests on? L5 states one such case, with its reason: is the reason true?
- **Locks**: a citation, a request and a proof hold the rule row; the calendar and the events take an advisory lock. Is any check a read without the lock that orders it? Any deadlock against -26's, -33's or -17's own order?
- **Tenancy, grants, RLS, the invariants**: the new tables' policies and grants; `assert_lateness_guard_invariants`; -26's and -33's invariants, carried with refilled lists only.

## Results so far (reproduce them)

- **Strict apply, twice**, on a fresh clone of `tally`: the first applies cleanly; the second is skipped by its marker, `late_fee_rules`.
- **`battery-35.sql`:** 317 checks, one transaction, rolled back.
- **`races/lateness-35.sh`:** 15 legs; `--selftest` passes.
- **`terms-35.py`:** 0 failures; both validators agree on every example and mutation of the six schemas.
- **`mutations-35.py`:** 215 of 215 caught.
- **Ported:** battery-21, battery-26, battery-33, races -26 and -33. Battery-34 needed no change.
- **`tests/ci.sh`** with -35 pending: all pass (64 steps).

## What to answer

1. **Does the patch implement the design and the rulings?** Name any requirement missed, half-done or wrong.
2. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
3. **Earlier patches' properties.** Do -17's, -26's, -33's and -34's invariants and fences still hold? Does any trigger -35 adds on `collections_decisions`, `payment_plan_terms` or `customer_program_enrollment_events` refuse a path an earlier patch takes? Are the five ports faithful (same meaning, not weakened)?
4. **Concurrency.** Is any wait, retry or lock order wrong or missing?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Limits L1–L11.** Is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv35opus`, Fable `rv35fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-35-frozen-r6.sql`. The races run as `bash lateness-35-frozen-r6.sh <name>` and commit rows: use a second clone of your own (`rv35opusr`, `rv35fabler`) with the patch applied. Do not run `mutations-35.py` (the author's runs use its database names); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-35/review/codex-r6-probes/`. Each probe runs as the owner, on a fresh clone with frozen r6 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-35/review/<you>-r6.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
