# Fable review: v5.4.2-35 r6 (what lateness costs)

**Date:** 2026-12-24 (run about 16:45 to 17:00 UTC). **Verdict: ready.** No blocking item, one should-fix (not opened by r6; a rare shape r6's second fix leaves half done), three notes.

Line numbers are those of `patch-35-frozen-r6.sql`.

## What I checked first

- The brief's md5, the 11 frozen files and the 34 law files all match. The live patch, battery, `terms-35.py`, `mutations-35.py` and `fill-manifest.py` carry the frozen hashes.
- Read `patch-35-r5-to-r6.diff`, `battery-35-r5-to-r6.diff`, `lateness-35-r5-to-r6.diff`, the r6 plan and my r5 review.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`; TEMP revoked before the patch; autovacuum off on `billing_runs`; both dropped at the end, my file removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35-frozen-r6.sql`: "all checks passed", three times on the same clone;
  - `lateness-35-frozen-r6.sh`: 15 legs pass (36 s; one other session was active on the server, no leg was inconclusive); `--selftest` passes;
  - `terms-35.py` (live copy): 0 failures;
  - `mutations-35.py --anchors`: 215 of 215 anchors unique.
- Not run: the full `mutations-35.py`, `ci.sh`, the ported batteries and races (r6 does not touch them; they passed for me on r5).
- I did not read `opus-r6.md` or any `codex-r6*` file. A `git status` at the end listed their names; I opened none.

My scripts and output: `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable-r6/`. Each probe is `pre.sql` (the frozen r6 battery's helpers and fixtures, lines 73 to `--@fixtures-end`) plus `h0.sql` plus the probe file, in one transaction, rolled back (`run.sh`). `p1.sql`, `p2.sql`, `p3.sql` and their `.out` files are the three probes below. r5's function is loaded beside r6's as `pg_temp.bd5` to compare them. "T" is today, 2026-12-24.

---

## The r5 findings: closed or not

| r5 finding | State in r6 | How I know |
|---|---|---|
| A bill dated ahead and not yet sent read its printed date in the first comparison, then another date once sent (Codex blocking, Opus note) | **Closed.** | Executed (`p1.sql`): 64 unsent bills, each read, then sent now and read again: the day and the due date are the same in all 64. Two hand breaks that put either comparison back (M1, M2) fail S4h2 and S4h3 |
| A copy of a held, voided, never-sent bill took "now" as its original's sending day, so its date moved with the day it was read (Opus note) | **Closed for the moving day; half closed for the date itself: S1.** | Executed (`p2.sql` W1 to W3): the copy now reads the same every day and before and after it is sent. A hand break that puts "now" back (M3) fails S4s |
| Breaks of a correction's own tests, and of the line between "the day they asked" and "after", seen only by the fingerprint (my r5 N3, Opus) | **Closed**, less one pair: N1. | Executed: six hand breaks; four now fail S4p2, S4o7 or S4o8 |
| L6 silent on the UTC evening and on a correction whose original went out after the end (my r5 N1, N2) | **Closed** (lines 89 to 92). | Read; both sentences say what the code does |
| The race script went on after six seconds without seeing the first session hold its locks (Opus) | **Closed.** | Read and executed: `HELD` is set to 0 at the start of every `two()`, to 1 only when session A is seen in `pg_sleep`; `verdict` reports BROKEN before it reads any outcome. The selftest has the case. A dead session A is still reported as its own failure first |

---

## Blocking

None.

## Should fix

### S1. A copy of a never-sent bill that was dated ahead loses its delay when the delay ends before the date printed on the bill that never went out (executed; the same in r5, not opened by r6)

r6 says an original that never went out "has only its date". Where that date is before the bill named, the copy falls through to its own days, which is what S4s checks. Where that date is on or after the bill named, the first comparison takes it as the day the bill counts from, and nothing caps it at the day the copy actually went out. An ordinary bill dated ahead is capped at its sending day; this one is not. So if the delay ends between the day the copy went out and the date printed on the unsent original, the copy is read as a bill issued after the end.

**Steps** (`p3.sql`, W7; customer c5 at premise d6; bill 28 dated T-10 is the bill named, standing request asked T-9, proof accepted):

```
bill 29 dated T+3, not sent; held; voided ("never sent")
bill 2a, a copy (invoice_type 'duplicate', replaces 29), dated T+3, first sent 1 day ago   -- built exactly as S4s builds its copy
the delay ended today, recorded 1 hour ago
```

**Output.**

```
W7   bill_day = T+3    reader as known 12 hours ago: T+28 (its 25th day)    reader now: T+18 (printed)
W7c  control, an ordinary bill dated T+3 sent 1 day ago, same end:
     bill_day = T-1    reader 12 hours ago: T+28                            reader now: T+28
```

The customer received the copy yesterday, while the delay stood; a paper printed from the reader said the 25th day; today the bill reads ten days earlier, and a late fee could follow that date. The statute gives the delay to a bill issued before the end.

Two more shapes of the same cause, both executed:

- **The bill named is itself such a copy** (W8): a one-bill request on a copy sent 2 days ago of a never-sent original dated T+3, ended today: the named bill reads T+18; the ordinary control reads T+28.
- **The unsent original dated later than its copy** (`p2.sql` W4): original dated T-1, copy dated and sent T-5, ended T-3: no delay (T+10), though the copy was dated and sent before the end.

**How likely.** It needs four things at once: a bill dated ahead, held and voided before it went out, re-issued as a copy before that date, and a delay ended in the days between. Each is ordinary; together they are rare. That is why I do not call it blocking. It is the same harm as the item r6 fixed for all other bills dated ahead (the date on the customer's paper stops counting), so it is worth closing with it.

**A fix that works** (executed as `pg_temp.bd7`, `p3.sql`): cap the never-sent original's date at the copy's own sending day. One token at line 2018:

```sql
least(ir.invoice_date, (coalesce(s.root_at, s.own_at) AT TIME ZONE 'UTC')::date) AS root,
```

With it W7 and W8 read T+28, W4 reads delayed, and S4s's shape (W1) is unchanged. Applied to my clone, the whole frozen battery passes up to the fingerprint check H9 (so no behaviour check objects), and across 256 ordinary bills (unsent and sent, originals and corrections, four end days) it gives the same day as r6 in every one. `d.named` (line 2020) has the same gap where the bill named is such a copy, but there it only makes the first comparison stricter and the "sent after they asked" test still catches later bills; I found no bill lost through it. A check: W7 as written above.

If no further round is wanted, this can go to the second collections patch; it should be written down either way, since L6 and the function comment now state "has only its date" as the rule.

---

## Notes

### N1. Two breaks still seen only by the fingerprint (executed)

Removing either half of "after they asked" from the original's test only (keeping it in the correction's own test) passes every behaviour check and fails at H9 (hand breaks M10, M11). For a bill that is its own original the two tests are the same test, so the second hides the first; only a correction whose original, dated before the bill named, went out after the customer asked would tell them apart, and S4r (the one such check) satisfies both halves at once. The four neighbours are now caught: `>=` for `>` in either test fails S4p2; either half removed from the correction's own test fails S4o7 or S4o8. Not worth a round.

### N2. Inside the transaction that records a request, an unsent bill does not yet read as covered (executed; the schema's convention)

`p2.sql` X2, X3: a request dated today and recorded in this transaction; an unsent bill dated before the bill named reads its printed date (T+11) in that transaction, and reads delayed (T+21) once sent a second later. "Now" is the transaction's start, the request carries the same instant, and equal is not "after". Any later transaction reads it right before and after sending (X1). This is the r6 plan's "kept as it is" item seen from the unsent side. The core should not print a bill in the transaction that records the request; one line in AC-70 would do.

### N3. Can a sent bill read otherwise than in r5? (executed: no, except the copy)

`p2.sql` V: 240 sent bills (originals; corrections of an old bill, of one sent after the request and dated before the bill named, of one dated after it, of one dated ahead; four dates; three sending days; four end days): r5's function and r6's give the same day in all 240. The only sent bills that differ are copies of a never-sent original dated before the bill named (W1: r5 gave "today", r6 gives the copy's own day), which is the intended change. Read: for a sent bill `s.own_at` and, where the original was sent, `s.root_at` are the stored instants, exactly r5's operands; `now()` is reached only for an unsent bill that is its own original, or an unsent correction's own day.

---

## The brief's questions

1. **Design and rulings.** Implemented; S1 is the one gap, in a rare shape.
2. **Paths around.** None found in what r6 changed: the function only reads.
3. **Earlier patches.** r6 touches no trigger, table or grant; the fingerprint list changed in the one line it had to.
4. **Concurrency.** 15 legs pass. The new BROKEN verdict cannot hide damage: it only turns an unseen order into "not a result".
5. **Tests.** S4h2, S4h3, S4o6 to S4o8, S4p2 and S4s each fail under the break its label describes (eleven hand breaks, M1 to M11; M5 is S1's fix). None is weaker than its label. N1 is what is left.
6. **Limits.** None blocks. L6's two new sentences are true as written.

The brief's two "read by nobody yet" questions:

- **Same date just before and just after sending on the same UTC day, for every kind of unsent bill:** yes (64 of 64 in `p1.sql`, plus the unsent copies W2, W3, W6). The exception is the request's own transaction (N2).
- **Can a sent bill read otherwise than in r5, other than a copy of a never-sent original:** no (N3).
