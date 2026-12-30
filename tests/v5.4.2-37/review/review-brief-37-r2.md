# Review brief: v5.4.2-37 r2: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 2.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r2 files. All three r1 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r2.sql` | `6fe5d3e1123c613b704412f45405a69e` |
| `tests/v5.4.2-37/review/battery-37-frozen-r2.sql` | `cbff0185cd72ca62875d77f5e72cabf8` |
| `tests/v5.4.2-37/review/terms-37-frozen-r2.py` | `23e2b8b75cfb7d43e06bb4cb93a55919` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r2.sh` | `d4ab35a45b475260d725d2bbe0a9c6a1` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r2.py` | `7115bea703fc75ee932a6ea35728098c` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r2.py` | `720941a8d07715d26c54b65317ae85c3` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r2.py` | `e3e798250a0252fb493156e0d2c36ae4` |
| `tests/v5.4.2-37/review/embed-37-frozen-r2.py` | `3c016a2bff2b4a83f3a1819afe6f6a52` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r2.sql` | `4c5ebf062ee6c27edc3d074223381f25` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r2.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r2.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r2.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r2.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r2.sql` | `371a486ffb2b3b208c67206124430960` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r2.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r2.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `977073ee884c251b5a3a49c478fdd745` |
| `law/disconnect/disconnect_rules.seed.sql` | `07f76ab4766c1ac68cadb5736155ecef` |
| `law/disconnect/disconnect_rules.yaml` | `14fdfe8d580325131e916546708f8cb0` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `dc10ca4ad2bb077884d4c312917940a8` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `0252219bb78c8a25e21ac6b2f99a5542` |
| `law/disconnect/examples/disconnect.tx_city_residential.yaml` | `81187469c9d53a71914cf1972fe9578e` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `bfa44b59134d3ea54213068c32ffaf53` |
| `law/disconnect/examples/disconnect.tx_district_residential.yaml` | `5f7ce1d5af1d5433b3c4af2b2865f926` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `8690d0e7194c06f81cc94198349a8cb5` |
| `law/disconnect/examples/disconnect.tx_small_commercial.yaml` | `818119afbdb0a72d724d36120c306d16` |
| `law/disconnect/examples/disconnect_tariff.brady.yaml` | `17b73069122404907ea348ae2cca3b70` |
| `law/disconnect/examples/disconnect_tariff.brenham.yaml` | `d31ac1ab27c668b79e680f23e9158c80` |
| `law/disconnect/examples/disconnect_tariff.cps.yaml` | `03642176b43c3ddf69fa36f04c33c562` |
| `law/disconnect/examples/disconnect_tariff.known_danger.yaml` | `e45ad97d32c369a36134eaf50df06eb4` |
| `law/disconnect/examples/disconnect_tariff.sealy.yaml` | `046e09b07615443648d8034517a5ee72` |
| `law/disconnect/examples/disconnect_tariff.stinnett.yaml` | `6c91099c8b2a561c61fdb1d1db97f4fe` |
| `law/fixtures/disconnect-states/examples/disconnect.ga_residential.yaml` | `bd4d838a99125b3ddaa0f3ed0b644648` |
| `law/fixtures/disconnect-states/examples/disconnect.il_municipal.yaml` | `c72c8bd8810d99fee89f9b980f021584` |
| `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml` | `c4aa5f53218fa85d1156be0991765b1c` |

The live copies are identical today. What changed since r1: `patch-37-r1-to-r2.diff`, `battery-37-r1-to-r2.diff`, `terms-37-r1-to-r2.diff`, `disconnect-37-r1-to-r2.diff`, `mutations-37-r1-to-r2.diff`, `make-schemas-37-r1-to-r2.diff`, `battery-19-for-37-r1-to-r2.diff`, `battery-33-for-37-r1-to-r2.diff`.

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. All three r1 reviews said "not yet". **`application/collections-rules-build-2026-12-23/v5.4.2-37-r2-plan.md` lists every finding, the answer and its check**; read it first. The design is `v5.4.2-37-design.md` beside it. Limits L1-L9 are in the patch header. `tests/ci.sh`'s PENDING list also holds -32 (Texas places, another stream's patch); it is not under review.

## Calls to check in particular

- **Is each r1 finding closed**, by the rule stated and not only for the example given? Does its check fail without the fix?
- **A notice that named a day too soon** [R3f] is measured by the tariff its own notice decision cited. What if that decision cites none, or several, or the notice has no decision? Does Ryan's ruling (the rule of the day of the cut-off decides the wait) still hold for a tariff lengthened and one shortened in between?
- **Steps in order** [R2k]: several languages per step, several services with different step lists, equal days, a step cited twice.
- **`disconnect_services`**: NULL (bill and meter disagree) against empty (nobody says), in every caller. Bills with only general lines, consolidated bills, children at other premises.
- **A notice serves once** [R2m]: orders, blocked or superseded executions, location-wide and meter-level cut-offs, two at once.
- **A bill paid or void** [R2l]: a part payment, a payment reversed, a corrected bill.
- **The medical hold** [R6c, R6e, R6f, R6g]: the later of request and statement in the terms, the governing day and the close floors; a shorter hold only where law and tariff both allow it.
- **Weather** [R5c, R5g]: hours measured in UTC from the day's first moment; one station.
- **The stops list** [F1c]: is any honest tariff refused, or any promised protection still left out?
- **The law rows**: the senior's delay for city and district homes, the unread district rows, the city rows' start date.
- **The scenarios' note of 2026-12-30** (the plan's section of that name): is any of the three points left for later really blocking, above all the calendar-day count of a rule in working days (L2)?
- **The ports** of -19 and -33 changed again (stops lists, hold terms): same meaning, not weakened?

## Results so far (reproduce them)

- **`battery-37.sql`**: 256 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 110 of 110 caught.
- **`tests/ci.sh`** with -32 and -37 pending: all 89 steps pass (2026-12-30).

## What to answer

1. **Is every r1 finding answered?** Name any that is half-done or wrong.
2. **Did r2 break or loosen anything** r1 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
4. **Concurrency.** Is any wait, retry or lock order wrong or missing in the new clauses?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Limits L1-L9** and the plan's "Limits kept": is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r2.sql`. The races run as `bash disconnect-37-frozen-r2.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r2-probes/`. Each probe runs as the owner, on a fresh clone with frozen r2 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r2.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
