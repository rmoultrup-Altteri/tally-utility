# Review brief: v5.4.2-37 r1: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-29. **Kind:** patch review, round 1.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's files.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r1.sql` | `c3f3869bbe1d63035ac1a96e949ccf56` |
| `tests/v5.4.2-37/review/battery-37-frozen-r1.sql` | `d6f548825a327c5aa86409eff2abee61` |
| `tests/v5.4.2-37/review/terms-37-frozen-r1.py` | `48758e914e3e7135dd8c0549192c3418` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r1.sh` | `dc3d6d18a3b6f5e9a091f38d996ed306` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r1.py` | `414df9683eb75df9e91bc4bbb412a643` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r1.py` | `720941a8d07715d26c54b65317ae85c3` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r1.py` | `55605b317403b7d4851db094297de6cd` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r1.sql` | `eade1de55279dcc5aa0315ff31289fd7` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r1.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r1.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r1.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r1.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r1.sql` | `bfa130316ef743e223e58016999e4a58` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r1.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r1.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `af12a4b1c045172a1355181816c2d30b` |
| `law/disconnect/disconnect_rules.seed.sql` | `fc58a1b1c20d4c80197c677733d880f8` |
| `law/disconnect/disconnect_rules.yaml` | `f666ac483ea3c095bd14c08ad787b3e1` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `469a6e4356e87dd1ce035e6b8f580569` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `3c089044a1fb6bd52170006b84cf8c11` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `c136bc77cc2d79586e0c7605caf4ce19` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `20e2016bff7fce81b1e41560eb3a136b` |
| `law/disconnect/examples/disconnect.tx_small_commercial.yaml` | `818119afbdb0a72d724d36120c306d16` |
| `law/disconnect/examples/disconnect_tariff.brady.yaml` | `b46970190ffa3d04130ac2f851db39bc` |
| `law/disconnect/examples/disconnect_tariff.brenham.yaml` | `9d02809c37572ea342cf2b7a37c73ec1` |
| `law/disconnect/examples/disconnect_tariff.cps.yaml` | `626fab164e8fdcf489cc1ed4c1c0e343` |
| `law/disconnect/examples/disconnect_tariff.known_danger.yaml` | `e45ad97d32c369a36134eaf50df06eb4` |
| `law/disconnect/examples/disconnect_tariff.sealy.yaml` | `ca8113d677f27cf645f37cc6d8d07472` |
| `law/disconnect/examples/disconnect_tariff.stinnett.yaml` | `d0ef4f3f1b1a7ad4b62fabe1b4a81a4d` |
| `law/fixtures/disconnect-states/examples/disconnect.ga_residential.yaml` | `bd4d838a99125b3ddaa0f3ed0b644648` |
| `law/fixtures/disconnect-states/examples/disconnect.il_municipal.yaml` | `c72c8bd8810d99fee89f9b980f021584` |
| `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml` | `d020d2434f9736dcfb3e446a601b3e9b` |

The live copies are identical today. The eight older test files were ported in the build; each `*-port-for-37.diff` shows the port.

## Background

The base is `tally` (`sql/tu.sql`), through -36 and -31. -37 is the only patch in `tests/ci.sh`'s PENDING list. It adds:

- one rule family, a law and a tariff table keyed by customer class and **ground** (`disconnect_rules`, `disconnect_tariffs`), with a comparison that refuses a tariff looser than binding law; nine Texas gas rows, nonpayment only;
- citations: an eligible notice, order or cut-off cites a law and a tariff row for each service it would stop, and an order or cut-off its notices (`collections_decision_notices`), checked at commit;
- the day a cut-off notice names (`disconnect_notice_facts`); what a wording says (`notice_template_versions.contents`);
- the weather, platform-held, and what a decision read of it (`weather_station_readings`, `weather_forecasts`, `heat_advisories`, `collections_decision_weather`);
- a medical hold's terms (`medical_hold_terms`), required at activation; a pledge's `received_on`; a language exemption (`notice_language_exemptions`).

**Ryan's calls (DECISION-LOG):** the rule in force on the **day of the cut-off** governs, not the notice's day (2026-12-29); at least one written notice says how to dispute the bill, for a city too (2026-12-23); a pledge's received day, and settings stated before go-live (2026-11-25). The database checks that the right rows and records are cited and refuses what cannot be true; whether to cut off is the core's to judge.

The design is `application/collections-rules-build-2026-12-23/v5.4.2-37-design.md` (F, R1–R8, "Settled in writing the tests", "Settled in building"); the sources are in `source-inventory.md` beside it. Limits L1–L7 are in the patch header. Read `sql/PATCH-LESSONS.md`'s index and the sections your questions touch.

## Calls to check in particular

- **The Texas rows** against their sources: is any wrong, over-claimed, or silent where the source speaks? The investor-owned and cooperative residential row starts 2023-12-05, since only that text of 7.460 was read; districts say `unverified`; governmental customers and other grounds have no row.
- **The comparison**: can a looser tariff be written? Both sides of each limit, mixed units, unknown forms, NULLs, steps matched in order. The freeze test: low over more hours, high over fewer, a low against a high. Is any stricter tariff wrongly refused?
- **The commit check** (`enforce_disconnect_rules_cited`): can an eligible decision commit without its rows, notices or weather, by any role, isolation level, `SET CONSTRAINTS`, savepoint or replica mode? Is `disconnect_services` right: a meter removed or installed that day, no meter, several services, a consolidated bill, water beside gas, a notice whose bill and meters disagree?
- **The notices**: is each refusal right (copy, kind, channel, customer, premises, meter, ground, wait, age, wording, language, named day)? A tariff changed between notice and cut-off. Can one sending be made to serve where it should not?
- **Language exemptions**: read on the day sent; can an end be recorded that strands a decision, or be raced past one?
- **Weather**: corrections, the live entry, the lock, dates in UTC (L1), a forecast issued before or after the decision's hour.
- **Medical holds**: is there a path to an active hold without terms, other than a history load? Is the load a path around the rule after go-live? A hold whose dates move after activation.
- **Close floors**: can a row be closed on or before a day a decision or an activated hold rests on?
- **The reissued guard** `enforce_collections_decision_rule()`: is every late-fee rule of -35 and -36 kept?
- **Locks**: rule rows, the exemption, the weather key, the enrollment. Any deadlock against -26's, -33's, -34's or -17's order?
- **Tenancy, grants, RLS, invariants**: `assert_disconnect_guard_invariants`; -26's, -33's, -34's and -35's carried with refilled lists only; -24's not carried, since it still holds: is that right?

## Results so far (reproduce them)

- **Strict apply, twice**; the second is skipped by its marker, `disconnect_rules`.
- **`battery-37.sql`** passes, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes; `--selftest` passes. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 84 of 84 caught.
- **`tests/ci.sh`** with -37 pending: all pass (84 steps).
- Two-session legs of -25, -26 and -37 were at times reported BROKEN ("never seen waiting") when many ran side by side; each passed when rerun, and in `ci.sh`.

## What to answer

1. **Does the patch implement the design and the rulings?** Name any requirement missed, half-done or wrong.
2. **Is there a path around any new rule?** Try each role, isolation level and statement shape, and a superuser history load.
3. **Earlier patches' properties.** Do -17's, -24's, -26's, -33's, -34's, -35's and -36's fences still hold? Does any new trigger refuse a path an earlier patch takes? Are the eight ports faithful (same meaning, not weakened)?
4. **Concurrency.** Is any wait, retry or lock order wrong or missing?
5. **The tests.** Is any check weaker than its label? What is missing?
6. **Limits L1–L7.** Is any of them actually blocking?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r1.sql`. The races run as `bash disconnect-37-frozen-r1.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r1-probes/`. Each probe runs as the owner, on a fresh clone with frozen r1 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r1.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
