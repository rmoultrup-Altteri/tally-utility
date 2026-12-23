# Review brief: v5.4.2-35 r2: what lateness costs (collections rules, wave 7, first of two)

**Date:** 2026-12-23. **Kind:** patch review, round 2. Round 1: all three "not yet".
**Reviewers:** Opus, Fable and Codex, each working alone. The r1 reviews are open to all; do not read each other's r2 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-35/review/patch-35-frozen-r2.sql` | `938447855f41f4b785ae8be5fb8f2233` |
| `tests/v5.4.2-35/review/battery-35-frozen-r2.sql` | `ae4cce53fa1abb2a47cae55f77356ebd` |
| `tests/v5.4.2-35/review/terms-35-frozen-r2.py` | `85e0876c69c7a15f4678994a2f8c7cbc` |
| `tests/v5.4.2-35/review/lateness-35-frozen-r2.sh` | `6df8ad68ab9908643704d99271a2d1fc` |
| `tests/v5.4.2-35/review/mutations-35-frozen-r2.py` | `6f3215cb4e6d922d3916f1c3a54dd348` |
| `tests/v5.4.2-35/review/fill-manifest-35-frozen-r2.py` | `1fd7ca639b6860c7dcb2e0b6ab2384a6` |
| `tests/v5.4.2-35/review/battery-21-for-35-frozen-r2.sql` | `898f01bb88cc29e7a0f20a9eefd6010e` |
| `tests/v5.4.2-35/review/battery-26-for-35-frozen-r2.sql` | `b8553ce6c197c7eb33c445da30a2f662` |
| `tests/v5.4.2-35/review/collections-26-for-35-frozen-r2.sh` | `c89691dc64e81ea303dcfdbb1ab49880` |
| `tests/v5.4.2-35/review/battery-33-for-35-frozen-r2.sql` | `190874d122c6401363f5b08bd8642d05` |
| `tests/v5.4.2-35/review/enrollments-33-for-35-frozen-r2.sh` | `1a48b52a35a0a176e166d9a6fde40b43` |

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
| `law/payment_due/payment_due_rules.seed.sql` | `1c8aa53f2e762ff4fc176435a620fb30` |
| `law/payment_due/payment_due_rules.yaml` | `42d5046c186ec7c7f8e3157427f5aa2b` |
| `law/payment_due/payment_due_tariff.v1.schema.json` | `d9154b2f9136fecbb3baf4ad16b6a4a3` |
| `law/payment_plan/examples/payment_plan.delegated.yaml` | `cbfe4b8003d4917c9763ea6dcddba33b` |
| `law/payment_plan/examples/payment_plan.tx_residential.yaml` | `86677e82e309cf232ad3069d41d9da09` |
| `law/payment_plan/examples/payment_plan_tariff.lenient.yaml` | `a947801badd0cb9997621c920edc847f` |
| `law/payment_plan/examples/payment_plan_tariff.strict.yaml` | `63412a5f1038d15e5a8acb73f8e399cb` |
| `law/payment_plan/payment_plan.v1.schema.json` | `c8790e807957a99f526b1b3de3f8ce30` |
| `law/payment_plan/payment_plan_rules.seed.sql` | `4e6de6034eb1d7c353883802effd433d` |
| `law/payment_plan/payment_plan_rules.yaml` | `1426374a8e9fc104df051817047edee7` |
| `law/payment_plan/payment_plan_tariff.v1.schema.json` | `f4fd8ac6574933b893a41f250b4aa279` |

The live copies are identical today. The five older test files were ported in the build; each `*-port-for-35-r2.diff` in the review folder shows the port against its state before -35.

## What round 2 is

`application/collections-rules-build-2026-12-23/v5.4.2-35-r2-plan.md` lists every r1 finding acted on, what r2 does about it, and its check. `patch-35-r1-to-r2.diff`, `battery-35-r1-to-r2.diff` and `lateness-35-r1-to-r2.diff` show the changes. **First ask, for each r1 finding of yours: is it closed, and did the fix open anything?** Then read the patch as a whole. A finding of yours the plan does not mention is worth naming again.

Ryan's r2 ruling (DECISION-LOG 2026-12-23): **a late fee recorded after a bill went out does not reach it, except one recorded while the utility was being set up.**

New in r2, and read by nobody yet:

- `lateness_tariff_on_record()` [R4j]: setup means recorded on or before the go-live day (UTC); a passed go-live counts even if moved. Is there a way round it: a cleared go-live, a tariff's `created_at`, `first_issued_at`, a correction chain, a NULL?
- `due_date_delay_bill_day()`: the one statement of which bills a request reaches, used by the reader, the close floor and the proof's locks. Do the three agree everywhere?
- An end reaches only bills issued after the UTC day it was recorded; `occurred_on` decides nothing.
- `payment_plan_terms.rules_cited_on`, the later-of-two-days judgement, the setup exception, and the floors that count only activated plans. A plan paused, reactivated, or moved after activation?
- A decision cites nothing for a day to come [R4k]; a plan is not activated before its first day [R5c], loads that cite rows included.
- The comparison repeated at use, [R4f] and [R5d]. Can it wrongly refuse a fee or plan that was right on its own day?
- The proof now locks several law rows, in day order. A deadlock against a close, a request or another proof?
- Investor-owned and cooperative residential and small commercial late-fee rows are out until 16 TAC 7.45(4)(B) is read by Kyle.

## Background

-35 is the money stream's patch for what lateness costs. The base is `tally` (`sql/tu.sql`), which carries everything mirrored up to -34. -35 is the only patch in `tests/ci.sh`'s PENDING list. It adds:

- three rule families on -17's rule-terms convention, each a law table and a tariff table keyed by a customer class: when a bill is due (`payment_due_*`), what a late payment costs (`late_fee_*`), what breaks a payment plan and what it may cost (`payment_plan_*`); seventeen Texas gas law rows;
- the utility's calendar (`utility_calendar_weeks`, `utility_calendar_days`), read as known at an instant;
- the due-date delay of Tex. Util. Code ch. 182 for a customer of 60 or more (`due_date_delay_requests`, `due_date_delay_events`), and `invoice_due_date_as_of()`, the date that counts;
- `collections_decision_rules`: an eligible late-fee decision cites one law and one tariff row for each service on its bill, checked at commit; `payment_plan_terms` cites its plan law and tariff, required at activation;
- -34's version-guard comment, reissued.

Ryan's calls (DECISION-LOG 2026-12-23): **a late fee follows the rule in force on the day the bill was first issued**, through every correction, up or down. (That a cut-off needs a written notice is the second patch's.) Earlier: a full-amount fee says once or monthly (2026-11-22); nothing is assumed for a city that has not said (K-07); a tariff may be stricter than binding law, never looser.

The design is `application/collections-rules-build-2026-12-23/v5.4.2-35-design.md` (sections F1–F3, R1–R6, "Settled at the build"); the inventory is `source-inventory.md` in the same folder. The limits L1–L9 are in the patch header; the obligation on app code is AC-70. Read `sql/PATCH-LESSONS.md`'s index and the sections your questions touch.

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
- **`battery-35.sql`:** 263 checks, one transaction, rolled back.
- **`races/lateness-35.sh`:** 15 legs; `--selftest` passes.
- **`terms-35.py`:** 0 failures; both validators agree on every example and mutation of the six schemas.
- **`mutations-35.py`:** 165 of 165 caught.
- **Ported:** battery-21, battery-26, battery-33, races -26 and -33. Battery-34 needed no change.
- **`tests/ci.sh`** with -35 pending: all pass (64 steps).

## What to answer

1. **Does the patch implement the design and the rulings?** Name any requirement missed, half-done or wrong.
2. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
3. **Earlier patches' properties.** Do -17's, -26's, -33's and -34's invariants and fences still hold? Does any trigger -35 adds on `collections_decisions`, `payment_plan_terms` or `customer_program_enrollment_events` refuse a path an earlier patch takes? Are the five ports faithful (same meaning, not weakened)?
4. **Concurrency.** Is any wait, retry or lock order wrong or missing?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Limits L1–L9.** Is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv35opus`, Fable `rv35fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-35-frozen-r2.sql`. The races run as `bash lateness-35-frozen-r2.sh <name>` and commit rows: use a second clone of your own (`rv35opusr`, `rv35fabler`) with the patch applied. Do not run `mutations-35.py` (it uses one shared database name); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-35/review/codex-r2-probes/`. Each probe runs as the owner, on a fresh clone with frozen r2 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-35/review/<you>-r2.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
