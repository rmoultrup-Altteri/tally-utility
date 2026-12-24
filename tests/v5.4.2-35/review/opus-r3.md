# Opus review: v5.4.2-35 r3 (what lateness costs)

**Date:** 2026-12-23 (the database's UTC day was already December 24). **Verdict: ready.** No blocking item. Three should-fix items (S1–S3) and six notes.

**Should anything hold the patch back? No.** All my r2 items are closed. S1 and S2 are each a small gap left by an r3 fix, and one changed condition closes each (I tried both). They are cheaper to fix before the mirror than in a later patch, but the patch is sound without them if they are stated as limits. S3 is one phrase in the application contract, which is not a frozen file.

N1 is a defect in an **earlier** patch that I met on the way. It is not -35's, but it deserves its own follow-up.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on fresh clones: clean; the second run is skipped by its marker.
- `battery-35`: all checks passed. `lateness-35.sh`: 15 legs pass; `--selftest` passes.
- `terms-35.py`: 0 failures. `mutations-35.py --anchors`: 184 of 184 unique (I did not run the mutations).
- Ported batteries 21, 26 and 33, and battery 34, all pass. **But 21 and 26 first failed on one of my clones**, for the reason in N1.
- Ported races: -33 passes, 20 legs. -26 reported one leg (CR13) "never seen waiting, inconclusive" on the first run; a second run on a fresh clone passed all 35. I read the first as a timing miss.
- The five ported files, `terms-35` and `lateness-35` are byte-identical to their r2 copies.
- Not run: `ci.sh`, the 184 mutations.
- My probes put lines 1–1163 of the frozen battery (its fixtures and helpers) ahead of my statements, in one rolled-back transaction. Scripts: `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus-r3/` (`p1.sql`, `p2.sql`, `p3.sql`, `p4b.sql`, `fix.sql`, `b.sh`, `gen.sh`). In `p3.sql` the H and I probes were set up wrongly; `p4b.sql` replaces them.
- All my databases are dropped and the copied patch is removed from the container.
- **Independence:** a `git status` showed me the names of Codex's r3 probe files, one of which suggests the same subject as S1. I opened none, and S1 had been executed by then.

Line numbers are those of `patch-35-frozen-r3.sql`.

---

## My r2 findings: is each closed?

| r2 | What it was | Closed? |
|---|---|---|
| S1 | A plan brought over could be activated on a closed tariff, or one its law forbids | **Yes, where it cites both rows.** The load is now refused [R5d] (executed); P6a and P6b cover the cases. One way round remains where it cites the tariff alone: S2 below |
| S2 | A plan signed for a later day is unprotected until activated, and nothing said so | **Yes.** The refusal and AC-70 say it |
| S3 | A service whose tariff breaks its law is set aside silently | **Yes, in words.** Header R4, L4 and AC-70. One phrase is missing: S3 below |
| N1, N2 | A slipped or missing go-live | **Stated** (L11, AC-70) |
| N3 | Proof that meets a close is refused misleadingly | **Stated** (AC-70: retry) |
| N4 | A standing request naming a correction reaches back | **Stated** (L6) |
| N5 | Column grants and column types not pinned | **Yes.** Re-run: both are caught |
| N6 | A plan pending from setup is never judged by today | **Yes** [R5e] |
| N7 | An investor-owned system cannot record "none" | **Stated** (L9) |
| N8 | Typing a plan late changes its terms | **Stated** (AC-70) |
| N9 | One late-recorded tariff refused the whole bill's fee | **Yes.** It is set aside |

---

## S — should fix

### S1. After a standing delay is asked for on a bill dated ahead, a bill sent later but dated earlier gets no delay (executed)

**What goes wrong.** r3 rules that a bill in the customer's hands is issued, whatever date is printed on it. `due_date_delay_bill_day()` uses that day for its *answer*, but still compares *printed* dates to decide which bills are "later". So a customer who asks for the delay on "this and every later bill" can be sent a later bill that the request does not reach. The reader then gives the printed date, and a late fee could follow.

**Steps** (`p2.sql`, section D; today is December 24):

```sql
newbill('40','c5','d6', today()+4, today()+19)              -- sent now, dated Dec 28
req('QD','c5','d6','40','this_and_later', today()); rev('QD','proof_accepted', today())
newbill('41','c5','d6', today()+1, today()+16)              -- entered after the request, dated Dec 25
```

**Output:**

```
bill | dated      | printed due | bill_day   | reads
40   | 2026-12-28 | 2027-01-12  | 2026-12-24 | 2027-01-22
41   | 2026-12-25 | 2027-01-09  | (none)     | 2027-01-09      <- should be 2027-01-19
```

**How likely.** It needs a bill dated ahead and then another for the same premise dated before it, such as a final bill after a move-out. That is rare, and the customer can still ask again on the second bill, which is why I do not call it blocking.

**Where.** Lines 1987–1988: `ir.invoice_date >= qr.invoice_date` and `i.invoice_date >= qr.invoice_date`.

**Suggested fix (tried).** Compare the same "earlier of the two days" on both sides:

```sql
WHEN least(ir.invoice_date, (ir.first_issued_at AT TIME ZONE 'UTC')::date)
  >= least(qr.invoice_date, (qr.first_issued_at AT TIME ZONE 'UTC')::date) THEN …
-- and the same with i in place of ir
```

Bill 41 then reads January 19. With this and S2's fix both in place, `battery-35` passes every check up to H9, which refuses only because the fingerprints changed; nothing after H9 ran. Add one check. Otherwise, say it in L6.

### S2. A plan brought over can still rest on a penalty its law forbids, if the law's citation is left off (executed)

**What goes wrong.** r3 judges what a history load cites, but the comparison of tariff with law needs both rows. A load that cites the tariff alone skips it. The clerk who is refused can remove the law and load again. The comment on `require_payment_plan_rules` ("what it cites, load or not, is … no looser than the law") and header R5 are not true of that plan.

**Steps** (`p1.sql`, section B; plan steps as `tally_app`, utility a5 in setup): a 5% penalty tariff is recorded; the law then bars any penalty; the plan cites both.

**Output:**

```
B3 load:                        23514 … its plan tariff is looser than the plan law it cites … [R5d]
B4 the clerk takes the law off: ACCEPTED
B5 load again:                  ACCEPTED
status active, no law cited, penalty {"kind": "percent", "percent": 5}
```

**How far it reaches.** Only a load during setup; an ordinary activation needs both rows [R5b].

**Where.** Line 2638.

**Suggested fix (tried).** A load cites both rows or neither. The line above it already lets a load citing neither through, so drop `NOT NEW.is_load AND`:

```sql
IF num_nonnulls(t.plan_rule_id, t.plan_tariff_id) < 2 THEN … [R5b]
```

B5 is then refused [R5b]. The battery result is the one given under S1. Add one check.

### S3. On a corrected bill of several services, the contract does not say which sending the core must test, and the natural reading charges a barred service (executed)

**What goes wrong.** A service whose tariff was recorded too late is now set aside silently, and AC-70 tells the core to find it with `lateness_tariff_on_record`, for a tariff "recorded after the bill first went out". The database tests the **original** bill's sending. A core that passes the corrected bill's own `first_issued_at` gets the opposite answer and takes a fee on a service that may not carry one. In r2 the database would have refused that decision, so this only matters since r3.

**Steps** (`p4b.sql`, section H): a gas-and-water bill sent December 12, corrected December 20; water tariff recorded December 15; gas tariff on record since July.

**Output:**

```
fee on the correction, citing gas and water: ACCEPTED   (water silently set aside)
lateness_tariff_on_record by the correction's own instant: t
                          by the original's:               f
```

**Where.** AC-70, the bullet "SILENT: a service set aside".

**Suggested fix.** Add: "the instant is the original's, `first_issued_at` of `invoice_lineage_root(bill)`". While there: the bullet above it says a tariff recorded too late "is refused", which is now true only when no other service can carry the fee.

---

## N — notes

- **N1 (executed; not -35's: an earlier patch's defect). Voiding a bill can fail with "permission denied for table billing_runs", depending on table statistics.** `void_invoice()` runs as `tally_void`, which holds no SELECT on `billing_runs`. The ledger trigger `enforce_dry_run_no_ledger` (`tu.sql:12012`) names that table in a condition the planner normally removes. After several ledger inserts in one session PostgreSQL may switch to a cached general plan, which keeps the table and so fails the permission check.
  - Batteries 21 and 26 pass on a fresh clone and fail after `VACUUM ANALYZE billing_runs`. The pre-port battery 21 does the same on a clone **without** -35 (`b.sh`).
  - The bare condition, run seven times as `tally_void` against an analyzed table, fails with 1 row and not with 5, 10, 15, 20, 200 or 2,000 (`gen.sh`, `gen2.sh`). So the exposure I could show is a database with an empty or nearly empty `billing_runs`.
  - It can also make `ci.sh` fail at random if autovacuum reaches that table. A fix is a nested `IF` (test the type first, then read the table), or a SELECT grant to `tally_void`, whose own invariants would need checking.
- **N2 (executed). The one-day grace also applies to ordinary bills.** The request guard's comment gives the grace to "a bill dated ahead", but a bill dated and sent today accepts a request dated yesterday, which r2 refused. Harmless, and it favours the customer. Correct the comment and the refusal text, which names a day one later than the first day accepted.
- **N3 (executed). An ordinary edit can be refused after go-live.** On a plan left pending from setup whose tariff has been withdrawn, changing only the covered amount is refused with "payment_plan_tariffs row … is not in force on 2026-12-24". The refusal is right, since that plan could not be activated, but the message does not say why an amount was judged. Mention it in AC-70.
- **N4 (executed). A fee can rest on a service that owes nothing.** A bill with a $0 gas line and $100 of water, the water tariff recorded too late, takes an eligible decision on the strength of gas. The database checks that a service *can* carry a fee, not that it has an amount to charge on. The amount is the core's (AC-70), so 5% of $0 is $0. One clause in L4 would do.
- **N5 (executed). The rule tables' own column types and NOT NULL are not pinned**, only column grants on them. Dropping NOT NULL on `late_fee_tariffs.created_at`, dropping its default, or changing its type passes every invariant function. [R4j] rests on that column. Only the owner could do it. Leave it for whoever next touches -17's invariant.
- **N6 (read). A tariff that was set aside still counts as cited.** The late-fee tariff's close floor counts every citation, so a wrongly dated water tariff cannot be closed before the day of a bill whose fee was taken on gas alone. This follows from "a citation holds its row" and I would keep it.

---

## The brief's questions on the new logic

- **`due_date_delay_bill_day()` and the request guard.**
  - *Backfilled bill* (dated December 1, sent December 24): the printed date counts; a request dated November 30 is refused and December 1 is accepted (executed).
  - *Correction*: the original's day where it was issued after the named bill, else its own (read; battery S4e). My own try at correcting a bill dated ahead stopped at -23's ledger-date rule, because of how the battery's fixture dates the charge, so that case is untested.
  - *NULL*: `least()` ignores it, so the printed date counts. The guard refuses an unissued bill outright (read).
  - *The floor* holds the law row to the printed date of a covered bill dated ahead, which is the day the reader reads the law for: a close two days before it is refused, one day after it is accepted (executed).
- **[R5e]: can a plan now never be activated?** No, provided the utility has a plan tariff in force today. As `tally_app`: activation is refused; rewriting the terms unchanged dates them and activation succeeds; with the tariff withdrawn, moving the plan to its successor and activating succeeds; dropping the citations is also allowed (all executed). A utility with no tariff in force today cannot activate it, as with any new plan.
- **An unchanged update that judges the citation.** N3 is the only surprise I found. An active plan's terms are never re-dated: -33 refuses the edit first (executed).
- **A service set aside: can a fee commit that no service carries?** Not by the tariffs. Both recorded late: refused. Gas late and water charging none: refused (both executed). N4 is the nearest case.
- **The invariant pins.** A column grant on a rule table is caught, for `tally_app` and for PUBLIC; granting and then revoking leaves no false alarm; a changed type on -35's own columns is caught (all executed). See N5 for what is outside them.
- **L10, "no application role can make it".** Confirmed for `tally_app`: clearing or moving `first_issued_at` is refused with 23001, and a value preset on a draft is discarded (executed).

## The standing questions

1. **Design and rulings.** Implemented. Ryan's r3 ruling (no late fee on the bills sent in between) is built as stated, and D6d tests it.
2. **Paths around.** S2 only. I did not repeat my earlier attempts on the commit-time check (replica mode, savepoints, isolation levels), since that mechanism has not changed.
3. **Earlier patches.** Their batteries and invariants hold on a fresh clone. The ports are unchanged since r2.
4. **Concurrency.** Nothing new: r3 adds no lock and changes no lock order. The 15 race legs pass.
5. **Tests.** Missing: S1's later bill dated before the named one, and S2's load citing one row.
6. **Limits L1–L11.** None blocks the patch. L6 needs a clause if S1 is not fixed.
