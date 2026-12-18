# v5.4.2-33 r2 review — Opus

**Verdict: ready.** Every round-1 finding of mine is closed, and I re-ran my own round-1 probes against r2 to check. Nothing is blocking. Two should-fix items remain:
- S1: a platform admin who moves go-live later reopens the load window on migrated protections.
- S2: an operator can still breach an on-time payment plan with no evidence, by naming `late_payments` or `new_arrears`.

Each has a small fix, or can be accepted with a header line.

## Setup and reproduction (executed)

- All eight frozen md5s match the brief, and so does the brief's own md5 (`2c0bd5b6d8db0bdca2363afa97b31548`). The live patch and race script are byte-identical to the frozen copies (`cmp`).
- Clone `rv33opus2` was made from `tally`, with TEMP revoked from PUBLIC, `tally_app` and `tally_core`. The frozen r2 patch was applied strictly twice. Run 1 finished silently with rc 0 (the closing DO ran every earlier invariant). Run 2 printed `already applied … nothing to do`.
- `battery-33` r2: 196 PASS, 0 FAIL. Ported batteries: -19 r2 172 PASS, -25 351 PASS, -26 424 PASS, 0 FAIL each.
- `enrollments-33.sh rv33opus2`: ER1–ER8 all PASS, ER2d first (17 legs).
- I then dropped and re-made the clone, because the races commit fixture ids that collide with the battery prelude, and ran my probes on the fresh one. Probe files are in `/private/tmp/claude-501/s/165571900525/scratchpad/rv33/` (`probes1.sql`, `probes2.sql`, `probes3.sql`, `race.sh`, and `r1p{1,2,3}.sql`, my round-1 probes re-run on r2). Each uses the battery's prelude and fixtures, runs as `tally_app` under `app.user_id`, and ends in ROLLBACK. The race script commits fixtures in a separate tenant of my clone.
- The database's UTC date was 2026-12-18 during the run (local 12-17). This is R1, as stated.

## Round-1 findings (mine)

| r1 | Finding | r2 status | Evidence (executed) |
|---|---|---|---|
| B1 | A lift dated in the future took effect today: a lapse, a breach on an installment not yet due, a cancel dated next year | **Closed** | My r1 probes O1c, O4e and O5c are now REFUSED `[S5a]`. Each status stays `active` and the flag `t`. |
| B2 | `completed` lifted any protection with a reason alone, including for a platform admin of another utility | **Closed** | O2e (operator completes a bankruptcy stay) and Q1d (platform admin of a2 completes an a1 protection) are REFUSED `[S4a]`. P1b (operator completes a payment plan) is REFUSED `[S4a]`. |
| B3 | A load after go-live lifted a live protection, backdated, with no supervisor | **Closed for every app user**, on the go-live date as it now stands | O3c is REFUSED `[M2]`. See S1 for go-live moved later. |
| S1 | The renewal locked the customer before the predecessor, which deadlocked with a writer following the stated order | **Closed** | Race ER2d is my r1 interleaving (B holds the predecessor, then cancels it; A renews). It PASSES: A waits, with no 40P01. Reading the function: the predecessor `FOR UPDATE` (line 573) comes before the successor UPDATE (626), and nothing earlier in the trigger touches `customers`. |
| S2 | A pending plan or hold could be retyped after it was linked | **Closed** | My r1 R1d is REFUSED `[F2]`. Races ER7 and ER7b PASS. In my own two-session race, a terms insert against a retype serialises in both orders (below). |
| S3 | The invariant missed column grants | **Closed** | My r1 Q2 (column grants to `tally_core` on events and on `status`) now raises 0LP01 "column's nullability or column grants have changed". |
| N2 | Go-live moved by the platform | **Partly**: moving it earlier no longer matters; moving it later does | S1 |
| N1, N3 | Header notes | **Closed** | Header lines 98–113 |
| N8 | Tests weaker than their labels | **Closed** | S4i2, S4s3, P4b5, M2e, M2g, M2j and M2k exist and pass. P4b2 is relabelled. |

Other closures I checked:
- Fable's shorter renewal: my r1 O6d is now REFUSED `[S6d]`.
- The replica-mode renewal across customers: REFUSED `[S6c]` both as `tally_app` and as owner (P3b, P3b2).
- `INSERT … ON CONFLICT (id) DO UPDATE` is refused 42501 (no UPDATE grant), and with a fresh id it could never conflict anyway.
- `MERGE … WHEN NOT MATCHED THEN INSERT` records the event and moves the status, both kept (P4c).

---

## B — blocking

None.

---

## S — should fix

### S1. A platform admin who moves go-live later reopens loads on migrated protections; an operator can then lift one, backdated, with no supervisor (executed)

M2 closes loads once `today > tenants.cutover_date`. M3 refuses a load only where the enrollment already has a live (non-load) event. So an enrollment carried in by the migration has only load events, and may have been protecting the customer for years. It is exposed again as soon as `cutover_date` moves to today or later, or to NULL. -12's `enforce_tenant_cutover_date` lets a platform admin acting through `tally_app` do that. It only checks the dates against meter tests, and a utility with none has no bound.

```
-- tenant a4: moratorium EW1 loaded active (go-live not set); owner then sets go-live 300 days ago
P2b operator: load-cancel after go-live                => REFUSED 23514 … loads from the old system close when go-live (2026-02-21) has passed [M2]
P2c platform admin moves a4 go-live to today           => ADMITTED
P2d operator: load-cancel backdated 300 days, no supervisor/evidence => ADMITTED
 P2 result | canceled | f
```

This is round 1's B3 outcome: a 300-day-retroactive lift by an operator, with no supervisor and no evidence. It now needs a platform act first, and that act is logged in `tenant_configuration_history`. That is why it is S, not B. The r2 plan's "moving go-live earlier no longer matters" is true; moving it later is the remaining direction.

Fix, any one of these (cheapest first):
- (a) In -33, bound a load by the earliest `cutover_date` the utility has ever had, not the current one. `tenant_configuration_history` already holds the history.
- (b) In -12's trigger, refuse moving `cutover_date` later, or to NULL, once today has passed it. That is another stream's function, so it goes through the board.
- (c) Accept it as a residual with a header line. The `-33` invariant should then at least pin `enforce_tenant_cutover_date`'s body and `tenants`' grants, since M2 now rests on them.

### S2. An operator, or a platform admin of another utility, can breach an on-time payment plan by naming a cause the database cannot see (executed)

The r2 plan keeps `breached` ungated "because the breach's evidence is in the data". That holds for `missed_installment`: the installment must be one of the plan's, due on or before today. It does not hold for `new_arrears` or `late_payments`. Neither cites anything.

```
-- EQ1: payment_arrangement, one installment due today+30, active; as b1 (operator)
P1b operator: completed, reason only                          => REFUSED 23514 … [S4a]
P1c operator: breached late_payments, no evidence, nothing due => ADMITTED
 P1 result | breached | f
P1d platform admin (a2 user): breached new_arrears on a1 plan  => ADMITTED   (breached | f)
```

After item 3, an operator may not mark a paid-off plan `completed`, but can end the same plan's protection by typing `late_payments`. The design (S table, CI-060) calls a breach "the rule's outcome, not an operator's call", but the database cannot tell the core's call from an operator's. Breach is limited to `payment_arrangement`, and the design states this position explicitly, so this is S, not B.

Fix, settled by R-38 attachment 2 ("evidence in the data"): for `new_arrears` and `late_payments`, require `evidence_ref` (the unpaid bill, or the late payments). Add a check and a mutation. Alternatively, put it to Ryan as a default, as item 3 was.

---

## N — notes

- **N1. The renewal identity's customer and tenant clauses have no test and no mutation (executed, reading).** S6q tests "itself", S6r a different type (M74, M75). Nothing tests a different customer or utility under replica mode. The guard works: in my P3b, a successor for e4 naming e3's active enrollment is REFUSED `[S6c]` under replica mode, as `tally_app` and as owner. But a mutation deleting `OR v_p.customer_id IS DISTINCT FROM v_e.customer_id` would pass the suite. Add a check and a mutation. These branches are untested in the same way:
  - S6d's `v_type.is_disconnect_protective` (P5: a shorter budget-billing renewal by an operator is ADMITTED, as intended, but no check pins that it is spared);
  - S6d's `NOT NEW.is_load`.
- **N2. Item 10 pins the `expiry_type` CHECK but not the enrollment columns' NOT NULL (reading).** A CHECK admits NULL. If `expiry_type` lost its NOT NULL, a successor with `expiry_type` NULL and an earlier end would skip S6d (`v_e.expiry_type = 'calendar'` is NULL). The S4 branch would then treat it as a calendar type. Pin NOT NULL on `expiry_type`, `program_type`, `effective_start_date` and `status` of `customer_program_enrollments` in `c_columns`.
- **N3. F2's other interleaving holds (executed).** `race.sh` runs two sessions in my clone:
  - A retypes a pending plan and holds; B inserts its terms. B waits about 2 s, then is REFUSED `[P3d]`.
  - A inserts terms and holds (FOR SHARE); B retypes. B waits about 2 s, then is REFUSED `[F2]`.
  - End state: e1 is `budget_billing` with 0 terms; e2 is `payment_arrangement` with 1. No race leg covers plan rows against a retype (ER7 and ER7b cover the link). Optional.
- **N4. Lock order (reading).** I traced every writer:
  - event: enrollment, then predecessor, then customer;
  - link: hold row, then plan FOR SHARE, then customer (AFTER recompute);
  - plan row: enrollment FOR SHARE;
  - retype: the row.

  Nothing takes the customer before an enrollment it later locks. The only new cycle I found is between a malformed renewal (naming an enrollment of another type, which S6c refuses anyway) and a link to that enrollment. It is covered by the retry rule.
- **N5. The dating rule refuses nothing I would call legitimate (executed and reading).**
  - A budget-billing end must be recorded on its day (S5e). That is an operational change for a cancel "at the end of the cycle", but it is consistent.
  - The core's lapse is recorded once past the end date.
  - A breach is recorded on the day it is found.

  For a load renewal, the nested `superseded` is dated today, not at the successor's historic start. The history then shows the predecessor ending on the load day. That is cosmetic for a pre-go-live load, but `NEW.effective_date` would be truer for a load.
- **N6. A payment-plan renegotiation may often need a supervisor (predicted).** If plans are entered with no end date, any renewal that has one counts as "ends earlier" under S6d. Worth checking against how the core will enter plans. It fails toward protection.
- **N7. A lapse's notice may be dated after the protection's end date (executed, P6, ADMITTED).** This is R3 as stated: the notice precedes the lapse, not the end.
- **N8. Earlier patches (executed).**
  - The -19, -25 and -26 batteries pass, and every earlier invariant passes at apply.
  - No function other than -33's writes the enrollment tables or events (`pg_proc.prosrc` search).
  - The -19 port's E1/E3 now matches `CI-062`, which closes my r1 N4.
  - tally_app cannot move `cutover_date` (-12) or promote a user (earlier user guards), so M2 and S4a's inputs are fenced, apart from S1.
- **N9. Mutations (reading; not run, per the brief).**
  - M58 and M56 are named S1k, an ON CONFLICT check. They are caught there only because S1k is the first non-protective move out of active by an operator. That is correct under the first-failure rule, but S4u is the dedicated check.
  - The rest name the check that tests their guard.
- **N10. Residuals R1–R7.** None is blocking. S1 should become a residual if it is not fixed.

Clone `rv33opus2` dropped after the review.
