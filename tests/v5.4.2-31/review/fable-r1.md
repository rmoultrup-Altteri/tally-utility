# Fable review: v5.4.2-31 r1 (franchise fees, keyed to the city as a place)

**Date:** 2026-12-29. **Reviewer:** Fable, independently (did not read `opus-r1.md`, `codex-r1.md` or `codex-r1.log`).

## Verdict: ready

No blocking item. Six should-fix items, of which S1 (the contract draft's first-day rule) needs Ryan's answer before the contract enters `APPLICATION-CONTRACTS.md`; none requires a change to the frozen SQL before the mirror, though S2, S3 and S4 are small SQL changes worth a round if one is opened anyway.

## What I ran

All six frozen md5s match the brief. Clone `rv31fable` from `tally`, TEMP revoked, frozen patch applied strictly; dropped at the end (confirmed gone).

| Reproduced | Result |
|---|---|
| Strict apply, then a second strict apply | clean both times; standing invariants notice both times (**executed**) |
| `battery-31-frozen-r1.sql` | 111 PASS, "all checks passed" (**executed**) |
| `franchise-31-frozen-r1.sh rv31fable` | 3 of 3 PASS (**executed**) |
| `validate_snapshot_reference()` body, `tally` against the clone | diffed; see N1 (**executed**) |
| Mutations, preconditions, `ci.sh` | not run (the brief forbids it); mutation list read as source |

My own probes ran on the battery's fixtures inside one rolled-back transaction, as `tally_app`, `tally_core`, a platform admin and the owner.

## Blocking

None.

## Should fix

### S1. The contract draft turns a missing record into a silent zero when a row says `period_start` (**predicted**, by reading; a contract and design point, not SQL)

The draft's "first day" bullet, and design section 4 step 3, say: when the row read on the period's last day names `period_start`, read the city and the row again on the first day, and "no city or no row there: no fee".

That sentence folds three different cases into one:
- the premise is recorded outside every city on the first day: no fee is right;
- the premise has nothing recorded either way on the first day: on the last day this same absence stops the bill;
- the premise is in a city on the first day and that city has no row for the customer type: on the last day this same absence stops the bill.

The schema says the opposite of the draft for the last two. The table comment: "No row for a customer's type in a city is a setup error that stops the bill, never a zero". The comment on `franchise_fee_as_of()`: "No row means nobody recorded one: the core stops the bill, never bills zero". Ryan's ruling of 2026-12-29 is the same.

A concrete path: a utility onboards and records its rows and memberships from its go-live date, mid-period, with `reference_date: period_start`. The first bill of every premise reads a row on the last day, reads nothing on the first day, and carries no fee, with no error. `franchise_fee_setup_gaps()` takes one date, so run on the go-live date or later it reports nothing.

Suggested: the contract distinguishes the three cases (recorded outside: no fee; nothing recorded, or a city with no row: stop), and a fee that had genuinely not begun is a row stating `none` for the earlier dates. If Ryan prefers "had not begun: no fee", then the table and function comments should say so, because today they contradict the draft. Either way this is Ryan's decision, not a drafting call.

### S2. The setup report is silent about a premise whose only meter is `failed` or `testing` (**executed**)

`franchise_fee_setup_gaps()` counts premises "with an active meter". `meters.status` allows `active`, `inactive`, `removed`, `failed`, `testing`. A premise whose meter has failed, or is out for a test, is still billed (an estimate, the customer charge).

Probe: the battery's two small-commercial premises in Battery City A, no fee row for that type. Baseline report: `no_fee_row / TX-B31-A / small_commercial / 2`. Set one meter to `failed` and the other to `testing`: the line disappears, and the report shows no gap for that city and type. The bill would still stop.

This is beyond L3 as the brief states it (L3 speaks of the customer, the type and the system kind). The function comment does say "active meter", so it is documented, but the report's purpose is "what would stop a bill". Suggested: count every status but `removed` and `inactive` (or whatever the core will treat as billable), or name this in L3. No mutation or check pins the choice either way: the mutation "meters no longer active counted" uses a `removed` meter only.

### S3. A fee row under a system kind the utility does not have is accepted and silences the report (**executed**)

L3 says "a row for one of a utility's systems answers for the service". The row need not be for one of the utility's systems at all. A tariff table with no law table skips the template's profile check (`rule_tariff_check` returns at once when `law_table` is NULL), and the insert check does not look at `utility_service_profiles`.

Probe, as `tally_app` for T1, whose only profile is gas / distribution:
- a row for `master_meter`: accepted;
- a row for service `water` (base `all_billed_lines`): accepted;
- with the `master_meter` row recorded for small commercial in Battery City A, the report drops its `small_commercial` line, while `franchise_fee_as_of(…, 'gas', 'distribution', …)` returns no row. The bill stops and the report said nothing.

So one mis-picked system kind on entry hides the gap. Suggested, either: the insert check requires a profile of the row's utility, state, service and system kind over the row's dates (what a law-backed tariff already gets); or the report counts a row only when its system kind is one the utility has a profile for on the date. `tax_levies` has the same opening (same template path); out of this patch's scope, but worth the same answer.

### S4. A citation on an invoice whose dates are inverted fails with a bare range error (**executed**)

`invoices` has no check that `period_end >= period_start` (I inserted one with period 2026-03-01 to 2026-02-20, invoice date 2026-02-15, as the owner; accepted). Citing a fee row from its snapshot raises `22000 range lower bound must be less than or equal to range upper bound`, from inside the dynamic query, with no mention of the invoice or the rule.

It fails closed, so nothing wrong is recorded. But the core gets an unnamed error for what is an invoice-data problem. Suggested: test the bounds first and raise the function's own `check_violation` naming the invoice's dates.

### S5. The template branch passes everything when the invoice is not found (**predicted**)

In the new branch, `v_inv` is read with `SELECT … FOR SHARE` and used whether or not the row was found. If it was not, `period_start`, `period_end` and `invoice_date` are NULL, `daterange(NULL, NULL, '[]')` is unbounded, and any row recorded by the instant is "in force on some day of the bill", including one that ended years before.

I could not reach it: `invoice_id` is NOT NULL with a foreign key, and `invoices` and the snapshots carry the same tenant policy, so a caller who sees the snapshot sees the invoice. So this answers the brief's question ("wrong when the invoice is not visible to the caller?") as: not reachable today, but it fails open if a future policy on `invoices` narrows further (a role that sees snapshots and not invoices). Suggested: in the template branch, `IF NOT FOUND` after the invoice read, refuse. One line, and it makes the rule fail closed.

### S6. Two test claims are narrower than they read (**source read**)

- **The seven older tables' branch.** `battery-31` exercises it only through refusals (S6, S7). No battery in the CI list from -09 onward cites one of the seven tables successfully except -21's. The brief's claim that the branch "behaves exactly as before" rests on reading the diff (N1), not on a test. A single positive citation of, say, a `rate_item_versions` row in `battery-31` would pin it.
- **A close known by the instant.** No check cites a row whose close was recorded at or before the snapshot's instant and whose end falls before the period. S4 and S11 use rows inserted with their end already set (`closed_at` NULL), and S1 uses a closed row that is still in force in March. The rule "its end counts when the close was known by then" is covered only by `franchise_fee_as_of()`'s Q3, a different function.
- Smaller: nothing checks that a platform admin may write another utility's row (the first clause of the insert check; I confirmed it works, **executed**), or that PUBLIC cannot execute the three new functions (the ACLs are right on the clone, **executed**).

## Notes

**N1. The older branch is unchanged (executed, by diff).** The only differences between `tally`'s body and the clone's, outside the new block: the invoice is read as a whole row instead of its status; `franchise_fee_rules` leaves the list; the refusal message says "one of the nine reference tables a snapshot cites" instead of "one of the eight bi-temporal reference tables"; one comment. No test outside frozen review copies matches the old message text. A NULL `source_table` raises `22004` from `format('%I')` as it did before.

**N2. The insert check gives the same answer to every role I tried (executed).** As `tally_app` for T1: own row accepted; another utility's rate item refused (23503) though row-level security already hides it; a rate as a string, with trailing zeros, or `1e-5` refused; a `none` row carrying `base` refused; a lower-case city code refused. As a platform admin: a T1 row excluding T1's item accepted, excluding T2's item refused. With no `app.user_id`: refused (`22P02` from the uuid cast, not the named message, but closed). The writer cannot set `created_at`, `closed_at` or `created_by`; a closed row cannot be reopened or extended; a close on the first day is refused by the range check (L2). `tally_core` reads `franchise_fee_as_of()` and the report and cannot call the insert check.

**N3. The two checks on `places` (executed for the three race legs; predicted for the rest).** I see no deadlock between a fee row, a levy and a close on one city. Both inserts take the city rows' locks shared, in id order; a close takes one row's lock exclusively (a second close of the same row is refused before the lock); the two commit checks only read. The schema-version lock is taken shared before the place locks by both inserts and exclusively only by a freeze, which takes no place lock. The commit checks fire in name order (`…franchise…` before `…levy…`); the order does not matter, since both are read-only and either refusal aborts the commit. The check finds its fee rows by kind, state and code with no index that leads on those columns (the exclusion index leads on `tenant_id`), so each closed place row is one scan of `franchise_fee_tariffs`; at about 84 towns by 7 types this is nothing, but a bulk succession load multiplies it.

**N4. A close in flight at the bill's instant: the mirror of L4 (predicted).** L4 covers a row recorded by a transaction still open at the instant. The same holds for a close: a closing transaction that began before the instant and committed after the core's read leaves `closed_at` earlier than the instant. The run read the row as open; when it then cites it, the end counts, and if that end is before the period the citation is refused. This fails closed (the bill cannot be issued with that citation, and a re-read gives the closed answer), so it does not block, but the L4 text could name both directions.

**N5. A fee on a corrected earlier charge (question, predicted).** A citation must be in force on some day from the period's first day to the later of its last day and the invoice date. A cancel-and-rebill carries the old period, so it cites the old row: fine. If the core ever puts a prior-period correction on the current bill and computes its fee from the earlier period's row, that row cannot be cited. The contract says "a credit enters as the charge it corrects", which reads as the current bill's row applying; if so, the rule is right as it stands.

**N6. The report read with another utility's id returns nothing (executed, and tested as G5).** It is the row-level security answer, but "no row" is also the report's "nothing is missing". A caller that passes the wrong utility gets a clean bill of health. A refusal when `p_tenant_id` is not the caller's own (unless the caller sees all) would be safer; small.

**N7. Leftovers naming the old table (executed).** No function body, view or column refers to `franchise_fee_rules` on the clone. One comment does: `get_correction_rate_date()`'s description still tells the caller to pass the date to "franchise_fee_rules queries". `APPLICATION-CONTRACTS.md` lines 184, 189 and 211 name it; the contract draft already says they change at the mirror (it lists AC-14, AC-15 and AC-19; check that line 189's list of `*_as_of` functions is among them).

**N8. The older-test change.** The two lines added to battery -30 run the queued checks and re-defer them before `places` is altered. They sit inside a transaction that is rolled back, so no -30 check is weakened: nothing in that battery relied on a check staying queued. The consequence for later patches is real, though: any migration that closes a place and then alters `places` in the same transaction must do the same (worth a line in `PATCH-LESSONS.md`, and -32's load should be checked against it).

**N9. Known limits.** L1 (money stream), L2 (the template's rule) and L4 do not block. L3 does not block as stated; S2 and S3 are two ways the report is silent that L3 does not name.

## Answers to the brief's questions

1. **Rules and paths around them.** Each rule held under every role, NULL and re-apply path I tried (N2). The openings are in what the report covers (S2, S3), not in the row rules.
2. **As known at an instant.** `franchise_fee_as_of()` and the citation rule read `created_at` and `closed_at` consistently. The only wrong-direction case is the in-flight close (N4), which fails closed.
3. **Earlier patches.** Nothing broken; the older branch is unchanged (N1), the -30 battery change is neutral (N8).
4. **Tests.** S6.
5. **Contract against schema.** S1.
6. **L1–L4.** None blocks (N9).
