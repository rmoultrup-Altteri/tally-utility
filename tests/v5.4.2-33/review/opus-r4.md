# v5.4.2-33 r4 review — Opus

**Verdict: ready.** Every round-3 finding is closed, Codex's blocker included. I checked the blocker in one statement under replica mode and in a two-session race. Nothing is blocking.

There is one should-fix item, and it fails toward protection:
- **S1.** A go-live typed in the past and corrected the same day can still close loading for good. This happens when the mistyped date is a go-live the utility had on an earlier day, before that date came.

The fix is small and I recommend it before the mirror, because a closure can never be removed. If it is not made, the header should state the case. Two notes follow: N1 (the date match the closing trigger relies on has no behavioural check) and N2 (UTC days in the evening, Texas time).

## Setup and reproduction (executed)

- **Hashes:** all eight frozen md5s match the brief. So does the brief's own md5 (`111faeac8c7ba01e5721d47b11afb656`).
- **Clone:** `rv33opus4` was made from `tally`, with TEMP revoked from PUBLIC, `tally_app` and `tally_core` right away.
- **Strict apply, twice** (`search_path=`, `check_function_bodies=on`): run 1 finished with rc 0 and no output. Run 2 printed `already applied … nothing to do`.
- **Batteries, before the races:**
  - `battery-33` r4: 238 PASS, 0 FAIL.
  - Ported batteries: -19 r2 172 PASS, -25 351 PASS, -26 424 PASS.
- **Races:** `enrollments-33.sh rv33opus4` passed all 20 legs.
- **Second clone:** I dropped the clone and made it again (same name, TEMP revoked, strict apply rc 0) for my own probes and a mutation of my own, because the battery cannot re-run after the races commit rows.
- **Probes** are in `/private/tmp/claude-501/s/165571900525/scratchpad/rv33r4/`:
  - `probes1.sql`: go-live closures.
  - `probes2.sql`: plan breaches.
  - `race.sh`: a two-session race.
  - `close_fn_mut.sql`: the mutation, run with `mut_newvalue.out`.

  The SQL probes run as the owner and end in ROLLBACK. Operator and platform-admin legs run as `tally_app` under `app.user_id`.
- **Dates:** during the run the UTC date was 2026-12-20; local time was 2026-12-19 evening (CST). The server timezone is UTC.
- **Clean-up:** the clone was dropped afterwards, and so was the patch copy in the container.

## Round-3 findings

| r3 finding | r4 status | Evidence |
|---|---|---|
| An operator alone ends a real plan's protection: a backdated renewal whose installment already fell due, or one due today breached today (Fable S1, Opus S3) | **Closed** | Executed. P4h, P4i and P4j pass. `probes2` Pa1: a plan entered today whose first installment fell due 30 days ago is REFUSED [P4b], and the message names the recorded day. Pa2: the same plan breached for new arrears, citing the bill, is ADMITTED for an operator, so a plan entered late is still breachable. Exactly one `active` event exists per enrollment: pending→active is the only way into active, and the move table has no way back. `recorded_at` is stamped `now()` by the ALWAYS BEFORE trigger (Pb: true); only the owner, with the add-only trigger off, can change it. |
| One statement moves a passed go-live and loads before the AFTER history row exists (Codex B1) | **Closed** | Executed. M2t passes. Mutation M86d (closing trigger ORIGIN only) is caught at M2t, so M2t's refusal comes from the closure, not from the old date. `race.sh`: while session A (platform admin) holds an uncommitted move of a passed go-live, a load in session B is refused at once, reading the old passed date. After A commits, B is refused again, reading the new date plus the closure. There is no window between the two. |
| An operator's typed history row closes or breaks loading (Codex S1, Opus S1, Fable S2) | **Closed** | Executed. M2s0/M2s, M2u0/M2u and H5m pass. M2 reads only the closures table. The closing trigger filters to `onboarding`/`trigger` rows, which a direct insert cannot write at depth 1. |
| A go-live typed in the past and corrected at once closes loading for good (Opus S2, Fable N1) | **Closed for the shape tested** | M2s passes: a typo of a new date is spared. A typo that repeats an old go-live value is not spared; see S1. |
| Existing closures at apply | Accepted, as documented | Predicted. The backfill reads only `trigger` rows with a well-formed date (regex plus `OFFSET 0` before the cast), so it cannot break on a typed row. It does not apply the same-day rule, which errs toward closing. The template has no history rows. |
| Pins (Fable N2) | **Closed** | H5o and H5p pass. The pins list the closures table's triggers, grants, policy, columns and constraints; the closing function's md5; and the history table's three triggers and two functions. My mutation in N1 was caught by H5a's body pin. |
| The closing edge of go-live (Fable N6) | **Closed** | M2v passes: a go-live of yesterday refuses a load. |
| Notes (Opus N1, Fable N3, N5) | **Closed** | The header has "Notes (r4)". |

## B — blocking

None.

## S — should fix

### S1. A go-live mistyped as one of the utility's earlier go-lives, then corrected the same day, closes loading for good (executed)

The closing trigger decides whether the passed date was "in force before today" like this: does any recorder row, dated before today, have `new_value` equal to the old date? But a date can have been in force on an earlier day only while it was still in the future, and then been replaced. If someone types that same date again today, the earlier row matches, and the closure is written.

`probes1` C1:
- The setup: tenant T1 was onboarded 100 days ago with go-live today-50. Eighty days ago it was moved to today+30, which was legitimate: the date had not come. The history rows were aged as owner.
- Today the platform admin types today-50 by mistake, perhaps copied from an old onboarding document. A minute later they correct it to today+30.
- Result: `T1 closed = t`. Loading is closed for good, though go-live has never passed.
- Control C1c: the same typo with a date that was never a go-live (today-40) gives `closed = f`.

The header claims that "a date typed in the past and corrected the same day closes nothing". That is not true for this shape. Recovery needs owner DDL, since the closure cannot be removed (H5n). The case is narrow, and it fails toward protection, so it is S, not B.

**Fix:** require that the *latest* recorder row for `cutover_date` is dated before today. The recorder fires ALWAYS, so that row's `new_value` is `OLD.cutover_date`, and it says how long the current value has stood:

```sql
AND ((SELECT (h.effective_from AT TIME ZONE 'UTC')::date FROM public.tenant_configuration_history h
       WHERE h.tenant_id = OLD.id AND h.config_key = 'cutover_date' AND h.change_source IN ('onboarding','trigger')
       ORDER BY h.effective_from DESC, h.id DESC LIMIT 1) < v_today
     OR NOT EXISTS (...recorder rows...))
```

This needs a check with aged history (C1's shape) and a mutation. Note that rows written in the same transaction share `effective_from`, so the tiebreak should be checked against the id type.

## N — notes

### N1. The closing trigger's value match has no behavioural check (executed)

I replaced `AND h.new_value = pg_catalog.to_jsonb(OLD.cutover_date)` with `AND true` in a transaction, then ran battery-33 on the fresh clone. 224 checks passed. The first failure was H5a, the body-md5 pin, and every check after H5a is a pin. So only the pin catches this clause.

No battery tenant has an earlier-day recorder row: a4, a6 and a9 have no rows, and the others' rows are dated today. A check with aged recorder rows would cover it, ideally together with S1's fix. The mutation list has no entry for this clause.

### N2. P4b's "recorded day" and the closing trigger's "same day" are UTC days (predicted)

In Texas the UTC day turns at 6 pm CST, or 7 pm CDT. This has two effects, and both fail toward protection:
- A go-live typo made at 5:55 pm and corrected at 6:05 pm local closes loading for good.
- A plan entered at 7 pm whose first installment is due that local day can never be breached for missing it. The plan reads as recorded "tomorrow".

R1 covers UTC days in general. A header line naming these two effects would help the operator guidance. During this run, `probes2` Pa1's message named 2026-12-20 as the recorded day, while it was the evening of 12-19 locally.

## Answers to the brief's questions

1. **Round-3 findings:** all are closed. The typo case is closed only for new dates; see S1.
2. **A new path around a rule:** none found. This was executed:
   - `probes1` C2: a platform admin's `INSERT … ON CONFLICT DO UPDATE` on `tenants` moving a passed go-live writes the closure.
   - C3: the owner's `MERGE` under replica mode clearing a passed go-live writes the closure.
   - COPY cannot update. `UPDATE OF` fires for ON CONFLICT and MERGE updates. No BEFORE trigger on `tenants` rewrites `NEW.cutover_date`; the only ones touching tenants' columns are -12's check and `set_updated_at`.
   - C4/C4b/C4c: the owner's direct insert into the closures table is refused, even with ON CONFLICT DO NOTHING (23514 [M2]). TRUNCATE is refused (23001).

   **Anything legitimate refused:** a plan entered late is still breachable for new arrears (Pa2), not for an installment missed before entry, as Ryan ruled. A go-live moved before it comes stays open (M2n, M2o). A utility with no go-live stays open (M2a). Beyond that, only S1 and N2, both toward protection.
3. **Earlier patches:** the ported -19, -25 and -26 batteries pass. -12's `a_enforce_tenant_cutover_date` runs first (alphabetical order) and is unchanged. The closing trigger never alters `NEW`. If -12 refuses, nothing is written.
4. **Concurrency:** the lock order is followed. The load path takes the enrollment `FOR UPDATE` and reads `tenants` and closures without locks. The closing trigger runs under the `tenants` row lock and inserts with ON CONFLICT DO NOTHING. There is no cycle. `race.sh` is above.
5. **The tests:**
   - The new checks match their labels. M2t is sound (M86d). M2s rests on the source filter (M86e).
   - Gap: N1.
   - The depth fence holds: `tally_app` has no TRIGGER privilege on any public table, owns no relation or function, has no CREATE on the database, and `tally` has no TEMP for it (`{=c/tally,tally=CTc/tally}`; lesson depth-fence-needs-no-temp). No rules exist. Of the trigger functions that run EXECUTE, none runs caller-chosen SQL: `enforce_rule_row_history` calls a configured `regproc` from platform data. Only `close_tenant_load_window` inserts into the closures table.
6. **Residuals R1–R8:** none is blocking. R1 should carry N2's two effects.
