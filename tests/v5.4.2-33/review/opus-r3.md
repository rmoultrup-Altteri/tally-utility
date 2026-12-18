# v5.4.2-33 r3 review — Opus

**Verdict: ready.** Every round-2 finding of mine is closed, and so is the round-2 blocker (Fable B1). I checked the blocker under replica mode in one transaction and in two-session races. Nothing is blocking.

There are three should-fix items. Two are in the new go-live history check, and both fail toward protection: they lock the load path shut when nothing should. The third is a payment plan that can still be born overdue, through a backdated start. The two go-live items have one-line or small fixes, and I recommend making them before the mirror, because the history rows they rest on can never be removed:
- **S1.** Any operator can permanently close their own utility's load window, by inserting one row into the configuration history. With a malformed date in that row, every later load errors instead.
- **S2.** A platform admin who types go-live a year early and corrects it a minute later closes the load window for good.
- **S3.** A payment plan can still be born overdue and breached at once, by giving it a backdated start. Fable's round-2 outcome repeats this way.

## Setup and reproduction (executed)

- **Hashes:** all eight frozen md5s match the brief, and so does the brief's own md5 (`8f66e42106d9d7e61e13a878e44ae64b`). The live `sql/v5.4.2-33-program-enrollments.sql` has the same md5 as the frozen r3 patch.
- **Clone:** `rv33opus3` was made from `tally`, with TEMP revoked from PUBLIC, `tally_app` and `tally_core`.
- **Strict apply:** the patch was applied twice, as the round-1 brief describes. Run 1 finished with rc 0 and no output. Run 2 printed `already applied … nothing to do`.
- **Batteries, before the races:**
  - `battery-33` r3: 220 PASS, 0 FAIL.
  - Ported batteries: -19 r2 172 PASS, -25 351 PASS, -26 424 PASS, 0 FAIL each.
- **Races:** `enrollments-33.sh rv33opus3` passed all 20 legs, with ER2d first. That includes ER7c, ER7d and ER8b.
- **Probes:** the files are in `/private/tmp/claude-501/s/165571900525/scratchpad/rv33r3/`:
  - `probes1.sql`: the go-live history check.
  - `probes2.sql`: the one-active check under replica mode, breach evidence, and the born-overdue plan.
  - `race.sh`: the one-active check, two sessions.

  Each SQL probe runs as the owner and ends in ROLLBACK. The ones marked "operator" switch to `tally_app` under `app.user_id`. `race.sh` commits its fixtures in its own tenant.
- **Dates:** both the local and the UTC date were 2026-12-18 during the run.
- **Clean-up:** the clone was dropped afterwards (`pg_database` count 0), and so was the patch copy in the container.

## Round-2 findings (mine), and the round-2 blocker

| r2 | Finding | r3 status | Evidence (executed) |
|---|---|---|---|
| Fable B1 | Under replica mode, two enrollments of one type are both active | **Closed** | The new check [S6f] refuses each shape I tried, 23514: <ul><li>One multi-row INSERT activating two elderly_disabled stays.</li><li>A data-modifying CTE activating two budget_billing enrollments.</li><li>The same two activations as loads.</li></ul>In two-session races, session B activates the second enrollment while A holds the first. B waited about 2 s on the customer row, then was refused [S6f]. I ran three races: replica/replica for a protective type, replica/replica for budget_billing (the recompute updates the customer row unconditionally, so a non-protective type serialises too), and origin `tally_app` A against replica B. End state each time: one active, one pending. |
| S1 | A platform admin who moves go-live later reopens loads on migrated protections | **Closed** | `probes1` M2-c: go-live set 300 days back, then moved to today+30. An operator's backdated load-cancel is REFUSED [M2]. M2-d: after go-live is cleared, REFUSED [M2]. M2-j: a move made on go-live day itself leaves the window open, as designed. |
| S2 | A breach for new arrears or late payments cites nothing | **Closed** | P4c-1: no evidence, REFUSED [P4c]. P4c-2: evidence of a tab plus a non-breaking space, REFUSED. P4c-3: a reference, ADMITTED, by an operator, as Ryan ruled. |
| N1 | The renewal identity's customer and utility legs had no tests | **Closed** | S6x, S6y, M92, M93. S6v, S6w and S6u cover the spared branches. |
| N2 | The enrollments' NOT NULL was not pinned | **Closed** | H5j and M96. `c_gatecols` covers all six columns. |
| N3 | Plan terms against a retype | **Closed** | ER7c and ER7d PASS. |
| N5 | A load renewal's `superseded` event was dated today | **Closed** | M2q. The date is now the earlier of the renewal's start and today. |
| N6, N7 | Header notes | **Closed** | Header "Notes (r3)". |

## B — blocking

None.

## S — should fix

### S1. Anyone in a utility can close its load window for good, with one row in the configuration history (executed)

The new go-live check [M2] reads every `cutover_date` row in `tenant_configuration_history`, whatever its `change_source`. `tally_app` has INSERT on that table, and the source guard refuses only the `onboarding` and `trigger` sources on a direct insert. So an operator can insert a `manual` row: `config_key = 'cutover_date'`, `old_value` an early date. That closes their utility's load window permanently. The history is immutable: there is no UPDATE or DELETE grant, and the immutability trigger fires ALWAYS, so the row can never be taken out.

`probes1` M2-h does the same with a non-date string:
```
INSERT INTO tenant_configuration_history (... 'cutover_date','"not a date"','null','manual')  => ADMITTED (operator)
next load on that utility  => ERROR 22007 invalid input syntax for type date: "not a date"
M2-i operator DELETE / UPDATE of history => 42501 (so it can never be undone without DDL)
```

This fails toward protection: nothing is lifted. But it refuses the migration, which is legitimate work, and only owner DDL or a new patch reverses it.

**Fix (one line):** read only rows the recorder wrote, `AND h.change_source IN ('trigger', 'onboarding')`. The source guard refuses those two sources on any direct insert. It runs ORIGIN only, but replica mode is the superuser's. Add a check and a mutation for it.

### S2. A go-live typed a year early and corrected at once closes the load window for good (executed)

-12's `enforce_tenant_cutover_date` bounds a new go-live date only against meter tests, so a past date is accepted. If a platform admin types `cutover_date` a year early and corrects it a minute later, the correction writes a history row. That row's old date is in the past, so it reads as a go-live that has passed. M2 then refuses every load from then on.

`probes1` M2-e/M2-f:
```
PA: cutover_date = today-365 (typo), then = today+60
operator: a pre-go-live load on that utility => REFUSED 23514 … loads … stay closed though it is later moved or cleared [M2]
```

A year typed wrong in December or January is a plausible slip. r2 closed the window only while the wrong date stood. r3 makes it permanent, and only owner DDL reverses it. This also fails toward protection, which is why it is S and not B.

The fix is a choice, so I give options:
- (a) Count an old date only if it stood on its own day: the row that set it was effective on or before that date. That spares a typo, but it also reopens the window when a go-live entered late is later moved later. That narrow case is my round-2 S1 shape.
- (b) Refuse a `cutover_date` set or changed to a date before today. This goes in -12's trigger, through the board, or as a -33 trigger on `tenants`, which is another stream's table. It prevents the typo at entry and leaves M2 as built.
- (c) Accept it, and state the recovery in the header: owner DDL.

I prefer (b), with (c)'s header line until it lands.

### S3. A payment plan can still be born overdue and breached at once, through a backdated start (executed)

The new rule [P3f] compares the first installment's due date with the plan's start date. But an activation takes effect on the start date [S3b], and nothing bounds how far back that start may be: moving toward protection needs only a reason. `probes2`:
```
P3f-1 start today, first due yesterday                      => REFUSED [P3f]   (the tested shape)
P3f-2 start today-60, first due today-30; operator activates => ADMITTED
P3f-3 operator breaches it at once, missed_installment       => ADMITTED  (breached)
P3f-4 operator renews an ON-TIME active plan with a successor started today-60, due today-30,
      then breaches it for that installment                 => ADMITTED  predecessor superseded,
      successor breached, do_not_disconnect f
```

P3f-4 is Fable's round-2 path, with the successor's start backdated. An operator ends an on-time plan's protection with no supervisor and no citation. Ryan's call does let any user breach with a cited reference. This route needs no citation at all, which makes it weaker than P4c. That is the reason for S and not N.

A backdated plan start is legitimate: an agreement made last week and entered today. So I would not refuse it at activation. **Fix:** in P4b, for a breach that is not a load, a missed installment must have fallen due on or after the day the plan's activation was recorded (`recorded_at`, UTC date). That is exactly "never born overdue", and it refuses nothing legitimate. Add a check and a mutation.

## N — notes

- **N1. The history check reads a timestamp from the start of the transaction (predicted).** This is lesson `history-stamped-at-xact-start`. `effective_from` defaults to `now()`, the time the platform admin's transaction began. Suppose go-live is day D. A transaction opened on or before day D, held past midnight, and committed later moves go-live later with `effective_from` dated D. That row does not count, so the window reopens. Only a platform admin can do it, and only deliberately. An alternative that also avoids it: close the window if any `cutover_date` the utility has ever had, old or new, is before today. That rule has S2's typo problem in the same form. Otherwise, list it as a residual.
- **N2. Coupling to another stream (reading).** The invariant now pins the body md5 of `record_tenant_configuration_change`. That function's policy-key list changes whenever a tenants policy column is added (-23 changed it). The next such patch must update -33's pin, or the closing DO fails. Say so on the board. The invariant does not pin the history table's grants, its row security or its immutability trigger, which M2 now also rests on. Today `tally_app` has `ar` only, and the trigger fires ALWAYS.
- **N3. The cast is safe in practice (executed).** The history query casts `old_value` to a date, while rows for other keys hold strings such as `"prorated"` and `"abc"`. With index and bitmap scans turned off, a load was ADMITTED with no cast error (`probes1` M2-g): the cheap `config_key` filter is evaluated first. That ordering is the planner's choice, not a guarantee. S1's source filter, or a `CASE`, would make it explicit.
- **N4. Should loads be exempt from the evidence rule? Yes (reading).** M2 bounds a load to before go-live, and M3 to enrollments with no live event. The old system's breach records may have no reference. This is consistent with loads needing no supervisor (M2r).
- **N5. Lock order (reading and executed).** S6f takes no new lock. It runs after the recompute's update of the customer row, so two activations for one customer serialise there in every mode (the races above). M2's reads of `tenants` and the history take no lock. A load racing a go-live change serialises before it, which is harmless. P3f reads installments under the enrollment's FOR UPDATE, which ER3 covers. No new cycle.
- **N6. Tests (reading).** The new checks match their labels. Mutations M85–M98 each remove or narrow the guard their named check tests. M32 now removes both the constraint's width and S6f, which is right, since S6f alone holds in origin mode too. M86b pins the go-live-day boundary. Gaps:
  - Nothing tests the history check's `jsonb_typeof = 'string'` filter, nor a row whose `old_value` is NULL (the first time go-live is set). Low value.
  - S1 and S3 above need checks.
- **N7. Earlier patches (executed).** The -19, -25 and -26 batteries pass. Every earlier invariant passes at apply. r3 changes no function outside -33's own.
- **N8. Residuals R1–R8.** R8 is honest: a breach's evidence is a reference the recorder gives, as R3's notice is. Add N1 as a residual if it is not fixed. S1, S2 and S3 should become residuals if they are accepted instead of fixed.

Clone `rv33opus3` dropped after the review.
