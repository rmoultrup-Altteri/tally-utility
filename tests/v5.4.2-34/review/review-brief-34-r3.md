# Review brief: v5.4.2-34 r3: one record of everything sent (notices, wave 5)

**Date:** 2026-12-22. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's round-3 files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-34/review/patch-34-frozen-r3.sql` | `09f439855632e3addbccafe3e3c93c67` |
| `tests/v5.4.2-34/review/battery-34-frozen-r3.sql` | `e901a5cf57ce8e4ba6fc42d85c8c2865` |
| `tests/v5.4.2-34/review/communications-34-frozen-r3.sh` | `b82bdfc225499a7c176a0296a1e1aadc` |
| `tests/v5.4.2-34/review/fill-manifest-34-frozen-r3.py` | `912401f40190b686886ea6ad0fc23e22` |
| `tests/v5.4.2-34/review/mutations-34-frozen-r3.py` | `ca2bb4b0921c44f297ea477a91f10cbf` |
| `tests/v5.4.2-34/review/battery-26-for-34-frozen-r2.sql` | `f250b5656cc8a92b0526320c9e50d12f` |
| `tests/v5.4.2-34/review/collections-26-for-34-frozen-r2.sh` | `8689f6e9610fda9f12eeabdf5d75fc87` |
| `tests/v5.4.2-34/review/battery-33-for-34-frozen-r2.sql` | `12bef3d28d13df126023dc6795aa4996` |
| `tests/v5.4.2-34/review/battery-13-for-34-frozen-r1.sql` | `7420c249ef913f8cb5ebcf6f7744f4c1` |

The live copies are identical today. Battery-26, race -26 and battery-33 are unchanged since round 2 (their r2 copies apply); battery-13 since round 1. Each file changed since round 2 has an r2→r3 diff beside it: `<name>-r2-to-r3.diff`.

## Background

Read round 1's brief (`review-brief-34-r1.md`) for the patch, Ryan's calls and the rulings, and round 2's (`review-brief-34-r2.md`). Round 2's three reports (`opus-r2.md`, `fable-r2.md`, `codex-r2.md`, with Codex's probes, their outputs and the author's run summary) are open to everyone.

What round 2 found and what r3 was to change is the plan `application/notices-build-2026-12-21/v5.4.2-34-r3-plan.md` (items 1–10, and its "As built" section). Every item was settled by a standing rule; no new decision by Ryan. The design's section "Settled in round 3" summarises r3; the patch header has an r3 paragraph, a rewritten lock order and residual R15 replaced.

## Where r3 departs from the plan (check these in particular)

1. **Item 2's retry is on the decision, not the notice.** `c_enforce_decision_after_notices` (a -34 trigger on -26's `collections_decisions`, after `b_enforce_collections_decision`, which holds the subject's lock) refuses 40001 a successor whose transaction began at or before the `sent_at` of a disconnection notice under the decision it supersedes. Is `c.sent_at >= now()` the right boundary given that `sent_at` is caller-supplied (never after `recorded_at`) and that a decision's `created_at` is its transaction start? Can a notice still be recorded against a decision the stamps then call superseded at its mailing (a notice whose `sent_at` is backdated below a successor already committed: it is refused by A4 as of `sent_at`; one backdated below its own decision: refused by the new `created_at > sent_at` rule)? Does the trigger see every committed notice under the lock (RLS for `tally_core`, which records decisions)?
2. **Item 5:** the clause "never later than an end already set" was dropped as implied by the other two. Is it?
3. **Item 6:** the backfill is now an owner-only function, `backfill_bill_sendings()`, called once by the patch. The projection writes the record's values exactly. Is a function left in the schema acceptable, and are its grants right?

## Calls to check in particular

- **The step as a log line (item 1):** the carried `enforce_dunning_event` passes `p_live = false` to `collections_act_check` for a `shutoff_notice_sent` step citing a communication; that skips A4, A10 and A11 for the step. A11 (void bill) is still refused later in the same function (E2c); A10's blocks were checked on the notice. Is anything a live check protected now lost? Is the step's binding (`enforce_dunning_communication`: tenant, customer, bill, kind, not a copy, the notice's decision, the notice's UTC day) complete?
- **The notice as of its mailing (item 2):** `collections_act_check(…, p_at = NEW.sent_at)` and `v_dec.created_at > NEW.sent_at` refused. A10's blocks as of `sent_at` too: is that right for a notice recorded late?
- **The setting (item 3):** after go-live a row for the key is refused below trigger depth 2 and stamped `clock_timestamp()` otherwise; before go-live, rows load with their own dates. The visit `PERFORM … FROM tenants … FOR SHARE` before reading the setting. Lock order: the visit takes -26's locks, then the tenants row; a settings change takes the tenants row, then writes history (and -33's load-window closing trigger). Any inversion? Any other writer of this key's history after go-live (onboarding, -33's closures)? Does the share lock block anything that should not wait?
- **The final read (item 4):** `coalesce(…, false)`.
- **Retirement (item 5):** the relaxed bracket check `OR (status = 'retired' AND effective_end = effective_start - 1)` and the exclusion's new WHERE (`status = 'approved' OR (status = 'retired' AND (effective_end IS NULL OR effective_end >= effective_start))`). Can an empty-bracket row reach the exclusion's range expression? Can a version be retired twice, or its empty bracket be used by a sending?
- **Invariants:** lists refilled (TRIGGERS 34, FUNCS 35; -26's TRIGGERS 31).

## Results so far (reproduce them)

- **Strict apply, twice** on a fresh clone of `tally`: the first applies cleanly; the second is skipped by its marker.
- **`battery-34.sql`:** 254 checks; the invariant checks (V5, H4, H5) last.
- **`races/communications-34.sh`:** CM1–CM19, 35 checks; `--selftest` passes (seqleg's seven literal cases included). CM17 (setting against a visit) and CM18 (Fable's earlier-begun successor) fail against frozen r2.
- **Ported:** battery-13 94, battery-26 428, race -26 35 of 35, battery-33 249.
- **`tests/v5.4.2-34/mutations-34.py`:** 96 mutations. Full run 2026-12-22 after the self-test: 93 of 96 caught at their named checks; of the three missed, two were caught by an earlier check (M11 by CM13b, since the projection's values are now exact; M102 by N1e) and were renamed, and one had no check (M110, a door hanger at the customer's other premises), so R3-4c was added. Those three were rerun: 3 of 3. No mutation restores r2's monotone projection: with the backfill's refusal and the bill fence, it cannot differ from the exact one on any bill (r3 plan, As built).
- **`tests/ci.sh`** with -34 pending: all 60 steps pass (2026-12-22).

## What to answer

1. **Is each round-2 finding closed?** Go through the r3 plan's items 1–10: closed, partly closed or open, with evidence. Judge the three departures above.
2. **Did r3 open anything new?** A path around a rule, a refusal of a true fact, a lock inversion, a regression in an earlier patch.
3. **The tests and the mutations.** Is any new check weaker than its label? Which guard has no mutation, or one named at the wrong check?
4. **Residuals R1–R15.** Is any blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv34opus`, Fable `rv34fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-34-frozen-r3.sql`. The races run as `bash communications-34-frozen-r3.sh <name>` and commit rows: use a second clone of your own (`rv34opusr`, `rv34fabler`) with the patch applied. Do not run the mutation runner (it drops and recreates its own database and takes over an hour); read it.

**Codex reviews source only.** Do not run docker, psql, `ci.sh`, the races or the mutations. Every database claim must be a probe file in `tests/v5.4.2-34/review/codex-r3-probes/`. Each probe runs as the owner, on a fresh clone with frozen r3 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-34/review/<you>-r3.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
