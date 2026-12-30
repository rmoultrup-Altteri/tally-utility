# Review brief: v5.4.2-37 r6: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 6: a check of the changes since r5, not a full review.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r6 files. All earlier reviews are open to you. **Keep your probes in a scratch folder of your own**: in round 4 two reviewers wrote over each other's.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r6.sql` | `af0485ed2fce10a9e2e8cf9906dba5df` |
| `tests/v5.4.2-37/review/battery-37-frozen-r6.sql` | `8ae99e3e20f244672c55297cd0be554f` |
| `tests/v5.4.2-37/review/terms-37-frozen-r6.py` | `7970da6cb51a7a98c516cc8afdd020cd` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r6.sh` | `70f604ba047777e62914c690b05af0ac` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r6.py` | `ecf0cb0639979519335937b0b0a602d0` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r6.py` | `deb79b317d20d8bb644f82f779b16eea` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r6.py` | `eac567fdddf84faf40d73b30902bdea4` |
| `tests/v5.4.2-37/review/embed-37-frozen-r6.py` | `3c016a2bff2b4a83f3a1819afe6f6a52` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r6.sql` | `868b36aecf92f6058d49ce8e6d513630` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r6.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r6.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r6.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r6.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r6.sql` | `9001fae1a54633a84121c31febef2ab6` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r6.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r6.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `f0048bcbde7e8dfba11cd5e10f1332bb` |
| `law/disconnect/disconnect_rules.seed.sql` | `bff45a0da0f6ecf92d938335b84ac7e6` |
| `law/disconnect/disconnect_rules.yaml` | `6576f954c96cdf21a085a6247db8f812` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `c87351c6a3e54d1f7fc085e121e8deba` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `0252219bb78c8a25e21ac6b2f99a5542` |
| `law/disconnect/examples/disconnect.tx_city_residential.yaml` | `81187469c9d53a71914cf1972fe9578e` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `bfa44b59134d3ea54213068c32ffaf53` |
| `law/disconnect/examples/disconnect.tx_district_residential.yaml` | `5f7ce1d5af1d5433b3c4af2b2865f926` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `085d878f99ccdc424868e07534889c4e` |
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

The live copies are identical today. What changed since r5: `patch-37-r5-to-r6.diff`, `battery-37-r5-to-r6.diff`, `mutations-37-r5-to-r6.diff`.

## Background

On r5 Codex said "ready"; Opus and Fable said "not yet" with nothing blocking, and that no further full round was needed once their items were fixed. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r6-plan.md` lists each and the answer.** Read it first, then the diffs; review what changed and what it touches. Kyle's rulings are in GBM `application/kyle-decisions-2026-12-02-batches-3-to-8.md`, batch 6. Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **The Texas law row's note** and the table comments: a short pledge nobody made up or accepted. The row is seeded once.
- **An agency's returned payment** [R2o]: bills compared by family; the ledger's day before the status's.
- **The days between two steps** [R2k]: the most any US zone counts.
- **The close floor**: one inert clause removed.

## Known limits, not findings

The header's L1 to L13, "Left as they are" in the r5 plan, and its two readings for Kyle (asked 2026-12-30). Also with Kyle since 2026-12-30, from the scenarios: whether the five working days after the due date and the notice's five may overlap (the Texas example's header says they may, the scenarios say not), the freeze forecast's high or low, and a broken plan's medical hold. The mirror may wait for those; the review does not.

## Results so far

- **`battery-37.sql`**: 373 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 205 of 205 caught (those whose label or check was corrected, and eight whose database could not be made, on a rerun).
- **`tests/ci.sh`** with -32 and -37 pending: 89 steps, all pass (2026-12-30), on the second run. In the first, one race of -17 and one of -25 never saw the second session waiting, with another session's work on the machine; each passed alone.

## What to answer

1. **Is each r5 finding answered?**
2. **Did r6 break or loosen anything** r5 had right, or refuse an honest act?
3. **Is anything that is fixed at the mirror (the law row, the pledge terms, the new table's key and columns) still wrong?** Only that is blocking.

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r6.sql`. The races run as `bash disconnect-37-frozen-r6.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r6-probes/`. Each probe runs as the owner, on a fresh clone with frozen r6 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r6.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
