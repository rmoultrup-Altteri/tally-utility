# Review brief: v5.4.2-34 r1: one record of everything sent (notices, wave 5)

**Date:** 2026-12-22. **Kind:** patch review, round 1.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r1.sql` | `b46b87e9cc0902036cad56dd2d334a67` |
| `tests/v5.4.2-34/review/battery-34-frozen-r1.sql` | `05c92a539e48797ca07cce4d0c08b431` |
| `tests/v5.4.2-34/review/communications-34-frozen-r1.sh` | `3fe6058677a2d5241121efd899b189d3` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r1.py` | `daa8f0c2ab7a95728797d0cca75f5ef0` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r1.sql` | `35e85bcf850e44f3d7fdad3b3df33b36` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r1.sh` | `3c877f7b180b5cc0859160b533e26495` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r1.sql` | `b2e1cc3f9b7111239d548837b0b022c5` |

The live copies (`sql/v5.4.2-34-communications.sql`, `tests/v5.4.2-34/`, battery-13, battery-26, race -26 and battery-33) are identical today. The four older test files were ported in the build; `<name>-port-for-34.diff` in the review folder shows each port against its state before -34.

## Background

-34 is the money stream's patch for notices: one add-only record of every item sent to a customer (`communications`, with outcomes in `communication_events`), the wording it was sent in (`notice_templates` → numbered, dated, approved `notice_template_versions` → per-language-and-format `notice_template_variants`), consent and accessible-format preferences, and the acts that must cite what was sent (a reminder or shutoff-notice step, an executed disconnection, an enrollment lapse).

The base is `tally` (`sql/tu.sql`), which carries everything mirrored up to -33 (program enrollments). -34 is the only patch in `tests/ci.sh`'s PENDING list.

Ryan's two calls (DECISION-LOG 2026-12-21, both entries):
1. **One record for everything sent, bills included.** A bill is `sent` only because a `bill` communication says so: the first one moves a pending bill to sent and writes `invoices.sent_at`; delivery attempts, failure and confirmation are projections of the record. A direct write of any of them is refused.
2. **The notice left at a disconnection is a utility setting, required by default.** `settings.disconnect_notice_left_required`, read through `tenant_configuration_history` as of the visit's arrival (`disconnect_notice_left_required_as_of`); never set means required.

Rulings, in `gas-billing-memory/application/`: Kyle 5.1 (a termination notice's method is recorded even when unlawful; consent does not override a mailed termination notice), R-3/R-6 (electronic delivery only with a live grant; withdrawal always succeeds and forces mail; delivery elected, default `mail`), K-06 (accessible-format preference and the format sent), R-07 (a lapse follows its notice), D-3 (a third party is a `customer_contacts` row), D9-1 (the supervisor's no-evidence approval at a disconnect). Invariants: CI-094, CI-095, CI-097, CI-068, CI-070, CI-066, CI-093.

The design is `application/notices-build-2026-12-21/v5.4.2-34-design.md` (sections T, L, B, N, P, M, Q, R and "Settled in writing the tests and the draft"); the inventory is `source-inventory.md` in the same folder. Residuals R1–R9 are in the patch header. Read `sql/PATCH-LESSONS.md`'s index and the sections your questions touch.

## Calls to check in particular

- **Wording frozen once approved** (T2a–T2e, T4): approval by an active `tenant_admin` of the utility, stamped from the session (not named by the caller); an approved version changes only by one end date and retirement; approved only with a variant; approved versions of one template never overlap (exclusion constraint, `status = 'approved'` only: does a retired version's bracket matter?); an end date never before the day of a sending that used the version (T2e, found while writing the races). Variants frozen with their version. Approved `bill_messages` frozen the same way. Any path to change what an approved version says?
- **The record is add-only** (L1, L7): no UPDATE or DELETE for any app role on `communications` or `communication_events`; `sent_at` never after `recorded_at`; the recorder is the session's active user of the same utility (`communication_recorder`). A regulated kind names an approved variant of its own kind in effect on the sent day (UTC), with that variant's language and format (L2a, L2b, L3); a door hanger is by hand at a named premises (L2c); a bill, location or contact named is the customer's own (L9, L5); a copy names a contact, carries its original's kind and content hash, and is never copied (L5). Any channel is accepted, consented or not (Kyle 5.1): is that what the rows allow?
- **Outcomes** (L6): between the sending and now; no `delivered` after a `bounced` or `returned`. Any order the guard misses?
- **A bill's sending** (B1–B3): an issued bill, not held or void, carrying its own image hash, through the -05 pre-delivery gate; the first moves pending → sent and writes `sent_at` once; a bill past pending gets `sent_at` only. Is there any path to `invoices.status = 'sent'`, `sent_at`, `delivery_attempts`, `delivery_failed_reason` or `delivery_confirmed_at` that is not the record (each role, replica mode, a writable CTE, a multi-row insert, a trigger of another patch at depth 2)? Does anything mirrored still write those columns directly (grep `tu.sql`: the void, hold, reissue and dunning paths)? Is the backfill described in design section M actually in the patch, and if not, does that matter?
- **Acts cite what was sent** (N1a, N1b, N2a, N2b, N3): a disconnection notice checked against its decision as live on its sent day through -26's `collections_act_check`; a `shutoff_notice_sent` / `reminder_sent` step cites its communication of its bill, customer and (for a notice) decision, and no other step cites one; an executed disconnect cites its final read of the order's meter (or the no-evidence approval) and, when the setting is on as of arrival, the notice left at the premises on the visit's day. Backdating a setting row (`effective_from` in the past, change_source `manual`): can it release a visit already recorded, or admit one that should be refused? The lapse: the fill (`a0_fill_enrollment_event_notice`) before -33's guard refuses nothing and reads nothing without a session user; every N3 refusal (`c_require_enrollment_lapse_notice`) runs after -33's guard. Does the fill ever change a row -33 would otherwise refuse into one it admits?
- **Preferences** (P1–P4): format needs and consents add-only; electing electronic bill delivery needs a live grant for bills; a withdrawal moves the election to mail in the same statement; `customers.billing_delivery_method` default now `mail`. Can an election survive its grant's withdrawal (two sessions, a grant of the wrong scope or channel, a withdrawal naming another customer's grant)? Does the new default or the new `customers` trigger break any mirrored path that inserts customers (onboarding, imports, -15, -19)?
- **Loads** (M): `tenant_load_window_open` restates -33's rule; loads skip wording and decision. Is a load a path around the rules after go-live?
- **Locks** (header): a communication share-locks its version, then the bill (FOR NO KEY UPDATE), then -26's decision locks; an outcome, a format need and a consent lock the customer row, then the bill; READ COMMITTED only. Is any check a read without the lock that orders it? Is a deadlock possible that the stated 40P01 retry doesn't cover, in particular against -26's and -33's own lock orders?
- **Tenancy, grants, RLS, the invariants**: the new tables' policies and grants; `assert_communication_guard_invariants` pins every -34 trigger and grant and refuses an added one; -26's `assert_collections_guard_invariants` and -33's `assert_enrollment_guard_invariants` are carried forward with refilled lists only (the fill script checks this). Are the refilled lists right?

## Results so far (reproduce them)

- **Strict apply, twice** (`search_path = ''`, `check_function_bodies = on`) on a fresh clone of `tally`, 2026-12-22: the first applies cleanly; the second is skipped by its marker, the table `communications`. `assert_communication_guard_invariants()` passes after it.
- **`battery-34.sql`:** 158 checks, one transaction, rolled back; passes with the invariants.
- **`races/communications-34.sh`:** CM1–CM9, 18 checks, each leg seen waiting on a lock where it should; `--selftest` passes.
- **Ported:** battery-13, battery-26 (with new checks N2v–N2y: the setting off, on, off again), race -26 (35 of 35), battery-33 (with S4o0–S4o3: a lapse cites a lapse-notice communication; a reference and a day alone are refused).
- **`tests/ci.sh`** with -34 pending (2026-12-21): all steps pass but one, -16's race R17 (`utility_service_profiles`, not a -34 table), whose lock wait was not seen once; three re-runs on a clone passed 20 of 20 each. A timing miss, recorded in the stream's handoff.
- **No mutation runner yet.** Earlier patches had one (`mutations-33.py`); -34 doesn't. Say which guards most need one.

## What to answer

1. **Does the patch implement the design and the rulings?** Name any requirement missed, half-done or wrong.
2. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
3. **Earlier patches' properties.** Do -05's gate, -13's, -21's, -25's, -26's and -33's invariants and fences still hold with -34 applied? Does any trigger -34 adds on an earlier patch's table (`invoices`, `customers`, `dunning_events`, `service_order_field_visits`, `customer_program_enrollment_events`, `tenant_configuration_history`, `bill_messages`) refuse a path an earlier patch's trigger or role takes? Are the four ports faithful (same meaning, not weakened)?
4. **Concurrency.** Is the lock order followed everywhere?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Residuals R1–R9.** Is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r1.sql`. The races run as `bash communications-34-frozen-r1.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r1-probes/`. Each probe runs as the owner, on a fresh clone with frozen r1 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r1.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
