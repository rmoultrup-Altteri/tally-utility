# Opus review: v5.4.2-35 r5 (what lateness costs)

**Date:** 2026-12-24. **Verdict: ready.** No blocking item, no should-fix, five notes.

**Should anything hold the patch back? No.** My r4 findings are closed. The new rule does what Ryan decided, and in an exhaustive comparison it takes the delay from no bill whose original went out before the end.

N1 is the one flaw in the new logic. A bill whose original never went out has no fixed day, so its answer can change overnight. -10 already refuses the ordinary way to make such a bill, so I do not ask for another round. If the function is opened again for any reason, take the one-line fix.

## What I ran

- The brief's md5 and all 45 file md5s match.
- Strict apply on two fresh clones: clean. The second run is skipped by its marker.
- `battery-35`: all checks pass. `terms-35.py`: 0 failures. `mutations-35.py --anchors`: 207 of 207 unique.
- `lateness-35.sh`: `--selftest` passes; all 15 legs pass on the first run (load average about 6).
- Ported batteries 21, 26 and 33, and battery 34: exit 0. The five ported files and `terms-35` are byte-identical to r4.
- Not run: `ci.sh`, the 207 mutations themselves, and the -26 and -33 race scripts (they passed on r4; r5 adds no lock and changes no order).
- My probes put the frozen battery's fixtures ahead of my statements, in one rolled-back transaction. Scripts and outputs are in `/private/tmp/claude-501/s/955566237746/scratchpad/rv35opus-r5/` (`a.sql` to `e.sql`, `grid.sql`, `fixfn.sql`).
- Both my databases are dropped and my files are removed from the container.
- **Independence:** a directory listing, and a `git status` after this review was written, showed me the names of Codex's r5 files, its probes among them. I opened none, and changed no finding afterwards.

Line numbers are those of `patch-35-frozen-r5.sql`.

---

## My r4 findings: is each closed?

| r4 | What it was | Closed? |
|---|---|---|
| S1 | A bill sent after a standing request, but dated before the bill named, had no delay | **Yes** (executed). It now reads 25 days after its date |
| N1 | On a busy machine the race script could report damage that did not happen | **Yes**, with a small remainder: N4 below |
| N2 | The first edit after setup, with no service profile today, did not name the plan | **Yes** (battery P6e2). It keeps P0002 |
| N3 | "Judged by today" was not exact for a plan that starts later | **Yes** (both messages) |
| N4 | A refused load was not told it may cite neither row | **Yes** (battery P6b2) |
| N5 | L3 did not mention payment plans | **Yes** |
| N6 | Column defaults on the rule tables are not pinned | Left, with its reason. Agreed |

---

## N — notes

### N1 (executed). A bill whose original never went out changes its answer from one day to the next

**What goes wrong.** A bill not yet sent is read as if it went out now. The function does the same for an *original* that was held, discarded and never sent (line 2010). Such an original is not waiting to be sent: it never will be. Its "sending day" is therefore today, every day.

**What it does.** Take a later bill that names such an original, where the original is dated before the bill in the standing request. The later bill has the delay while the request stands. After the delay ends it loses it at the next UTC midnight, though it was sent well before the end. r4 kept the delay.

**Steps** (`d.sql`, D1; today is December 24):
1. Bill 40 is dated and sent December 14. The customer asks, with proof, on December 15.
2. Bill 41, dated December 12, is held, then voided unsent (as `tally_app`).
3. Bill 42, of type `duplicate`, names 41. It is dated and sent December 19.
4. The end is recorded on December 23.

```
bill 42                     r4's day     r5's day     r5 reads
before the end is recorded  2026-12-19   2026-12-24   2027-01-13
end recorded December 23    2026-12-19   2026-12-24   2027-01-03   <- printed date; the delay is lost
same, with the fix below    2026-12-19   2026-12-19   2027-01-13
```

**Why it does not block.** -10 refuses a `correction` of a bill that was never issued, and refuses `final`, `prebill`, `regular` and `consolidated` bills that name an original. Only `duplicate` and `credit_memo` get through, as `tally_app` (all executed). A copy of a bill nobody received is not something a utility has reason to send.

**Fix (tried).** Only a bill that is its own original can still be waiting to go out:

```sql
CASE WHEN ir.id = i.id THEN coalesce(ir.first_issued_at, now()) ELSE ir.first_issued_at END AS root_at
```

An original that never went out then has no sending day, and the later bill's own days decide. `battery-35` passes with it up to H9, which refuses because the function's fingerprint changed. Nothing after H9 ran.

### N2 (executed). A draft dated ahead is not quite read "as if it went out now"

The comment (line 2019) says an unsent bill "is printed with the date that will count". That fails in one case. The delay's end is recorded today, and a draft dated three days ahead is then sent today.

- As a draft it reads January 11, with no delay, because its printed date is after the end.
- Once sent it reads January 21, because it went out on the day of the end, which S4h says keeps the delay.

The paper shows the earlier date. The error favours the customer, and it needs a bill dated ahead and sent on the very day the end is recorded. Using `s.root_at` and `s.own_at` inside the two `least(...)` calls (lines 2011–2012) should close it (predicted, not tried). Otherwise, soften the comment.

### N3 (executed). Around UTC midnight, a bill the customer already had can count as later

"On a UTC day after `requested_on`" compares a UTC day with a day the clerk types, which is normally the local one. Suppose two bills go out on one American evening, already the next day in UTC, and the customer asks that same evening. The clerk types the local day. The other bill, dated before the one named, is then covered although the customer had it when they asked. This favours the customer and matches the day of grace in L1. One clause in L6 would state it.

### N4 (read). The race script can still fall back to the old guess

After 60 polls without seeing session A asleep, `two()` starts session B anyway. On a very slow machine the old false FAIL could return. Reporting BROKEN there would remove it. No leg can now pass that should not: a PASS still needs B seen blocked by A, the expected outcome, and the row read back.

### N5 (executed). Five breaks of the new tests are seen only by the fingerprint

I broke the function by hand and ran the battery. Each of these passed every behaviour check and was stopped only at H9:

- For a correction's own sending, dropping "after the request was recorded" (a correction sent later on the day they asked).
- For a correction's own sending, dropping "after the day asked" (one sent before the request was typed in).
- For a correction's own sending, dropping "as if it went out now" (a correction not yet sent).
- Changing "after the day asked" to "on or after" it, for the original.
- The same change, for the correction.

S4o2, S4o3 and S4o5 test the first three for an original only, and M199 removes the correction's whole branch at once. The last two need one check: a bill sent on the day they asked, before the request was recorded, is not a later bill. The fingerprint protects the mirrored function, so these can wait.

---

## The brief's questions on r5

- **Is there a bill r4 covered and r5 does not?** Yes, of two kinds:
  - N1's.
  - A correction whose original first went out after the delay ended, but whose own printed date falls before the end. The bill went out after the end, so no delay is right (executed, `a.sql` B5).
- **Is there one r5 covers that the customer had when they asked?** Only N3's, around midnight, and N1's shape. I compared r4's rule and r5's over 182,952 combinations of printed days, sending days, day asked, day recorded and end, in whole days (`grid.sql`):

  | | Count |
  |---|---|
  | Covered by r4, not by r5 | 565, every one with its original sent after the end |
  | … of these, original bills | 0 |
  | Newly covered by r5 | 5,000 |
  | … of these, already sent by the day asked | 0 |
  | Sent after the day asked and by the end, yet not covered | 0 |

- **Does the order of the four tests hold for every chain?** For every original and correction in that grid, yes. The function looks only at the original and the bill itself, never at a correction between them; L6 says so.
- **Do the proof's locks and the close floor still hold every row the reader reads?** Yes, for sent bills: both ask the same function. An unsent bill is held by neither, as in r4. It is counted once it goes out.
- **The plan rule's catch.** It keeps the original error's code and text, and a changed citation is still refused in its own words (battery P6e3).
- **The seven older checks.** Each is as strong as its label. The sending days they now give put those bills in the customer's hands before the request, which is what the labels say. With the correction's own-date test removed, S4m catches it; with the original's date test removed, S4b does (executed).

## The standing questions

1. **Design and rulings.** Implemented, including Ryan's decision of December 24.
2. **Paths around.** None new, apart from N1's odd shape.
3. **Earlier patches.** Their batteries pass, and the ports are unchanged.
4. **Concurrency.** r5 adds no lock and changes no order.
5. **Tests.** N5 lists what is missing.
6. **Limits L1–L11.** None blocks the patch.
