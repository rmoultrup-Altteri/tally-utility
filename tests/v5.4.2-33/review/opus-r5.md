# Opus review: v5.4.2-33 r5 (program enrollments), short round

**Verdict: ready.** No blocking item. One should-fix in the tests only: no check holds the "set today" date edge one day out. Three notes.

**Setup (executed).** All eight frozen files match their md5s, and so does the brief (`55e8f6ed…`, same as `review-brief-33-r5.md5`). I cloned `rv33opus5` from `tally` and revoked TEMP from PUBLIC, `tally_app` and `tally_core` right away. I applied `patch-33-frozen-r5.sql` strictly (`search_path=''`, `check_function_bodies=on`, ON_ERROR_STOP) twice. Both runs exit 0; the second is skipped by its marker. The battery passes 244 checks ("all checks passed"), then `enrollments-33.sh rv33opus5` passes 20 legs. I did not run the ported batteries, `mutations-33.py` or `ci.sh`.

## Round-4 findings

| r4 finding | Closed? | Evidence |
|---|---|---|
| Opus S1 / Fable N3: an earlier go-live date retyped and corrected the same day still closes loading | **Closed** (executed) | M2y passes: tenant ab's rows record today−5 and are aged 150 days; today it is retyped to today−5 and corrected; the load is admitted. Under r4's code the aged row naming today−5 would have closed loading, so M2y tells r4 and r5 apart. I also ran a live two-session probe without aging (below): typo, then correction while the typo is held: 0 closures. |
| Codex S1 / Fable S1 / Opus N1: no check holds the closing trigger's main branch | **Closed** (executed) | M2x passes: tenant aa's go-live was recorded 60 days ago, has passed, and is moved later; the load is refused at [M2]. M86b (`SELECT true`) is caught there. |
| Fable N9: the plan rule's lower edge checked only 29 days out | **Closed** (executed) | P4k0 and P4k pass. An installment due the day before the plan was recorded active is refused at [P4b], and M88e (`>= v_recorded - 1`) is caught there. |
| Fable N4: -12's go-live trigger on tenants not pinned | **Closed** (executed) | H5q passes. The trigger is pinned as `A`, and `enforce_tenant_cutover_date()`'s body md5 is in the function list. The live trigger is `A` on the clone. |
| Opus N2 / Fable N1: UTC days in Texas evenings | **Closed** | The header Notes (r5) and the dated note on the 2026-12-19 decision record are both present (DECISION-LOG line 15). Both state the fail-toward-protection direction correctly. |

## S1 (tests only; executed): the "set today" date edge is not held one day out

The new date test `(h.effective_from AT TIME ZONE 'UTC')::date >= v_today` is held only at today (M2y, M2s) and at 60 days back (M2x). Nothing checks a go-live recorded **yesterday** and moved today. This is the same gap as Fable's r4 N9, which r5 fixed for the plan rule.

On my clone I replaced only that line with `>= v_today - 1`, so a go-live recorded yesterday counts as "set today" and moving it does not close loading. I then re-ran the battery. Every behavioural check passed: 229 PASS before the first failure, which is H5a, the function md5 pin. Since the mutation runner refreshes the pin for a body mutant, this mutant would survive there.

Suggested check: a tenant whose go-live recorder row is aged by 1 day (`age_history(…, 1)`), with the go-live already passed, moved later today; the load is refused at [M2]. Add a mutant `>= v_today - 1` caught at it.

## N1 (executed): `seq` is a sound meaning of "latest"

- The `seq` column is `GENERATED ALWAYS AS IDENTITY`, and its sequence has `seqcache = 1`, `increment 1`. So `nextval` follows call order across sessions; there is no per-session cached block that could hand out an older number later.
- Recorder rows for one tenant come only from `trg_record_tenant_configuration_change`. That is an AFTER ROW trigger (tgtype 21), fired by an UPDATE that already holds the tenant row's lock. A second writer waits for that lock. Its `nextval` therefore comes after the first writer's, and its BEFORE trigger is a volatile plpgsql query, which takes a fresh snapshot and sees the first writer's committed rows.
- Live probe on the clone: A sets go-live F→today−7 and holds for 3 s; B sets today−7→F meanwhile. B waits, then the result is 0 closures, with seq 345, 350, 351 in write order.
- Several changes in one transaction take increasing `seq` with the same `effective_from`, and the trigger orders by `seq` alone, so ties cannot occur.
- The app can choose `seq` only on a `manual` or `backfill` row (see N2). The trigger skips those rows. Only an insert from inside another trigger, which only the owner can create, can write a recorder-shaped row.

## N2 (executed; existing since -02, not -33): the app can block every tenant's configuration changes

`tally_app` has INSERT on `tenant_configuration_history`, and PostgreSQL lets any inserter use `OVERRIDING SYSTEM VALUE` on an identity column. In a rolled-back transaction as `tally_app`, I inserted a `manual` row with `seq = max(seq)+1`. The owner's next go-live change, on a different tenant, then failed with `23505 tenant_configuration_history_seq_key`. The sequence is shared by every tenant, so one row blocks every tenant's configuration change until the sequence counts past it.

This fails closed (the change is refused, never left unrecorded), so it is no path around M2, and r5 does not make it worse. It belongs to whoever owns tenant configuration history. Possible fixes: the source guard refuses a supplied `seq`, or the history `seq` is assigned by the guard.

## N3 (predicted, by reading the code): which legitimate paths "a latest row naming another date closes" can refuse

While the recorder is on (it is `ENABLE ALWAYS`), the newest recorder row always names the current go-live. The value-match half can therefore refuse something only when:

- **The owner turned the recorder off.** That is M2z's case, intended.
- **RLS hides the history from the updating session.** All of a tenant's rows are hidden or none are, so `v_set_today` is NULL and loading closes. r4 did the same through `NOT EXISTS`, so this is not new, and the platform administrator who sets go-lives sees every row.

`to_jsonb(date)` is ISO whatever DateStyle says, so the value comparison is stable. A recorder row naming a go-live that was in force before today, and dated today, can arise only from a change *to* that go-live today, which contradicts its being in force before today. Without the owner, I found no way around this.

## N4 (executed): the aged fixtures prove only what they claim

`age_history` disables the history table's add-only trigger, shifts only `effective_from`, and turns the trigger back on as ALWAYS. That matches the pin, and the later H5 checks pass. The closing trigger reads only `effective_from` and `seq`, and aging keeps the two in the same order. For example, ab's two earlier rows are aged together and its two rows from today are newer. No check depends on the trigger being off beyond standing in for an earlier day.

The three new mutants each target one half of the condition:
- M86i (`seq ASC`) is caught at M2y;
- M86j (no value comparison) at M2z;
- M86h (`coalesce(…, true)`) at M2l.

## Housekeeping

When I started, `docker ps --filter ancestor=crystaldba/postgres-mcp` showed 2 running containers. I did not touch them. I dropped `rv33opus5` when done.
