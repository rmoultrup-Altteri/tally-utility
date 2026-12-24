# Opus review: v5.4.2-35 r6 (what lateness costs)

**Date:** 2026-12-24. **Verdict: ready.** No blocking item, no should-fix, three notes.

**Should anything hold the patch back? No.** Every r5 finding acted on is closed. For every kind of unsent bill I tried, the reader now gives the same day before and after the bill is sent on the same UTC day. No sent bill reads otherwise than in r5, except a copy of a bill that never went out.

N1 is a sentence in the header that is too broad. N2 and N3 are what is left of the odd shape in my r5 N1, a copy of a bill nobody received. None of the three needs another round.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on two fresh clones: clean. A second run on one of them is skipped by its marker.
- `battery-35`: all checks pass, on the fresh clone and again after my breaks were undone.
- `lateness-35.sh`: `--selftest` passes; all 15 legs pass on the first run (load average about 4 to 5).
- `terms-35.py`: 0 failures. `mutations-35.py --anchors`: 215 of 215 unique.
- The five ported files, `terms-35` and `fill-manifest-35` are byte-identical to r5, so I did not run the ported batteries or races again.
- Not run: `ci.sh` and the full set of 215 breaks. I made the eight new ones (M208 to M215) and M92 by hand.
- My probes put the frozen battery's fixtures ahead of my statements, in one rolled-back transaction. Scripts and outputs are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus-r6/` (`g.sql`, `h.sql`, `l6.sql`, `mut.py`, `fix.sql`).
- Both my databases are dropped and my files are removed from the container.
- **Independence:** a directory listing and a `git status` showed me the names of Codex's r6 log and two of its probes. I opened none.

Line numbers are those of `patch-35-frozen-r6.sql`.

---

## The brief's two questions on the function (executed)

I ran the real r5 and r6 functions side by side on real rows. The grid covers printed days from 4 days back to 3 ahead, sending days from 4 days back to today, never sent, and six pairs of day asked and day recorded (`g.sql`, G; triggers off for the grid only). Times differ by whole days, with the request recorded one minute earlier in the day than the bills.

**1. Does an unsent bill read the same just before and just after it is sent, on the same UTC day?** Yes.

| Bill not yet sent | Cases | Changed on sending, r5 | Changed on sending, r6 |
|---|---|---|---|
| Original | 48 | 18 | **0** |
| Correction of a sent bill | 1,920 | 330 | **0** |
| Copy of a never-sent bill | 384 | 0 | **0** |

This compares the function's answer. The due-date reader takes nothing else from the sending time, so its date follows.

**2. Can a sent bill read otherwise than in r5?** Only a copy of a never-sent original.

| Sent bill | Cases | Differs from r5 |
|---|---|---|
| Original | 240 | **0** |
| Correction of a sent bill | 9,600 | **0** |
| Copy of a never-sent bill | 1,920 | 408 |

## The r5 findings: is each closed?

| What it was | Closed? |
|---|---|
| A bill dated ahead printed one date and read another once sent (Codex B1, my N2) | **Yes** (grid; S4h2, S4h3) |
| A copy of a never-sent bill lost its delay overnight (my N1) | **Yes**, for an original dated back and discarded. N2 and N3 are the remainder |
| Breaks seen only by the fingerprint (my N5, Fable N3) | **Yes**. Each of M208 to M215 now fails first at its named check |
| L6 silent on the UTC evening and on a correction after the end | The first **yes**; the second is too broad: N1 |
| The race script guessed when the first session was never seen (my N4) | **Yes**. It reports BROKEN, and the selftest covers it |

M92 is now caught by S4h3, a check of an *unsent* bill. S4k, which checks a *sent* one, is not weaker for it: with S4h3 taken out, S4k catches M92.

---

## N: notes

### N1 (executed). L6's last new sentence is too broad

It says: "A correction whose original first went out after the delay ended has none, whatever date it bears." That holds only where the original is dated **before** the bill named. Where the original is dated between the bill named and the end, the function counts it from its printed date, and both it and its correction keep the delay.

**Steps** (`l6.sql`; today is December 24):
1. Bill 40 is dated and sent December 14. The customer asks, with proof, on December 15. The end is recorded December 22.
2. Bill 41 is dated December 20 and first sent December 23, after the end.
3. Bill 42 corrects 41, dated and sent December 24.

```
bill 41   counted from 2026-12-20   printed due 2027-01-04   reads 2027-01-14 (delayed)
bill 42   counted from 2026-12-20   printed due 2027-01-08   reads 2027-01-18 (delayed)
```

The behaviour is r5's, is in the customer's favour and is not in question; only the sentence is wrong. **Fix:** "A correction of a bill dated before the one named, whose original first went out after the delay ended, has none, whatever date the correction bears." It is a header comment, so no fingerprint changes.

### N2 (executed). A copy of a never-sent bill dated ahead still loses its delay

A never-sent original now "has only its date" (line 2017). If that date is ahead, the copy is counted from a day that has not come, and an end recorded today takes its delay away. r5 did the same.

**Steps** (`h.sql`, second part of H, and I):
1. Bill 41 is dated December 27, held, then voided unsent.
2. Bill 42, of type `duplicate`, names 41. It is dated and sent December 24, under a standing delay.
3. The end is recorded December 24.

Bill 42 is counted from December 27. It reads January 18 before the end and January 8 after it. The same happens where 42 is itself the bill the customer asked about.

**Why it does not block.** Only `duplicate` and `credit_memo` can name a never-sent original (my r5 N1), and a utility has no reason to copy a bill nobody received.

**Fix (tried), if the function is opened again.** Give a never-sent original no day at all, and let the bill's own day decide:

```sql
WHEN ir.id = qr.id THEN coalesce(d.root, d.own)
...
CASE WHEN s.root_at IS NOT NULL THEN least(ir.invoice_date, (s.root_at AT TIME ZONE 'UTC')::date) END AS root
```

Both cases then keep January 18. `battery-35` passes with it up to H9, which refuses because the fingerprint changed. Nothing after H9 ran.

### N3 (executed). "Never went out never will" is not always true

The comment at lines 2015 to 2016 says an original behind a later bill that never went out never will. The database does not enforce that. As `tally_app` I issued a `duplicate` of a bill still in draft, then issued the original.

The copy was sent December 19 and read January 13. The end was recorded December 23. When the original went out on December 24, the copy's date fell back to January 3 (`h.sql`, first part of H).

This is the same odd shape in a different order, and it changes once, not daily. The N2 fix does not cover it. Softening the comment is enough here. Whether a copy of an unsent bill should be refused at all is a question for the billing rules, not this patch.

---

## The standing questions

1. **Design and rulings.** Still implemented. r6 changes no ruling.
2. **Paths around.** None new.
3. **Earlier patches.** r6 touches nothing of theirs, and the ports are unchanged.
4. **Concurrency.** r6 adds no lock and changes no order.
5. **Tests.** The seven new checks are as strong as their labels.
6. **Limits L1 to L11.** None blocks the patch. L6 needs N1's correction.
