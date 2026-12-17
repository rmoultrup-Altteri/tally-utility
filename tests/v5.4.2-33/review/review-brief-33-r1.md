# Review brief: v5.4.2-33 r1 — program enrollments

**Date:** 2026-12-17. **Kind:** patch review, round 1.
**Reviewers:** Opus, Fable and Codex, independently. Do not read each other's files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-33/review/patch-33-frozen-r1.sql` | `cf068809ec3dd58bb5e66759a217c8ae` |
| `tests/v5.4.2-33/review/battery-33-frozen-r1.sql` | `09763b6e3f335392335a69312ab013bd` |
| `tests/v5.4.2-33/review/enrollments-33-frozen-r1.sh` | `2e69bb60fee1981373e612f93ae2228e` |
| `tests/v5.4.2-33/review/mutations-33-frozen-r1.py` | `7e22fbc5277ae5ac82273c617fd1e6ea` |
| `tests/v5.4.2-33/review/fill-manifest-33-frozen-r1.py` | `478074accd2249746c3bcdfe5482b089` |
| `tests/v5.4.2-33/review/battery-19-for-33-frozen-r1.sql` | `c0abba774bd2378562c2bc6be77b1452` |
| `tests/v5.4.2-33/review/battery-25-for-33-frozen-r1.sql` | `629297005e69f48f1e4844afe2101057` |
| `tests/v5.4.2-33/review/battery-26-for-33-frozen-r1.sql` | `d74235db2ed1bd3c84b1f02bf034e1fc` |

The live copies (`sql/v5.4.2-33-program-enrollments.sql`, `tests/v5.4.2-33/`, and batteries -19, -25, -26) are identical today. The three older batteries were ported to the event path in the build; `battery-NN-port-for-33.diff` shows each port.

## Background

-33 is the money stream's patch for program enrollments: the records that put a customer under a protection (medical certificate, payment arrangement, moratorium and similar) or another program, and that drive `customers.do_not_disconnect` through `recompute_do_not_disconnect` (unchanged). Before -33 an enrollment's status was a column anyone with UPDATE could write; nothing recorded who moved it, when, or why.

The base is `tally` (`sql/tu.sql`), which carries everything mirrored up to -26 (collections decisions, mirrored). -33 is the only patch in `tests/ci.sh`'s PENDING list.

Ryan's call (DECISION-LOG 2026-12-16): **an end date alone does not end a protection.** A protective enrollment leaves active only by a recorded status change; a dated one past its end is listed by `enrollments_past_end` for the core to lapse, with a notice. The rulings, in `gas-billing-memory/application/`: Kyle R-07 (an add-only, dated history of status changes; a lapse is preceded by a notice), R-38 attachment 2 (lifting a protection needs a supervisor and an evidence reference), CCK-15 (never retroactive), K-CCK (fail toward protection), K-07 (no assumed defaults). Texas munis are not bound by 16 TAC §7.45 (memory: their rules are tariff rows), so §7.45's medical-hold details are wave 7's, not this patch's.

The design is `application/enrollments-build-2026-12-16/v5.4.2-33-design.md` (sections S, F, P, M, the lock order, tests, "Built"); the inventory is `source-inventory.md` in the same folder (what is in and out of scope, and why). Residuals R1–R7 are in the patch header. Read `sql/PATCH-LESSONS.md`'s index and the sections your questions touch.

## Calls to check in particular

- **Status only by events** (S1, S2): the enrollment row's guard refuses a direct status write by any role at trigger depth < 2, and a new row not pending. The event guard fills `from_status`, `recorded_by` (from `app.user_id`), `recorded_at`, and moves the status in the BEFORE trigger. Is there any path to `customer_program_enrollments.status` that is not an event? (Every role: tally_app, tally_core, the owner roles of earlier patches; the superuser; ALTER TABLE … DISABLE TRIGGER is out of scope. Multi-row inserts, a writable CTE, COPY.) Does the depth fence admit anything it should not (a trigger of another patch at depth 2 writing status)?
- **Allowed moves** (S3) and the activation date (S3b). Is any move admitted that should be final?
- **Lifting a protection** (S4, S5): the supervisor (`tenant_admin` of the enrollment's own utility, active) and an evidence reference for a cancel or an event-type expiry; a calendar expiry only after the end date and with a notice sent before it takes effect; nothing before today (UTC). Are `breached` and `completed` rightly ungated beyond their reason and cause? Is a platform admin impersonating a utility a supervisor here, and should it be?
- **Renewal** (S6): a deferrable exclusion constraint replacing the unique index of the same name; the successor activated first, then the predecessor superseded by a nested event, then the constraint made immediate. Can two actives of one type survive a transaction? Does anything already mirrored depend on the old index (ON CONFLICT, a lookup by name)? Does the protection flag ever flip false and back?
- **Frozen facts** (F1): type, dates, expiry type, renewal link once not pending; the tenant always. Anything left editable that a protection's meaning depends on?
- **Payment plans** (P3–P6): terms and installments only for a pending payment_arrangement of the same utility; at activation numbered 1..n, dated strictly in order, summing to the covered amount; a breach names its cause, a missed installment one of the plan's, already due; `breach_applies` per program type; a medical hold's installment agreement link (same customer, a payment_arrangement, set once).
- **Loads** (M2): `is_load` events dated on or before `tenants.cutover_date` (or the utility has none); they skip the supervisor and the forward-only rule. Is a load a path around the gates after go-live? Can the app set `is_load`, and should it?
- **Locks** (header): enrollment FOR UPDATE, then the predecessor, then the customer; plan rows FOR SHARE on their enrollment; READ COMMITTED only. Is any check a read without the lock that orders it? Can two sessions deadlock in a way the stated retry does not cover?
- **Migration** (M1): one backfilled event per existing enrollment with no recorder; the recorder check allows that only when `from_status` is null. Can the app forge a backfill-shaped event?
- **Tenancy, grants, RLS, the invariant**: the new tables' policies and grants; `assert_enrollment_guard_invariants` pins what it should, and refuses an added trigger or grant.

## Results so far (reproduce them)

- **Strict apply, twice:** `search_path = ''`, `check_function_bodies = on`. The second run is skipped by its marker, the table `customer_program_enrollment_events`.
- **`battery-33.sql`:** 155 checks, one transaction, rolled back.
- **`races/enrollments-33.sh`:** ER1–ER6, 10 legs, each seen waiting on a lock.
- **`mutations-33.py`:** 68 of 68 caught, each at its named check as the first failure. M34 (a renewal reading its predecessor without FOR UPDATE) is not run: measured redundant, since both sessions already serialize on the customer row.
- **`tests/ci.sh`:** 58 steps, all pass, with -33 pending (2026-12-17; four checks were added after that run, then battery and races re-run alone).

## What to answer

1. **Does the patch implement the design and the rulings?** Name any requirement missed, half-done, or wrong.
2. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
3. **Earlier patches' properties.** Do -19's, -24's, -25's and -26's invariant functions and fences still hold with -33 applied? Does any trigger -33 adds on `customer_program_enrollments` refuse a path an earlier patch's trigger or role takes (the dispute and agency-pledge triggers, `recompute_do_not_disconnect`, -26's decisions reading the flag)? Are the three ports faithful (same meaning, not weakened)?
4. **Concurrency.** Is the lock order followed everywhere?
5. **The tests.** Is any check weaker than its label? Does any mutation pass for the wrong reason? What is missing?
6. **Residuals R1–R7.** Is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv33opus`, Fable `rv33fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutation runner. Every database claim must be a probe file in `tests/v5.4.2-33/review/codex-r1-probes/`. Each probe runs as the owner, on a fresh clone with frozen r1 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `mutations-33.py`; it uses fixed database names. Do not run `tests/ci.sh`.
- Run `enrollments-33.sh` only against your own clone; it commits rows.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clone when done.

**Output:** `tests/v5.4.2-33/review/<you>-r1.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
