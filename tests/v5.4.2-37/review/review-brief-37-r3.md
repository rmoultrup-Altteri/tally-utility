# Review brief: v5.4.2-37 r3: when service may be cut off (collections rules, wave 7, second of two)

**Date:** 2026-12-30. **Kind:** patch review, round 3.
**Reviewers:** Opus, Fable and Codex, each working alone. Do not read each other's r3 files. All r1 and r2 reviews are open to you.

## Frozen files

Review exactly these files. Check the hashes first; if one differs, stop and report it.

| File | md5 |
|---|---|
| `tests/v5.4.2-37/review/patch-37-frozen-r3.sql` | `2a38ccd69c04302f0459edcc705c6c3e` |
| `tests/v5.4.2-37/review/battery-37-frozen-r3.sql` | `67392ecf8a891feec6a560c4e19f2b18` |
| `tests/v5.4.2-37/review/terms-37-frozen-r3.py` | `8581e9a4177572034dd64b3e1a23ba90` |
| `tests/v5.4.2-37/review/disconnect-37-frozen-r3.sh` | `c6bab714a27e46f0d3fda6fcd200adce` |
| `tests/v5.4.2-37/review/mutations-37-frozen-r3.py` | `86e8ce5edde6836f6f9ca8c32d0569cb` |
| `tests/v5.4.2-37/review/fill-manifest-37-frozen-r3.py` | `a67d9015ccfba216dd30a2a4e1a4ff62` |
| `tests/v5.4.2-37/review/make-schemas-37-frozen-r3.py` | `17a906c252eeb4510ee86b79e46b9032` |
| `tests/v5.4.2-37/review/embed-37-frozen-r3.py` | `3c016a2bff2b4a83f3a1819afe6f6a52` |
| `tests/v5.4.2-37/review/battery-19-for-37-frozen-r3.sql` | `868b36aecf92f6058d49ce8e6d513630` |
| `tests/v5.4.2-37/review/battery-24-for-37-frozen-r3.sql` | `51104ce570b11a9ef20752da0d005943` |
| `tests/v5.4.2-37/review/suspense-24-for-37-frozen-r3.sh` | `658acbeb70115c77158b98bd43846856` |
| `tests/v5.4.2-37/review/battery-26-for-37-frozen-r3.sql` | `c8bb0acd838bd8f25d6994522184b8d5` |
| `tests/v5.4.2-37/review/collections-26-for-37-frozen-r3.sh` | `26871b62b16ec6283c32fc354582daf7` |
| `tests/v5.4.2-37/review/battery-33-for-37-frozen-r3.sql` | `9001fae1a54633a84121c31febef2ab6` |
| `tests/v5.4.2-37/review/battery-34-for-37-frozen-r3.sql` | `109e99ec073fe6148f53a5afa506ec29` |
| `tests/v5.4.2-37/review/communications-34-for-37-frozen-r3.sh` | `530d2e4e3f9f4c41e76b63a26004d1fb` |

The law files are reviewed in place and must match too:

| File | md5 |
|---|---|
| `law/disconnect/disconnect.v1.schema.json` | `0289e81fe16cbacd5b9a79f501fcd399` |
| `law/disconnect/disconnect_rules.seed.sql` | `afe533f90c27d739e2a2581a44fcb3ae` |
| `law/disconnect/disconnect_rules.yaml` | `4f66bbca23f50a211b4d62528618c07e` |
| `law/disconnect/disconnect_tariff.v1.schema.json` | `69da6a52c5659a4adb3822ae6edc8a31` |
| `law/disconnect/examples/disconnect.tx_city.yaml` | `0252219bb78c8a25e21ac6b2f99a5542` |
| `law/disconnect/examples/disconnect.tx_city_residential.yaml` | `81187469c9d53a71914cf1972fe9578e` |
| `law/disconnect/examples/disconnect.tx_district.yaml` | `bfa44b59134d3ea54213068c32ffaf53` |
| `law/disconnect/examples/disconnect.tx_district_residential.yaml` | `5f7ce1d5af1d5433b3c4af2b2865f926` |
| `law/disconnect/examples/disconnect.tx_other.yaml` | `3d39087fde51ac986f05f73881e61a7d` |
| `law/disconnect/examples/disconnect.tx_residential.yaml` | `fc646602da64447ab261daf44407487a` |
| `law/disconnect/examples/disconnect.tx_small_commercial.yaml` | `3a65a98e992627fa7ab59fca1f84bf36` |
| `law/disconnect/examples/disconnect_tariff.brady.yaml` | `00f537b6447fe0f1e1d69e691d238bb4` |
| `law/disconnect/examples/disconnect_tariff.brenham.yaml` | `f7c9ff00383d75f30399b97835a2c3f5` |
| `law/disconnect/examples/disconnect_tariff.cps.yaml` | `4af80873084fdec29a8755df38105cc2` |
| `law/disconnect/examples/disconnect_tariff.known_danger.yaml` | `e45ad97d32c369a36134eaf50df06eb4` |
| `law/disconnect/examples/disconnect_tariff.sealy.yaml` | `4f5d040239ddbc1e49bda7ab1565d777` |
| `law/disconnect/examples/disconnect_tariff.stinnett.yaml` | `027963ba125e93dedcaf72ebeed30230` |
| `law/fixtures/disconnect-states/examples/disconnect.ga_residential.yaml` | `bd4d838a99125b3ddaa0f3ed0b644648` |
| `law/fixtures/disconnect-states/examples/disconnect.il_municipal.yaml` | `c72c8bd8810d99fee89f9b980f021584` |
| `law/fixtures/disconnect-states/examples/disconnect.pa_residential.yaml` | `9098212020c87ce88841bfb13863dd2e` |

The live copies are identical today. What changed since r2: `patch-37-r2-to-r3.diff`, `battery-37-r2-to-r3.diff`, `terms-37-r2-to-r3.diff`, `disconnect-37-r2-to-r3.diff`, `mutations-37-r2-to-r3.diff`, `fill-manifest-37-r2-to-r3.diff`, `make-schemas-37-r2-to-r3.diff`, `battery-19-for-37-r2-to-r3.diff`, `battery-33-for-37-r2-to-r3.diff`.

## Background

The r1 brief (`review-brief-37-r1.md`) describes the patch, its base and Ryan's calls; they stand. On r2, Opus and Codex said "not yet", Fable "ready" with five things to fix. **`application/collections-rules-build-2026-12-23/v5.4.2-37-r3-plan.md` lists every finding and the answer**; read it first, then the diffs. The r2 plan and the design are beside it. Limits L1-L9 are in the patch header. -32 (Texas places, another stream's) is also pending in `tests/ci.sh`; it is not under review.

## Calls to check in particular

- **Is each r2 finding closed**, by the rule stated and not only for the example given?
- **The format gained a required term, `wait_until`** (`cutoff` or `next_step`), and the format is fixed at the mirror. Is it the right shape? Does the comparison with the law rank the two correctly? Does R2k do the right thing for a mix of both, for several sendings in a step, and for equal days?
- **The day a notice names** [R3f] is now measured by the utility's tariff in force on the day it went out. Look for a tariff row this misses or wrongly picks: a class or ground changed since, a rule entered late, one closed that day, several steps of one kind.
- **The day given to a sending before 10:00 UTC**: does it let a notice through that no US clock would allow?
- **One notice, one cut-off** [R2m], asked at the decision and at the visit (`disconnect_notice_used`, `enforce_visit_notice_unused`): trigger order against -26's and -34's visit guards, the lock it relies on, a meter swapped, removed or unnamed, several visits in one statement, a visit loaded or recorded late.
- **Consolidated bills** (`disconnect_services`, R2l): children void, paid, draft, at other premises, several at one premises.
- **`collections_decision_notices.service_type`**: every reader of the table, and the fences on it.
- **The tests:** does each new check fail without its fix, for the reason its label gives?

## Known and not yet answered in r3

Kyle's rulings of 2026-12-02 reached this repo after r3 was built (board, `HANDOFF.md`, scenarios to money, 2026-12-30; the files are GBM `application/kyle-decisions-2026-12-02-*.md`). The board note names three points for -37, to be weighed before the mirror:
- a pledge protects to the later of the billing period's end and the agency's pay-by date moved to a business day, and an operator may accept a short pledge: r3's pledge terms cannot say either;
- a candidate for held money is protected from the day the money arrives;
- an agency's bounced payment calls for a fresh notice of five working days.

Do not report these as new findings. Do say what else in -37 they touch, and what shape the pledge term should take if you see one.

## Results so far (reproduce them)

- **`battery-37.sql`**: 286 checks pass, also with every plan generic. **`races/disconnect-37.sh`**: every leg passes, DR9 new. **`terms-37.py`**: 0 failures.
- **`mutations-37.py`:** 137 of 137 caught.
- **`tests/ci.sh`** with -32 and -37 pending: all 89 steps pass (2026-12-30). The patch's header comments were edited after that run; the battery, races and terms check were run again after the edit.

## What to answer

1. **Is every r2 finding answered?** Name any that is half-done or wrong.
2. **Did r3 break or loosen anything** r2 had right, or refuse an honest act?
3. **Is there a path around any new rule?** Try each role, isolation level and statement shape.
4. **Concurrency** of the new visit guard.
5. **The tests.** Is any check weaker than its label?
6. **What would be costly to change after the mirror** (formats, keys, columns), if anything here is wrong?

## How to probe

**Opus and Fable** may query the running `tally-pg` read-only. For experiments, clone into your own scratch database (Opus `rv37opus`, Fable `rv37fable`):
1. `CREATE DATABASE <name> TEMPLATE tally`.
2. Revoke TEMP on the clone from PUBLIC, `tally_app` and `tally_core` right after creating it.
3. `docker cp` the frozen patch into the container under a name of your own, then apply it strictly:

```
docker exec -e PGOPTIONS="-c search_path= -c check_function_bodies=on" tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q -f <patch>
```

The battery runs as `docker exec -i tally-pg psql -U tally -d <name> -v ON_ERROR_STOP=1 -q < battery-37-frozen-r3.sql`. The races run as `bash disconnect-37-frozen-r3.sh <name>` and commit rows: use a second clone of your own (`rv37opusr`, `rv37fabler`) with the patch applied. Do not run `mutations-37.py` (the author has); make a single mutation by hand on your own clone if you need one.

**Codex reviews source only.** Do not run docker, psql, `ci.sh` or the races. Every database claim must be a probe file in `tests/v5.4.2-37/review/codex-r3-probes/`. Each probe runs as the owner, on a fresh clone with frozen r3 applied, ends in ROLLBACK, and prints SQLSTATE and message for each caught error with RAISE NOTICE (a COPY probe must print its own error). The author will run the probes.

**Restrictions (everyone):**
- Roles are cluster-wide: do not create, drop or alter any role.
- Do not run `tests/ci.sh`.
- Never modify `tally`, the `ci_*` databases, `sql/tu.sql` or any repo file except your output file (and Codex's probes).
- Drop your clones when done.

**Output:** `tests/v5.4.2-37/review/<you>-r3.md` (opus, fable, codex): verdict "ready" or "not yet"; items B (blocking), S (should fix), N (note), each marked executed or predicted, with the evidence.
