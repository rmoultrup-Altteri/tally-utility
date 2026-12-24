# Fable review: v5.4.2-35 r4 (what lateness costs)

**Date:** 2026-12-23 (run about 05:00 UTC on the 24th, the evening of the 23rd in Texas). **Verdict: ready.** No blocking item, one should-fix, five notes.

Nothing I found should hold the patch back. The should-fix item is not something r4 opened: it is the other half of the case r4 closed, it behaves as it did in r3, and it can be settled with one sentence in the patch header.

Line numbers are those of `patch-35-frozen-r4.sql`.

## What I checked first

- The brief's md5, the 11 frozen files and the 34 law files all match. The live patch, battery, `terms-35.py` and `mutations-35.py` carry the frozen hashes.
- Reproduced on my own clones (`rv35fable`, `rv35fabler`, `rv35fable_1`, `rv35fable_2`; all dropped at the end, my files removed from the container):
  - strict apply twice: the first clean, the second skipped by the `late_fee_rules` marker;
  - `battery-35-frozen-r4.sql`: "all checks passed";
  - `lateness-35-frozen-r4.sh`: 15 legs pass when run alone (see N5 for the first run);
  - `terms-35.py` (live copy): 0 failures;
  - the three ported batteries (-21, -26, -33) pass on the patched clone.
- Not run: `mutations-35.py`, `ci.sh`, `--selftest`, the two ported race scripts.
- I did not read `opus-r4.md` or any `codex-r4*` file. A `git status` at the end listed the file names of Codex's r4 probes; I opened none.

My scripts and their output are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35fable-r4/`. Each probe is `pre.sql` (the frozen r4 battery's helpers and fixtures, lines 73 to `--@fixtures-end`) plus `h0.sql` plus the probe file, in one transaction, rolled back (`run.sh`). The SQL below uses the battery's helper names.

---

## My r3 findings: closed or not

| r3 item | State in r4 | How I know |
|---|---|---|
| S1 a plan brought over that cited its tariff and left the law off was activated on a tariff the law forbids | **Closed.** | Executed (`r3_pb.sql`, my r3 probe unchanged): the load citing the tariff alone is now `REFUSED 23514 ... [R5b]`; the load citing both is still refused with [R5d]. Battery P6b2, P6b3. A load that cites nothing still passes (P6c), as designed |
| S2 six breaks of r3's logic that only the fingerprint caught | **Closed.** | Executed (`mut.py`, hand mutations M01, M02, M03, M10, M11, M12): each now fails a behaviour check (S4i, S4j, S4k, P6b2, P6f2, P6b4) before the fingerprint. Three new ones for r4's code: N2 |
| N1 the first edit after go-live of a plan left pending from setup was refused without naming the plan or the reason | **Closed.** | Executed (`r3_pb2.sql`): `REFUSED 23514 payment plan 41642f20-...: its rules were cited while the utility was being set up, and the first edit after that judges them by today: payment_plan_tariffs row ... is not in force on 2026-12-24 (v5.4.2-17)`. The contract for app code (AC-70) now says it. What the catch does not reach: N3 |
| N2 the day of grace reaches every bill, and the comment said only a bill dated ahead | **Closed** (words). | Read: the comment at 1940 and the function comment at 1978 now say what the code does |
| N3 "this and later" compared printed dates | **Closed for the case reported.** | Executed (`r3_pa.sql`): bill 42, sent today after the bill named and printed with an earlier date, now reads 2027-01-18 (its 25th day), not its printed 2027-01-08. Battery S4l, S4m. The other half: S1 below |
| N4 a bill dated back and sent after a delay ended keeps the delay | Kept, in the customer's favour; the table comment (1909) now says "whose date, or whose first sending". | Executed (`r3_pa.sql`): unchanged |
| N5 the type pin did not reach the six rule tables | **Closed.** | Executed (`r3_pd2.sql`, `ph.sql`): a changed type, a dropped NOT NULL, an added column and a dropped column on a rule table are each noticed (0LP01). A changed default on `created_at` is not, and need not be: -17's insert trigger stamps that column whatever the default |
| N6 the fee's governing day is the printed date while the delay uses the earlier of two days | Kept and stated (the r4 plan). | Read |

---

## Blocking

None.

---

## Should fix

### S1. A bill sent after the bill named, but printed with a date before it, still has no delay (executed; unchanged from r3; I am unsure it is more than a note)

**What goes wrong.** A customer of 60 or more asks for a delay on "this bill and every later one". r4 decides "later" by one issue day for each bill: the earlier of its printed date and the day it went out. That closes the case all three reviewers found in r3 (the bill named was dated ahead). It leaves the mirror case: the next bill goes out after the bill named, but is printed with a date before the named bill's day. Its issue day is its printed date, so it is not "later", and it reads its printed due date. The customer did not have that bill when they asked, so by the plain meaning of the request it is a later bill. The same holds for a correction sent since, of an older bill, printed with such a date.

**Steps** (`pe.sql`; tenant a1, customer c5 at premise d6, `tally_app`, user b1; today is 2026-12-24):

```sql
newbill('45','c5','d6', today()-3, today()+12);  issued('45', now() - interval '3 days');   -- dated and sent Dec 21
req('QM','c5','d6','45','this_and_later', today()-3);  rev('QM','proof_accepted', today()-3);
newbill('46','c5','d6', today()-5, today()+10);          -- sent now, Dec 24, printed Dec 19
newbill('47','c5','d6', today()-3, today()+10);          -- sent now, printed Dec 21 (the named bill's day)
newbill('48','c5','d6', today()-6, today()+9, '12');     -- a correction of bill 12, sent now, printed Dec 18
```

**Output.**

```
bill 45: dated 2026-12-21, first sent 2026-12-21, printed due 2027-01-05
bill 46: dated 2026-12-19, first sent 2026-12-24, printed due 2027-01-03
bill_day(QM, 46) => NULL (not reached)
reader, bill 45 (named) => 2027-01-15
reader, bill 46 (sent after the bill named; its 25th day is today+20) => 2027-01-03
reader, bill 47 (its 25th day is today+22) => 2027-01-15
the customer asks on bill 46 itself, today; proof => ACCEPTED
reader, bill 46 after its own request => 2027-01-13
bill_day(QM, 48) => NULL (not reached)
reader, bill 48 (its 25th day is today+19) => 2027-01-02
```

**Where.** `due_date_delay_bill_day`, 1989 to 1990 with 1998 to 2000: `d.root` and `d.own` take the printed date whenever it is the earlier, so a bill held back and sent late is ordered by a day on which the customer did not yet have it.

**How much it matters.** Little, and it is not a regression: r3 compared printed dates and gave the same answer. It needs a bill sent some days after the date printed on it and out of order with the bill named (a held billing run, or a correction prepared a day or two before the named bill was printed and sent after it). The customer loses nothing they cannot get back: a request on that bill itself is accepted and moves it, as the output shows.

**Suggested fix.** Either is enough:
- words only: add the mirror sentence to L6 beside the one r4 added ("nor is a bill sent after the one named, where the date it bears is before the named bill's day; the customer may ask on that bill"); or
- one line: also treat a bill as later when it first went out on or after the UTC day the named bill first went out. I checked the diverging cases on paper only (predicted): it adds exactly the bills above, and a bill loaded with history after the request, which the reader's own test ("a request made after the 25th day moves nothing") already leaves unmoved in most cases. This changes which bills are covered, so it is Ryan's to choose; the words-only fix needs no ruling.

---

## Notes

- **N1. The bill S4n changed on purpose, as the customer meets it (executed).** `pe.sql`: bill 50 dated and sent today; bill 51 sent two days ago and dated three days ahead; a standing request on bill 50 today. Bill 51 reads its printed 2027-01-11 (r3 gave it the 25th day), and a one-bill request on it today is accepted and moves it to 2027-01-21. This is the rule read consistently, it is in L6, and I found no other bill that r4 takes out of a delay: comparing r3's test with r4's, the only bills that leave are those first sent on a UTC day before the named bill's issue day and printed on or after its printed date (and a correction of the same shape). L6's new sentence ("a bill already sent when the one named went out is not a later bill, whatever date it bears") is slightly too broad where the bill named was itself entered late: its day is then its printed date, and a bill sent between that date and its sending is still "later" (predicted, from the code; in the customer's favour).
- **N2. Three breaks of r4's code that only the fingerprint catches (executed, `mut.py`).** Fifteen other hand mutations of the four changed functions were caught by a behaviour check. These pass every behaviour check and fail only at H9: (a) `d.root >= d.named` made `>`: no check has a second bill whose issue day equals the named bill's; (b) the catch widened from `check_violation` to every error; (c) the first-edit words added to every refused write of a plan's terms, not only an unchanged one (the checks match a part of the message, so the longer message still passes). One check each would pin them; none is worth a round.
- **N3. The catch explains a refusal only (read; one case executed).** `enforce_payment_plan_rules` 2608 to 2619 catches `check_violation` alone. Executed (`pf.sql`): the first edit after go-live where the plan law was closed, with or without a replacement, is refused with the new words (the cited row "is not in force" is raised first, and it is a `check_violation`); a changed citation that is refused keeps its plain message, unprefixed. Not reached, by reading: "no law binds this utility" (P0002) and "N law rows match" (21000) from the law lookup, which need the cited row still in force while the lookup fails, so only after the utility's own profile changes. Those would still name neither the plan nor the reason. No other refusal is hidden or changed: any other error passes through untouched, and a caught error that is not an unchanged edit is raised again as it was.
- **N4. The locks taken inside the catch last to commit (executed, `lock.sh`).** Session A, as `tally_app`, wrote a plan's terms citing tariff PP1 and held its transaction open for 8 seconds; session B's close of PP1, started 2.5 seconds in, was seen waiting (`Lock/advisory`) and returned at the instant A ended (A wrote at 05:02:07.3 and ended at 05:02:15.3; B started at 05:02:09.8 and returned at 05:02:15.3). A lock taken in a block that ends without an error is kept by the enclosing transaction; one taken in a block that raised is released with a statement that fails anyway.
- **N5. One race leg was inconclusive on my first run, under load (executed).** With the battery running beside it on another clone, `LR1b` printed `BROKEN ... B was never seen waiting on a lock (outcome as expected: sequential, inconclusive)` and the script exited 1. Run alone on a fresh clone, all 15 legs pass. The outcome was right both times; the leg's wait detection is sensitive to a busy server, which is the board's "one `ci.sh` run at a time" rule and not a fault of the patch.

---

## The brief's questions

1. **Design and rulings.** Implemented as written. r4's four function changes do what the plan says; S1 is the one place where "later" still depends on a printed date.
2. **Paths around.** None found. A load now cites both plan rows or neither (P6b2, P6b3; `r3_pb.sql`).
3. **Earlier patches.** -21's, -26's and -33's batteries pass on the patched clone. r4 refuses nothing an earlier patch does: the only tightened path is a history load citing one plan row, which no earlier test takes.
4. **Concurrency.** The 15 race legs pass. The new subtransaction keeps its locks to commit (N4) and adds no lock and no new order.
5. **Tests.** The six r3 gaps are pinned; N2 lists three small ones in r4's code.
6. **Limits.** None blocks. L6 wants one more sentence (S1).

The brief's four "read by nobody yet" points:
- **The bill day.** No bill r3 covered or left out now goes the other way wrongly: the bills that changed are S4l and S4m (gained) and S4n (lost on purpose, N1). The proof's locks (2050 to 2064) and the due-date law's close floor (2271 to 2278) ask the same function as the reader, so they changed with it and still hold every row the reader reads (read; the proof's set is a superset, since it ignores an end). A bill's reach cannot shrink when it is issued: the day it goes out is never before the named bill's.
- **A load's citations.** Closed.
- **The catch.** Locks last (N4); no other refusal is hidden or changed (N3).
- **The column pins.** Every column of the six rule tables is pinned for type, NOT NULL, presence and column grants (`ph.sql`).
