# Review brief: v5.4.2-37 r10: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 10: a check of the few changes since r9, not a full review.
**Reviewers:** Opus, Fable and Codex, each alone. All earlier reviews are open to you; the other two of this round are not.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r10.sql` | `c32c9dfc30f5172c811cd521abac241f` |
| `tests/v5.4.2-37/review/battery-37-frozen-r10.sql` | `27479a927146bfc1f63ce3c4807a81ca` |
| `tests/v5.4.2-37/review/terms-37-frozen-r10.py` | `b7de71d85a1931c1ab08c4a9b620ea5e` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r10.sh` | `70f604ba047777e62914c690b05af0ac` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r10.py` | `c9cefe26fd2eb9f57176b7a0c1135279` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r10.py` | `deb79b317d20d8bb644f82f779b16eea` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r10.py` | `baa1f1f12e874a75565662b5a825c2ea` |
| `tests/v5.4.2-37/review/embed-37-frozen-r10.py` | `3c016a2bff2b4a83f3a1819afe6f6a52` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r10.sql` | `91724f87858c1367ba8ef2ca3bbc798f` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r10.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r10.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r10.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r10.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r10.sql` | `9001fae1a54633a84121c31febef2ab6` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r10.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r10.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `fc2b85e2824d7c3b313dcc9607934640` |
| `law/disconnect/disconnect_rules.seed.sql` | `a659964f1053ad509e719fbacdbd6ed4` |
| `law/disconnect/disconnect_rules.yaml` | `0c230584216d62d740dd70b4fedab0a7` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `6c2bf0bc3d1246993465434481fa17c4` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `0252219bb78c8a25e21ac6b2f99a5542` |
| `law/disconnect/examples/disconnect.tx_city_residential.yaml` | `81187469c9d53a71914cf1972fe9578e` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `bfa44b59134d3ea54213068c32ffaf53` |
| `law/disconnect/examples/disconnect.tx_district_residential.yaml` | `5f7ce1d5af1d5433b3c4af2b2865f926` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `a0388e5e93340bc6fc192800bd0739d1` |
| `law/disconnect/examples/disconnect.tx_small_commercial.yaml` | `febad9354e4b962718b24dcb55ee118c` |
| `law/disconnect/examples/disconnect_tariff.brady.yaml` | `0bd76fc7a82525d8bc7cc6b20d912c78` |
| `law/disconnect/examples/disconnect_tariff.brenham.yaml` | `f159f12bdc4c187cd25e9727729c238e` |
| `law/disconnect/examples/disconnect_tariff.cps.yaml` | `57c8b76479e92f916e54b8d84b1e0e26` |
| `law/disconnect/examples/disconnect_tariff.known_danger.yaml` | `e45ad97d32c369a36134eaf50df06eb4` |
| `law/disconnect/examples/disconnect_tariff.sealy.yaml` | `1150f84cd7cd958726ef0927554ba414` |
| `law/disconnect/examples/disconnect_tariff.stinnett.yaml` | `027963ba125e93dedcaf72ebeed30230` |
| `law/disconnect/examples/disconnect_tariff.tx_standard.yaml` | `37d16d93f9e4be09becde8ae5767c1c3` |
| `law/fixtures/disconnect-states/examples/disconnect.ga_residential.yaml` | `bd4d838a99125b3ddaa0f3ed0b644648` |
| `law/fixtures/disconnect-states/examples/disconnect.il_municipal.yaml` | `c72c8bd8810d99fee89f9b980f021584` |
| `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml` | `9098212020c87ce88841bfb13863dd2e` |

The live copies are identical today. What changed since r9: `patch-37-r9-to-r10.diff`, `battery-37-r9-to-r10.diff`, `mutations-37-r9-to-r10.diff`, `battery-19-for-37-r9-to-r10.diff`.

## Background

All three reviewers called r9 ready. r10 takes up their should-fix items, because two of them are in notes that cannot be edited after the mirror. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r10-plan.md` lists each and what r10 does with it.** Limits L1-L13 are in the patch header. -32 (Texas places) is also pending in `tests/ci.sh`; it is not under review.

## The changes

- **Both 7.45 notes**: "on the fifth working day after mailing".
- **[R2p]**: a bankruptcy spends a notice only if it was recorded since the notice went out.
- **The comment on `disconnect_rules`** defines the remaining counts; the Sealy example's day is 21. One refusal's grammar.

## Results so far

- **`battery-37.sql`**: 410 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 238 of 238 caught.
- **`tests/ci.sh`** with -32 and -37 pending: 89 of 89 steps pass.

## What to answer

1. **The two 7.45 rows and their notes**: is every sentence right? This is the last look before they are permanent. Only this, and the new table's key and columns, can be blocking.
2. **The bankruptcy change**: does it admit a cut-off it should refuse, or still refuse an honest one?
3. **The comment's definitions**: do the code, the rows and the examples agree with them? Did r10 break or loosen anything else?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r10.sql`. The races run as `bash disconnect-37-frozen-r10.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r10-probes/`. Each probe runs as the owner, on a fresh clone with frozen r10 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r10.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
