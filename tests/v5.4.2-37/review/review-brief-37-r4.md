# Review brief: v5.4.2-37 r4: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 4.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r4 files. All r1, r2 and r3 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r4.sql` | `94ce3952d30a5e260775d90d78ad3b24` |
| `tests/v5.4.2-37/review/battery-37-frozen-r4.sql` | `06d3378a3538492f3f0026fd77b1fc8e` |
| `tests/v5.4.2-37/review/terms-37-frozen-r4.py` | `cdd09397ed10b3f4cc43eb7f4b8480c9` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r4.sh` | `70f604ba047777e62914c690b05af0ac` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r4.py` | `7ee5df42a4214bdcedb36e7d4443c003` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r4.py` | `deb79b317d20d8bb644f82f779b16eea` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r4.py` | `cf7c6a9bfb83ede210b3a935f64dd7bb` |
| `tests/v5.4.2-37/review/embed-37-frozen-r4.py` | `3c016a2bff2b4a83f3a1819afe6f6a52` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r4.sql` | `868b36aecf92f6058d49ce8e6d513630` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r4.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r4.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r4.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r4.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r4.sql` | `9001fae1a54633a84121c31febef2ab6` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r4.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r4.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `8ba9f6612f80b3cc6ee92aa79c017f2e` |
| `law/disconnect/disconnect_rules.seed.sql` | `44841435a36aa1b1ad92ace2c6348ced` |
| `law/disconnect/disconnect_rules.yaml` | `7342e480efebe685a66ed3e1bcca1987` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `094715511c4bad01e7360fdb918fc65d` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `0252219bb78c8a25e21ac6b2f99a5542` |
| `law/disconnect/examples/disconnect.tx_city_residential.yaml` | `81187469c9d53a71914cf1972fe9578e` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `bfa44b59134d3ea54213068c32ffaf53` |
| `law/disconnect/examples/disconnect.tx_district_residential.yaml` | `5f7ce1d5af1d5433b3c4af2b2865f926` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `d7118d584ba8e2c3951828f6d2cf1d73` |
| `law/disconnect/examples/disconnect.tx_small_commercial.yaml` | `3a65a98e992627fa7ab59fca1f84bf36` |
| `law/disconnect/examples/disconnect_tariff.brady.yaml` | `00f537b6447fe0f1e1d69e691d238bb4` |
| `law/disconnect/examples/disconnect_tariff.brenham.yaml` | `f7c9ff00383d75f30399b97835a2c3f5` |
| `law/disconnect/examples/disconnect_tariff.cps.yaml` | `3b842b8682e360373f3c13e84995662d` |
| `law/disconnect/examples/disconnect_tariff.known_danger.yaml` | `e45ad97d32c369a36134eaf50df06eb4` |
| `law/disconnect/examples/disconnect_tariff.sealy.yaml` | `4f5d040239ddbc1e49bda7ab1565d777` |
| `law/disconnect/examples/disconnect_tariff.stinnett.yaml` | `027963ba125e93dedcaf72ebeed30230` |
| `law/fixtures/disconnect-states/examples/disconnect.ga_residential.yaml` | `bd4d838a99125b3ddaa0f3ed0b644648` |
| `law/fixtures/disconnect-states/examples/disconnect.il_municipal.yaml` | `c72c8bd8810d99fee89f9b980f021584` |
| `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml` | `9098212020c87ce88841bfb13863dd2e` |

The live copies are identical today. What changed since r3: `patch-37-r3-to-r4.diff`, `battery-37-r3-to-r4.diff`, `terms-37-r3-to-r4.diff`, `disconnect-37-r3-to-r4.diff`, `mutations-37-r3-to-r4.diff`, `fill-manifest-37-r3-to-r4.diff`, `make-schemas-37-r3-to-r4.diff`.

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. On r3, Opus and Codex said "not yet", Fable "ready" with four things to fix. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r4-plan.md` lists every finding and the answer, and what Kyle's rulings of 2026-12-02 changed**; read it first, then the diffs. The rulings are in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, batch 6. Limits L1-L12 are in the patch header. -32 (Texas places, another stream's) is also pending in `tests/ci.sh`; it is not under review.

## Calls to check in particular

- **The pledge terms, before the format is fixed at the mirror:** `protects` (three ends) and `short_pledge` (three answers), their comparison with the law, and the Texas residential row. Is each ruling said rightly? Can a term be read two ways? Is the ranking of `short_pledge` right?
- **`agency_pledge_acceptances`:** its key, columns, fences, tenancy, and the lock it shares with a pledge's events.
- **An agency's returned payment** [R2o]: which payments count, the time compared, the statuses a payment can pass through, a payment restricted to a bill or a line, and whether it refuses an honest cut-off.
- **The day a notice names** [R3f] and the days between steps [R2k], by each day an evening sending may have gone out.
- **Which bills inside a consolidated bill keep a notice alive** [R2l], and what a notice would stop (`disconnect_services`): several services, fees, drafts, other premises, a bill voided and issued again.
- **The close floor** now counts notices sent: does it hold a rule open that should close, or miss one?
- **The tests:** does each new check fail without its fix, for the reason its label gives?

## Known limits, not findings

L10 to L12 in the header, and "Left as they are" in the plan. Say so if a reason given there is wrong.

## Results so far (reproduce them)

- **`battery-37.sql`**: 333 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes, DR10 new. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 173 of 173 caught (ten on a rerun, after seven labels were corrected and two checks added).
- **`tests/ci.sh`** with -32 and -37 pending: 89 steps, all pass (2026-12-30).

## What to answer

1. **Is every r3 finding answered?** Name any that is half-done or wrong.
2. **Did r4 break or loosen anything** r3 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape.
4. **Do the pledge terms and the bounced-payment rule say what Kyle ruled?**
5. **The tests.** Is any check weaker than its label?
6. **What would be costly to change after the mirror** (formats, keys, columns, seeded rows), if anything here is wrong?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r4.sql`. The races run as `bash disconnect-37-frozen-r4.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r4-probes/`. Each probe runs as the owner, on a fresh clone with frozen r4 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r4.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
