# Fable review: v5.4.2-35 r5 (what lateness costs)

**Date:** 2026-12-24 (run about 16:10 to 16:50 UTC). **Verdict: ready.** No blocking item, no should-fix, four notes.

Line numbers are those of `patch-35-frozen-r5.sql`.

## What I checked first

- The brief's md5, the 11 frozen files and the 34 law files all match. The live `terms-35.py` carries the frozen hash.
- Read `patch-35-r4-to-r5.diff`, `battery-35-r4-to-r5.diff`, `lateness-35-r4-to-r5.diff`, the r5 plan and my r4 review.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`; TEMP revoked before the patch; both dropped at the end, my file removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35-frozen-r5.sql`: "all checks passed" (but see N4);
  - `lateness-35-frozen-r5.sh`: 15 legs pass, run alone on an idle server (36 s); `--selftest` passes;
  - `terms-35.py` (live copy): 0 failures;
  - the ported batteries -21, -26 and -33 pass on the patched clone.
- Not run: `mutations-35.py`, `ci.sh`, the two ported race scripts.
- I did not read `opus-r5.md` or any `codex-r5*` file. A `git status` at the end listed their names; I opened none.

My scripts and output: `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable-r5/`. Each probe is `pre.sql` (the frozen r5 battery's helpers and fixtures, lines 73 to `--@fixtures-end`) plus `h0.sql` plus the probe file, in one transaction, rolled back (`run.sh`). The SQL below uses the battery's helper names. "Today" was 2026-12-24.

---

## My r4 findings: closed or not

| r4 item | State in r5 | How I know |
|---|---|---|
| S1 a bill sent after the bill named, printed with a date before it, had no delay | **Closed**, by Ryan's ruling. | Executed: battery S4o to S4r pass; hand breaks M07, M08, M09, M13, M16, M17, M18, M20 each fail one of them (N3). The fix opens N1 and N2, both small |
| N1 L6's sentence too broad where the bill named was entered late | **Closed** (words, lines 82 to 84). | Read |
| N2 a, c: two breaks seen only by the fingerprint | **Closed.** S4g2 and P6e3 added. | Executed: the battery passes with them. N2 b was not taken; with the error's own code kept, I agree |
| N3 the catch missed "no law binds this utility" (P0002) | **Closed.** | Executed: P6e2 passes; a break that drops `no_data_found` (M14) and one that forces the code back to `check_violation` (M15) each fail P6e2. "N law rows match" (21000) is still uncaught, which is right: it is a defect of the rule tables, not of the plan |
| N4 locks inside the catch last to commit | Unchanged; the catch gained an error class, not a lock. | Read |
| N5 a race leg inconclusive under load | **Closed** as far as I can test. | Executed: 15 legs pass alone. Read: no new way to pass (see "Concurrency" below) |

---

## Blocking

None.

## Should fix

None.

---

## Notes

### N1. One correction that r4 covered, r5 does not (executed; defensible, not stated)

The brief asks whether r5 drops a bill r4 covered. It drops one shape. The original's sending test now comes before the correction's own date test, so a correction whose original went out after the delay ended is judged by that day, even where the correction itself is printed with a date from before the end. r4 took the correction's printed date and covered it.

**Steps** (`p1.sql`, part A; customer c5 at premise d6):

```sql
newbill('45','c5','d6', today()-5, today()+10); issued('45', now() - interval '5 days');
req('QA','c5','d6','45','this_and_later', today()-5, now() - interval '5 days');
rev('QA','proof_accepted', today()-5, now() - interval '5 days'); rev('QA','ended', today()-2, now() - interval '2 days');
newbill('46','c5','d6', today()-6, today()+9);          -- dated before the bill named, first sent now, after the end
newbill('47','c5','d6', today()-3, today()+12, '46');   -- corrects 46; printed with a date before the end; sent now
```

**Output.**

```
bill_day(QA,46) => 2026-12-24            reader 46 => printed (today+9): no delay, as S4q says
bill_day(QA,47) r5 => 2026-12-24         reader 47 => printed (today+12): no delay
bill_day(QA,47) by r4's two tests => 2026-12-21  (end recorded on 2026-12-22): r4 gave it its 25th day
```

This is the rule read consistently: bill 47 corrects a bill that had no delay, and both went out after the end. It is the only shape I found (a correction's own issue day can be earlier than the day its original went out only when it is dated back). No fix needed; one clause in L6 or the r5 plan would record it.

### N2. Two bills r5 covers that the customer already had when they asked (executed; in the customer's favour)

The brief asks this too. "After they asked" has a second test: sent on a UTC day after `requested_on`. `requested_on` is a date the clerk enters, and may be up to a day before the named bill went out, or as early as the date printed on it. So:

**(a) The American evening** (`p1.sql`, part B1). Bills go out in the evening, which is already the next UTC day. The customer asks an hour or two later and the request is dated with the local day.

```sql
newbill('50','c1','d1', today(), today()+15);   issued('50', now() - interval '2 hours');
newbill('51','c1','d1', today()-2, today()+13); issued('51', now() - interval '2 hours');
req('QB','c1','d1','50','this_and_later', today()-1);  rev('QB','proof_accepted', today());   -- recorded now
-- bill_day(QB,51) => 2026-12-24;  reader 51 => today+23 (its 25th day), printed today+13
```

Dated today instead, bill 51 keeps its printed date (`p3.sql`: `bill_day => NULL`, reader today+11), which is S4p's intent.

**(b) A named bill dated well before it went out, and the request dated back to that date** (`p2.sql`).

```sql
newbill('52','c1','d1', today()-10, today()+5); issued('52', now() - interval '2 days');
newbill('53','c1','d1', today()-12, today()+3); issued('53', now() - interval '5 days');   -- in the customer's hands 3 days before bill 52
req('QC','c1','d1','52','this_and_later', today()-10);  rev('QC','proof_accepted', today());
-- reader 53 => today+13 (its 25th day).  With the request dated today: today+3 (printed).
```

Both give the customer more days, never fewer; (a) is bounded to bills of one evening, (b) needs a request dated before the day the customer could have asked. The application cannot forge the other test: `created_at` on a request is stamped (executed, `p1.sql` part D: a `tally_app` insert with `created_at` 30 days back reads back as now). Words in L6 would be enough ("a bill sent on the UTC day after the day asked counts as sent after, though the customer asked later that evening").

### N3. What only the fingerprint holds in the new function (executed, `mut.py`, 21 hand breaks)

Twelve breaks fail a behaviour check: the order of the tests (S4r), the day a bill counts from (S4q, S4q2), either sending test removed (S4r, S4o4), either half of "after they asked" removed from both tests (S4o2, S4o3), an unsent bill not read as sent now (S4o5), and the two catch changes (P6e2).

These pass every behaviour check and fail only at H9:

- **`d.root_sent > q.requested_on` made `>=` in both tests** (M19). No check has a bill sent on the day asked and before the request was recorded. That is the line between S4o2 and S4p, and the one N2 turns on; `p3.sql` above is the check, and the frozen code gets it right.
- **Either half of "after they asked" removed from one test only** (M01, M02, M04, M05), `>=` in one test (M03, M06), the unsent rule removed from one test (M10, M11). For a bill that is not a correction the two tests are the same test, so one hides the other; S4o4 and S4r, the two checks on corrections, satisfy both halves at once. A correction sent on the day asked after the request was recorded, and one sent before it was recorded on a later day, would pin them.
- `>` against `created_at` made `>=` (M12, M21): only a bill issued in the request's own transaction differs. Not worth a check.

None is worth a round.

### N4. The battery passed, then failed on the same clone nine minutes later (executed; the earlier patch's defect, but it now sits in more checks)

My first run of `battery-35-frozen-r5.sql` passed at about 16:10 UTC. After several rolled-back runs on that clone, the unchanged battery failed:

```
FAIL S3f a corrected bill issued while the delay stands is a later bill too ...: refused with 42501 (permission denied for table billing_runs)
```

`pg_stat_user_tables` showed autovacuum had visited `billing_runs` at 16:19:10 (`reltuples` went from -1 to 0). That is the defect the r4 plan describes (voiding a bill as `tally_void`, the plan chosen for `enforce_dry_run_no_ledger`), not -35's. On a fresh clone with `ALTER TABLE billing_runs SET (autovacuum_enabled = false)` the battery passed every time, and all my later runs used that.

Why it matters here: every battery check that corrects a bill trips it, and a rolled-back battery run is what leaves the dead rows that bring autovacuum. A second run on the same database, `mutations-35.py` if it reuses one, and `ci.sh` can each fail this way, and a mutation can be reported "caught" for this reason alone (my first mutation run reported eleven such false catches at S3f). Worth checking that the 207 catches name the check they were meant to fail. The fix belongs to its own patch, as the plan says; it should come soon.

---

## The brief's questions

1. **Design and rulings.** Implemented. `due_date_delay_bill_day` (1990 to 2016) does what Ryan ruled: a bill first sent after the customer asked is covered, from the day it went out. Messages [R5a], [R5b], [R5e] now say what the code does.
2. **Paths around.** None found in what r5 changed. The recorded instant of a request cannot be set by the application (N2).
3. **Earlier patches.** -21's, -26's and -33's batteries pass. r5 refuses nothing new: the function is a reader, and the catch only rewords.
4. **Concurrency.** 15 legs pass. The new wait in `two()` starts B when A is seen in `pg_sleep`, or A has exited, or after 6 seconds. It adds no way to pass: `verdict` is unchanged, a dead A is still BROKEN, and a B that never waited is still BROKEN, not PASS. If B takes more than 3 seconds to connect, the leg is inconclusive, as before.
5. **Tests.** N3. The seven older checks: each now gives the earlier bill a sending day before the request, which is what its label describes; without it the bill would be "sent today" and covered by the new rule, so the change strengthens them. I found none weaker than its label.
6. **Limits.** None blocks. L6 could carry N1 and N2 in a clause each.

The brief's "read by nobody yet" points:

- **A bill r4 covered and r5 does not:** one shape, N1. **One r5 covers that the customer had:** two shapes, N2.
- **The order of the four tests.** Holds for the chains I tried and reasoned through: a correction of a covered original keeps the original's day through an end (S4r, executed); a correction of an original the customer already had is judged by its own two tests (S4o4, S4q2); only the first and the last bill of a chain are read, as in r4. A correction never goes out before its original, so the original's sending test, where it holds, gives the earlier day; the single exception is N1.
- **The proof's locks and the close floor with an unsent bill.** Both skip unsent bills (`first_issued_at IS NOT NULL`, 2068 and 2289), as in r4, so the time-dependent answer never reaches them; for a sent bill the answer is fixed. The reader reads the law row of the bill's printed date; the locks and the floor hold that same date. Every bill r5 newly covers is dated on or before `requested_on`, a day the floor already holds (read, not executed). An unsent bill whose law row is gone makes the reader raise, not read "no delay", as before.
- **An unsent bill read as known in the past** (executed, `p1.sql` part C): under a request ended two days ago it reads its printed date; read as known three days ago it reads delayed (today+19). The bill's day is "now" while the end is taken as of the instant given. A sent bill behaves the same way (S4c), so this is consistent; the core should print with the instant "now".
- **The catch.** `no_data_found` is caught and its code kept (P6e2; M14, M15).
- **The race script.** See 4.
