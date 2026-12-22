# Review brief: v5.4.2-34 r2: one record of everything sent (notices, wave 5)

**Date:** 2026-12-22. **Kind:** patch review, round 2.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's round-2 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r2.sql` | `6cbaf9a722a2f6ab20b6e88b211f6a36` |
| `tests/v5.4.2-34/review/battery-34-frozen-r2.sql` | `c74153d31dbe1190e61d2179f5cea534` |
| `tests/v5.4.2-34/review/communications-34-frozen-r2.sh` | `a39ac1f82e88afe496a4f5b31cd18435` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r2.py` | `531f359d912267236d966833f07e5893` |
| `tests/v5.4.2-34/review/mutations-34-frozen-r2.py` | `10f0b3f4ab1c9dbf86c1ae8cfdf0d7c2` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r2.sql` | `f250b5656cc8a92b0526320c9e50d12f` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r2.sh` | `8689f6e9610fda9f12eeabdf5d75fc87` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r2.sql` | `12bef3d28d13df126023dc6795aa4996` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |

The live copies (`sql/v5.4.2-34-communications.sql`, `tests/v5.4.2-34/`, battery-26, race -26 and battery-33) are identical today. Battery-13 is unchanged since round 1 (`battery-13-for-34-frozen-r1.sql` still applies). Each changed file has an r1→r2 diff beside it: `<name>-r1-to-r2.diff`.

## Background

Round 1's brief (`review-brief-34-r1.md`) describes the patch, Ryan's two calls of 2026-12-21, the rulings and invariants; read it first. Round 1's three reports (`opus-r1.md`, `fable-r1.md`, `codex-r1.md`, with Codex's probes and their outputs) are now open to everyone: read them for what was found.

What round 1 found, and what r2 was to change, is the plan: `application/notices-build-2026-12-21/v5.4.2-34-r2-plan.md` (items 1–20, and two questions). Both questions are settled (DECISION-LOG 2026-12-22, two entries):
- **Q1, Ryan:** a withdrawal moves the customer to mail only when no live email grant for bills remains; a second live grant of the same channel and scope for one customer is refused.
- **Q2, Kyle's coda ruling R-3/R-6** (`gas-billing-memory/application/kyle-decisions-2026-08-26-coda-items-4-7.md`): customers paperless in the old system are grandfathered, not given an invented grant; while the load window is open a customer may be written with an electronic election and no grant; `customers_electronic_without_consent(tenant)` lists them.

The design's new section "Settled in round 2" summarises r2 in design terms. The patch header's lock order is rewritten and residuals R10–R15 are added.

## Where r2 departs from the plan (check these in particular)

1. **Item 4, the notice-left setting.** Built: only the forward-only rule (after go-live, a row for `settings.disconnect_notice_left_required` may not take effect before it is recorded; trigger `a_enforce_notice_left_setting_forward` on `tenant_configuration_history`). Not built: "`changed_by` is the session's tenant_admin", because these rows are written by the trigger on `tenants` with no session user. Is the forward-only rule alone enough to close Codex B1 / Opus S2 / Fable S3? Is `effective_from < now()` the right comparison (residual R15: a visit recorded while the setting's transaction is open reads the earlier setting)?
2. **Q2's elections.** Built: any write while the load window is open may elect electronic delivery with no grant; no session user is required (residual R14 extended). Is the load window alone a sufficient mark of a load here?
3. **Item 19, the backfill.** Planned: one `delivered` or `bounced` load event per bill whose old delivery columns say so. Built instead: the projection keeps pre-34 values (attempts never fall, `LEAST` for the first confirmation, the old failure kept until the record has one), and the backfill refuses by name any sent bill with half an image pair or `status = 'sent'` with no `sent_at`. Equivalent? Any value lost?
4. **Item 18, `project_bill_sending`'s grant.** Planned: revoke from `tally_app`. Built: revoked from PUBLIC only; `tally_app` keeps EXECUTE because the AFTER trigger calls it as the invoker (revoking it refused every bill sending with 42501). Can an app session call it directly to any effect it could not reach through the record?
5. **Item 5, the late notice log.** Built: -26's `enforce_dunning_event` carried forward with one change: for `shutoff_notice_sent` citing a communication, `collections_act_check`'s `p_at` is the communication's `recorded_at` (so the superseded test reads only decisions recorded by then). The plan said "as of its sent day". Is `recorded_at` the right instant?

## Calls to check in particular

- **Consent (item 1, Q1):** `customer_consent_live_now` (a grant is live when no withdrawal names it) read after the customer lock; consents' `recorded_at := clock_timestamp()`; the electronic election pins READ COMMITTED; a duplicate live grant refused [P2]. Any route left by which an election survives the last bills grant's withdrawal? Does the load-window exemption reopen one after go-live?
- **The projection (items 2, 6, 7):** locks the bill first; returns on a void or missing bill; copies excluded from all three reads; monotone update. Any path by which the bill's delivery columns disagree with the record (in either direction)?
- **Wording (items 3, 9, 12):** READ COMMITTED on every version update; retirement needs an end date at or before today; the exclusion covers `approved` and `retired`; no sending before its version's approval day except a load; a retired version cited for its own days. Bill messages: draft → active only by the session's supervisor, stamped; frozen once active.
- **Acts (items 5, 8, 10, 13):** a disconnection notice share-locks its bill after -26's subject lock and is refused on a void bill; unique indexes for one step, one visit, one lapse per communication; a step dated its communication's day; the final read a final or turn-off read of the visit's UTC day, active.
- **Outcomes (item 14):** ordered by `occurred_at` both ways under the customer lock.
- **Locks:** the header's rewritten order. Any inversion against -26's or -33's orders introduced by the new locks (the projection's bill lock taken inside an outcome that already holds the customer; the notice's bill share lock after -26's subject lock)?
- **Invariants:** the refilled lists (TRIGGERS 33, CONSTRAINTS 76, FUNCS 33, COLUMNS 83, INDEXES 11; -26's TRIGGERS 30, FUNCS 32; -33's INDEXES 3); the new check that `customers.billing_delivery_method` defaults to `'mail'`.

## Results so far (reproduce them)

- **Strict apply, twice** on a fresh clone of `tally`: the first applies cleanly; the second is skipped by its marker.
- **`battery-34.sql`:** 221 checks, one transaction, rolled back. The invariant checks (V5, H4, H5) run last, so the mutation runner reaches each named check first.
- **`races/communications-34.sh`:** CM1–CM16, 29 checks. CM10–CM15 were each run against frozen r1: every one failed there, each on the bug it targets (CM13 on its readback, CM13b). `--selftest` passes.
- **Ported:** battery-13 94 (unchanged), battery-26 428 (its visit helper now records a turn-off read on the arrival's day), race -26 35 of 35 (turn-off reads dated today), battery-33 249 (the lapse wording's approval moved back a year by the owner).
- **`tests/v5.4.2-34/mutations-34.py`:** 65 mutations, in round 1's order of need (plan item 17). A clean full run on 2026-12-22: 65 of 65 caught, each at its named check, after the self-test (15 classifier cases and the race file's `--selftest`). The item-16 checks (R2-16a–l) were added to the battery during that run, after every named check and before V5; they precede no named check.
- **`tests/ci.sh`** with -34 pending: all 60 steps pass (2026-12-22).

## What to answer

1. **Is each round-1 finding closed?** Go through the plan's items 1–20 and Q1–Q2: closed, partly closed, or open, with evidence. Judge the five departures above.
2. **Did r2 open anything new?** A path around a new rule, a refusal of a true fact, a lock inversion, a regression in an earlier patch's property.
3. **The tests and the mutations.** Is any new check weaker than its label? Which guard has no mutation, or a mutation whose named check is not the one that should catch it?
4. **Residuals R1–R15.** Is any of them blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r2.sql`. The races run as `bash communications-34-frozen-r2.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied. Do not run the mutation runner (it drops and recreates its own database and takes over an hour); read it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutations. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r2-probes/`. Each probe runs as the owner, on a fresh clone with frozen r2 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r2.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
